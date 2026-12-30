import Combine
import SwiftUI
import AVFoundation
import UserNotifications

@main struct PrayerCornerApp: App {
    var body: some Scene { WindowGroup { PrayerHome() } }
}

private enum Panel { case today, account, saved, tomorrow, plus, checkout, unlocked, journey, home, mood, welcome, breathe, verse, invitation, pray, quiet, closing, blessing, finish, journal, settings, library, support }

@MainActor private struct PrayerHome: View {
    @Environment(\.scenePhase) var lifecycle
    @StateObject private var room = Corner()
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @AppStorage("instantSpeech") private var instantSpeech = true
    @State private var inConversation = false
    @State private var panel = Panel.today
    @State private var diary = Diary()
    @State private var loaded = false
    @State private var mood = Mood.anxiety
    @State private var verse = Mood.anxiety
    @State private var event = ""
    @State private var message = ""
    @State private var context = false
    @AppStorage("spokenPrayer") private var spoken = true
    @State private var draft = ""
    @State private var transcript: [String] = []
    @State private var showTranscript = false
    @State private var awaitingPrompt = false
    @FocusState private var typing: Bool
    @State private var reply = ""
    @State private var turns: [String] = []
    @State private var opening = false
    @State private var manualMood = false
    @State private var micFailed = false
    @State private var voicePaused = false
    @State private var lastSpeechEnd = Date()
    @State private var wasSpeaking = false
    @State private var priorIdleSetting: Bool?
    private var ending: Bool { panel == .closing || panel == .blessing }
    private var prompt: String {
        !returningPrayer ? "What would you like to bring to God today? Speak now. Take your time. When you’re ready, pause, then say Send prayer, or tap Send." : "What would you like to add to your prayer? Speak now. Take your time. When you’re ready, pause, then say Send prayer, or tap Send."
    }
    @State private var responseLine: String?
    @State private var sceneStrip = false
    @State private var answering = false
    @State private var stand = false
    @State private var reminder = false
    @State private var paused = false
    @State private var seconds = 0
    @StateObject private var mic = PrayerListener()
    private var listening:Bool {
        #if PRAYER_LAYOUT && targetEnvironment(simulator)
        return !muted
        #else
        return mic.active
        #endif
    }
    @State private var muted = false
    @State private var carouselIndex: Int?
    @State private var returningPrayer = false
    @StateObject private var speaker = Narrator()
    @AppStorage("demoProfile") private var profile = ""
    @AppStorage("demoPlusPlan") private var plusPlan = ""
    @State private var annual = true
    @State private var firstSave = false
    @State private var resumeJourney = false
    private var premium: Bool { !plusPlan.isEmpty }
    @AppStorage("prayerCloudOptIn") private var consent = false
    @State private var cloudAccount = false
    @State private var aiReady = false
    @State private var checkedProvisioning = false
    @State private var savedID: UUID?
    @State private var tomorrow = Calendar.current.date(byAdding: .day,value: 1,to: Date())!
    private var cloud: Bool { aiReady && consent }
    private var firstPrayerSession: Bool { !diary.entries.contains { $0.conversation != true } }
    @State private var plan = JourneyPlan.standard
    @State private var planning: Task<Void,Never>?
    @State private var inJourney = false
    @State private var lineIndex = 0
    @State private var reflection = ""
    @State private var topic = ""
    @State private var day = 1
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
    @AppStorage("todayShareRecent") private var shareRecent = false
    @AppStorage("todayVerses") private var seen = ""
    @AppStorage("todayTouch") private var touch = true
    @AppStorage("usePrayerHistory") private var history = false
    private let clock = Timer.publish(every: 0.25,on: .main,in: .common).autoconnect()
    @State private var lastTick = Date()
    private var playing: Bool { [.welcome,.breathe,.verse,.invitation,.pray,.quiet,.closing,.blessing].contains(panel) }
    private var night: Bool { Calendar.current.component(.hour,from: Date()) >= 17 }
    private var intention: String {
        let words = [topic,event.trimmingCharacters(in: .whitespacesAndNewlines)].filter { !$0.isEmpty }.joined(separator: " — ")
        return manualMood && words.isEmpty ? mood.rawValue : words
    }
    private var lines: [String] {
        let subject = intention
        let specific = subject.localizedCaseInsensitiveContains("interview") ? "My worth is not decided by one conversation. Help me find honest words." : followup
        return ["Heavenly Father, I come before You just as I am. Thank You for hearing me.",
                "Forgive me where I have fallen short. Help me receive Your grace.",
                cloud && !intention.isEmpty && reply.isEmpty ? "Lord, I bring this to You: " + String(subject.prefix(180)) : "",
                cloud || specific.hasPrefix("My worth") ? specific : "", reply.isEmpty ? mood.request : reply,
                cloud && inJourney && reply.isEmpty ? plan.prayers[day-1] : "",
                mood == .gratitude ? "Help me share this joy with someone who needs encouragement." : "Please be near to others carrying this same burden. Show me how to love them today.",
                "I trust You with what I cannot change. Help me listen now."].filter { !$0.isEmpty }
    }
    private var guide: String { lines[min(lineIndex,lines.count-1)] }

    private var rootPage: Bool {
        [.today, .journal].contains(panel)
    }

    private func destination(_ page: Panel, _ title: String) -> some View {
        Button {
            guard panel != page else { return }
            home()
            if page == .library { verse = diary.entries.first?.verse ?? .anxiety }
            panel = page
        } label: {
            VStack(spacing: 3) {
                if page == .journal {
                    StoryQuill().frame(width:24,height:24)
                } else {
                    Image(systemName:"sun.max").font(.system(size:21)).frame(height:24)
                }
                Text(title).font(.caption2.weight(panel == page ? .semibold : .regular))
            }
            .padding(.top,8)
            .padding(.bottom,3)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(panel == page ? Color.antiqueGold : Color.mutedInk)
            .contentShape(Rectangle())
        }.accessibilityAddTraits(panel == page ? .isSelected : [])
    }

    private var prayDestination: some View {
        Button { home() } label: {
            VStack(spacing:3) {
                PrayerMark(diameter:32)
                    .frame(width:54,height:54)
                    .background(LinearGradient.prayerGold,in:Circle())
                    .prayerGlass()
                    .shadow(color:Color.antiqueGold.opacity(0.20),radius:9,y:5)
                Text("Pray").font(.caption.weight(.semibold)).foregroundStyle(Color.antiqueGold)
            }
            .padding(.top,-21).padding(.bottom,3)
            .frame(maxWidth:.infinity)
            .contentShape(Rectangle())
        }
    }

    private var navigation: some View {
        HStack(spacing:0) {
            destination(.today, "Today")
            prayDestination
            destination(.journal, "My Story")
        }.buttonStyle(.plain)
            .background {
                Rectangle().fill(.regularMaterial).ignoresSafeArea(edges:.bottom)
                    .shadow(color:Color.antiqueGold.opacity(0.10),radius:14,y:-3)
            }
    }

    private var showRoom: Bool { panel == .home || panel == .mood || playing }

    @ViewBuilder private var pageBody: some View {
        if !message.isEmpty {
            Button(message + "  ×") { message = "" }.font(.callout)
                .foregroundStyle(panel == .checkout ? Color.warningInk : .antiqueGold)
            if micFailed { Link("Open Settings",destination:URL(string:UIApplication.openSettingsURLString)!) }
        }

        if panel == .home {
            Text(Date.now.formatted(.dateTime.weekday(.wide).month().day())).eyebrow()
            Text(night ? "An evening prayer" : "A moment with God")
                .font(.system(size:38,weight:.regular,design:.serif))
                .fixedSize(horizontal:false,vertical:true)
            Button { startPrayer(false) } label: {
                Label("Begin prayer",systemImage:spoken ? "waveform" : "book")
            }.buttonStyle(GoldButton()).padding(.top,10)
            if access != .authorized { permission }
            else { placement }
        } else {
            content
            if panel == .saved {
                Button("Continue my journey") { panel = premium ? .tomorrow : .plus }.buttonStyle(GoldButton())
                Button("Keep the free plan") { panel = .tomorrow }.buttonStyle(.plain)
            }
        }
    }

    private var pageContents: some View {
        VStack(spacing: showRoom ? 16 : 18) { pageBody }
            .frame(maxWidth: 560)
            .padding(.horizontal,24)
            .padding(.vertical,showRoom ? 24 : 32)
            .background {
                if showRoom && access == .authorized {
                    UnevenRoundedRectangle(topLeadingRadius:28,topTrailingRadius:28)
                        .fill(Color.ivory.opacity(0.95))
                        .ignoresSafeArea(.container, edges: .bottom)
                }
            }
            .frame(maxWidth:.infinity)
    }

    @ViewBuilder private var page: some View {
        if panel == .today {
            if !message.isEmpty { Button(message + " ×") { message = "" } }
            TodayView(talking:$inConversation, diary:diary, remember:history, share:history && shareRecent, cloud:cloud, ready:aiReady,
                      library:{ verse = $0; panel = .library },
                      favorite:{ item in
                          var copy = diary
                          if !copy.favorites.insert(item).inserted { copy.favorites.remove(item) }
                          _ = commit(copy)
                      }, settings:{ cloudAccount = true }, support:{ panel = .support },
                      save:{ words,item in
                          var copy = diary
                          copy.entries.insert(PrayerEntry(mood:item,event:words,verse:item,conversation:true),at:0)
                          _ = commit(copy)
                      })
        } else if showRoom && !typing {
            ViewThatFits(in:.vertical) {
                VStack(spacing:0) {
                    Spacer(minLength: 12)
                    pageContents.fixedSize(horizontal:false,vertical:true)
                }
                ScrollView { pageContents }
            }.id(panel)
        } else {
            GeometryReader { bounds in
                ScrollView {
                    pageContents.frame(minHeight:bounds.size.height,alignment:rootPage || panel == .saved || typing ? .top : .center)
                }.scrollDismissesKeyboard(.interactively).id(panel)
            }
        }
    }

    private func leavePrayer() {
        home()
        panel = .today
    }

    private var voiceMode: some View {
        Button(spoken ? "Voice" : "Silent",systemImage: spoken ? "speaker.wave.2" : "speaker.slash") {
            spoken.toggle()
            speaker.stop()
            wasSpeaking = false
            awaitingPrompt = false
            if spoken && playing && !narration.isEmpty { speak(narration) }
        }
    }

    @ViewBuilder private var header: some View {
        if ending { EmptyView() } else if showRoom {
            HStack {
                Button("Today", systemImage:"chevron.left") { leavePrayer() }.labelStyle(.iconOnly)
                Spacer()
                voiceMode
                Spacer()
                Button("Scenes",systemImage:sceneStrip ? "xmark" : "square.stack.3d.up") { withAnimation { sceneStrip.toggle() } }.labelStyle(.iconOnly)
            }.buttonStyle(PrayerToolbarStyle()).padding(.horizontal,20).padding(.vertical,8)
            if sceneStrip {
                scenes
                if access == .authorized {
                    HStack {
                    if playing && room.phase == .preview {
                        Button("Save spot",systemImage:"mappin") { room.save(); sceneStrip = false }
                    }
                    Button("Reposition",systemImage:"viewfinder") {
                        room.start(reset:true)
                        sceneStrip = false
                    }
                    }.buttonStyle(PrayerToolbarStyle())
                }
            }
        } else if !rootPage {
            HStack {
                Button("Close",systemImage:"xmark") { dismissPanel() }.labelStyle(.iconOnly)
                Spacer()
            }.buttonStyle(PrayerToolbarStyle()).padding()
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors:[.white,.ivory],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            if showRoom && access != .authorized {
                SanctuaryLight()
                    .scaleEffect(panel == .mood || panel == .verse ? 0.72 : 1,anchor:.top)
                    .opacity(typing ? 0.22 : 1)
                    .ignoresSafeArea()
            }
            if access == .authorized {
                RoomCamera(room: room).ignoresSafeArea().opacity(showRoom ? 1 : 0)
            }
            if panel == .home && !sceneStrip && access == .authorized && (room.phase == .scan || room.phase == .restoring) {
                SurfaceSearch().offset(y:-64)
            }
            VStack(spacing: 0) {
                header
                page.overlay {
                    if typing { Color.clear.contentShape(Rectangle()).onTapGesture { typing = false } }
                }
                if panel == .mood || (playing && !ending) { transport.background(Color.ivory.ignoresSafeArea(edges:.bottom)) }
                if rootPage && !inConversation { navigation }
            }
        }
        .preferredColorScheme(.light)
        .foregroundStyle(Color.prayerInk).symbolRenderingMode(.monochrome).tint(Color.antiqueGold)
        .buttonStyle(SoftButton()).multilineTextAlignment(.center)
        .animation(.easeOut(duration:0.18),value:panel)
        .onAppear {
            #if PRAYER_LAYOUT && targetEnvironment(simulator)
            Task {
                if ProcessInfo.processInfo.arguments.contains("--theme-check") {
                    panel = .mood
                    opening = true
                    precondition(!canSubmit)
                    try? await Task.sleep(for:.seconds(3))
                    selectTheme(.sleep)
                    precondition(canSubmit && intention == Mood.sleep.rawValue)
                    try? await Task.sleep(for:.seconds(3))
                    muted = true
                    topic = mood.topics[0]
                    precondition(canSubmit && intention == topic)
                    try? await Task.sleep(for:.seconds(3))
                    selectTheme(.sleep)
                    precondition(!canSubmit && topic.isEmpty)
                    selectTheme(.gratitude)
                    submitInput()
                    precondition(panel == .welcome && transcript.last == Mood.gratitude.rawValue && !canSubmit)
                    return
                }
                if ProcessInfo.processInfo.arguments.contains("--editor-check") {
                    panel = .mood
                    opening = true
                    receive("I have been worrying about tomorrow.",automatic:true)
                    try? await Task.sleep(for:.seconds(3))
                    typing = true
                    try? await Task.sleep(for:.seconds(3))
                    editableInput.wrappedValue += " I need some quiet tonight."
                    receive("Please help me find peace.",automatic:true)
                    precondition(event.hasSuffix("tonight. Please help me find peace."))
                    try? await Task.sleep(for:.seconds(3))
                    editableInput.wrappedValue += String(repeating:" Help me listen with patience and speak with kindness.",count:5)
                    try? await Task.sleep(for:.seconds(3))
                    submitInput()
                    precondition(panel == .welcome && transcript.last == event)
                    return
                }
                if ProcessInfo.processInfo.arguments.contains("--draft-check") {
                    panel = .mood
                    opening = true
                    try? await Task.sleep(for:.seconds(3))
                    receive("I want to know",automatic:true)
                    advance(at:Date().addingTimeInterval(180))
                    precondition(panel == .mood && canSubmit)
                    try? await Task.sleep(for:.seconds(3))
                    receive("when I could be rich.",automatic:true)
                    muted = true
                    precondition(event == "I want to know when I could be rich.")
                    try? await Task.sleep(for:.seconds(3))
                    editableInput.wrappedValue = "I’m worried about money."
                    muted = false
                    submitInput()
                    precondition(panel == .welcome && transcript.last == "I’m worried about money.")
                    return
                }
                for section:Panel in [.journey,.mood,.welcome,.verse,.invitation,.pray,.quiet] {
                    if section == .mood { opening = true }
                    if section == .welcome { event = "I’m worried about my interview tomorrow."; transcript = [event] }
                    panel = section
                    print("SHOT",section)
                    try? await Task.sleep(for:.seconds(3))
                }
                muted = true
                print("SHOT muted")
            }
            #else
            activate()
            #if PRAYER_REHEARSAL
            Task {
                print("SHOT home")
                try? await Task.sleep(for:.seconds(3))
                sceneStrip = true
                try? await Task.sleep(for:.seconds(1))
                print("SHOT scenes")
                try? await Task.sleep(for:.seconds(3))
                startPrayer(false)
            }
            #endif
            #endif
        }
        .onChange(of: panel) { previous, current in
            mic.freePrayer = current == .quiet
            mic.composing = current == .mood
            #if !PRAYER_LAYOUT
            if current == .mood { startOpening() } else { awaitingPrompt = false }
            #endif
            if current != .mood && (!playing || ending) { stopMic() }
            if previous == .mood && current != .mood { opening = false }
            if current == .today || current == .finish || current == .support || current == .home || current == .journey {
                if let priorIdleSetting {
                    UIApplication.shared.isIdleTimerDisabled = priorIdleSetting
                    self.priorIdleSetting = nil
                }
            }
            #if PRAYER_REHEARSAL
            print("SHOT",current)
            if current == .finish {
                Task {
                    for step: Panel in [.saved,.account,.plus,.checkout,.unlocked,.tomorrow,.journey,.library,.journal,.settings] {
                        try? await Task.sleep(for:.seconds(3))
                        panel = step
                    }
                }
            }
            #endif
        }
        .onChange(of: listening) { _,ready in
            if ready && awaitingPrompt && panel == .mood {
                awaitingPrompt = false
                speak(prompt)
            }
        }
        .sheet(isPresented:$cloudAccount,onDismiss:{ activate() }) {
            NavigationStack {
                ScrollView { CloudAccount(diary:diary,restore:commit).padding() }
                    .navigationTitle("AI account")
                    .toolbar { Button("Done") { cloudAccount = false } }
            }.preferredColorScheme(.light)
                .foregroundStyle(Color.prayerInk).symbolRenderingMode(.monochrome).tint(Color.antiqueGold)
        }
        .sheet(isPresented:$showTranscript) {
            NavigationStack {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        ForEach(transcript.indices,id:\.self) { index in
                            Text(transcript[index]).frame(maxWidth:.infinity,alignment:.leading).prayerGroup()
                        }
                        if !liveWords.isEmpty { Text(liveWords).foregroundStyle(Color.antiqueGold) }
                    }.padding()
                }.navigationTitle("Your words").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { showTranscript = false } }
            }.presentationDetents([.medium,.large]).preferredColorScheme(.light)
                .foregroundStyle(Color.prayerInk).symbolRenderingMode(.monochrome).tint(Color.antiqueGold)
        }
        .onChange(of: room.style) { _,index in carouselIndex = index }
        .onChange(of: room.phase) { _, phase in
            if phase == .preview && playing { sceneStrip = false }
        }
        .onChange(of: typing) { _, focused in
            if focused { if panel == .mood { opening = false; awaitingPrompt = false; speaker.stop() } else { speaker.pause() } }
            else if !paused {
                speaker.resume()
                if playing || panel == .mood { listen(automatic:true) }
                if panel == .mood && listening { opening = true }
            }
        }
        .onChange(of: showRoom) { _, visible in
            if visible && access == .authorized { room.start() } else { room.pause() }
        }

        .onChange(of: lifecycle) { _, value in
            if value == .active { activate() }
            if value == .background { preserveSpeech(); room.pause(); stopMic(); speaker.pause() }
            if value == .active && !paused {
                if !typing { speaker.resume() }
                if playing || panel == .mood { listen(automatic:true) }
            }
        }
        .onReceive(clock) { now in
            guard lifecycle == .active else { return }
            if access == .authorized { room.tick() }
            #if !PRAYER_LAYOUT
            advance(at: now)
            #endif
        }
        .alert(removal.title,isPresented: $confirm) {
            Button("Cancel",role: .cancel) {}
            Button("Delete",role: .destructive) { erase() }
        }
    }

    private func startOpening() {
        if priorIdleSetting == nil { priorIdleSetting = UIApplication.shared.isIdleTimerDisabled }
        UIApplication.shared.isIdleTimerDisabled = true
        micFailed = false
        muted = false
        paused = false
        voicePaused = false
        returningPrayer = !event.isEmpty
        opening = !typing
        lastTick = Date()
        awaitingPrompt = spoken && opening
        listen(automatic:true)
    }

    private func advance(at now: Date) {
        guard (playing || (panel == .mood && opening)), !awaitingPrompt, !typing, !answering, !paused else { return }
        if speaker.isSpeaking { wasSpeaking = true; return }
        if wasSpeaking { lastSpeechEnd = now; lastTick = now; wasSpeaking = false }
        guard mic.partial.isEmpty, now.timeIntervalSince(lastSpeechEnd) > 0.6 else { return }
        #if PRAYER_REHEARSAL
        if panel == .mood && now.timeIntervalSince(lastSpeechEnd) > 3 {
            receive("I am worried about my interview tomorrow",automatic:true)
            submitInput()
            return
        }
        if panel == .quiet && now.timeIntervalSince(lastSpeechEnd) > 4 {
            receive("In Jesus name Amen",automatic:true)
            return
        }
        #endif
        if panel == .mood || (PrayerDraft.canSend(draft) && !ending) { return }
        guard now.timeIntervalSince(lastTick) >= 1 else { return }
        lastTick = now
        if seconds > 0 { seconds -= 1 }
        if seconds == 0 { next() }
    }

    private func activate() {
        #if PRAYER_REHEARSAL
        aiReady = false
        if access == .authorized { room.start() }
        #else
        #if PERSONAL_TEAM
        if !checkedProvisioning {
            checkedProvisioning = true
            _ = GuideAPI.provisionDemo()
        }
        aiReady = GuideAPI.demoPass != nil || GuideAPI.login != nil
        #else
        aiReady = GuideAPI.login != nil
        #endif
        access = AVCaptureDevice.authorizationStatus(for: .video)
        if showRoom && access == .authorized { room.start() } else { room.pause() }
        if !loaded {
            do { diary = try Diary.load(); loaded = true }
            catch { message = "Journal unavailable. Unlock your device and try again." }
        }
        #endif
    }

    @ViewBuilder private var permission: some View {
        if access == .notDetermined {
            Button("Place a candle in your room",systemImage:"arkit") {
                Task { _ = await AVCaptureDevice.requestAccess(for:.video); activate() }
            }.buttonStyle(.plain).font(.subheadline)
        } else {
            Link("Enable camera for AR",destination:URL(string:UIApplication.openSettingsURLString)!).font(.subheadline)
        }
    }

    private var scenes: some View {
        VStack(spacing:6) {
            GeometryReader { geo in
                ScrollView(.horizontal) {
                    LazyHStack(spacing:14) {
                        ForEach(Corner.names.indices,id:\.self) { index in
                            Image(uiImage:room.thumbnail(index)).resizable().scaledToFit()
                                .frame(width:110,height:110)
                                .background(RadialGradient(colors:[.white,.dawn],center:.center,startRadius:2,endRadius:74),in:Circle())
                                .clipShape(Circle())
                                .shadow(color:Color.antiqueGold.opacity(0.16),radius:7,y:4)
                                .overlay { if room.style == index { Circle().inset(by:4).stroke(Color.champagne) } }
                                .scaleEffect(room.style == index ? 1 : 0.76)
                                .opacity(room.style == index ? 1 : 0.76)
                                .accessibilityLabel(Corner.names[index])
                                .id(index)
                        }
                    }.scrollTargetLayout()
                }.scrollIndicators(.hidden)
                 .safeAreaPadding(.horizontal,max(0,(geo.size.width-110)/2))
                 .scrollTargetBehavior(.viewAligned)
                 .scrollPosition(id:$carouselIndex,anchor:.center)
                 .onAppear { carouselIndex = room.style }
                 .onChange(of:carouselIndex) { _,index in
                     if let index, index != room.style { room.style = index }
                 }
            }.frame(height:118)
            Text(Corner.names[room.style]).font(.subheadline.bold()).shadow(radius:4)
        }.padding(.vertical,8).background(.regularMaterial,in:RoundedRectangle(cornerRadius:32)).padding(.horizontal,12)
    }

    @ViewBuilder private var placement: some View {
        switch room.phase {
        case .preview:
            Button("Save this spot",systemImage:"mappin.and.ellipse") { room.save() }
                .buttonStyle(.plain).font(.subheadline)
        case .saving: ProgressView()
        case .restoring, .scan:
            Label(room.isWall ? "Point at a wall to place your scene" : room.phase == .restoring ? "Face your saved spot to restore the scene" : "Point at a table to place your scene",systemImage:"viewfinder")
                .foregroundStyle(Color.mutedInk).font(.footnote).padding(.vertical,6)
        case .placed:
            Text("Swipe to change scenes  ·  Drag to move").font(.footnote).foregroundStyle(Color.mutedInk)
        }
    }

    @ViewBuilder private var content: some View {
        switch panel {
        case .today, .home: EmptyView()
        case .account: accountPreview
        case .saved: firstPrayer
        case .tomorrow: reminderPanel
        case .plus: paywallPreview
        case .checkout: checkoutPreview
        case .unlocked:
            Image(systemName: "checkmark.seal").font(.largeTitle).foregroundStyle(Color.antiqueGold).frame(width:76,height:76).prayerGlass()
            Text("Plus preview unlocked").editorial()
            Text("All seven days are available on this phone. No trial, charge or renewal was created.")
            Button(firstSave ? "Choose a reminder" : "Continue journey") {
                if firstSave { panel = .tomorrow }
                else if resumeJourney { startPrayer(true) }
                else { panel = .journey }
            }.buttonStyle(GoldButton())
        case .journey: journeyView
        case .mood: intentionView
        case .journal: journal
        case .settings:
            VStack(alignment:.leading,spacing:20) {
                Text("My space").editorial(36)
                Text("Prayer preferences").eyebrow()
                VStack(spacing:15) {
                    Toggle("Spoken prayer",isOn:$spoken)
                    Divider()
                    Toggle("Larger prayer text",isOn:$stand)
                    Divider()
                    Toggle("Remember prayer updates",isOn:$history)
                    Toggle("Gentle vibrations",isOn:$touch)
                    Toggle("Faster voice replies",isOn:$instantSpeech)
                    Text("Use the iPhone voice for quick English replies. Turn off to hear the DeepSeek voice.").font(.caption)
                    aiSettings
                    if history && cloud {
                        Toggle("Personalize Today with recent prayers",isOn:$shareRecent)
                        Text("Share excerpts from your last three entries with the AI service for cards and voice conversations.").font(.caption)
                    }
                }.prayerGroup()
                Text("Account & room").eyebrow()
                VStack(spacing:16) {
                    Button("AI account",systemImage:"person.circle") { cloudAccount = true }
                    Divider()
                    Button("Demo profile",systemImage:"person") { panel = .account }
                    Divider()
                    Button("Prayer Corner Plus",systemImage:"sparkles") { panel = .plus }
                    Divider()
                    Button("Reposition scene",systemImage:"viewfinder") { home(); room.start(reset:true) }
                }.prayerGroup()
                DisclosureGroup("Manage data") {
                    VStack(alignment:.leading,spacing:22) {
                        Button("Reset demo sign-in & Plus") { profile = ""; plusPlan = ""; message = "Demo reset. Your journal is unchanged." }
                        Button("Delete saved room",role:.destructive) { removal = .room; confirm = true }.foregroundStyle(Color.warningInk)
                        Button("Clear prayer history",role:.destructive) { removal = .journal; confirm = true }.foregroundStyle(Color.warningInk)
                    }.padding(.vertical)
                }.prayerGroup()
            }.buttonStyle(.plain).multilineTextAlignment(.leading)
        case .support:
            Text("You deserve support right now.").font(.title2.bold())
            Text("If you are in immediate danger, contact local emergency services. Reach out to someone you trust or a mental health professional.")
            Link(destination: URL(string: "https://findahelpline.com/")!) { Text("Find local support").underline() }
        case .library: scripture
        case .finish:
            Image(systemName:"sun.horizon").font(.largeTitle).foregroundStyle(Color.antiqueGold).frame(width:72,height:72).prayerGlass()
            Text("After prayer").eyebrow()
            Text("What feels different?").editorial(30)
            Text("Write a thought if you’d like. Tap Save to My Story to keep this prayer, or close to leave without saving.").font(.subheadline).foregroundStyle(Color.mutedInk)
            VStack(alignment:.leading,spacing:12) {
                Text("Reflection").eyebrow()
                TextField("A thought to remember…",text:$reflection,prompt:Text("A thought to remember…").foregroundColor(.mutedInk),axis:.vertical).lineLimit(2...5)
                Divider()
                Text("Prayer intention").eyebrow()
                TextField("What you brought to God",text:$event,prompt:Text("What you brought to God").foregroundColor(.mutedInk),axis:.vertical).lineLimit(1...4)
            }.multilineTextAlignment(.leading).prayerGroup()
            if !firstPrayerSession { Toggle("Remind me tomorrow",isOn:$reminder) }
            Button("Save to My Story") { savePrayer() }.buttonStyle(GoldButton())
            ShareLink(item:verse.reading.card) { Label(verse.reading.source,systemImage:"square.and.arrow.up") }.buttonStyle(.plain).foregroundStyle(Color.antiqueGold)
        default: player
        }
    }

    @ViewBuilder private var scripture: some View {
        Text("Scripture").editorial(36).frame(maxWidth:.infinity,alignment:.leading)
        VStack(spacing:24) {
            Image(systemName:"book.pages").font(.title2).foregroundStyle(Color.antiqueGold).frame(width:62,height:62).prayerGlass()
            Text(verse.reading.words).editorial(stand ? 32 : 27).lineSpacing(5)
            Text(verse.reading.source).eyebrow()
            if context { Text(verse.reading.context).font(.callout).foregroundStyle(Color.mutedInk) }
            HStack(spacing:22) {
                Button("Listen",systemImage:"speaker.wave.2") { speak("Hear these words from " + verse.reading.source.replacingOccurrences(of:" · KJV",with:"") + ". " + verse.reading.words) }
                Button("Context",systemImage:context ? "info.circle.fill" : "info.circle") { context.toggle() }
                Button("Save verse",systemImage:diary.favorites.contains(verse) ? "bookmark.fill" : "bookmark") {
                    var copy = diary
                    if !copy.favorites.insert(verse).inserted { copy.favorites.remove(verse) }
                    _ = commit(copy)
                }
            }.labelStyle(.iconOnly).buttonStyle(PrayerToolbarStyle())
        }.padding(.vertical,30).prayerGroup()
        Button("Another verse",systemImage:"arrow.right") { changeVerse() }.buttonStyle(GoldButton())
        if panel == .library {
            Text("Verse history").eyebrow()
            ForEach(seen.split(separator:"|").compactMap { Mood(rawValue:String($0)) },id:\.self) { item in
                Button(item.reading.source) { speaker.stop(); verse = item; context = false }
            }
            if !diary.entries.isEmpty { Text("From My Story").eyebrow() }
            ForEach(diary.entries) { entry in
                Button(entry.date.formatted(date:.abbreviated,time:.omitted) + " · " + entry.verse.reading.source) { verse = entry.verse; context = false }
            }
            Text("Favorites").eyebrow()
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

    private var narration: String {
        if let responseLine { return responseLine }
        switch panel {
        case .welcome: return PrayerSpeech.welcome(mood,words:intention)
        case .breathe: return "Take a slow breath in. Let it out gently. Let’s come before God."
        case .verse: return "Hear these words from " + verse.reading.source.replacingOccurrences(of:" · KJV",with:"") + ". " + verse.reading.words
        case .invitation: return "You can listen, or pray each line with me. There’s no need to tap the screen."
        case .pray: return guide
        case .quiet: return "Now pray in your own words. I’ll be quiet. When you’re ready to finish, say Amen."
        case .blessing: return ""
        case .closing: return "Father, I leave this in Your hands. In Jesus’ name, Amen."
        default: return ""
        }
    }

    private var liveWords: String {
        #if PRAYER_REHEARSAL
        return ""
        #else
        return mic.partial
        #endif
    }

    private var participation: String {
        if typing { return listening ? "Speak or type" : "Type your prayer" }
        if paused { return listening ? "Paused · Say “Resume”" : "Paused · Type Resume and send" }
        if answering || speaker.waiting { return "Preparing your prayer" }
        if !liveWords.isEmpty { return "Keep speaking" }
        if responseLine != nil { return spoken ? "Listen" : "Read silently" }
        switch panel {
        case .mood:
            if canSubmit { return "Ready when you are" }
            return listening ? "Speak now or type" : "Type or choose a theme"
        case .breathe: return "Breathe slowly"
        case .verse: return spoken ? "Listen or read along" : "Read the passage"
        case .invitation: return spoken ? "Listen" : "Read silently"
        case .pray:
            if !spoken { return "Read silently" }
            return wasSpeaking ? "Listen to this line" : "Repeat it or stay silent"
        case .quiet: return listening ? "Your turn · Pray freely" : "Pray in silence"
        case .closing: return spoken ? "Listen to the closing prayer" : "Read the closing prayer"
        default: return "Rest quietly"
        }
    }

    private var stepHint: String? {
        if typing || paused || answering || speaker.waiting || !liveWords.isEmpty { return nil }
        if responseLine != nil { return "Your prayer will continue automatically." }
        switch panel {
        case .mood:
            if manualMood && !PrayerDraft.canSend(inputText) { return "Tap ↑ to send, or add your own words." }
            if canSubmit { return listening ? "Tap ↑, or pause and say “Send prayer”." : "Review your words, then tap ↑ to send." }

            return listening ? "Take your time. Your words will appear below." : "Type below or tap Speak."
        case .welcome: return "No reply needed. We’ll take a breath next."
        case .breathe: return "Scripture comes next. No need to tap."
        case .verse: return mood == .silence ? "A quiet moment follows automatically." : "The guided prayer follows automatically."
        case .pray: return spoken ? "We’ll pause after each line, then continue." : "The next line will appear automatically."
        case .quiet: return "After a minute of silence, we’ll close in prayer."
        case .closing: return "No reply needed. Take a moment to rest."
        default: return nil
        }
    }

    @ViewBuilder private var stepCaption: some View {
        if let stepHint {
            Text(stepHint).font(.subheadline).foregroundStyle(Color.mutedInk)
                .fixedSize(horizontal:false,vertical:true)
        }
    }

    @ViewBuilder private var player: some View {
        if panel == .blessing {
            PrayerMark(diameter:38).padding(12)
            Text("Amen").editorial(40)
            Text("Your reflection will open in a moment.").font(.subheadline)
        } else {
            Text(participation).eyebrow()
            if panel == .verse && responseLine == nil {
                ScriptureLeaf(reading:verse.reading,large:stand)
            } else {
                Text(displayLine).editorial(stand ? 32 : 25).lineSpacing(4)
                    .foregroundStyle(Color.prayerInk)
            }
            stepCaption
            if answering || speaker.waiting { ProgressView() }
        }
    }

    private var displayLine: String {
        if panel == .quiet && !listening { return "Take a quiet moment. Type Amen and press Send when you’re ready." }
        if panel == .invitation && !spoken { return "Read each prayer silently. The lines will advance on their own." }
        return speaker.fallback && spoken ? mood.request : narration
    }

    private var inputText: String {
        PrayerDraft.join(panel == .mood ? event : draft, liveWords)
    }

    private var canSubmit: Bool {
        (panel == .mood && (manualMood || !topic.isEmpty)) || PrayerDraft.canSend(inputText)
    }

    private var editableInput: Binding<String> {
        Binding(get: { inputText }, set: { edited in
            // The edited string already includes the visible interim transcript.
            if !liveWords.isEmpty { mic.acceptEdit() }
            if panel == .mood { event = edited } else { draft = edited }
        })
    }

    private func preserveSpeech() {
        guard !liveWords.isEmpty else { return }
        let words = mic.takePartial()
        if panel == .mood { event = PrayerDraft.join(event,words) }
        else if playing { draft = PrayerDraft.join(draft,words) }
    }

    private func submitInput() {
        preserveSpeech()
        typing = false
        if panel == .mood {
            preparePrayer()
        } else if playing && PrayerDraft.canSend(draft) {
            respond(draft)
        }
    }

    private var transport: some View {
        VStack(spacing:8) {
            if !typing, panel != .mood, let latest = transcript.last {
                Button { showTranscript = true } label: {
                    HStack(alignment:.firstTextBaseline,spacing:8) {
                        Text("You").font(.caption.bold()).foregroundStyle(Color.antiqueGold)
                        Text(latest).font(.subheadline).multilineTextAlignment(.leading)
                            .lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                        Image(systemName:"chevron.up").font(.caption)
                    }.padding(.vertical,6)
                }.buttonStyle(.plain).accessibilityHint("Show all your words")
            }
            HStack(alignment:.bottom,spacing:0) {
                TextField("",text:editableInput,
                          prompt:Text(panel == .mood && !manualMood ? "What’s on your heart?" : "Add a thought or prayer…").foregroundColor(Color.mutedInk),axis:.vertical)
                    .lineLimit(typing ? 5...9 : 1...4)
                    .focused($typing).multilineTextAlignment(.leading)
                    .sensoryFeedback(.selection, trigger:typing) { _, focused in focused }
                    .padding(.leading,16).padding(.trailing,canSubmit ? 4 : 16)
                    .padding(.vertical,13).frame(maxWidth:.infinity,minHeight:48,alignment:.topLeading)
                if canSubmit {
                    Button {
                        UIImpactFeedbackGenerator(style:.light).impactOccurred()
                        submitInput()
                    } label: {
                        Image(systemName:"arrow.up").font(.system(size:16,weight:.bold))
                            .foregroundStyle(Color.prayerInk).frame(width:32,height:32)
                            .background(Color.champagne,in:Circle())
                            .frame(width:44,height:44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Send")
                        .padding(.trailing,3).padding(.bottom,2)
                }
            }
            .crystal(radius:20)
            .overlay(RoundedRectangle(cornerRadius:20).stroke(typing ? Color.antiqueGold : .clear).allowsHitTesting(false))
            .animation(.easeOut(duration:0.2),value:typing)
            Button {
                UIImpactFeedbackGenerator(style:.light).impactOccurred()
                if listening {
                    preserveSpeech()
                    muted = true
                    stopMic()
                } else {
                    muted = false
                    micFailed = false
                    message = ""
                    listen(automatic:false)
                }
            } label: {
                Label(listening ? "Stop" : "Speak",
                      systemImage:listening ? "stop.fill" : "mic")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(listening ? Color.prayerInk : Color.antiqueGold)
                    .frame(minWidth:112,minHeight:38)
                    .prayerGlass()
                    .frame(maxWidth:.infinity,minHeight:56)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityHint(listening ? "Stop listening and keep your words" : "Start voice input")
                .background(alignment:.bottom) {
                    ListeningMist(listening:listening,speech:!liveWords.isEmpty).padding(.horizontal,-28).offset(y:18)
                }
        }.padding(.horizontal,22)
    }

    private func begin(_ step: Panel, duration: Int = 18) {
        speaker.stop()
        responseLine = nil
        panel = step
        paused = false
        lastTick = Date()
        voicePaused = false
        if step == .blessing {
            room.amen()
            seconds = 6
            return
        }
        if step == .quiet { seconds = max(60,duration) }
        else if step == .pray && spoken { seconds = min(11,max(4,narration.split(separator:" ").count / 2)) }
        else if step == .verse { seconds = spoken ? 4 : max(9,verse.reading.words.count/10) }
        else if step == .breathe { seconds = spoken && !micFailed ? 1 : 6 }
        else { seconds = spoken ? 2 : max(5,narration.count / 13) }
        #if PRAYER_REHEARSAL
        if step == .pray { print("SHOT line",lineIndex) }
        #endif
        #if !PRAYER_LAYOUT
        if spoken { speak(narration) }
        #endif
    }

    private func next() {
        switch panel {
        case .welcome: begin(.breathe)
        case .breathe: begin(.verse)
        case .verse: begin(mood == .silence ? .quiet : .invitation)
        case .invitation: begin(.pray)
        case .pray:
            if lineIndex + 1 < lines.count { lineIndex += 1; begin(.pray) }
            else { begin(.quiet) }
        case .quiet: begin(.closing)
        case .closing: begin(.blessing)
        default: amen()
        }
    }

    private func speak(_ text: String) {
        wasSpeaking = true
        speaker.read(text,cloud:cloud,substitute:mood.request)
        if cloud && panel == .pray && lineIndex+1 < lines.count {
            speaker.prepare(lines[lineIndex+1])
        }
    }

    private func stopMic() { mic.stop() }

    private func listen(automatic: Bool) {
        #if !PRAYER_LAYOUT
        guard !ending, !muted else { return }
        mic.start { words in
            #if PRAYER_REHEARSAL
            print("CHECK recognized speech")
            #else
            if panel == .mood {
                if (speaker.isSpeaking || wasSpeaking) && PrayerSpeech.isReadAlong(words,line:prompt) { return }
            } else if PrayerSpeech.isReadAlong(words,line:narration) { return }
            if typing && panel != .mood {
                draft = PrayerDraft.join(draft,words)
                return
            }
            receive(words,automatic:automatic)
            #endif
        } failure: { detail in
            micFailed = true
            if awaitingPrompt { awaitingPrompt = false; speak(prompt) }
            message = detail
            #if PRAYER_REHEARSAL
            print("CHECK",detail)
            #else
            if panel == .mood { opening = false }
            #endif
        }
        #endif
    }

    private func receive(_ words: String, automatic: Bool) {
        lastTick = Date()
        if PrayerSpeech.normalized(words) == "send prayer" {
            guard !speaker.isSpeaking, canSubmit else { return }
            submitInput()
            return
        }
        if panel == .mood {
            event = PrayerDraft.join(event,words)
            return
        }
        if PrayerEntry.needsSupport(words) { planning?.cancel(); speaker.stop(); panel = .support; return }
        if PrayerSpeech.endsPrayer(words) {
            let beforeAmen = words.replacingOccurrences(of:"(?i)\\b(?:in jesus[’']?s? name[, ]*)?amen[.!? ]*$",with:"",options:.regularExpression).trimmingCharacters(in:.whitespacesAndNewlines)
            if !beforeAmen.isEmpty { transcript.append(beforeAmen); reflection += (reflection.isEmpty ? "" : "\n") + beforeAmen }
            begin(.closing)
            return
        }
        guard playing else { return }
        if voicePaused && !["resume","next","repeat"].contains(PrayerSpeech.normalized(words)) { return }
        if panel == .quiet && !["next","repeat","pause","resume"].contains(PrayerSpeech.normalized(words)) {
            if !words.isEmpty {
                transcript.append(words)
                reflection += (reflection.isEmpty ? "" : "\n") + words
                turns.append("User: " + words)
            }
            seconds = 60
            return
        }
        if panel == .pray && PrayerSpeech.isReadAlong(words, line:narration) { return }
        if !words.isEmpty { respond(words) }
    }

    private func respond(_ words: String) {
        let text = words.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        typing = false
        if PrayerEntry.needsSupport(text) { planning?.cancel(); speaker.stop(); panel = .support; return }
        if answering {
            planning?.cancel()
            answering = false
        }
        switch PrayerSpeech.normalized(text) {
        case "amen": begin(.closing)
        case "next": next()
        case "repeat": paused = false; voicePaused = false; if spoken { speak(narration) }; seconds = 5
        case "pause": paused = true; voicePaused = true; speaker.pause()
        case "resume": paused = false; voicePaused = false; speaker.resume()
        case "i want to pray myself", "silence": begin(.quiet,duration:60)
        default:
            speaker.stop()
            transcript.append(text)
            turns.append("Prayer: " + narration)
            turns.append("User: " + text)
            reflection = [reflection,text].filter { !$0.isEmpty }.joined(separator:"\n")
            requestGuidance(addition: text)
        }
    }

    private func requestGuidance(addition: String?) {
        planning?.cancel()
        answering = addition != nil
        let context = [String(intention.prefix(140)),String(turns.suffix(6).joined(separator:"\n").suffix(350))].joined(separator:"\n")
        planning = Task {
            let result = cloud ? try? await GuideAPI.plan(mood:mood,event:context,recent:[],responding:addition != nil) : nil
            guard !Task.isCancelled else { return }
            planning = nil
            answering = false
            if let addition {
                let answer = result?.prayers.first ?? PrayerSpeech.feeling(addition,fallback:mood).request
                turns.append("Response: " + answer)
                responseLine = answer
                seconds = spoken ? 2 : max(5,answer.count / 13)
                lastTick = Date()
                if spoken && !paused && !typing { speak(answer) }
            } else if let result {
                if firstPrayerSession || (inJourney && diary.journeyDays == 0) { plan = result }
                reply = result.prayers[0]
            }
        }
    }

    private func amen() {
        stopMic()
        speaker.stop()
        planning?.cancel()
        panel = .finish
    }

    private func home() {
        stopMic()
        speaker.stop()
        speaker.clearPrepared()
        manualMood = false
        mood = .anxiety
        opening = false
        firstSave = false
        resumeJourney = false
        message = ""
        planning?.cancel()
        planning = nil
        draft = ""
        reply = ""
        responseLine = nil
        turns = []
        transcript = []
        showTranscript = false
        answering = false
        sceneStrip = false
        savedID = nil
        event = ""
        reflection = ""
        topic = ""
        lineIndex = 0
        inJourney = false
        plan = .standard
        followup = ""
        context = false
        reminder = false
        panel = .home
    }

    @ViewBuilder private var journal: some View {
        HStack {
            Text("My Story").editorial(36)
            Spacer()
            Button("Settings",systemImage:"gearshape") { panel = .settings }.labelStyle(.iconOnly).buttonStyle(PrayerToolbarStyle())
        }
        if !diary.entries.isEmpty {
            Text("On my heart").eyebrow()
            ForEach(Mood.allCases.filter { topic in diary.entries.contains { $0.mood == topic } },id:\.self) { topic in
                let items = diary.entries.filter { $0.mood == topic }
                DisclosureGroup(topic.rawValue + " · " + String(items.count)) {
                    ForEach(items) { entry in
                        Text(entry.date.formatted(date:.abbreviated,time:.omitted) + " · " + entry.event).frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
                    }
                }.prayerGroup()
            }
        }
        if diary.entries.isEmpty {
            VStack(spacing:20) {
                StoryQuill().frame(width:37,height:37).foregroundStyle(Color.antiqueGold).frame(width:84,height:84).prayerGlass()
                Text("Your first entry").editorial(27)
                Text("After you pray, save a thought here to return to later.").foregroundStyle(Color.mutedInk)
            }.padding(.vertical,48).prayerGroup()
            Button("Begin prayer") { home() }.buttonStyle(GoldButton())
        }
        else {
            Button(diary.journeyDays == 0 ? "Start a seven-day journey" : "Continue your journey") { panel = .journey }
        }
        ForEach(diary.entries) { entry in
            VStack(alignment:.leading,spacing:14) {
            Text(entry.date.formatted(date: .abbreviated,time: .shortened)).eyebrow()
            Text((entry.conversation == true ? "Voice companion" : entry.mood.rawValue) + " · " + entry.verse.reading.source)
            Text(entry.event).editorial(21)
            if let note = entry.reflection, !note.isEmpty { Text(note).italic() }
            if entry.conversation != true {
            Text("How did it go?")
            Picker("Status",selection: Binding(get: { entry.status },set: { status in
                var copy = diary
                guard let i = copy.entries.firstIndex(where: { $0.id == entry.id }) else { return }
                copy.entries[i].status = status
                _ = commit(copy)
            })) {
                ForEach(["Waiting","Peace","Answered"],id: \.self) { Text($0) }
            }.pickerStyle(.segmented)
            }
            HStack {
                Button("Pray About It Again") {
                    mood = entry.mood
                    event = entry.event
                    followup = history ? ["Waiting":"Help me wait with patience.","Peace":"Thank You for a moment of peace.","Answered":"Thank You for hearing me."][entry.status] ?? "" : ""
                    panel = .mood
                }
                Button("Delete",role: .destructive) { removal = .entry(entry.id); confirm = true }
            }
            }.multilineTextAlignment(.leading).padding(.vertical,8)
            Rectangle().fill(Color.giltLine).frame(height:0.5)
        }
        if !diary.entries.isEmpty { ShareLink(item: Diary.url) { Text("Export My Story") } }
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
            if case .journal = removal { seen = "" }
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
        if inJourney || firstPrayerSession {
            entry.journeyDay = firstPrayerSession ? 1 : day
            if diary.journeyDays == 0 { entry.plan = plan }
        }
        var copy = diary
        copy.entries.insert(entry,at: 0)
        guard commit(copy) else { return }
        if reminder { schedule(entry.id,at: Calendar.current.date(byAdding:.day,value:1,to:Date())!) }
        let completed = inJourney
        let first = copy.entries.filter { $0.conversation != true }.count == 1
        home()
        firstSave = first
        if first {
            savedID = entry.id
            tomorrow = Calendar.current.date(byAdding:.day,value:1,to:Date())!
            panel = .saved
        }
        else { panel = completed ? .journey : .journal }
    }
}

private extension PrayerHome {
    func selectTheme(_ item: Mood) {
        manualMood = !(manualMood && mood == item)
        mood = item
        topic = ""
        followup = ""
    }

    func themeChoice(_ item: Mood) -> some View {
        let chosen = manualMood && mood == item
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            selectTheme(item)
        } label: {
            HStack(spacing:4) {
                Image(systemName:item.icon).foregroundStyle(Color.antiqueGold)
                Text(item.rawValue)
                if chosen { Image(systemName:"checkmark").font(.caption2) }
            }
                .font(.footnote.weight(.medium))
                .foregroundStyle(chosen ? Color.antiqueGold : .prayerInk)
                .frame(maxWidth:.infinity,minHeight:44)
                .background(chosen ? Color.dawn : .white,in:RoundedRectangle(cornerRadius:15))
                .shadow(color:Color.antiqueGold.opacity(0.10),radius:7,y:3)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
    }

    func startPrayer(_ journey: Bool) {
        home()
        inJourney = journey
        day = diary.currentDay
        if journey {
            if day > 1 && !premium { resumeJourney = true; panel = .plus; return }
            plan = diary.journey
            if history, let last = diary.entries.first(where: { $0.journeyDay != nil }) ?? diary.entries.first {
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
        Text("My journey").editorial(36).frame(maxWidth:.infinity,alignment:.leading)
        Text(progress == 7 ? "All 7 days complete" : "Day " + String(current) + " of 7").eyebrow()
        Text(progress == 7 ? "A week in prayer" : saved.titles[current-1]).editorial()
        Text(saved.memory).font(.callout).foregroundStyle(Color.mutedInk)
        if let recent = diary.entries.first(where: { $0.journeyDay != nil }) {
            Text(recent.event.isEmpty ? recent.mood.rawValue : recent.event).font(.headline)
            Button("How did it go? · " + recent.status) { panel = .journal }
            if !Calendar.current.isDateInToday(recent.date) && !premium {
                Button("Free follow-up prayer") { startPrayer(false); mood = recent.mood; event = recent.event }
            }
        }
        Button(current > 1 && !premium ? "Unlock the rest of your journey" : progress == 7 ? "Revisit day 7" : "Pray day \(current)") {
            startPrayer(true)
        }.buttonStyle(GoldButton())
        if !premium && current > 1 {
            Button("Continue with free daily prayer") { startPrayer(false) }
        }
        VStack(spacing:8) {
        ForEach(1...7,id: \.self) { number in
            HStack(spacing: 15) {
                JourneyNode(day:number,symbol: number <= progress ? "checkmark.circle" : number > 1 && !premium ? "lock" : number == current ? "circle.circle" : "circle",extensionLength:16)
                VStack(alignment: .leading,spacing: 4) {
                    Text("Day \(number)").eyebrow()
                    Text(saved.titles[number-1]).font(.headline)
                }
                Spacer()
            }.fixedSize(horizontal:false,vertical:true).padding(12).background(number == current ? Color.dawn : .white,in: RoundedRectangle(cornerRadius: 16))
        }
        }
    }

    @ViewBuilder var intentionView: some View {
        if inJourney { Text("Day \(day)  ·  " + plan.titles[day-1]).eyebrow() }
        Text(participation).eyebrow()
        Text(returningPrayer ? "What would you like to add?" : "What’s on your heart?").editorial()
        stepCaption
        if !typing {
            VStack(spacing:8) {
                Text("Choose a theme · Optional").font(.subheadline.weight(.medium))
                    .frame(maxWidth:.infinity,alignment:.leading)
                HStack(spacing:8) {
                    themeChoice(.anxiety)
                    themeChoice(.sleep)
                    themeChoice(.silence)
                }
                HStack(spacing:8) {
                    themeChoice(.relationships)
                    themeChoice(.gratitude)
                }
                if manualMood {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach(mood.topics,id: \.self) { value in
                                Button {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    topic = topic == value ? "" : value
                                } label: {
                                    Text(value).font(.footnote.weight(.medium))
                                        .foregroundStyle(topic == value ? Color.prayerInk : .antiqueGold)
                                        .padding(.horizontal,12).frame(minHeight:44)
                                        .background(topic == value ? Color.dawn : .clear,in:Capsule())
                                        .background(Color.white.opacity(0.96),in:Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(topic == value ? .isSelected : [])
                            }
                        }
                    }
                }
            }
        }
        if aiReady && !consent {
            DisclosureGroup("Personalize my prayer") { cloudConsent }.font(.subheadline)
        }
    }

    func preparePrayer() {
        guard !PrayerEntry.needsSupport(intention) else { speaker.stop(); panel = .support; return }
        typing = false
        if !intention.isEmpty { transcript.append(intention) }
        listen(automatic:true)
        if !manualMood { mood = PrayerSpeech.feeling(intention,fallback: intention.isEmpty ? .silence : mood) }
        verse = mood
        let needsPlan = firstPrayerSession || (inJourney && diary.journeyDays == 0)
        if needsPlan { plan = .local(mood, intention) }
        begin(.welcome)
        if cloud { requestGuidance(addition:nil) }
    }
}

private extension PrayerHome {
    func chooseProfile(_ name: String) {
        profile = name
        panel = .account
    }

    @ViewBuilder var accountPreview: some View {
        Image(systemName: firstSave ? "checkmark.circle" : "person.crop.circle")
            .font(.system(size: 34)).foregroundStyle(Color.antiqueGold).frame(width:78,height:78).prayerGlass()
        Text(firstSave ? "Saved on this iPhone" : "Account preview").eyebrow()
        if profile.isEmpty {
            Text(firstSave ? "Come back to this prayer" : "Your prayer space").editorial()
            Text("Your journal stays on this device. Preview sign-in without entering any details.").font(.callout)
            Button("Try Apple sign-in · Demo") { chooseProfile("Apple") }.buttonStyle(GoldButton())
            Button("Try email sign-in · Demo") { chooseProfile("Email") }
            Button("Continue as guest") {
                if firstSave { chooseProfile("") } else { home() }
            }.buttonStyle(.plain).foregroundStyle(Color.antiqueGold)
        } else {
            Text(profile + " · Demo profile").editorial()
            Text("Local preview only. No account was created.")
            Button("View membership") { panel = .plus }
            Button("Sign out of demo") { profile = "" }
        }
    }

    @ViewBuilder var firstPrayer: some View {
        let journey = diary.journey
        Text("Saved · Day 1 complete").eyebrow()
        Text("Your journey is ready").editorial()
        Text(journey.memory).font(.callout)
        VStack(spacing:14) {
        ForEach(0..<7,id: \.self) { i in
            HStack {
                JourneyNode(day:i+1,symbol:i == 0 ? "checkmark.circle" : "circle")
                Text("Day \(i+1)").font(.caption.bold()).foregroundStyle(Color.mutedInk)
                Text(journey.titles[i]).font(.callout).multilineTextAlignment(.leading)
                Spacer()
            }.fixedSize(horizontal:false,vertical:true)
        }
        }.prayerGroup()
    }

    func dismissPanel() {
        if panel == .library { speaker.stop(); context = false; panel = .today }
        else if panel == .settings || panel == .journey { panel = .journal }
        else if panel == .account && !firstSave { panel = .settings }
        else if panel == .checkout { message = ""; panel = .plus }
        else if firstSave && panel != .tomorrow { message = ""; panel = .tomorrow }
        else { home() }
    }

    func schedule(_ id: UUID,at date: Date) {
        Task {
            let center = UNUserNotificationCenter.current()
            do {
                guard try await center.requestAuthorization(options:[.alert,.sound]) else {
                    message = "Prayer saved. Enable notifications in Settings for reminders."
                    return
                }
                guard diary.entries.contains(where:{ $0.id == id }), date > Date() else { return }
                let note = UNMutableNotificationContent()
                note.title = "Prayer Corner"
                note.body = "How did it go? You can update your prayer."
                note.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval:max(1,date.timeIntervalSinceNow),repeats:false)
                try await center.add(UNNotificationRequest(identifier:id.uuidString,content:note,trigger:trigger))
                message = "Reminder set for tomorrow at " + date.formatted(date:.omitted,time:.shortened)
            } catch { message = "Prayer saved. Reminder unavailable." }
        }
    }

    @ViewBuilder var reminderPanel: some View {
        Image(systemName:"bell").font(.largeTitle).foregroundStyle(Color.antiqueGold).frame(width:76,height:76).prayerGlass()
        Text("Come back tomorrow").editorial()
        Text("Take a moment to check in tomorrow. Your reminder will keep your prayer private.").foregroundStyle(Color.mutedInk)
        DatePicker("Tomorrow",selection:$tomorrow,displayedComponents:.hourAndMinute).prayerGroup()
        Button("Remind me tomorrow") {
            if let id = savedID { schedule(id,at:tomorrow) }
            home()
        }.buttonStyle(GoldButton())
        Button("Not now") { home() }
    }

    @ViewBuilder var cloudConsent: some View {
        Toggle("Personalized guidance",isOn:$consent)
        Text("Your prayer, spoken or typed replies and narration text are shared with a third-party service. Recent entries are shared only if you opt in separately.").font(.caption)
    }

    @ViewBuilder var aiSettings: some View {
        if aiReady { Divider(); cloudConsent }
    }

    @ViewBuilder var paywallPreview: some View {
        Text("Prayer Corner Plus · Demo").eyebrow()
        if premium {
            Text("Plus preview is active").editorial()
            Text(plusPlan + " · Simulated on this device")
            Button("View journey") { panel = .journey }.buttonStyle(GoldButton())
            Button("End preview") { plusPlan = "" }
        } else {
            Text("Keep your journey going").editorial()
            Text("Unlock days 2–7 with daily intentions and guided prayers. Everyday prayer and your first check-in stay free.").font(.callout)
            ForEach([true,false],id: \.self) { yearly in
                Button { annual = yearly } label: {
                    HStack {
                        Image(systemName: annual == yearly ? "checkmark.circle" : "circle")
                            .foregroundStyle(Color.antiqueGold)
                        Text(yearly ? "Annual" : "Monthly").bold()
                        Spacer()
                        Text(yearly ? "$59.99 / year" : "$9.99 / month")
                    }.padding(16).background(annual == yearly ? Color.dawn : .white,in: RoundedRectangle(cornerRadius: 18))
                    .shadow(color:Color.antiqueGold.opacity(0.10),radius:9,y:4)
                }.buttonStyle(.plain)
            }
            Text(annual ? "Demo · 7 days free, then $59.99/year. No real charge." : "Demo · $9.99/month. No real charge.").font(.caption)
            Button(annual ? "Try 7 days free · Demo" : "Continue monthly · Demo") { panel = .checkout }.buttonStyle(GoldButton())
            Button("Continue with free plan") { if firstSave { panel = .tomorrow } else { startPrayer(false) } }
        }
    }

    func unlockPreview() {
        message = ""
        plusPlan = annual ? "Annual" : "Monthly"
        panel = .unlocked
    }

    @ViewBuilder var checkoutPreview: some View {
        Text("Simulated checkout").eyebrow()
        Text("Prayer Corner Plus").editorial()
        Text(annual ? "Annual · 7 days free, then $59.99 / year" : "Monthly · $9.99 / month")
        Divider()
        Text("Actual charge: $0.00").font(.headline).prayerGroup()
        Text("No payment information is collected. This preview does not start a subscription.").font(.callout)
        Button("Simulate success") { unlockPreview() }.buttonStyle(GoldButton())
        Button("Simulate failure") { message = "Demo payment failed. No charge. Try again or cancel." }
        Button("Cancel") { message = ""; panel = .plus }
    }
}
