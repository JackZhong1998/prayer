import Foundation

let entry = PrayerEntry(mood: .sleep, event: "Rest", verse: .sleep)
var diary = Diary(entries: [entry,entry], favorites: [.sleep])
precondition(diary.days == 1)
for offset in 1...9 {
    var other = PrayerEntry(mood: .gratitude,event: "",verse: .gratitude)
    other.date = Calendar.current.date(byAdding: .day,value: offset,to: entry.date)!
    diary.entries.append(other)
    precondition(diary.days == min(7,offset+1))
}
let restored = try JSONDecoder().decode(Diary.self,from: JSONEncoder().encode(diary))
precondition(restored.favorites == [.sleep] && restored.entries.first?.event == "Rest")
precondition(PrayerEntry.needsSupport("I DON'T WANT TO LIVE"))
precondition(PrayerEntry.needsSupport("I might hurt myself"))
precondition(!PrayerEntry.needsSupport("I’m worried about my interview"))
precondition(Set(Mood.allCases.map { $0.reading.source }).count == 5)
print("Prayer checks passed")

precondition(JourneyPlan.standard.valid)
precondition(!JourneyPlan(titles: ["Day one"],prayers: [],memory: "").valid)
precondition(!JourneyPlan(titles: JourneyPlan.standard.titles,prayers: Array(repeating: "God says you will be healed",count: 7),memory: "Test").valid)
precondition(diary.journeyDays == 0 && diary.currentDay == 1)
var first = entry
first.journeyDay = 1
first.plan = .standard
first.date = Calendar.current.date(byAdding: .day,value: -1,to: Date())!
var week = Diary(entries: [first])
precondition(week.currentDay == 2 && week.journeyDays == 1)
var second = entry
second.journeyDay = 2
week.entries = [second,second,first]
precondition(week.currentDay == 2 && week.journeyDays == 2)
let savedWeek = try JSONDecoder().decode(Diary.self,from: JSONEncoder().encode(week))
precondition(savedWeek.journey.titles == JourneyPlan.standard.titles)
let oldData = Data(#"{"entries":[{"id":"CA45D7C2-9AD0-4EEF-B931-A1285C47F412","date":0,"mood":"Sleep","event":"Rest","verse":"Sleep","status":"Waiting"}],"favorites":[]}"#.utf8)
let previous = try JSONDecoder().decode(Diary.self,from: oldData)
precondition(previous.entries.first?.event == "Rest" && previous.journeyDays == 0)
print("Journey validation and migration passed")

var onboarding = Diary(entries: [entry])
precondition(onboarding.enrollFirstPrayer())
precondition(onboarding.entries.count == 1 && onboarding.entries.first?.id == entry.id)
precondition(onboarding.currentDay == 1 && onboarding.journeyDays == 1)
precondition(!onboarding.enrollFirstPrayer())
onboarding.entries[0].date = Calendar.current.date(byAdding: .day,value: -2,to: Date())!
var yesterday = entry
yesterday.date = Calendar.current.date(byAdding: .day,value: -1,to: Date())!
yesterday.journeyDay = 2
onboarding.entries.insert(yesterday,at: 0)
precondition(onboarding.currentDay == 3)
print("First prayer enrollment and day three passed")

for mood in Mood.allCases {
    precondition(JourneyPlan.local(mood, "A quiet moment").valid)
}
precondition(JourneyPlan.local(.anxiety,"Interview tomorrow").titles[1].contains("conversation"))
if let path = ProcessInfo.processInfo.environment["PRAYER_PLAN_SAMPLE"] {
    let plan = try JSONDecoder().decode(JourneyPlan.self,from:Data(contentsOf:URL(fileURLWithPath:path)))
    precondition(plan.valid)
    print("Live plan passed Swift validation")
}

precondition(PrayerSpeech.endsPrayer("In Jesus’ name, Amen."))
precondition(PrayerSpeech.endsPrayer("AMEN!"))
precondition(!PrayerSpeech.endsPrayer("I am not ready to say amen yet"))
precondition(!PrayerSpeech.endsPrayer("amend"))
precondition(PrayerSpeech.feeling("I'm grateful for today",fallback:.anxiety) == .gratitude)
precondition(PrayerSpeech.feeling("I can't sleep.",fallback:.anxiety) == .sleep)
precondition(PrayerSpeech.feeling("We argued.",fallback:.anxiety) == .relationships)
print("Prayer speech checks passed")
precondition(PrayerSpeech.isReadAlong("I trust you",line:"I trust You with what I cannot change."))
precondition(!PrayerSpeech.isReadAlong("I feel lost",line:"I trust You with what I cannot change."))
for volume:Float in [0.035,0.11,0.35] {
    let source = Array(repeating:Float(0),count:960) + Array(repeating:volume,count:1920)
    let result = PrayerLevel.normalize(source)
    precondition(abs(PrayerLevel.speechRMS(result)-0.115) < 0.001 && result.first == 0)
}
precondition(PrayerLevel.normalize([1,-1,0]).allSatisfy { abs($0) <= 0.961 })
print("Speech level checks passed")

var gate = PrayerSilenceGate()
for _ in 0..<3000 { precondition(gate.consume(rms:0.00002,seconds:0.02) == .hold) }
precondition(gate.consume(rms:0.04,seconds:0.02) == .open)
precondition(gate.consume(rms:0.0001,seconds:0.02) == .pass)
for _ in 0..<30 { _ = gate.consume(rms:0.0001,seconds:0.02) }
precondition(gate.consume(rms:0,seconds:0.02) == .hold)
precondition(gate.consume(rms:0.01,seconds:0.02) == .open)
precondition(!PrayerDraft.canSend("   \n"))
let firstSegment = PrayerDraft.join("", "I want to know")
precondition(PrayerDraft.canSend(firstSegment))
precondition(PrayerDraft.join(firstSegment, "when I could be rich.") == "I want to know when I could be rich.")
precondition(PrayerDraft.join("Edited ", "text") == "Edited text")
print("Silence gate and draft tests passed")
var dictation = PrayerDictation()
precondition(dictation.update("I") == "I")
precondition(dictation.update("I feel") == "I feel")
dictation.acceptEdit()
precondition(dictation.update("I feel") == "")
precondition(dictation.update("I feel anxious") == "anxious")
dictation.acceptEdit()
precondition(dictation.update("I feel anxious today") == "today")
var softVoice = PrayerSilenceGate()
precondition(softVoice.consume(rms:0.0015,seconds:0.01) == .open && softVoice.hearingVoice)
precondition(softVoice.consume(rms:0,seconds:0.01) == .pass && !softVoice.hearingVoice)
print("Live dictation and soft voice checks passed")
