import Foundation

/// A snapshot of recognized speech only. Never includes generated answers or profiles.
struct TranscriptExport: Sendable {
    let text: String
    let count: Int
    let hasPartial: Bool
    let partialLabel: String
    let filename: String

    init?(_ transcript: Transcript, endedAt: Date = Date(), language: InterfaceLanguage = .portuguese) {
        let marker = language.text("Parcial")
        var partial = false
        let lines = transcript.allTurns.compactMap { turn -> String? in
            let line = turn.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { return nil }
            if turn.final { return line }
            partial = true
            return "[" + marker + "] " + line
        }
        guard !lines.isEmpty else { return nil }
        count = lines.count
        hasPartial = partial
        partialLabel = marker
        text = lines.joined(separator: "\n\n") + "\n"
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH-mm-ss"
        filename = "Hearly " + formatter.string(from: endedAt) + ".txt"
    }

    static func folder() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
        let directory = base.appendingPathComponent("Hearly/Transcrições", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func save(in directory: URL) throws -> URL {
        let data = Data(text.utf8)
        var url = directory.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .withoutOverwriting)
        } catch CocoaError.fileWriteFileExists {
            url = url.deletingPathExtension().appendingPathExtension(UUID().uuidString + ".txt")
            try data.write(to: url, options: .withoutOverwriting)
        }
        return url
    }
}
