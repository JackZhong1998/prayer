// Run with: swift Tests/voice-latency.swift <recording-directory>
// Each turn contains input-N.wav, played-N.caf and timestamps in timing.json.
// Use actual speech start callbacks, never the time an utterance is enqueued.
import Foundation
import AVFoundation

struct Timing: Decodable {
    let inputStart, recognitionEnd, replyStart: Double
}

func voiced(_ url: URL) throws -> (first: Double, last: Double) {
    let file = try AVAudioFile(forReading: url)
    let rate = file.processingFormat.sampleRate
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                  frameCapacity: AVAudioFrameCount(rate / 100))!
    var first: Double?
    var last = 0.0
    while file.framePosition < file.length {
        let time = Double(file.framePosition) / rate
        try file.read(into: buffer, frameCount: buffer.frameCapacity)
        let count = Int(buffer.frameLength)
        if count == 0 { break }
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: count)
        let power = samples.reduce(0.0) { $0 + Double($1 * $1) }
        if sqrt(power / Double(count)) > 0.002 {
            if first == nil { first = time }
            last = Double(file.framePosition) / rate
        }
    }
    guard let first else { throw CocoaError(.fileReadCorruptFile) }
    return (first, last)
}

guard CommandLine.arguments.count == 2 else { fatalError("Expected a recording directory") }
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let data = try Data(contentsOf: folder.appendingPathComponent("timing.json"))
let turns = try JSONDecoder().decode([Timing].self, from: data)
precondition(!turns.isEmpty)
var samples = [Double]()
for (i, turn) in turns.enumerated() {
    let end = turn.inputStart + (try voiced(folder.appendingPathComponent("input-\(i+1).wav"))).last
    let start = turn.replyStart + (try voiced(folder.appendingPathComponent("played-\(i+1).caf"))).first
    guard start >= end, turn.recognitionEnd >= end else { throw CocoaError(.fileReadCorruptFile) }
    samples.append(start - end)
    print(String(format: "%d   ASR %.3fs   audible %.3fs", i+1, turn.recognitionEnd-end, start-end))
}
print(String(format: "Mean %.3fs, max %.3fs, within 2s %d/%d",samples.reduce(0,+)/Double(samples.count),
             samples.max()!, samples.filter { $0 <= 2 }.count, samples.count))
