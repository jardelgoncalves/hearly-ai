import Foundation

/// Only the selected profile can substantiate a claim about the candidate.
/// Questions, job titles and previous suggestions are deliberately excluded.
struct SuggestionEvidence {
    enum Gap {
        case number, experience, profile

        var reason: String {
            switch self {
            case .number: "O perfil não confirma esse número."
            case .experience: "O perfil não confirma essa experiência."
            case .profile: "Adicione experiências ao perfil para personalizar a resposta."
            }
        }

        func reply(style: Style) -> String {
            let text = switch self {
            case .number: "I don't have a verified figure to share."
            case .experience: "Could I explain how I would approach that instead?"
            case .profile: "Which part of my background would you like me to focus on?"
            }
            return style == .notes ? "• " + text : text
        }
    }

    private let facts: String
    private let question: String
    private let quantities: Set<String>
    private let hypothetical: Bool

    init(_ request: InterviewRequest) {
        facts = String(request.profile.facts.prefix(InterviewProfile.factsLimit))
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        question = (request.utterances.last ?? "").lowercased()
        hypothetical = question.contains(/\b(?:(?:would|should) (?:you|your|we|i|a|an|the)|how could you)\b/) &&
            !question.contains(/\b(did|was|were|have you|your (last|previous)|(?:would|could) you (?:tell|describe|share|explain))\b/)
        quantities = Self.figures(in: facts)
    }

    var gap: Gap? {
        guard !hypothetical else { return nil }
        // A leading question can supply a false metric even if the model later
        // repeats a valid one ("Yes, it was 15%" in response to "Was it 50%?").
        if question.contains(/\b(was|were|did|is|are|have|had|right|correct)\b/),
           !Self.figures(in: question).isSubset(of: quantities) { return .number }
        if !question.contains("how many years") && question.contains(/\b(how many|how big|what size|size of)\b/) &&
            question.contains(/\b(team|people|engineers|developers|members|reports|employees)\b/) {
            if !quantities.contains(where: { $0.hasSuffix(" people") }) { return .number }
        }
        if question.contains(/\b(how many years|how long have you|years of experience)\b/) &&
            !quantities.contains(where: { $0.hasSuffix(" years") || $0.hasSuffix(" months") }) {
            return .number
        }
        if let match = question.firstMatch(of: /\b(?:role at|work(?:ed)? at|job at|did you use|have you used) ([\w+#.-]+)/) {
            let name = String(match.1).trimmingCharacters(in: CharacterSet(charactersIn: "."))
            let generic = ["a", "an", "the", "that", "this", "it", "them", "your", "to", "any", "for", "in", "on"]
            let terms = facts.matches(of: /[\w+#-]+(?:\.[\w+#-]+)*/).map { String($0.output) }
            if !generic.contains(name) && !terms.contains(name) { return .experience }
        }
        if facts.isEmpty && question.contains(/\b(your|yourself|did you|have you|were you|you managed|you built)\b/) {
            return .profile
        }
        return nil
    }

    /// Check each cumulative snapshot before it can reach the UI. A year or a
    /// team size in the profile cannot authorize the same number as a percent.
    func permits(_ answer: String) -> Bool {
        hypothetical || Self.figures(in: answer.lowercased()).isSubset(of: quantities)
    }

    // A snapshot may stop halfway through a figure or its unit. Wait for the
    // surrounding text before displaying it. The final answer is checked whole.
    func streamingText(_ snapshot: String) -> String {
        guard !hypothetical, let match = snapshot.firstMatch(of: /(?i)\b(?:\d+(?:[.,]\d*)?|one|two|three|four|five|six|seven|eight|nine|ten)(?:\s*[a-z]*)?$/)
        else { return snapshot }
        return String(snapshot[..<match.range.lowerBound])
    }

    private static func figures(in text: String) -> Set<String> {
        let numbers = ["one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
                       "six": "6", "seven": "7", "eight": "8", "nine": "9", "ten": "10",
                       "um": "1", "uma": "1", "dois": "2", "duas": "2", "três": "3",
                       "quatro": "4", "cinco": "5", "seis": "6", "sete": "7", "oito": "8", "nove": "9", "dez": "10"]
        let pattern = #/
            \b(\d+(?:[.,]\d+)?|one|two|three|four|five|six|seven|eight|nine|ten
               |um|uma|dois|duas|três|quatro|cinco|seis|sete|oito|nove|dez)
            \s*
            (%|(?:percent|por\s+cento|years?|anos?|months?|mês|meses|people|persons?
                |developers?|engineers?|employees?|team\s+members?|pessoas?|engenheir[oa]s?
                |desenvolvedor(?:a|es|as)?)\b)
            /#
        return Set(text.matches(of: pattern).map { match in
            let value = numbers[String(match.1)] ?? match.1.replacingOccurrences(of: ",", with: ".")
            let unit: String
            switch match.2 {
            case "%", "percent", "por cento": unit = "%"
            case "year", "years", "ano", "anos": unit = "years"
            case "month", "months", "mês", "meses": unit = "months"
            default: unit = "people"
            }
            return value + " " + unit
        })
    }
}
