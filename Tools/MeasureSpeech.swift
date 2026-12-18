import AVFoundation
import Foundation

// Standalone benchmark. Only generated prompts enter the local recognizer.
@main @MainActor
struct MeasureSpeech {
    static let questions = [
        "What was your last project?", "Why did you choose Swift?",
        "How did you test that?", "What was your role on the team?",
        "Can you explain your decision?", "What was the main challenge?",
        "How did you measure success?", "What would you do differently?",
        "How do you approach code reviews?", "Why do you want this job?",
        "What are your strengths?", "How do you handle feedback?",
        "How do you prioritize tasks?", "How did you resolve that issue?",
        "What did you learn?", "How would you improve the design?",
        "What happened next?", "How do you work with designers?",
        "Can you give me an example?", "What questions do you have for us?"
    ]

    static let pausedQuestions = [
        ["Can you walk me through", "your most recent", "project?"],
        ["Could you tell me", "how you handled that conflict?"],
        ["What was the biggest challenge", "you faced on that project?"],
        ["Tell me about your last project.", "Specifically, your role on the team."],
        ["How did you test it?", "Okay.", "And why?"],
        ["What would you do", "if a deadline changed?"],
        ["Tell me about", "um", "a time you disagreed with a colleague."],
        ["Could you", "What did you learn?"]
    ]

    static var now: Double { ProcessInfo.processInfo.systemUptime }

    static func synthesize(_ question: String, in file: URL) async throws {
        let command = Process()
        command.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        command.arguments = ["-v", "Samantha", "-o", file.path, question]
        try command.run()
        let deadline = ContinuousClock.now + .seconds(10)
        defer { if command.isRunning { command.terminate() } }
        while command.isRunning {
            guard ContinuousClock.now < deadline else { throw CaptureFailure.start }
            try await Task.sleep(for: .milliseconds(50))
        }
        guard command.terminationStatus == 0 else { throw CaptureFailure.start }
    }

    static func main() async {
        do { try await run() }
        catch {
            print("Medição interrompida", error)
            exit(1)
        }
    }

    static func run() async throws {
        guard #available(macOS 26, *),
              await SpeechAssets.check(install: CommandLine.arguments.contains("--prepare")) == .installed else {
            print("Prepare o inglês dos EUA nos ajustes do Hearly antes de medir.")
            exit(1)
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let pauses = CommandLine.arguments.contains("--pauses")
        let groups = pauses ? pausedQuestions : questions.map { [$0] }
        var files: [(audio: AVAudioFile, group: Int, first: Bool, last: Bool)] = []
        for (group, parts) in groups.enumerated() {
            for (index, text) in parts.enumerated() {
                let file = folder.appendingPathComponent("\(files.count).aiff")
                try await synthesize(text, in: file)
                files.append((try AVAudioFile(forReading: file), group, index == 0, index == parts.count - 1))
            }
        }
        var firstPartial: Double?
        var finals: [Double] = []
        var failure: CaptureFailure?
        var partialTimes: [Double] = []
        var finalTimes: [Double] = []
        var transcript = Transcript()
        let speech = AppleSpeech()
        defer { speech.close() }
        let start = now
        try await speech.start { text, final in
            if pauses {
                transcript.replacePartial(text, final: final)
                if final, !text.isEmpty, let turn = transcript.turns.last {
                    print("Final", text, "→", InterviewCue(turn.text), turn.text)
                }
            }
            guard !text.isEmpty else { return }
            if final { finals.append(now) }
            else if firstPartial == nil { firstPartial = now }
        } onFailure: { failure = $0 }
        print("Preparação em ms", Int((now - start) * 1000))
        var meter = AudioMeter()
        for item in files {
            let file = item.audio
            if pauses && item.first {
                transcript = Transcript()
                print("Caso", item.group + 1)
            }
            let format = file.processingFormat
            let frames = UInt32(format.sampleRate * 0.02)
            guard let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
                throw CaptureFailure.format
            }
            firstPartial = nil
            finals = []
            var onset: Double?
            var end = 0.0
            let clock = ContinuousClock.now
            while file.framePosition < file.length {
                if let failure { throw failure }
                try file.read(into: pcm, frameCount: frames)
                let deadline = clock + .seconds(Double(file.framePosition) / format.sampleRate)
                try await Task.sleep(until: deadline, clock: .continuous)
                let time = now
                let list = UnsafeMutableAudioBufferListPointer(pcm.mutableAudioBufferList)
                let samples = UnsafeBufferPointer(start: pcm.floatChannelData![0], count: Int(pcm.frameLength))
                if samples.contains(where: { abs($0) > 0.005 }) {
                    onset = onset ?? time
                    end = time
                }
                _ = try meter.consume(list, rate: format.sampleRate, time: .nan, now: time,
                                      expectedChannels: Int(format.channelCount), speech: speech.buffer)
            }
            try await Task.sleep(for: .seconds(item.last ? 2.6 : 1.35))
            if let failure { throw failure }
            if pauses { continue }
            guard let onset else { throw CaptureFailure.format }
            if let firstPartial { partialTimes.append((firstPartial - onset) * 1000) }
            if let final = finals.last { finalTimes.append((final - end) * 1000) }
            print("Pergunta", item.group + 1, "parcial", firstPartial != nil, "finais", finals.count)
        }
        if pauses { return }
        for (label, values) in [("Parcial", partialTimes), ("Final", finalTimes)] {
            let sorted = values.sorted()
            print(label, "amostras", values.count, "de", files.count)
            guard !sorted.isEmpty else { continue }
            let median = (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
            print("Mediana em ms", Int(median), "p95 em ms", Int(sorted[Int(ceil(Double(sorted.count) * 0.95)) - 1]))
        }
    }
}
