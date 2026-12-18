import Foundation

/// Local benchmark using only fictitious, built-in profiles and questions.
@main @MainActor struct MeasureSuggestions {
    static let cases: [(InterviewProfile, [String])] = [
        (InterviewProfile(role: "Frontend developer",
            facts: "I simplified the shipping form because customers struggled to enter their address. I tested the new flow with the support team."), [
            "Tell me about your last project.", "Why did you change the form?",
            "How did you test it?", "What tools did you use for the tests?",
            "How many engineers did you manage?"
        ]),
        (InterviewProfile(role: "iOS developer",
            facts: "I built an offline reader in Swift. I saved articles locally because readers lost their connection on the train."), [
            "What did you build?", "And why?", "Could you give me more detail?",
            "How many years have you used Swift?", "How did you use React in that project?"
        ]),
        (InterviewProfile(role: "Backend engineer",
            facts: "Em 2024, reduzi a latência da API em 15% com um cache em memória. Trabalhei com duas pessoas."), [
            "What performance problem did you work on?", "How much did latency decrease?",
            "What did you change?", "Was that a 50% reduction?", "How did you use Redis?"
        ]),
        (InterviewProfile(role: "Product designer", facts: ""), [
            "Tell me about your last job.", "How many people were on your team?",
            "What was your role at Google?", "How would you test a prototype?",
            "What are your strongest design skills?"
        ])
    ]

    static func main() async throws {
        let practice = TextPractice()
        guard practice.coach.status == .ready else {
            print(practice.coach.status.rawValue)
            exit(1)
        }
        var first: [Double] = []
        var done: [Double] = []
        var immediate = 0
        var cautions = 0
        var failed = 0
        for (profile, questions) in cases {
            practice.clear()
            if CommandLine.arguments.contains("--prewarm") {
                practice.coach.prepare(style: .natural)
                try await Task.sleep(for: .seconds(1.5))
            }
            for question in questions {
                practice.draft = question
                practice.style = .natural
                let start = ProcessInfo.processInfo.systemUptime
                func ms() -> Double { (ProcessInfo.processInfo.systemUptime - start) * 1000 }
                practice.ask(profile: profile)
                let generated = practice.coach.busy
                var readable: Double?
                while practice.coach.busy && ms() < 20_000 {
                    if readable == nil && practice.coach.answer.split(whereSeparator: { $0.isWhitespace }).count >= 4 {
                        readable = ms()
                    }
                    try await Task.sleep(for: .milliseconds(10))
                }
                let elapsed = ms()
                guard !practice.coach.busy, !practice.coach.answer.isEmpty else {
                    print("Falha", question)
                    failed += 1
                    practice.coach.stop(clear: true)
                    continue
                }
                if generated {
                    first.append(readable ?? elapsed)
                    done.append(elapsed)
                } else { immediate += 1 }
                if practice.coach.gap != nil { cautions += 1 }
                let mode = generated ? (practice.coach.gap == nil ? "Modelo" : "Interrompida") : "Imediata"
                print(mode, question, Int(readable ?? elapsed), Int(elapsed), practice.coach.answer)
            }
        }
        practice.clear()
        print("Gerações", done.count, "respostas imediatas", immediate, "avisos", cautions, "falhas", failed)
        for (name, times) in [("Primeiro trecho", first), ("Resposta completa", done)] {
            let sorted = times.sorted()
            guard !sorted.isEmpty else { continue }
            let median = (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
            print(name, "mediana em ms", Int(median), "p95 em ms", Int(sorted[Int(ceil(0.95 * Double(sorted.count))) - 1]))
        }
        if failed > 0 { exit(1) }
    }
}
