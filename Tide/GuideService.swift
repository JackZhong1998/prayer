import AVFoundation
import SwiftUI
import Security

enum GuideAPI {
    static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "PrayerCorner.Supabase.Session",
        kSecAttrAccount as String: "personal"
    ]
    #if PERSONAL_TEAM
    static var demoQuery: [String:Any] {
        var match = query
        match[kSecAttrService as String] = "PrayerCorner.DemoPass"
        return match
    }
    static var demoPass: String? { key(demoQuery) }

    // Only an explicit developer launch can provision this device's test pass.
    static func provisionDemo() -> Bool {
        let env = ProcessInfo.processInfo.environment
        guard env["PRAYER_ENABLE_DEMO"] == "1",
              let token = env["PRAYER_DEMO_PASS"], token.count == 64,
              token.allSatisfy({ $0.isHexDigit }) else { return false }
        return store(token, in: demoQuery) && demoPass == token
    }
    #endif
    static func key(_ query: [String:Any] = GuideAPI.query) -> String? {
        var match = query
        match[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(match as CFDictionary,&item) == errSecSuccess,
              let bytes = item as? Data else { return nil }
        return String(data: bytes,encoding: .utf8)
    }
    static func store(_ key: String, in query: [String:Any] = GuideAPI.query) -> Bool {
        if key.isEmpty {
            let result = SecItemDelete(query as CFDictionary)
            return result == errSecSuccess || result == errSecItemNotFound
        }
        let attributes: [String: Any] = [kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary,attributes as CFDictionary)
        if status == errSecItemNotFound {
            return SecItemAdd(query.merging(attributes) { _,new in new } as CFDictionary,nil) == errSecSuccess
        }
        return status == errSecSuccess
    }

    struct Login: Codable {
        let id: String
        let email: String
        let access_token: String
        let refresh_token: String
    }

    static var login: Login? {
        guard let key = key() else { return nil }
        return try? JSONDecoder().decode(Login.self,from: Data(key.utf8))
    }
    static func saveSession(_ data: Data) throws {
        let value = try JSONDecoder().decode(Login.self,from: data)
        guard store(String(decoding: try JSONEncoder().encode(value),as: UTF8.self)) else { throw URLError(.cannotCreateFile) }
    }

    // Keep connections warm across recognition, response generation and speech.
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        return URLSession(configuration:config)
    }()

    // Use the same ephemeral session as speechStream; never send speech or credentials here.
    static func warmCompanion() async {
        guard var request = try? makeRequest([:], token:nil) else { return }
        request.httpMethod = "GET"
        request.httpBody = nil
        request.timeoutInterval = 4
        _ = try? await session.data(for:request)
    }

    private static func makeRequest(_ body:[String:Any], token:String?) throws -> URLRequest {
        let url = URL(string:"https://prayer-corner-api.vercel.app/api/prayer")!
        var request = URLRequest(url:url,timeoutInterval:body["responding"] as? Bool == true || body["action"] as? String == "tts" ? 9 : 60)
        request.httpMethod = "POST"
        if let token { request.setValue("Bearer " + token,forHTTPHeaderField:"Authorization") }
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject:body)
        return request
    }

    static func request(_ body: [String:Any], token: String? = nil) async throws -> Data {
        let (data,response) = try await session.data(for:makeRequest(body,token:token))
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw URLError(.badServerResponse) }
        guard status == 200 else { throw CloudError(status:status) }
        try Task.checkCancellation()
        return data
    }
    struct CloudError: LocalizedError {
        let status: Int
        var errorDescription: String? {
            switch status {
            case 401: return "Sign in again to continue."
            case 404: return "No cloud backup found."
            case 429: return "Request limit reached. Please try later."
            case 503: return "Cloud setup is incomplete. On-device prayer is available."
            case 400,422: return "Check your email, password and confirmation link."
            default: return "Cloud request failed. Your local journal is unchanged."
            }
        }
    }
    actor Client {
        private var refreshing: Task<Login,Error>?
        func send(_ body: [String:Any]) async throws -> Data {
            try await authorized(body) { try await GuideAPI.request(body,token:$0) }
        }

        func speechStream(_ input:String, textOnly:Bool) async throws -> URLSession.AsyncBytes {
            let body:[String:Any] = ["action":"companion","stream":true,"textOnly":textOnly,"input":input]
            return try await authorized(body) { token in
                let request = try GuideAPI.makeRequest(body,token:token)
                let (bytes,response) = try await GuideAPI.session.bytes(for:request)
                guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                guard http.statusCode == 200 else { throw CloudError(status:http.statusCode) }
                guard http.mimeType == "application/x-ndjson" else { throw URLError(.cannotParseResponse) }
                return bytes
            }
        }

        private func authorized<T>(_ body:[String:Any],perform:(String) async throws -> T) async throws -> T {
            #if PERSONAL_TEAM
            if let action = body["action"] as? String, ["asr","tts","plan","today","companion"].contains(action),
               let pass = GuideAPI.demoPass {
                return try await perform("demo." + pass)
            }
            #endif
            guard let current = GuideAPI.login else { throw CloudError(status:401) }
            do { return try await perform(current.access_token) }
            catch let error as CloudError where error.status == 401 {
                if refreshing == nil {
                    refreshing = Task {
                        let data = try await GuideAPI.request(["action":"refresh","refresh_token":current.refresh_token])
                        guard GuideAPI.login?.refresh_token == current.refresh_token else { throw CloudError(status:401) }
                        try GuideAPI.saveSession(data)
                        return try JSONDecoder().decode(Login.self,from:data)
                    }
                }
                defer { refreshing = nil }
                guard let renewed = try await refreshing?.value else { throw CloudError(status:401) }
                return try await perform(renewed.access_token)
            }
        }
    }
    static let client = Client()

    static func plan(mood: Mood, event: String, recent: [PrayerEntry], responding: Bool = false) async throws -> JourneyPlan {
        let input: [String: Any] = ["responding": responding, "mood": mood.rawValue,"intention": String(event.prefix(500)),
            "recent": recent.prefix(3).map { ["event": String($0.event.prefix(240)), "status": $0.status,"reflection": String(($0.reflection ?? "").prefix(180))] }]
        let data = try await client.send(input.merging(["action":"plan"]) { _,new in new })
        struct Reply: Decodable {
            struct Block: Decodable { let text: String? }
            let content: [Block]
        }
        let raw = try JSONDecoder().decode(Reply.self,from: data).content.compactMap(\.text).joined()
        guard let first = raw.firstIndex(of: "{"),let last = raw.lastIndex(of: "}"),first < last else { throw URLError(.cannotParseResponse) }
        let result = try JSONDecoder().decode(JourneyPlan.self,from: Data(raw[first...last].utf8))
        guard result.valid else { throw URLError(.cannotParseResponse) }
        return result
    }

    static func transcribe(_ wav: Data) async throws -> String {
        let data = try await client.send(["action":"asr","audio":wav.base64EncodedString()])
        struct Transcript: Decodable { let text: String }
        return try JSONDecoder().decode(Transcript.self,from: data).text
    }

    static func audio(_ text: String) async throws -> Data {
        let pcm = try await client.send(["action":"tts","text":text])
        guard !pcm.isEmpty,pcm.count.isMultiple(of:2),pcm.count < 12_000_000 else { throw URLError(.cannotDecodeContentData) }
        let samples = pcm.withUnsafeBytes { bytes in
            bytes.bindMemory(to:Int16.self).map { Float($0) / 32768 }
        }
        return speechWave(samples)
    }

    static func speechWave(_ samples:[Float]) -> Data {
        let scaled = PrayerLevel.normalize(samples).map { Int16($0 * 32767) }
        let pcm = scaled.withUnsafeBytes { Data($0) }
        var wav = Data("RIFF".utf8)
        func write<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { wav.append(contentsOf: $0) }
        }
        write(UInt32(pcm.count+36))
        wav.append(Data("WAVEfmt ".utf8))
        write(UInt32(16)); write(UInt16(1)); write(UInt16(1)); write(UInt32(24000))
        write(UInt32(48000)); write(UInt16(2)); write(UInt16(16))
        wav.append(Data("data".utf8)); write(UInt32(pcm.count)); wav.append(pcm)
        return wav
    }
}

@MainActor final class Narrator: ObservableObject {
    private static let recordings: [String:String] = {
        guard let url = Bundle.main.url(forResource:"index",withExtension:"json",subdirectory:"PrayerVoice"),
              let data = try? Data(contentsOf:url) else { return [:] }
        return (try? JSONDecoder().decode([String:String].self,from:data)) ?? [:]
    }()
    private var prepared: (line:String, audio:Task<Data,Error>)?
    func clearPrepared() {
        prepared?.audio.cancel()
        prepared = nil
    }
    func prepare(_ text:String) {
        guard Self.recordings[text] == nil, prepared?.line != text else { return }
        clearPrepared()
        prepared = (text,Task { try await GuideAPI.audio(text) })
    }

    private func recording(_ url:URL) throws -> AVAudioPlayer {
        let file = try AVAudioFile(forReading:url)
        guard file.processingFormat.sampleRate == 24000, file.processingFormat.channelCount == 1,
              let buffer = AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:AVAudioFrameCount(file.length)) else {
            return try AVAudioPlayer(contentsOf:url)
        }
        try file.read(into:buffer)
        guard let channel = buffer.floatChannelData?[0] else { return try AVAudioPlayer(contentsOf:url) }
        let samples = Array(UnsafeBufferPointer(start:channel,count:Int(buffer.frameLength)))
        return try AVAudioPlayer(data:GuideAPI.speechWave(samples))
    }

    private var player: AVAudioPlayer?
    private var job: Task<Void,Never>?
    private var paused = false
    @Published var waiting = false
    @Published var fallback = false
    var isSpeaking: Bool { waiting || player?.isPlaying == true }
    func stop() {
        job?.cancel()
        player?.stop()
        player = nil
        waiting = false
        paused = false

    }
    func pause() {
        guard isSpeaking else { return }
        paused = true
        player?.pause()

    }
    func resume() {
        if paused { player?.play() }
        paused = false

    }
    func read(_ text: String, cloud: Bool, substitute: String? = nil) {
        stop()
        fallback = false
        if AVAudioSession.sharedInstance().category != .playAndRecord {
            try? AVAudioSession.sharedInstance().setCategory(.playback,mode:.spokenAudio)
        }
        if let file = Self.recordings[text],
           let url = Bundle.main.url(forResource:file,withExtension:nil,subdirectory:"PrayerVoice"),
           let audio = try? recording(url), audio.play() {
            player = audio
            #if PRAYER_REHEARSAL
            print("PLAY", file,audio.duration)
            #endif
            return
        }
        guard cloud else { useRecording(substitute); return }
        let pending = prepared?.line == text ? prepared?.audio : nil
        if pending != nil { prepared = nil }
        waiting = true
        job = Task {
            do {
                let data: Data
                if let pending { data = try await pending.value }
                else { data = try await GuideAPI.audio(text) }
                try Task.checkCancellation()
                let audio = try AVAudioPlayer(data: data)
                player = audio
                if !paused && !audio.play() { throw URLError(.cannotDecodeContentData) }
            } catch {
                guard !Task.isCancelled else { return }
                useRecording(substitute)
            }
            waiting = false
        }
    }
    private func useRecording(_ line:String?) {
        fallback = true
        guard let line, let file = Self.recordings[line],
              let url = Bundle.main.url(forResource:file,withExtension:nil,subdirectory:"PrayerVoice"),
              let audio = try? recording(url) else { return }
        player = audio
        if !paused { audio.play() }
    }
}

@MainActor final class CloudInput: ObservableObject {
    private var recorder: AVAudioRecorder?
    private var task: Task<Void,Never>?
    @Published var recording = false
    @Published var busy = false
    func cancel() {
        task?.cancel()
        if let recorder {
            recorder.stop()
            recorder.deleteRecording()
            try? AVAudioSession.sharedInstance().setActive(false,options: .notifyOthersOnDeactivation)
        }
        recorder = nil
        recording = false
        busy = false
    }
    func toggle(_ completion: @escaping (String?) -> Void) {
        if recording { recorder?.stop(); return }
        guard !busy else { return }
        busy = true
        task = Task {
            do {
                guard await AVAudioApplication.requestRecordPermission() else { throw URLError(.noPermissionsToReadFile) }
                try Task.checkCancellation()
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord,mode: .measurement,options: .defaultToSpeaker)
                try session.setActive(true)
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".wav")
                defer { try? FileManager.default.removeItem(at: url) }
                let mic = try AVAudioRecorder(url: url,settings: [AVFormatIDKey:kAudioFormatLinearPCM,AVSampleRateKey:16000,AVNumberOfChannelsKey:1,AVLinearPCMBitDepthKey:16])
                recorder = mic
                guard mic.record(forDuration: 60) else { throw URLError(.cannotCreateFile) }
                recording = true
                while mic.isRecording { try await Task.sleep(for: .milliseconds(100)) }
                try Task.checkCancellation()
                recording = false
                try session.setActive(false,options: .notifyOthersOnDeactivation)
                let bytes = try Data(contentsOf: url)
                mic.deleteRecording()
                recorder = nil
                let result = try await GuideAPI.transcribe(bytes)
                try Task.checkCancellation()
                busy = false
                completion(result)
            } catch {
                if !Task.isCancelled { cancel(); completion(nil) }
            }
        }
    }
}

struct ServicePanel: View {
    @AppStorage("guideCloud") var enabled = false
    @AppStorage("usePrayerHistory") var history = false
    var body: some View {
        VStack(spacing: 16) {
            Text("Voice & memory").editorial()
            Text("Cloud guidance sends tapped recordings, narrated text and journey intentions to a third-party service. Your room map and camera stay on this phone.").font(.callout)
            if GuideAPI.login != nil {
                Toggle("Enable cloud guidance",isOn:$enabled)
                if enabled {
                    Toggle("Include up to 3 recent prayers when creating my journey",isOn:$history)
                }
            } else {
                Text("Sign in under Account to enable cloud guidance. Your phone can guide you offline.").font(.callout)
            }
            Link("Service provider privacy policy",destination: URL(string:"https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy.html")!)
        }
    }
}

// All buffers are mono 24 kHz signed 16-bit little-endian PCM on the wire.
@MainActor final class CompanionPlayback: ObservableObject {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate:24000,channels:1)!
    private var pending = Data()
    private var queued = 0
    private var generation = UUID()
    private(set) var started = false
    var playing:Bool { queued > 0 }

    init() {
        engine.attach(node)
        engine.connect(node,to:engine.mainMixerNode,format:format)
    }

    func append(_ bytes:Data, final:Bool = false) throws {
        pending.append(bytes)
        guard !final || pending.count.isMultiple(of:2) else { throw URLError(.cannotDecodeContentData) }
        guard final || pending.count >= 4800 else { return }
        let frames = pending.count / 2
        guard frames > 0 else { return }
        guard let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else { throw URLError(.cannotDecodeContentData) }
        buffer.frameLength = buffer.frameCapacity
        pending.withUnsafeBytes { raw in
            for i in 0..<frames {
                channel[i] = Float(raw.loadUnaligned(fromByteOffset:i*2,as:Int16.self))/32768
            }
        }
        pending = Data(pending.dropFirst(frames*2))
        if !engine.isRunning {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback,mode:.spokenAudio)
            try session.setActive(true)
            try engine.start()
        }
        let key = generation
        queued += 1
        node.scheduleBuffer(buffer,completionCallbackType:.dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.generation == key else { return }
                self.queued -= 1
            }
        }
        if !started { node.play(); started = true }
    }

    func stop() {
        generation = UUID()
        if started { node.stop() }
        if engine.isRunning { engine.stop() }
        pending = Data()
        queued = 0
        started = false
    }
}
