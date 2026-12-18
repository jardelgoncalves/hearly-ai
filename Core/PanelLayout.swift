import CoreGraphics
import Foundation

enum PanelLayout {
    static let minimum = CGSize(width: 360, height: 280)
    static let maximum = CGSize(width: 600, height: 680)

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
