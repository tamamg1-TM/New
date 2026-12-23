import CoreGraphics
import Foundation
import PencilKit

enum RecognizedShape: String {
    case line, arrow, rectangle, circle
}

enum ShapeRecognizer {
    static func recognize(_ stroke: PKStroke) -> (RecognizedShape, PKStroke)? {
        let pts = Array(stroke.path).map(\.location)
        guard pts.count > 6 else { return nil }

        let xs = pts.map(\.x)
        let ys = pts.map(\.y)
        let minX = xs.min()!, maxX = xs.max()!
        let minY = ys.min()!, maxY = ys.max()!
        let w = max(maxX - minX, 1)
        let h = max(maxY - minY, 1)
        let start = pts.first!, end = pts.last!
        let closed = hypot(end.x - start.x, end.y - start.y) < min(w, h) * 0.28

        if isLine(pts) {
            let shape: RecognizedShape = hasArrowHead(pts) ? .arrow : .line
            return (shape, rebuild(shape, start: start, end: end, bounds: CGRect(x: minX, y: minY, width: w, height: h), template: stroke))
        }

        if closed, aspectNearSquare(w: w, h: h), isCircular(pts, cx: (minX + maxX) / 2, cy: (minY + maxY) / 2, r: (w + h) / 4) {
            return (.circle, rebuild(.circle, start: start, end: end, bounds: CGRect(x: minX, y: minY, width: w, height: h), template: stroke))
        }

        if closed, isRectangular(pts, minX: minX, maxX: maxX, minY: minY, maxY: maxY) {
            return (.rectangle, rebuild(.rectangle, start: start, end: end, bounds: CGRect(x: minX, y: minY, width: w, height: h), template: stroke))
        }

        return nil
    }

    private static func isLine(_ pts: [CGPoint]) -> Bool {
        let a = pts.first!, b = pts.last!
        let len = hypot(b.x - a.x, b.y - a.y)
        guard len > 40 else { return false }
        let dist = pts.map { perpendicularDistance($0, a, b) }.reduce(0, +) / Double(pts.count)
        return dist < 8
    }

    private static func hasArrowHead(_ pts: [CGPoint]) -> Bool {
        guard pts.count > 12 else { return false }
        let tail = pts[pts.count / 2]
        let tip = pts.last!
        let near = pts.suffix(8)
        let spread = near.map { hypot($0.x - tip.x, $0.y - tip.y) }.max() ?? 0
        return spread > 12 && hypot(tip.x - tail.x, tip.y - tail.y) > 20
    }

    private static func isCircular(_ pts: [CGPoint], cx: CGFloat, cy: CGFloat, r: CGFloat) -> Bool {
        guard r > 18 else { return false }
        let err = pts.map { abs(hypot($0.x - cx, $0.y - cy) - r) }.reduce(0, +) / CGFloat(pts.count)
        return err < r * 0.18
    }

    private static func isRectangular(_ pts: [CGPoint], minX: CGFloat, maxX: CGFloat, minY: CGFloat, maxY: CGFloat) -> Bool {
        let inset: CGFloat = 10
        let onEdge = pts.filter { p in
            min(abs(p.x - minX), abs(p.x - maxX)) < inset ||
            min(abs(p.y - minY), abs(p.y - maxY)) < inset
        }
        return Double(onEdge.count) / Double(pts.count) > 0.72
    }

    private static func aspectNearSquare(w: CGFloat, h: CGFloat) -> Bool {
        let r = w / h
        return r > 0.72 && r < 1.35
    }

    private static func perpendicularDistance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double {
        let num = abs((b.x - a.x) * (a.y - p.y) - (a.x - p.x) * (b.y - a.y))
        let den = hypot(b.x - a.x, b.y - a.y)
        return den == 0 ? 0 : Double(num / den)
    }

    private static func rebuild(
        _ shape: RecognizedShape,
        start: CGPoint,
        end: CGPoint,
        bounds: CGRect,
        template: PKStroke
    ) -> PKStroke {
        var points: [PKStrokePoint] = []
        let ink = template.ink
        func add(_ x: CGFloat, _ y: CGFloat, t: TimeInterval) {
            points.append(
                PKStrokePoint(
                    location: CGPoint(x: x, y: y),
                    timeOffset: t,
                    size: CGSize(width: 3.2, height: 3.2),
                    opacity: 1,
                    force: 1,
                    azimuth: 0,
                    altitude: .pi / 2
                )
            )
        }

        switch shape {
        case .line, .arrow:
            add(start.x, start.y, t: 0)
            add(end.x, end.y, t: 0.2)
            if shape == .arrow {
                let ang = atan2(end.y - start.y, end.x - start.x)
                let len: CGFloat = 16
                add(end.x - len * cos(ang - 0.5), end.y - len * sin(ang - 0.5), t: 0.3)
                add(end.x, end.y, t: 0.35)
                add(end.x - len * cos(ang + 0.5), end.y - len * sin(ang + 0.5), t: 0.4)
            }
        case .rectangle:
            add(bounds.minX, bounds.minY, t: 0)
            add(bounds.maxX, bounds.minY, t: 0.1)
            add(bounds.maxX, bounds.maxY, t: 0.2)
            add(bounds.minX, bounds.maxY, t: 0.3)
            add(bounds.minX, bounds.minY, t: 0.4)
        case .circle:
            let cx = bounds.midX, cy = bounds.midY
            let rx = bounds.width / 2, ry = bounds.height / 2
            for i in 0...32 {
                let a = CGFloat(i) / 32 * .pi * 2
                add(cx + cos(a) * rx, cy + sin(a) * ry, t: TimeInterval(i) * 0.01)
            }
        }

        let path = PKStrokePath(controlPoints: points, creationDate: Date())
        return PKStroke(ink: ink, path: path, transform: .identity)

    }
}
