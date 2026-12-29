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
