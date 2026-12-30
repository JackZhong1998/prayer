import SwiftUI
import AVFoundation

private struct Comfort: Codable, Hashable {
    let label, detail: String
}
private struct Moment: Codable {
    let line: String
    let words: [Comfort]

    static func local(_ mood: Mood) -> Moment {
        let pair: (String,String)
        switch mood {
        case .anxiety: pair = ("You can take this one breath at a time.", "Courage")
        case .sleep: pair = ("What’s unfinished can wait until morning.", "Rest")
        case .relationships: pair = ("You can care deeply and still leave room for yourself.", "Grace")
        case .gratitude: pair = ("Even a small kindness is worth lingering over.", "Grateful")
        case .silence: pair = ("You can come to God without finding the right words.", "Stillness")
        }
        return Moment(line:pair.0,words:[
            Comfort(label:pair.1,detail:pair.0 + " " + mood.request),
            Comfort(label:"I am enough",detail:"You have nothing to prove in this quiet moment."),
            Comfort(label:"Let go",detail:"Relax your shoulders. Let one worry rest in God’s hands."),
            Comfort(label:"I am loved",detail:"God’s love has room for you exactly as you are today.")
        ])
    }
}
private struct Deck: Decodable { let cards:[Moment] }
private struct VoiceFrame: Decodable {
    let text, pcm, error:String?
    let done, complete:Bool?
}
private struct ResponseEnvelope: Decodable {
    struct Block: Decodable { let text:String? }
    let content:[Block]
}

private func generate<T:Decodable>(_ action:String, _ input:[String:Any]) async throws -> T {
    let data = try JSONSerialization.data(withJSONObject:input)
    let result = try await GuideAPI.client.send(["action":action,"input":String(decoding:data,as:UTF8.self),"responding":action == "companion"])
    let raw = try JSONDecoder().decode(ResponseEnvelope.self,from:result).content.compactMap(\.text).joined()
    guard let a = raw.firstIndex(of:"{"), let b = raw.lastIndex(of:"}"), a<b else { throw URLError(.cannotParseResponse) }
    return try JSONDecoder().decode(T.self,from:Data(raw[a...b].utf8))
}

@MainActor struct TodayView: View {
    @Binding var talking:Bool
    let diary:Diary
    let remember, share, cloud, ready:Bool
    @AppStorage("prayerCloudOptIn") private var consent = false
    @AppStorage("instantSpeech") private var instantSpeech = true
    @State private var startAfterConsent = false
    @StateObject private var recorder = CloudInput()
    @State private var manual = false
    let library, favorite:(Mood)->Void
    let settings, support:()->Void
    let save:(String,Mood)->Void
    @AppStorage("todayTouch") private var touch = true
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("todayVerses") private var seen = ""
    @State private var now = Date()
    @State private var position:Int? = 0
    private var index:Int { position ?? 0 }
    @State private var player:AVAudioPlayer?
    @State private var fallback = false
    @State private var cards:[Moment] = []
    @State private var chosen:Comfort?
    @State private var breathing = false
    @State private var inhale = false
    @State private var voice = AVSpeechSynthesizer()
    @StateObject private var quickVoice = QuickReplyVoice()
    @StateObject private var mic = PrayerListener()
    @StateObject private var stream = CompanionPlayback()
    @State private var job:Task<Void,Never>?
    @State private var earlyReply: (words:String, work:Task<URLSession.AsyncBytes,Error>)?
    @State private var lastWords = ""
    @State private var reading = false
    @State private var status = ""
    @State private var line = ""
    @State private var turns:[String] = []
    @State private var notes:[String] = []
    @State private var alertSettings = false
    @State private var localOnly = false

    private var period:String { Self.period(at:now) }
    private static func period(at date:Date) -> String {
        switch Calendar.current.component(.hour,from:date) {
        case 5..<12: return "morning"
        case 12..<18: return "afternoon"
        default: return "evening"
        }
    }
    private var topics:[Mood] {
        let first:Mood = remember && (!cloud || share) ? diary.entries.first?.verse ?? .silence : .silence
        let next:Mood = period == "evening" ? .sleep : period == "morning" ? .gratitude : .anxiety
        var result = [first]
        for item in [next,.relationships,.gratitude,.anxiety] where !result.contains(item) { result.append(item) }
        return Array(result.prefix(3))
    }
    private var recent:[String] {
        guard share else { return [] }
        return diary.entries.prefix(3).map { String($0.event.prefix(180)) + " · " + $0.status + " " + String(($0.reflection ?? "").prefix(80)) }
    }
    private var topic:Mood { topics[index] }
    private func moment(_ i:Int) -> Moment { cards.isEmpty ? .local(topics[i]) : cards[i] }
    private func pulse() {
        if touch { UIImpactFeedbackGenerator(style:.soft).impactOccurred(intensity:0.8) }
    }

    var body:some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing:20) {
                upper
                lower.id("comfort")
            }
        }.scrollIndicators(.hidden).allowsHitTesting(!talking).accessibilityHidden(talking)
        .onChange(of:chosen) { _,choice in
            if choice != nil {
                withAnimation(reduced ? nil:.easeOut(duration:0.36)) { proxy.scrollTo("comfort",anchor:.bottom) }
            }
        }
        }
        .buttonStyle(.plain)
        .overlay { if talking { conversation } }
        .alert("Voice companion",isPresented:$alertSettings) {
            if ready {
                Button("Enable & Open Up") { startAfterConsent = true; consent = true }
            } else { Button("AI account",action:settings) }
            Button("Cancel",role:.cancel) {}
        } message:{
            Text(ready ? "Personalized guidance sends your spoken or typed words and narration text to DeepSeek for responses and audio. You can turn it off in My Story." : "Sign in to your AI account to open up. You can listen to cards offline.")
        }
        .onChange(of:cloud) { _,enabled in
            if enabled && startAfterConsent { startAfterConsent = false; beginTalk() }
        }
        .onChange(of:topic,initial:true) { _,item in
            let previous = seen.split(separator:"|").map(String.init).filter { $0 != item.rawValue }
            seen = ([item.rawValue] + previous).joined(separator:"|")
        }
        .onChange(of:index) { _,_ in stop(); chosen = nil; breathing = false }
        .onReceive(Timer.publish(every:60,on:.main,in:.common).autoconnect()) { time in
            if !talking && !reading && !breathing { now = time }
        }
        .onChange(of:phase) { _,p in
            if p == .background { finish(); breathing = false }
            if p == .active && !talking { now = Date() }
        }
        .onDisappear { finish(); breathing = false }
        .task(id:period + String(cloud) + recent.joined()) {
            localOnly = false
            chosen = nil
            if !talking { cards = [] }
            guard cloud else { return }
            let deck:Deck? = try? await generate("today",["period":period,"verses":topics.map{$0.reading.card},"recent":recent])
            guard !Task.isCancelled else { return }
            guard let deck, deck.cards.count == 3, deck.cards.allSatisfy({ card in
                (1...135).contains(card.line.count) && card.words.count == 4 && card.words.allSatisfy {
                    (1...25).contains($0.label.count) && (1...220).contains($0.detail.count)
                }
            }) else { localOnly = true; return }
            if !talking && !reading && chosen == nil { cards = deck.cards; localOnly = false }
        }
    }

    private var upper:some View {
        VStack(spacing:14) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:5) {
                    Text(now.formatted(.dateTime.weekday(.wide).month().day())).eyebrow()
                    Text("Good " + period).editorial(29)
                }
                Spacer()
                Button { library(topic) } label: {
                    HStack(spacing:5) {
                        Image(systemName:"clock.arrow.circlepath").font(.body)
                        Text("History").font(.footnote.weight(.medium))
                    }.foregroundStyle(Color.antiqueGold).padding(.horizontal,12).frame(minHeight:44).prayerGlass()
                }.accessibilityLabel("Verse history")
            }.padding(.horizontal,24)
            ScrollView(.horizontal) {
                HStack(spacing:12) {
                    ForEach([2,0,1],id:\.self) { i in
                        card(i).containerRelativeFrame(.horizontal).id(i)
                            .scrollTransition { view,phase in
                                view.scaleEffect(y:phase.isIdentity ? 1:0.93)
                            }
                    }
                }.scrollTargetLayout()
            }.scrollIndicators(.hidden).contentMargins(.horizontal,32,for:.scrollContent)
                .scrollTargetBehavior(.viewAligned).defaultScrollAnchor(.center)
                .scrollPosition(id:$position,anchor:.center)
            HStack(spacing:6) {
                ForEach([2,0,1],id:\.self) { i in
                    Capsule().fill(i == index ? Color.antiqueGold:.giltLine).frame(width:i == index ? 18:5,height:5)
                }
            }
            if localOnly || fallback {
                Text(fallback ? "Using device voice" : "Offline reflections").font(.caption).foregroundStyle(Color.mutedInk)
            }
        }.padding(.top,14)
    }

    private func card(_ i:Int) -> some View {
        let item = topics[i]
        let saved = diary.favorites.contains(item)
        let active = reading && i == index
        return VStack(alignment:.leading,spacing:12) {
            Text(moment(i).line).editorial(25).lineSpacing(2)
            Text(item.reading.words).font(.system(size:17,design:.serif)).italic().lineSpacing(3)
                .foregroundStyle(Color.prayerInk).fixedSize(horizontal:false,vertical:true)
            Text(item.reading.source).eyebrow()
            Spacer(minLength:48)
            HStack(spacing:6) {
                Button { pulse(); favorite(item) } label: {
                    Image(systemName:saved ? "heart.fill":"heart").font(.title3)
                        .foregroundStyle(saved ? Color.antiqueGold:.mutedInk).frame(width:44,height:44)
                }.accessibilityLabel(saved ? "Remove favorite":"Save verse")
                Spacer(minLength:0)
                Button {
                    if active { stop() }
                    else { read(moment(i).line + " " + item.reading.words + " Lord, " + item.request + " Amen.") }
                } label: {
                    ViewThatFits(in:.horizontal) {
                        HStack(spacing:4) {
                            Image(systemName:active ? "stop.fill":"play")
                            Text(active ? "Stop":"Listen")
                        }.fixedSize()
                        Image(systemName:active ? "stop.fill":"play")
                    }.font(.footnote).padding(.horizontal,10).frame(minWidth:44,minHeight:44)
                        .foregroundStyle(Color.antiqueGold).prayerGlass()
                }.accessibilityLabel(active ? "Stop" : "Listen")
                Button {
                    stop()
                    guard cloud else { alertSettings = true; return }
                    beginTalk()
                } label: {
                    Label("Open Up",systemImage:"waveform").font(.subheadline.weight(.semibold))
                        .padding(.horizontal,15).frame(minHeight:48)
                        .foregroundStyle(Color.prayerInk).goldSurface()
                }.layoutPriority(1).accessibilityLabel("Open Up")
            }.labelStyle(.titleAndIcon).padding(.leading,-8)
        }.multilineTextAlignment(.leading).padding(.horizontal,22).padding(.top,26).padding(.bottom,16)
            .frame(maxWidth:.infinity,minHeight:344,maxHeight:.infinity,alignment:.leading)
            .background { Horizon(palette:i) }
            .clipShape(RoundedRectangle(cornerRadius:28))
            .shadow(color:Color.antiqueGold.opacity(0.14),radius:12,y:6)
            .padding(.vertical,12)
    }

    private var lower:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("A Moment for You").editorial(25)
            if let chosen {
                Text(chosen.detail).editorial(19).foregroundStyle(Color.antiqueGold)
                    .multilineTextAlignment(.leading).lineSpacing(3)
                    .transition(.opacity.combined(with:.move(edge:.top)))
            }
            Text(breathing ? (inhale ? "Breathe in":"Breathe out") : "Tap for comfort · Hold to breathe").font(.subheadline).foregroundStyle(Color.mutedInk)
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12) {
            ForEach(moment(index).words,id:\.self) { word in
                Text(word.label).font(.system(size:18,design:.serif))
                    .padding(.horizontal,8).frame(maxWidth:.infinity,minHeight:48)
                    .background(chosen == word ? Color.dawn : .white,in:Capsule())
                    .shadow(color:Color.antiqueGold.opacity(0.11),radius:9,y:4)
                    .shadow(color:Color.champagne.opacity(chosen == word ? 0.25:0),radius:20)
                    .scaleEffect(chosen == word && !reduced ? (inhale ? 1.16:1.06):1)
                    .foregroundStyle(chosen == nil || chosen == word ? Color.prayerInk : .mutedInk)
                    .onTapGesture { select(word,false) }
                    .onLongPressGesture { select(word,true) }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { select(word,false) }
                    .accessibilityAction(named:"Breathe") { select(word,true) }
            }
            }

        }.padding(.horizontal,26).padding(.bottom,32)
        .task(id:breathing) {
            guard breathing else { return }
            for _ in 0..<4 {
                withAnimation(reduced ? nil:.easeInOut(duration:3)) { inhale.toggle() }
                pulse()
                do { try await Task.sleep(for:.seconds(3)) } catch { return }
            }
            breathing = false
        }
    }
    private func select(_ word:Comfort,_ breathe:Bool) {
        stop()
        if !breathe { pulse() }
        withAnimation(reduced ? nil:.easeOut(duration:0.45)) {
            chosen = word
            inhale = false
            breathing = breathe
        }
    }

    private func beginTalk() {
        mic.warmVoiceChat()
        if cloud && instantSpeech { Task { await GuideAPI.warmCompanion() } }
        manual = false
        breathing = false
        lastWords = ""
        talking = true
        read(moment(index).line + " Take your time. I’m listening.")
    }

    private var conversation:some View {
        VStack(spacing:16) {
            Text("AI companion").eyebrow()
            Text(topic.reading.source).font(.caption).foregroundStyle(Color.mutedInk)
            TimelineView(.animation(minimumInterval:1.0/24,paused:reduced)) { tick in
                let time = reduced ? 0 : tick.date.timeIntervalSinceReferenceDate
                let pulse = sin(time * (reading ? 3.0 : 1.7))
                ZStack {
                    Circle().fill(RadialGradient(colors:[Color.white,.dawn,.clear],center:.center,startRadius:6,endRadius:90))
                    ForEach(0..<3) { ring in
                        Circle().stroke(Color.antiqueGold.opacity(0.44-Double(ring)*0.10),lineWidth:1)
                            .frame(width:84+CGFloat(ring)*32,height:84+CGFloat(ring)*32)
                            .scaleEffect(1+0.08*pulse)
                    }
                    Image(systemName:mic.active || recorder.recording ? "mic":"waveform")
                        .font(.title).foregroundStyle(Color.antiqueGold)
                }
            }.frame(height:172).accessibilityHidden(true)
            Text(recorder.recording ? "Recording…" : recorder.busy ? "Transcribing…" : status)
                .font(.subheadline.weight(.medium)).foregroundStyle(Color.antiqueGold)
            ScrollView {
                VStack(spacing:16) {
                    if !lastWords.isEmpty && line != lastWords && mic.partial.isEmpty {
                        Text("“" + lastWords + "”").font(.callout).lineLimit(2).foregroundStyle(Color.mutedInk)
                    }
                    Text(mic.partial.isEmpty ? line:mic.partial).editorial(23).lineSpacing(4)
                        .frame(maxWidth:.infinity).id(line)
                }
            }.scrollIndicators(.hidden)
            if manual {
                Text("Tap Record to send up to 60 seconds of audio to DeepSeek for transcription.").font(.caption)
            }
            HStack {
                if manual {
                    Button(recorder.recording ? "Send":"Record",systemImage:"mic") {
                        if !recorder.recording { stop() }
                        recorder.toggle { words in
                            if let words, !words.isEmpty { respond(words) }
                            else { status = "Check microphone access and try again." }
                        }
                    }.disabled(recorder.busy && !recorder.recording)
                } else {
                    Button(reading ? "Interrupt" : mic.active ? "Send":"Speak",systemImage:"mic") {
                        if mic.active { mic.finish() } else { listen() }
                    }
                }
                Button("End",systemImage:"xmark") { finish() }
            }.buttonStyle(SoftButton())
            Text(remember ? "Your words will be saved in My Story." : "This conversation won’t be saved.").font(.caption)
        }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background {
                ZStack {
                    Color.ivory
                    Horizon(palette:index).opacity(0.44)
                }.ignoresSafeArea()
            }
    }
    private func stop() {
        job?.cancel()
        discardCandidate()
        mic.onCandidate = nil
        quickVoice.stop()
        stream.stop()
        recorder.cancel()
        mic.stop()
        player?.stop()
        player = nil
        voice.stopSpeaking(at:.immediate)
        reading = false
    }
    private func finish() {
        stop()
        talking = false
        if remember && !notes.isEmpty { save(notes.joined(separator:"\n"),topic) }
        turns = []
        notes = []
    }
    private func read(_ text:String) {
        stop()
        line = text
        reading = true
        status = notes.isEmpty ? "Preparing voice…" : "Preparing to speak…"
        fallback = false
        job = Task {
            try? AVAudioSession.sharedInstance().setCategory(.playback,mode:.spokenAudio)
            let fast = instantSpeech && talking
            if cloud && !fast {
                do {
                    let audio = try await GuideAPI.audio(text)
                    try Task.checkCancellation()
                    let output = try AVAudioPlayer(data:audio)
                    guard output.play() else { throw URLError(.cannotDecodeContentData) }
                    player = output
                } catch {
                    guard !Task.isCancelled else { return }
                    fallback = true
                }
            }
            if fast { quickVoice.enqueue(text) }
            else if player == nil {
                let speech = AVSpeechUtterance(string:text)
                speech.voice = AVSpeechSynthesisVoice(language:"en-US")
                speech.rate = 0.45
                voice.speak(speech)
            }
            status = fallback ? "Speaking · device voice" : "Speaking"
            repeat { try? await Task.sleep(for:.milliseconds(120)) }
            while (player?.isPlaying == true || voice.isSpeaking || quickVoice.busy) && !Task.isCancelled
            guard !Task.isCancelled else { return }
            reading = false
            if talking { if manual { status = "Tap Record to reply" } else { listen() } }
        }
    }
    private func listen() {
        stop()
        status = "Listening…"
        mic.conversational = true
        if instantSpeech { mic.onCandidate = anticipate }
        mic.start(words:respond) { detail in
            discardCandidate()
            manual = true
            status = detail
        }
    }
    private func discardCandidate() {
        guard let old = earlyReply else { return }
        earlyReply = nil
        old.work.cancel()
        Task { if let stream = try? await old.work.value { stream.task.cancel() } }
    }
    private func requestReply(_ words:String) async throws -> URLSession.AsyncBytes {
        let input:[String:Any] = ["period":Self.period(at:Date()),"verse":topic.reading.card,"comfort":moment(index).line,"recent":recent,"turns":turns.suffix(6).map { String($0.prefix(210)) },"utterance":String(words.prefix(600))]
        let payload = try JSONSerialization.data(withJSONObject:input)
        return try await GuideAPI.client.speechStream(String(decoding:payload,as:UTF8.self),textOnly:instantSpeech)
    }
    private func anticipate(_ words:String?) {
        discardCandidate()
        guard let words, talking, instantSpeech, !PrayerEntry.needsSupport(words) else { return }
        earlyReply = (words,Task { try await requestReply(words) })
    }
    private func respond(_ words:String) {
        guard talking, !words.isEmpty else { return }
        mic.stop()
        if PrayerSpeech.normalized(words) == "amen" { finish(); return }
        if PrayerEntry.needsSupport(words) { finish(); support(); return }
        if earlyReply?.words != words { discardCandidate() }
        let candidate = earlyReply?.work
        earlyReply = nil
        lastWords = words
        notes.append(words)
        line = words
        status = "Thinking…"
        job = Task {
            var spoken = ""
            var response = ""
            var complete = false
            var finished = false
            do {
                let bytes:URLSession.AsyncBytes
                if let candidate {
                    bytes = try await withTaskCancellationHandler(operation:{ try await candidate.value },onCancel:{ candidate.cancel() })
                } else { bytes = try await requestReply(words) }
                defer { bytes.task.cancel() }
                for try await raw in bytes.lines {
                    try Task.checkCancellation()
                    let frame = try JSONDecoder().decode(VoiceFrame.self,from:Data(raw.utf8))
                    if let token = frame.text {
                        response += token
                        line = response
                        if !reading { status = "Preparing voice…" }
                    }
                    if frame.complete == true { complete = true }
                    if frame.error != nil { throw URLError(.networkConnectionLost) }
                    if instantSpeech {
                        let tail = response.dropFirst(spoken.count)
                        if complete || tail.trimmingCharacters(in:.whitespaces).last.map({ ".!?。！？".contains($0) }) == true {
                            let phrase = tail.trimmingCharacters(in:.whitespacesAndNewlines)
                            if !phrase.isEmpty {
                                quickVoice.enqueue(phrase)
                                reading = true
                                status = "Speaking"
                            }
                            spoken = response
                        }
                        if complete {
                            finished = true
                            break
                        }
                        continue
                    }
                    if let pcm = frame.pcm, let bytes = Data(base64Encoded:pcm) {
                        try stream.append(bytes)
                        if stream.started && !reading {
                            reading = true
                            status = "Speaking"
                        }
                    }
                    if frame.done == true {
                        try stream.append(Data(),final:true)
                        finished = true
                        break
                    }
                }
                guard finished, complete, stream.started || !spoken.isEmpty else { throw URLError(.cannotDecodeContentData) }
                turns += ["User: " + String(words.prefix(260)), "AI: " + String(response.prefix(260))]
                bytes.task.cancel()
                while stream.playing || quickVoice.busy { try await Task.sleep(for:.milliseconds(40)) }
                try Task.checkCancellation()
                stream.stop()
                reading = false
                if talking { if manual { status = "Tap Record to reply" } else { listen() } }
            } catch {
                guard !Task.isCancelled, talking else { return }
                let heard = stream.started || !spoken.isEmpty
                quickVoice.stop()
                stream.stop()
                reading = false
                if !heard && complete && !response.isEmpty {
                    turns += ["User: " + String(words.prefix(260)), "AI: " + String(response.prefix(260))]
                    read(response)
                } else {
                    status = heard ? "Audio interrupted. Tap Speak to continue." : error.localizedDescription
                }
            }
        }

    }
}

private struct Horizon:View {
    let palette:Int
    var body:some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let x = w * [0.74,0.34,0.58][palette]
            let y = h - [96,106,90][palette]
            ZStack {
                LinearGradient(colors:[.white,.ivory,.dawn],startPoint:.top,endPoint:.bottom)
                Canvas { context, _ in
                    context.translateBy(x:x,y:y)
                    for i in 0...36 {
                        var ray = Path()
                        ray.move(to:CGPoint(x:22,y:0))
                        ray.addLine(to:CGPoint(x:i.isMultiple(of:3) ? 84 : 58,y:0))
                        context.stroke(ray,with:.color(.champagne.opacity(0.55)),lineWidth:0.75)
                        context.rotate(by:.degrees(-5))
                    }
                }
                Circle().fill(Color.white).frame(width:36,height:36)
                    .shadow(color:Color.champagne.opacity(0.65),radius:9).position(x:x,y:y)
                ForEach(0..<3) { layer in
                    Path { p in
                        let y = y + CGFloat(layer)*12
                        p.move(to:CGPoint(x:0,y:h))
                        for n in 0...80 {
                            let t = CGFloat(n)/80
                            let wave = sin(t*6+CGFloat(layer)*2)*9 + cos(t*13+CGFloat(layer))*5
                            p.addLine(to:CGPoint(x:t*w,y:y+wave))
                        }
                        p.addLine(to:CGPoint(x:w,y:h))
                        p.closeSubpath()
                    }.fill(layer == 0 ? Color.champagne.opacity(0.24) : Color.white.opacity(0.65))
                }
            }
        }
    }
}

// AVSpeechSynthesizer.isSpeaking can still be false immediately after enqueue.
@MainActor private final class QuickReplyVoice: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    private let synth = AVSpeechSynthesizer()
    private var pending = Set<ObjectIdentifier>()
    var busy: Bool { !pending.isEmpty }
    override init() {
        super.init()
        synth.delegate = self
    }
    func enqueue(_ phrase:String) {
        let speech = AVSpeechUtterance(string:phrase)
        speech.voice = AVSpeechSynthesisVoice(language:"en-US")
        speech.rate = 0.47
        pending.insert(ObjectIdentifier(speech))
        synth.speak(speech)
    }
    func stop() {
        pending.removeAll()
        synth.stopSpeaking(at:.immediate)
    }
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer, didFinish utterance:AVSpeechUtterance) {
        let key = ObjectIdentifier(utterance)
        Task { @MainActor in self.pending.remove(key) }
    }
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer, didCancel utterance:AVSpeechUtterance) {
        let key = ObjectIdentifier(utterance)
        Task { @MainActor in self.pending.remove(key) }
    }
}
