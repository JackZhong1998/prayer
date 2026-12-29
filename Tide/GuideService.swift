import AVFoundation
import SwiftUI
import Security

enum GuideAPI {
    static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "PrayerCorner.Supabase.Session",
        kSecAttrAccount as String: "personal"
    ]
    static func key() -> String? {
        var match = query
        match[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(match as CFDictionary,&item) == errSecSuccess,
              let bytes = item as? Data else { return nil }
        return String(data: bytes,encoding: .utf8)
    }
    static func store(_ key: String) -> Bool {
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

    static func request(_ body: [String:Any], token: String? = nil) async throws -> Data {
        let url = URL(string:"https://prayer-corner-api.vercel.app/api/prayer")!
        var request = URLRequest(url:url,timeoutInterval:60)
        request.httpMethod = "POST"
        if let token { request.setValue("Bearer " + token,forHTTPHeaderField:"Authorization") }
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject:body)
        let session = URLSession(configuration:.ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data,response) = try await session.data(for:request)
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
            guard let current = GuideAPI.login else { throw CloudError(status:401) }
            do { return try await GuideAPI.request(body,token:current.access_token) }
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
                return try await GuideAPI.request(body,token:renewed.access_token)
            }
        }
    }
    static let client = Client()

    static func plan(mood: Mood, event: String, recent: [PrayerEntry]) async throws -> JourneyPlan {
        let input: [String: Any] = ["mood": mood.rawValue,"intention": String(event.prefix(500)),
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
        guard pcm.count.isMultiple(of: 2),pcm.count < 12_000_000 else { throw URLError(.cannotDecodeContentData) }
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
    private let local = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var job: Task<Void,Never>?
    private var paused = false
    @Published var waiting = false
    @Published var fallback = false
    var isSpeaking: Bool { waiting || local.isSpeaking || player?.isPlaying == true }
    func stop() {
        job?.cancel()
        player?.stop()
        player = nil
        waiting = false
        paused = false
        local.stopSpeaking(at: .immediate)
    }
    func pause() {
        paused = true
        player?.pause()
        local.pauseSpeaking(at: .immediate)
    }
    func resume() {
        paused = false
        player?.play()
        local.continueSpeaking()
    }
    func read(_ text: String, cloud: Bool) {
        stop()
        fallback = false
        try? AVAudioSession.sharedInstance().setCategory(.playback,mode: .spokenAudio)
        if !cloud { systemRead(text); return }
        waiting = true
        job = Task {
            do {
                let data = try await GuideAPI.audio(text)
                try Task.checkCancellation()
                let audio = try AVAudioPlayer(data: data)
                player = audio
                if !paused && !audio.play() { throw URLError(.cannotDecodeContentData) }
            } catch {
                guard !Task.isCancelled else { return }
                fallback = true
                systemRead(text)
            }
            waiting = false
        }
    }
    private func systemRead(_ text: String) {
        let line = AVSpeechUtterance(string: text)
        line.voice = AVSpeechSynthesisVoice(language: "en-US")
        line.rate = 0.42
        local.speak(line)
        if paused { local.pauseSpeaking(at: .immediate) }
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
            Text("Cloud guidance sends tapped recordings, narrated text and journey intentions through Prayer Corner to DeepSeek. Your room map and camera stay on this phone.").font(.callout)
            if GuideAPI.login != nil {
                Toggle("Enable DeepSeek",isOn:$enabled)
                if enabled {
                    Toggle("Include up to 3 recent prayers when creating my journey",isOn:$history)
                }
            } else {
                Text("Sign in under Account to enable cloud guidance. Your phone can guide you offline.").font(.callout)
            }
            Link("DeepSeek privacy policy",destination: URL(string:"https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy.html")!)
        }
    }
}
