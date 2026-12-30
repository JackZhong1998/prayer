import Foundation

struct Reading {
    let source: String
    let words: String
    let context: String
    init(_ reference: String, _ words: String, _ context: String) {
        source = reference + " · KJV"
        self.words = words
        self.context = context
    }
    var card: String { words + "\n" + source }
}

enum Mood: String, Codable, CaseIterable {
    case anxiety = "Anxiety", sleep = "Sleep", relationships = "Relationships", gratitude = "Gratitude", silence = "Silence"

    var reading: Reading {
        switch self {
        case .anxiety: return Reading("Psalm 56:3","What time I am afraid, I will trust in thee.","The psalmist names fear openly while asking God for help.")
        case .sleep: return Reading("Psalm 4:8","I will both lay me down in peace, and sleep: for thou, LORD, only makest me dwell in safety.","An evening prayer ends in trust after a day of distress.")
        case .relationships: return Reading("Romans 12:18","If it be possible, as much as lieth in you, live peaceably with all men.","Paul encourages peace while acknowledging the limits of what one person can do.")
        case .gratitude: return Reading("Psalm 107:1","O give thanks unto the LORD, for he is good: for his mercy endureth for ever.","This song remembers people who found help in times of need.")
        case .silence: return Reading("Psalm 62:1","Truly my soul waiteth upon God: from him cometh my salvation.","The speaker waits quietly for God amid pressure from others.")
        }
    }

    var request: String {
        switch self {
        case .anxiety: return "Help me take one small step and leave the outcome in Your hands."
        case .sleep: return "Let my thoughts settle. Help me lay down the work that can wait."
        case .relationships: return "Give me patience to listen and courage to hold loving boundaries."
        case .gratitude: return "Thank You for the kindness I have received. Help me pass it on."
        case .silence: return "Stay with me here, even when I cannot find the words."
        }
    }
}

struct PrayerEntry: Identifiable, Codable {
    var id = UUID()
    var date = Date()
    let mood: Mood
    let event: String
    let verse: Mood
    var status = "Waiting"
    var reflection: String?
    var plan: JourneyPlan?
    var journeyDay: Int?
    var conversation: Bool?

    static func needsSupport(_ text: String) -> Bool {
        let line = text.lowercased().replacingOccurrences(of: "’",with: "'")
        return ["suicid","kill myself","end my life","hurt myself","self harm","self-harm","want to die","don't want to live","hurt someone","kill him","kill her","being abused","自杀","自残","不想活"].contains { line.contains($0) }
    }
}

struct Diary: Codable {
    var entries: [PrayerEntry] = []
    var favorites: Set<Mood> = []
    var days: Int { min(7,Set(entries.map { Calendar.current.startOfDay(for: $0.date) }).count) }
    static let url = URL.applicationSupportDirectory.appendingPathComponent("PrayerJournal.json")
    static func load() throws -> Diary {
        guard FileManager.default.fileExists(atPath: url.path) else { return Diary() }
        return try JSONDecoder().decode(Diary.self,from: Data(contentsOf: url))
    }
    func save() throws {
        try FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(),withIntermediateDirectories: true)
        var file = Self.url
        try JSONEncoder().encode(self).write(to: file,options: [.atomic,.completeFileProtection])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try file.setResourceValues(values)
    }
}

struct JourneyPlan: Codable {
    let titles: [String]
    let prayers: [String]
    let memory: String

    var valid: Bool {
        titles.count == 7 && prayers.count == 7 && Set(titles).count == 7 &&
        titles.allSatisfy { (1...48).contains($0.count) } &&
        prayers.allSatisfy { (8...200).contains($0.count) } && memory.count <= 180 &&
        !(titles + prayers + [memory]).contains { line in
            PrayerEntry.needsSupport(line) || line.contains("://") ||
            line.contains("\n") || line.trimmingCharacters(in: .whitespaces).isEmpty ||
            ["god says","god told","i guarantee","you will be healed","i am god"].contains(where: line.lowercased().contains)
        }
    }

    static let standard = JourneyPlan(
        titles: ["Name what hurts","Make space for rest","Release control","Ask for help","Notice kindness","Choose a small step","Look back with hope"],
        prayers: ["Give me the courage to name what is on my heart.",
                  "Let me rest for a moment before I try to solve anything.",
                  "Help me release the part of this that I cannot control.",
                  "Show me someone safe I can reach out to today.",
                  "Open my eyes to one kindness I might have missed.",
                  "Give me wisdom to take one small, honest step.",
                  "Help me notice what has changed and carry hope into the week ahead."],
        memory: "A week of making space for prayer.")
}

extension Diary {
    var journeyDays: Int {
        min(7,Set(entries.filter { $0.journeyDay != nil }.map { Calendar.current.startOfDay(for: $0.date) }).count)
    }
    var currentDay: Int {
        let today = entries.contains { $0.journeyDay != nil && Calendar.current.isDateInToday($0.date) }
        return min(7,max(1,journeyDays + (today ? 0 : 1)))
    }
    var journey: JourneyPlan {
        entries.compactMap(\.plan).first(where: { $0.valid }) ?? .standard
    }
}

extension Diary {
    mutating func enrollFirstPrayer() -> Bool {
        guard entries.count == 1, entries[0].journeyDay == nil else { return false }
        entries[0].journeyDay = 1
        entries[0].plan = .standard
        return true
    }
}

extension JourneyPlan {
    static func local(_ mood: Mood, _ intention: String) -> JourneyPlan {
        let interview = intention.localizedCaseInsensitiveContains("interview")
        let topics: [String]
        switch mood {
        case .sleep: topics = ["Set down the day","Quiet racing thoughts","Rest after waking","Comfort in loneliness","A moment of stillness","A gentle bedtime ritual","Remember moments of rest"]
        case .relationships: topics = ["Name the hurt","Listen with patience","Notice boundaries","Ask for wisdom","Choose kindness","Take a gentle step","Look back with grace"]
        case .gratitude: topics = ["Notice a gift","Remember kindness","Give thanks for provision","Find a small joy","Share what you have","Thank someone","Gather the week’s gifts"]
        case .silence: topics = ["Arrive in silence","Make room for grief","Breathe slowly","Rest in stillness","Listen quietly","Pause without answers","Close the week gently"]
        case .anxiety: topics = interview ? ["Calm before the interview","Courage for the conversation","Waiting without guessing","Your worth beyond results","Making space for rest","The next small step","Remember your courage"] : standard.titles
        }
        return JourneyPlan(titles:topics,prayers:standard.prayers,memory:intention.isEmpty ? "Seven days of prayer · " + mood.rawValue : "A week of prayer for “" + String(intention.prefix(130)).replacingOccurrences(of:"\n",with:" ") + "”")
    }
}

enum PrayerSpeech {
    static func normalized(_ words: String) -> String {
        words.lowercased().split { !$0.isLetter }.joined(separator: " ")
    }

    static func isReadAlong(_ words: String, line: String) -> Bool {
        let spoken = normalized(words).split(separator:" ")
        guard spoken.count >= 3 else { return false }
        let expected = Set(normalized(line).split(separator:" "))
        return spoken.filter(expected.contains).count * 5 >= spoken.count * 4
    }

    static func endsPrayer(_ words: String) -> Bool {
        let text = normalized(words)
        return text == "amen" || text.hasSuffix(" amen")
    }

    static func feeling(_ words: String, fallback: Mood) -> Mood {
        let text = " " + normalized(words) + " "
        let groups: [(Mood,[String])] = [
            (.silence, ["silence","quiet prayer","no words"]),
            (.sleep, ["sleep","insomnia","exhausted","tired","rest tonight"]),
            (.relationships, ["argument","argued","fighting","marriage","forgive","relationship","conflict"]),
            (.anxiety, ["afraid","worried","anxious","interview","scared","anxiety"]),
            (.gratitude, ["thank","thanks","thankful","grateful","gratitude","blessing"])
        ]
        return groups.first { _, keys in keys.contains { text.contains(" " + $0 + " ") } }?.0 ?? fallback
    }

    static func welcome(_ mood: Mood, words: String) -> String {
        if words.isEmpty { return "You don’t need to find the right words. Let’s be still together." }
        if normalized(words).contains("interview") {
            return "That interview matters to you. You don’t have to know how it will go to bring it to God."
        }
        switch mood {
        case .gratitude: return "Let’s linger with that gift for a moment, and give thanks."
        case .sleep: return "There’s room here to rest. Let’s set down what can wait until tomorrow."
        case .relationships: return "Relationships can be tender. Let’s bring both the hurt and the hope to God."
        case .silence: return "We can leave some space for what’s hard to say."
        case .anxiety: return "Thank you for sharing that. Let’s bring what’s on your heart to God, one breath at a time."
        }
    }
}

// One gain per utterance, ignoring long silent gaps. Never ride the gain between syllables.
enum PrayerLevel {
    static func speechRMS(_ samples: [Float]) -> Float {
        var energy = 0.0, count = 0
        for start in stride(from:0,to:samples.count,by:960) {
            let end = min(start+960,samples.count)
            var block = 0.0
            for i in start..<end { block += Double(samples[i] * samples[i]) }
            if block > 0.0001 * Double(end-start) {
                energy += block
                count += end-start
            }
        }
        return Float(sqrt(energy / Double(max(1,count))))
    }

    static func normalize(_ samples:[Float]) -> [Float] {
        let gain = min(4,0.115 / max(0.001,speechRMS(samples)))
        return samples.map { sample in
            let x = sample * gain
            let magnitude = abs(x)
            if magnitude <= 0.70 { return x }
            let limited = 0.70 + 0.26 * tanhf((magnitude-0.70)/0.26)
            return x < 0 ? -limited : limited
        }
    }
}

// Silence closes only the ASR gate, never the user's draft.
struct PrayerSilenceGate {
    enum Action { case hold, open, pass }
    private(set) var hearingVoice = false
    private var tail = 0.0
    private var floor = 0.0006
    mutating func consume(rms:Double, seconds:Double) -> Action {
        let voiced = rms >= min(0.007, max(0.0010, floor * 2.2))
        hearingVoice = voiced
        if voiced {
            let opening = tail == 0
            tail = 0.55
            return opening ? .open : .pass
        }
        if tail > 0 {
            tail = max(0,tail-seconds)
            return .pass
        }
        floor += min(1,seconds*2) * (rms-floor)
        return .hold
    }
}

// On-device English dictation revises the entire utterance on every update.
// Words already edited in the field belong to the user, even if ASR revises them.
struct PrayerDictation {
    private var editedCount = 0
    private var latestCount = 0

    mutating func update(_ words: String) -> String {
        let tokens = words.split(whereSeparator: { $0.isWhitespace })
        latestCount = tokens.count
        guard editedCount > 0 else { return words }
        return tokens.dropFirst(editedCount).joined(separator:" ")
    }

    mutating func acceptEdit() {
        editedCount = latestCount
    }
}

enum PrayerDraft {
    static func join(_ saved:String, _ live:String) -> String {
        guard !live.isEmpty else { return saved }
        let space = saved.isEmpty || saved.last?.isWhitespace == true ? "" : " "
        return saved + space + live
    }
    static func canSend(_ value:String) -> Bool {
        !value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
    }
}
