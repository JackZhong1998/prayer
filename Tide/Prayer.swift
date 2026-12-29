import Combine
import SwiftUI
import AVFoundation
import UserNotifications

@main struct PrayerCornerApp: App {
    var body: some Scene { WindowGroup { PrayerHome() } }
}

private enum Panel { case account, plus, service, journey, home, mood, breathe, verse, pray, quiet, finish, journal, settings, library, support }

@MainActor private struct PrayerHome: View {
    @Environment(\.scenePhase) var lifecycle
    @StateObject private var room = Corner()
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var panel = Panel.home
    @State private var diary = Diary()
    @State private var loaded = false
    @State private var mood = Mood.anxiety
    @State private var verse = Mood.anxiety
    @State private var event = ""
    @State private var message = ""
    @State private var context = false
    @State private var compact = false
    @State private var stand = false
    @State private var reminder = false
    @State private var paused = false
    @State private var seconds = 0
    @State private var listening = false
    @State private var voiceID = UUID()
    @State private var mic = LocalVoice(language: "en-US")
    @StateObject private var speaker = Narrator()
    @StateObject private var store = Membership()
    @StateObject private var input = CloudInput()
    @AppStorage("guideCloud") private var cloud = false
    @State private var plan = JourneyPlan.standard
    @State private var planning: Task<Void,Never>?
    @State private var inJourney = false
    @State private var lineIndex = 0
    @State private var reflection = ""
    @State private var auto = true
    @State private var readAlong = false
    @State private var topic = ""
    @State private var day = 1
    @State private var ownPrayer = false
    @State private var confirm = false
    private enum Removal {
        case room, journal, entry(UUID)
        var title: String {
            switch self {
            case .room: return "Delete the saved room map?"
            case .journal: return "Delete all prayers, reminders and favorite verses?"
            case .entry: return "Delete this prayer and its reminder?"
            }
        }
    }
    @State private var removal = Removal.room
    @State private var followup = ""
    @AppStorage("usePrayerHistory") private var history = false
    private let clock = Timer.publish(every: 0.25,on: .main,in: .common).autoconnect()
    @State private var lastTick = Date()
    private var playing: Bool { [.breathe,.verse,.pray,.quiet].contains(panel) }
    private var night: Bool { Calendar.current.component(.hour,from: Date()) >= 17 }
    private var intention: String {
        [topic,event.trimmingCharacters(in: .whitespacesAndNewlines)].filter { !$0.isEmpty }.joined(separator: " — ")
    }
    private var lines: [String] {
        let subject = intention.isEmpty ? mood.rawValue.lowercased() : intention
        let specific = subject.localizedCaseInsensitiveContains("interview") ? "My worth is not decided by one conversation. Help me find honest words." : followup
        return ["God, \(night ? "tonight" : "today") I bring this to You: \(subject).",
                specific,mood.request,inJourney ? plan.prayers[day-1] : "",
                "Stay near as I take this next breath. I leave this moment in Your hands."].filter { !$0.isEmpty }
    }
    private var guide: String { lines[min(lineIndex,lines.count-1)] }

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(red: 0.87,green: 0.49,blue: 0.24),Color(red: 0.27,green: 0.16,blue: 0.22),Color(red: 0.055,green: 0.06,blue: 0.12)],center: .init(x: 0.5,y: 0.32),startRadius: 5,endRadius: 430).ignoresSafeArea()
            if access != .authorized {
                VStack {
                    Text("Prayer Corner").eyebrow().padding(.top,36)
                    Spacer()
                    BreathLight(expanded: true)
                    Spacer()
                    Spacer()
                }
            }
            if access == .authorized {
                RoomCamera(room: room).ignoresSafeArea()
            }
            VStack(spacing: 12) {
                if access == .authorized {
                    if !room.hint.isEmpty {
                        Text(room.hint).font(.callout).padding(12).crystal(radius: 18)
                    }
                    if room.phase == .placed && panel == .home {
                        HStack {
                            scenes
                            Spacer()
                            Button("Account",systemImage: "person.crop.circle") { panel = .account }.labelStyle(.iconOnly)
                            Button("Settings",systemImage: "slider.horizontal.3") { panel = .settings }.labelStyle(.iconOnly)
                        }.padding(10).crystal()
                    }
                }
                Spacer(minLength: 8)
                VStack(spacing: 10) {
                    if !message.isEmpty {
                        Button(message + "  ×") { message = "" }.font(.callout)
                    }
                    if access != .authorized { permission }
                    else if room.phase != .placed && !playing && panel != .finish { placement }
                    else if compact && playing {
                        HStack {
                            Button("Expand",systemImage: "chevron.up") { compact = false }
                            pauseButton
                            Button("Amen") { amen() }
                        }
                    } else {
                        if panel != .home {
                            HStack {
                                Button("Close",systemImage: "xmark") { home() }.labelStyle(.iconOnly)
                                Spacer()
                                if playing {
                                    voiceButton.labelStyle(.iconOnly).tint(listening ? .orange : .white)
                                    Button("Minimize",systemImage: "chevron.down") { compact = true }.labelStyle(.iconOnly)
                                }
                            }
                        }
                        ScrollView {
                            VStack(spacing: 14) { content }.frame(maxWidth: .infinity)
                        }.scrollBounceBehavior(.basedOnSize)
                        .id(panel)
                        .frame(maxHeight: panel == .home ? 235 : playing ? (stand ? 316 : 238) : 470)
                        if playing { transport }
                    }
                }.padding(18).crystal()
            }.padding(14)
        }
        .preferredColorScheme(.dark).tint(Color(red: 1,green: 0.81,blue: 0.52))
        .buttonStyle(SoftButton()).multilineTextAlignment(.center)
        .animation(.easeInOut(duration: 0.3),value: panel)
        .task { await store.observe() }
        .onAppear { activate() }

        .onChange(of: lifecycle) { _, value in
            if value == .active { activate() }
            if value == .background { room.pause(); stopMic() }
        }
        .onReceive(clock) { now in
            guard access == .authorized, lifecycle == .active else { return }
            room.tick()
            guard playing, !paused, !listening, now.timeIntervalSince(lastTick) >= 1 else { return }
            lastTick = now
            if seconds > 0 { seconds -= 1 }
            if seconds == 0 && !speaker.isSpeaking {
                if panel == .quiet { paused = true; speak("When you’re ready, say Amen.") }
                else if panel == .breathe || (auto && !readAlong) { next() }
            }
        }
        .alert(removal.title,isPresented: $confirm) {
            Button("Cancel",role: .cancel) {}
            Button("Delete",role: .destructive) { erase() }
        }
    }

    private func activate() {
        Task { await store.refresh() }
        access = AVCaptureDevice.authorizationStatus(for: .video)
        if access == .authorized { room.start() } else { room.pause(); home() }
        if !loaded {
            do { diary = try Diary.load(); loaded = true }
            catch { message = "Journal unavailable. Unlock your device and try again." }
        }
    }

    @ViewBuilder private var permission: some View {
        Text("Your room · Your ritual").eyebrow()
        if access == .notDetermined {
            Text("A quiet place to pray.").editorial(34)
            Text("Camera access is used to place your prayer corner in your room. Room tracking is processed on device.")
            Button("Enable Camera") { Task { _ = await AVCaptureDevice.requestAccess(for: .video); activate() } }.buttonStyle(GoldButton())
        } else {
            Text("Camera access is required").font(.title2.bold())
            Text("Enable camera access in Settings to place and remember your prayer space.")
            Link("Open Settings",destination: URL(string: UIApplication.openSettingsURLString)!)
            Button("Try Again") { activate() }
        }
    }

    private var scenes: some View {
        Menu("Change Scene",systemImage: "sparkles") {
            ForEach(Array(["Candle & Scripture","Cross of Light","Quiet Candle"].enumerated()),id: \.offset) { index, name in
                Button(name) { room.style = index; room.build() }
            }
        }
    }

    @ViewBuilder private var placement: some View {
        switch room.phase {
        case .preview:
            scenes
            Button("Place Here") { room.save() }.buttonStyle(GoldButton())
        case .saving: ProgressView()
        case .restoring, .scan:
            Image(systemName: "viewfinder").font(.largeTitle)
            Button("Scan Again") { room.start(reset: true) }
            if room.phase == .restoring {
                Button("Delete Saved Room",role: .destructive) { removal = .room; confirm = true }
            }
        case .placed: EmptyView()
        }
    }

    @ViewBuilder private var content: some View {
        switch panel {
        case .home:
            Text(Date.now.formatted(.dateTime.weekday(.wide).month().day())).eyebrow()
            Text(night ? "Rest in His presence" : "Make room for peace").editorial()
            Button(night ? "Begin tonight’s prayer" : "Begin today’s prayer") { startPrayer(false) }.buttonStyle(GoldButton())
            HStack(spacing: 6) {
                Button { verse = diary.entries.first?.verse ?? .anxiety; panel = .library } label: { tab("Verse","book") }
                Button { panel = .journey } label: { tab("Journey","point.topleft.down.to.point.bottomright.curvepath") }
                Button { panel = .journal } label: { tab("Journal","bookmark") }
            }.buttonStyle(.plain)
            if let last = diary.entries.first, !Calendar.current.isDateInToday(last.date) {
                Button("How did it go? Update your prayer") { panel = .journal }
            }
        case .account:
            AccountPanel(account: store)
            CloudAccount(diary: diary,restore: commit)
            Button("View membership") { panel = .plus }
        case .plus:
            SubscriptionPanel(store: store)
            Button("Continue with free prayer") { startPrayer(false) }
        case .service: ServicePanel()
        case .journey: journeyView
        case .mood: intentionView
        case .journal: journal
        case .settings:
            Text("Your space").editorial()
            Button("Account",systemImage: "person") { panel = .account }
            Button("Prayer Corner Plus",systemImage: "sparkles") { panel = .plus }
            Button("Voice & memory",systemImage: "waveform") { panel = .service }
            Button("Reposition",systemImage: "viewfinder") { home(); room.start(reset: true) }
            Button("Delete Saved Room",role: .destructive) { removal = .room; confirm = true }
            Button("Clear Prayer History",role: .destructive) { removal = .journal; confirm = true }
        case .support:
            Text("You deserve support right now.").font(.title2.bold())
            Text("If you are in immediate danger, contact local emergency services. Reach out to someone you trust or a mental health professional.")
            Link("Find local support",destination: URL(string: "https://findahelpline.com/")!)
        case .library: scripture
        case .finish:
            Image(systemName: "sparkles").foregroundStyle(Color.honey).font(.title)
            Text("Amen").editorial(38)
            Text("What feels different now?").font(.headline)
            TextField("A thought to remember…",text: $reflection,axis: .vertical).textFieldStyle(.roundedBorder)
            Text(mood.rawValue + " · " + verse.reading.source)
            TextField("Prayer intention",text: $event,axis: .vertical).textFieldStyle(.roundedBorder)
            Toggle("Remind me tomorrow",isOn: $reminder)
            Button("Save Prayer") { savePrayer() }.buttonStyle(GoldButton())
            ShareLink(item: verse.reading.card) { Text("Share Verse") }
        default: player
        }
    }

    @ViewBuilder private var scripture: some View {
        Text(verse.reading.source).font(.headline)
        Text(verse.reading.words).editorial(stand ? 30 : 23)
        if context { Text(verse.reading.context) }
        HStack {
            Button("Listen") { speak(verse.reading.words) }
            Button("Context") { context.toggle() }
            Button(diary.favorites.contains(verse) ? "Saved" : "Save Verse") {
                var copy = diary
                if !copy.favorites.insert(verse).inserted { copy.favorites.remove(verse) }
                _ = commit(copy)
            }
        }
        Button("Change Verse") { changeVerse() }
        if panel == .library {
            ForEach(Mood.allCases.filter { diary.favorites.contains($0) },id: \.self) { item in
                Button("★ " + item.reading.source) { verse = item; context = false }
            }
        }
    }

    private func changeVerse() {
        let pool = Mood.allCases
        verse = pool[((pool.firstIndex(of: verse) ?? 0)+1) % pool.count]
        context = false
        if panel == .verse { begin(.verse) } else { speaker.stop() }
    }

    @ViewBuilder private var player: some View {
        let index = [Panel.breathe,.verse,.pray,.quiet].firstIndex(of: panel) ?? 0
        HStack {
            ForEach(0..<4) { n in
                Capsule().fill(n <= index ? Color.honey : .white.opacity(0.18)).frame(height: 3)
            }
        }
        Text(["01   •   Breathe","02   •   Scripture","03   •   Prayer","04   •   Stillness"][index]).eyebrow()
        if speaker.waiting { ProgressView("Preparing voice…") }
        if speaker.fallback { Text("Using on-device voice").font(.caption) }
        switch panel {
        case .breathe:
            BreathLight(expanded: seconds > 5).scaleEffect(0.64).frame(height: 86)
            Text(seconds > 5 ? "Breathe in slowly" : "Let your breath go").editorial()

            Button("Extend 10s  ·  \(seconds)s left") { seconds += 10 }
        case .verse: scripture
        case .pray:
            Text(guide).editorial(stand ? 32 : 25)
            Text("Line \(lineIndex+1) of \(lines.count)").eyebrow()
            HStack {
            Button(readAlong ? "Listen" : "Read along") {
                readAlong.toggle()
                if readAlong { speaker.stop() } else { speak(guide) }
            }
            Button("Pray myself") { ownPrayer = true; begin(.quiet, duration: 60) }
            }
        default:
            if ownPrayer {
                Text("What do you want to bring to God?").editorial()
                TextField("Your own prayer…",text: $reflection,axis: .vertical).textFieldStyle(.roundedBorder)
            } else { Text(verse.reading.card).editorial(21) }
            Text("\(seconds)s").font(.largeTitle.monospacedDigit())
            HStack {
                ForEach([30,60,180],id: \.self) { duration in
                    Button("\(duration)s") { begin(.quiet,duration: duration) }
                }
            }
        }
    }

    private var transport: some View {
        HStack(spacing: 6) {
            pauseButton
            Button("Repeat") { begin(panel,duration: max(30,seconds)) }
            if panel != .quiet { Button("Next") { next() } }
            Button("Amen") { amen() }.buttonStyle(GoldButton())
        }.lineLimit(1).minimumScaleFactor(0.72)
    }

    private var pauseButton: some View {
        Button(paused ? "Resume" : "Pause") {
            if paused && panel == .quiet && seconds == 0 { seconds = 30 }
            paused.toggle()
            if paused { speaker.pause() }
            else { speaker.resume() }
        }
    }

    private func begin(_ step: Panel, duration: Int = 30) {
        stopMic()
        speaker.stop()
        guard !PrayerEntry.needsSupport(event) else { panel = .support; return }
        panel = step
        paused = false
        lastTick = Date()
        seconds = step == .quiet ? duration : step == .breathe ? 10 : 4
        switch step {
        case .breathe: speak("Take one slow breath in… and breathe out.")
        case .verse: speak(verse.reading.words)
        case .pray: if !readAlong { speak(guide) }
        default: break
        }
    }

    private func next() {
        switch panel {
        case .breathe: begin(.verse)
        case .verse: begin(mood == .silence ? .quiet : .pray)
        case .pray:
            if lineIndex + 1 < lines.count { lineIndex += 1; begin(.pray) }
            else { begin(.quiet) }
        default: amen()
        }
    }

    private func speak(_ text: String) {
        stopMic()
        speaker.stop()
        speaker.read(text,cloud: cloud)
    }

    private func stopMic() {
        input.cancel()
        voiceID = UUID()
        listening = false
        mic.stop()
    }

    private var voiceButton: some View {
        Button(listening ? "Finish listening" : playing ? "Voice command" : "Speak",systemImage: "mic") {
            if listening { mic.finish(); return }
            speaker.stop()
            listening = true
            let token = voiceID
            mic.start { words in
                guard voiceID == token else { return }
                listening = false
                if PrayerEntry.needsSupport(words) { panel = .support; compact = false; return }
                if !playing { event = words; return }
                switch words.lowercased().trimmingCharacters(in: .punctuationCharacters) {
                case "next": next()
                case "repeat": begin(panel)
                case "pause": paused = true
                case "i want to pray myself": ownPrayer = true; begin(.quiet,duration: 60)
                case "amen": amen()
                default: message = "Try Next, Repeat, Pause, I want to pray myself, or Amen."
                }
            } failure: { _ in
                guard voiceID == token else { return }
                listening = false
                message = "Voice input unavailable. Check permissions or use the controls."
            }
        }
    }

    private func amen() {
        stopMic()
        speaker.stop()
        compact = false
        room.amen()
        panel = .finish
    }

    private func home() {
        stopMic()
        speaker.stop()
        compact = false
        message = ""
        planning?.cancel()
        planning = nil
        event = ""
        reflection = ""
        topic = ""
        readAlong = false
        ownPrayer = false
        lineIndex = 0
        inJourney = false
        plan = .standard
        followup = ""
        context = false
        reminder = false
        panel = .home
    }

    @ViewBuilder private var journal: some View {
        Text("Prayer journal").editorial()
        Text("\(diary.entries.count) saved prayers").eyebrow()
        if diary.entries.isEmpty { Text("Your saved prayers will appear here.") }
        else {
            Button(diary.journeyDays == 0 ? "Start a seven-day journey" : "Continue your journey") { panel = .journey }
        }
        ForEach(diary.entries) { entry in
            Divider()
            Text(entry.date.formatted(date: .abbreviated,time: .shortened))
            Text(entry.mood.rawValue + " · " + entry.verse.reading.source)
            Text(entry.event).font(.headline)
            if let note = entry.reflection, !note.isEmpty { Text(note).italic() }
            Text("How did it go?")
            Picker("Status",selection: Binding(get: { entry.status },set: { status in
                var copy = diary
                guard let i = copy.entries.firstIndex(where: { $0.id == entry.id }) else { return }
                copy.entries[i].status = status
                _ = commit(copy)
            })) {
                ForEach(["Waiting","Peace","Answered"],id: \.self) { Text($0) }
            }.pickerStyle(.segmented)
            HStack {
                Button("Pray About It Again") {
                    mood = entry.mood
                    event = entry.event
                    followup = history ? ["Waiting":"Help me wait with patience.","Peace":"Thank You for a moment of peace.","Answered":"Thank You for hearing me."][entry.status] ?? "" : ""
                    panel = .mood
                }
                Button("Delete",role: .destructive) { removal = .entry(entry.id); confirm = true }
            }
        }
        if !diary.entries.isEmpty { ShareLink(item: Diary.url) { Text("Export Journal") } }
    }

    private func commit(_ copy: Diary) -> Bool {
        guard loaded else { message = "Journal unavailable. Try again after unlocking."; return false }
        do { try copy.save(); diary = copy; return true }
        catch { message = "Could not save your journal. Please try again."; return false }
    }

    private func erase() {
        var copy = diary
        switch removal {
        case .room:
            do { try room.erase(); home() } catch { message = "Could not delete your room." }
            return
        case .entry(let id):
            copy.entries.removeAll { $0.id == id }
        case .journal:
            copy = Diary()
        }
        let kept = Set(copy.entries.map(\.id))
        let ids = diary.entries.filter { !kept.contains($0.id) }.map { $0.id.uuidString }
        if commit(copy) {
            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: ids)
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    private func savePrayer() {
        guard !PrayerEntry.needsSupport(event) else { panel = .support; return }
        guard !PrayerEntry.needsSupport(reflection) else { panel = .support; return }
        var entry = PrayerEntry(mood: mood,event: intention,verse: verse)
        entry.reflection = reflection
        if inJourney {
            entry.journeyDay = day
            if diary.journeyDays == 0 { entry.plan = plan }
        }
        var copy = diary
        copy.entries.insert(entry,at: 0)
        guard commit(copy) else { return }
        if reminder {
            Task {
                let center = UNUserNotificationCenter.current()
                do {
                    guard try await center.requestAuthorization(options: [.alert,.sound]) else {
                        message = "Prayer saved. Enable notifications in Settings for reminders."
                        return
                    }
                    guard diary.entries.contains(where: { $0.id == entry.id }) else { return }
                    let note = UNMutableNotificationContent()
                    note.title = "Prayer Corner"
                    note.body = "How did it go? You can update your prayer."
                    note.sound = .default
                    let tomorrow = Calendar.current.date(byAdding: .day,value: 1,to: entry.date)!
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1,tomorrow.timeIntervalSinceNow),repeats: false)
                    try await center.add(UNNotificationRequest(identifier: entry.id.uuidString,content: note,trigger: trigger))
                } catch { message = "Prayer saved. Reminder unavailable." }
            }
        }
        let completed = inJourney
        home()
        panel = completed ? .journey : .journal
    }
}

private extension PrayerHome {
    func tab(_ title: String, _ icon: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon).font(.title3).foregroundStyle(Color.honey)
            Text(title).font(.caption.weight(.medium))
        }.frame(maxWidth: .infinity,minHeight: 62).contentShape(Rectangle())
    }

    func startPrayer(_ journey: Bool) {
        home()
        inJourney = journey
        day = diary.currentDay
        if journey {
            if day > 2 && !store.premium { panel = .plus; return }
            plan = diary.journey
            if let last = diary.entries.first(where: { $0.journeyDay != nil }) ?? diary.entries.first {
                mood = last.mood
                event = last.event
                followup = last.status == "Waiting" ? "Help me hold what is still unresolved." : "Thank You for what has changed since my last prayer."
            }
        }
        panel = .mood
    }

    @ViewBuilder var journeyView: some View {
        let progress = diary.journeyDays
        let current = diary.currentDay
        let saved = diary.journey
        Text("Seven days · \(progress) complete").eyebrow()
        Text(progress == 7 ? "A week in prayer" : saved.titles[current-1]).editorial()
        Text(saved.memory).font(.callout).foregroundStyle(.secondary)
        if let recent = diary.entries.first(where: { $0.journeyDay != nil }) {
            Text(recent.event.isEmpty ? recent.mood.rawValue : recent.event).font(.headline)
            Button("How did it go? · " + recent.status) { panel = .journal }
        }
        Button(current > 2 && !store.premium ? "Unlock the rest of your journey" : progress == 7 ? "Revisit day 7" : "Pray day \(current)") {
            startPrayer(true)
        }.buttonStyle(GoldButton())
        ForEach(1...7,id: \.self) { number in
            HStack(spacing: 15) {
                Image(systemName: number <= progress ? "checkmark.circle.fill" : number > 2 && !store.premium ? "lock" : "circle")
                    .frame(width: 26).foregroundStyle(Color.honey)
                VStack(alignment: .leading,spacing: 4) {
                    Text("Day \(number)").eyebrow()
                    Text(saved.titles[number-1]).font(.headline)
                }
                Spacer()
            }.padding(12).background(.white.opacity(number == current ? 0.13 : 0.04),in: RoundedRectangle(cornerRadius: 16))
        }
    }

    @ViewBuilder var intentionView: some View {
        if inJourney { Text("Day \(day)  ·  " + plan.titles[day-1]).eyebrow() }
        Text("What’s on your heart?").editorial()
        ScrollView(.horizontal,showsIndicators: false) {
            HStack {
                ForEach(Mood.allCases,id: \.self) { item in
                    Button {
                        mood = item
                        topic = ""
                        followup = ""
                    } label: {
                        tab(item.rawValue,item.icon).frame(width: 108,height: 84)
                            .background(.white.opacity(mood == item ? 0.15 : 0.05),in: RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(mood == item ? Color.honey : .clear))
                    }.buttonStyle(.plain)
                }
            }.padding(1)
        }
        ScrollView(.horizontal,showsIndicators: false) {
            HStack {
                ForEach(mood.topics,id: \.self) { value in
                    Button((topic == value ? "✓ " : "") + value) { topic = topic == value ? "" : value }
                }
            }
        }
        TextField("Tell me a little more…",text: $event,axis: .vertical).lineLimit(2...5)
            .padding(14).background(.white.opacity(0.09),in: RoundedRectangle(cornerRadius: 17))
            .multilineTextAlignment(.leading)
        if cloud {
            Button(input.recording ? "Finish recording" : input.busy ? "Transcribing…" : "Speak with DeepSeek",systemImage: "waveform") {
                input.toggle { words in
                    guard let words else { message = "Couldn’t transcribe. Try on-device speech or type."; return }
                    if PrayerEntry.needsSupport(words) { panel = .support } else { event = words }
                }
            }.disabled(input.busy && !input.recording)
        } else { voiceButton }
        if planning != nil {
            ProgressView("Preparing seven days…")
            Button("Use on-device plan") { planning?.cancel(); planning = nil; begin(.breathe) }
        } else {
            Button(inJourney && day == 1 && cloud && diary.journeyDays == 0 ? "Create journey & pray" : "Begin guided prayer") {
                preparePrayer()
            }.buttonStyle(GoldButton()).disabled(input.busy || listening)
        }
        Toggle("Advance automatically",isOn: $auto)
        Toggle("Set phone down · larger text",isOn: $stand)
        if stand { Text("Rest your phone on a stable surface with your corner in view.").font(.footnote) }
    }

    func preparePrayer() {
        guard !PrayerEntry.needsSupport(intention) else { panel = .support; return }
        verse = mood
        guard cloud && inJourney && diary.journeyDays == 0 else { begin(.breathe); return }
        let selected = mood, text = intention
        let recent = history ? Array(diary.entries.prefix(3)) : []
        planning = Task {
            let created = try? await GuideAPI.plan(mood: selected,event: text,recent: recent)
            guard !Task.isCancelled else { return }
            planning = nil
            guard selected == mood && text == intention else { message = "Your intention changed. Please start again."; return }
            plan = created ?? .standard
            begin(.breathe)
            if created == nil { message = "DeepSeek unavailable. Using the on-device journey." }
        }
    }
}
