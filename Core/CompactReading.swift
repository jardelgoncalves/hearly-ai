import Foundation

/// A question and its answer travel together, even while live speech continues.
struct CompactReading: Equatable, Identifiable {
    let id: String
    let question: String
    let answer: String
    let caution: String?
    let style: Style
    let generating: Bool
}

extension Session {
    var reading: CompactReading? {
        guard let turn, let answer else { return nil }
        return CompactReading(id: "\(index)-\(style.rawValue)-\(alternative)", question: turn.question,
                              answer: answer, caution: nil, style: style, generating: false)
    }
}

/// Page by the visible height, retaining one line of context where space allows.
struct ReadingScroll: Equatable {
    let offset: CGFloat
    let height: CGFloat
    let limit: CGFloat

    init(offset: CGFloat = 0, height: CGFloat = 0, content: CGFloat = 0) {
        self.height = max(0, height)
        limit = height > 0 ? max(0, content - height) : 0
        self.offset = min(limit, max(0, offset))
    }

    var above: Bool { offset > 1 }
    var below: Bool { limit - offset > 1 }

    static let spacing: CGFloat = 3

    static func viewport(available: CGFloat, lineHeight: CGFloat) -> CGFloat {
        guard lineHeight > 0, available >= lineHeight else { return max(0, available) }
        let stride = lineHeight + spacing
        return floor((available + spacing) / stride) * stride - spacing
    }

    func target(forward: Bool, lineHeight: CGFloat) -> CGFloat {
        let stride = lineHeight + Self.spacing
        let lines = floor((height + Self.spacing) / stride)
        let step = min(height, max(1, lines - 1) * stride)
        return min(limit, max(0, offset + (forward ? step : -step)))
    }
}
