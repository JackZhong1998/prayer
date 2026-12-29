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
