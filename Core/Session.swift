import Foundation

enum Style: String, CaseIterable {
    case natural = "Natural", short = "Curta", notes = "Tópicos"
}

struct Turn {
    let question: String
    let translation: String
    let natural: [String]
    let short: [String]
    let notes: [String]

    func answer(_ style: Style, alternative: Bool) -> String {
        let index = alternative ? 1 : 0
        switch style {
        case .natural: return natural[index]
        case .short: return short[index]
        case .notes: return notes[index]
        }
    }
}

enum Profile: String, CaseIterable {
    case frontend = "Frontend"
    case teamwork = "Trabalho em equipe"

    var turns: [Turn] {
        switch self {
        case .frontend: SampleData.frontend
        case .teamwork: SampleData.teamwork
        }
    }
}

struct Session {
    enum Phase { case idle, playing, paused }

    private(set) var phase = Phase.idle
    private(set) var profile = Profile.frontend
    private(set) var style = Style.natural
    private(set) var index = 0
    private(set) var alternative = false
    private var accumulated: TimeInterval = 0
    private var started: TimeInterval = 0

    var active: Bool { phase != .idle }
    var turn: Turn? { active ? profile.turns[index] : nil }
    var answer: String? { turn?.answer(style, alternative: alternative) }
    var hasNext: Bool { active && index + 1 < profile.turns.count }

    func elapsed(at now: TimeInterval) -> TimeInterval {
        accumulated + (phase == .playing ? max(0, now - started) : 0)
    }

    mutating func select(_ profile: Profile) {
        guard !active else { return }
        self.profile = profile
    }

    mutating func start(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard !active else { return }
        started = now
        phase = .playing
    }

    mutating func togglePause(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        switch phase {
        case .idle: return
        case .playing:
            accumulated = elapsed(at: now)
            phase = .paused
        case .paused:
            started = now
            phase = .playing
        }
    }

    mutating func changeStyle(_ style: Style) {
        guard phase == .playing else { return }
        self.style = style
        alternative = false
    }

    mutating func regenerate() {
        guard phase == .playing else { return }
        alternative.toggle()
    }

    mutating func next() {
        guard phase == .playing && hasNext else { return }
        index += 1
        alternative = false
    }

    mutating func end() {
        let previous = profile
        self = Session()
        profile = previous
    }
}
