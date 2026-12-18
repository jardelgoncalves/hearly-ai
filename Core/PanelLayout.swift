import CoreGraphics
import Foundation

enum PanelPreset: String, CaseIterable {
    case small = "Pequeno", standard = "Padrão", large = "Grande"

    func size(expanded: Bool) -> CGSize {
        switch self {
        case .small: expanded ? CGSize(width: 460, height: 500) : CGSize(width: 400, height: 320)
        case .standard: expanded ? CGSize(width: 580, height: 560) : CGSize(width: 480, height: 390)
        case .large: expanded ? CGSize(width: 760, height: 700) : CGSize(width: 620, height: 490)
        }
    }
}

enum PanelLayout {
    static let minimum = CGSize(width: 360, height: 280)
    static let maximum = CGSize(width: 900, height: 860)

    static func frame(size: CGSize, visible: CGRect, topLeft: CGPoint) -> CGRect {
        let bounds = visible.insetBy(dx: 12, dy: 10)
        let width = min(max(minimum.width, size.width), maximum.width, bounds.width)
        let height = min(max(minimum.height, size.height), maximum.height, bounds.height)
        return CGRect(x: max(bounds.minX, min(topLeft.x, bounds.maxX - width)),
                      y: min(bounds.maxY, max(topLeft.y, bounds.minY + height)) - height,
                      width: width, height: height)
    }

    static func resized(_ old: CGRect, to size: CGSize, visible: CGRect) -> CGRect {
        let right = old.midX > visible.midX
        let x = right ? old.maxX - size.width : old.minX
        return frame(size: size, visible: visible, topLeft: CGPoint(x: x, y: old.maxY))
    }
}
