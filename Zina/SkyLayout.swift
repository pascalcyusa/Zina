// SkyLayout.swift
// The geometry of the solar system. No UI code, so it can be tested on its own.
import Foundation

struct SkyLayout: Equatable {
    var size: CGSize
    var scale: Double = 1
    var offset: CGSize = .zero

    static let scaleRange = 1.0...4.0

    var center: CGPoint {
        CGPoint(x: size.width / 2 + offset.width, y: size.height / 2 + offset.height)
    }

    /// Leaves room for names and for stars that slip past the last orbit.
    private var outerRadius: Double { max(80, Double(min(size.width, size.height)) / 2 - 38) }
    private var innerRadius: Double { outerRadius * 0.32 }
    private var gap: Double { (outerRadius - innerRadius) / Double(Orbit.allCases.count - 1) }

    /// `orbit` can be fractional, for stars that have slipped outward.
    func radius(orbit: Double) -> Double {
        (innerRadius + gap * (orbit - 1)) * scale
    }

    func point(orbit: Double, angle: Double) -> CGPoint {
        let r = radius(orbit: orbit)
        return CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
    }

    func point(for person: Person, now: Date) -> CGPoint {
        point(orbit: Double(person.orbit.rawValue) + person.slip(now: now), angle: person.angle ?? 0)
    }

    /// The orbit and angle nearest to a touch.
    func place(at point: CGPoint) -> (orbit: Orbit, angle: Double) {
        let dx = point.x - center.x, dy = point.y - center.y
        let distance = (dx * dx + dy * dy).squareRoot()
        let orbit = Orbit.allCases.min {
            abs(radius(orbit: Double($0.rawValue)) - distance) < abs(radius(orbit: Double($1.rawValue)) - distance)
        }!
        return (orbit, atan2(dy, dx))
    }

    /// Zooms so the point under the fingers stays where it is.
    func zoomed(to newScale: Double, around anchor: CGPoint) -> SkyLayout {
        var copy = self
        copy.scale = min(max(newScale, Self.scaleRange.lowerBound), Self.scaleRange.upperBound)
        let ratio = copy.scale / scale
        let base = CGPoint(x: size.width / 2, y: size.height / 2)
        copy.offset.width = (anchor.x - base.x) - ((anchor.x - base.x) - offset.width) * ratio
        copy.offset.height = (anchor.y - base.y) - ((anchor.y - base.y) - offset.height) * ratio
        return copy.clamped()
    }

    func panned(by delta: CGSize) -> SkyLayout {
        var copy = self
        copy.offset.width += delta.width
        copy.offset.height += delta.height
        return copy.clamped()
    }

    private func clamped() -> SkyLayout {
        var copy = self
        let reach = radius(orbit: Double(Orbit.allCases.count))
        copy.offset.width = min(max(offset.width, -reach), reach)
        copy.offset.height = min(max(offset.height, -reach), reach)
        return copy
    }

    /// Where a card about a star should go: near it, without hiding it or the sun, and over as few other stars as possible.
    func cardCenter(size card: CGSize, star: CGPoint, others: [CGPoint] = []) -> CGPoint {
        let x = Self.steps(from: card.width / 2 + 12, to: size.width - card.width / 2 - 12)
        let y = Self.steps(from: card.height / 2 + 8, to: size.height - card.height / 2 - 8)
        // The star's box leaves room for its name.
        let starBox = CGRect(x: star.x - 30, y: star.y - 18, width: 60, height: 46)
        let sunBox = CGRect(x: center.x - 20, y: center.y - 20, width: 40, height: 40)

        func hidden(_ box: CGRect, by rect: CGRect) -> Double {
            let shared = box.intersection(rect)
            return shared.isNull ? 0 : Double(shared.width * shared.height / (box.width * box.height))
        }
        func cost(_ c: CGPoint) -> Double {
            let rect = CGRect(x: c.x - card.width / 2, y: c.y - card.height / 2, width: card.width, height: card.height)
            let dx = max(rect.minX - star.x, 0, star.x - rect.maxX), dy = max(rect.minY - star.y, 0, star.y - rect.maxY)
            return hidden(starBox, by: rect) * 2000 + hidden(sunBox, by: rect) * 1000
                + Double(others.filter(rect.contains).count) * 12
                + Double(hypot(dx, dy)) + Double(abs(c.x - star.x)) * 0.05
        }
        return x.flatMap { x in y.map { CGPoint(x: x, y: $0) } }.min { cost($0) < cost($1) }!
    }

    private static func steps(from low: CGFloat, to high: CGFloat) -> [CGFloat] {
        guard high > low else { return [low] }
        let count = max(1, Int((high - low) / 12))
        return (0...count).map { low + (high - low) * CGFloat($0) / CGFloat(count) }
    }

    /// The middle of the widest empty stretch on an orbit.
    static func freeAngle(among taken: [Double], orbit: Orbit) -> Double {
        let turn = 2 * Double.pi
        // Each orbit starts somewhere different so first stars don't line up.
        guard !taken.isEmpty else { return (Double(orbit.rawValue) * 2.4).truncatingRemainder(dividingBy: turn) }
        let sorted = taken.map { a -> Double in
            let r = a.truncatingRemainder(dividingBy: turn)
            return r < 0 ? r + turn : r
        }.sorted()
        var best = (start: sorted[0], width: 0.0)
        for (i, a) in sorted.enumerated() {
            let next = i + 1 < sorted.count ? sorted[i + 1] : sorted[0] + turn
            if next - a > best.width { best = (a, next - a) }
        }
        return (best.start + best.width / 2).truncatingRemainder(dividingBy: turn)
    }

    /// Orders points into a short path, so a constellation reads as a shape and not a scribble.
    static func chain(_ points: [CGPoint]) -> [CGPoint] {
        guard points.count > 2 else { return points }
        func d(_ a: CGPoint, _ b: CGPoint) -> Double {
            let x = a.x - b.x, y = a.y - b.y
            return x * x + y * y
        }
        let mid = CGPoint(
            x: points.map(\.x).reduce(0, +) / Double(points.count),
            y: points.map(\.y).reduce(0, +) / Double(points.count)
        )
        var left = points
        let start = left.indices.max { d(left[$0], mid) < d(left[$1], mid) }!
        var path = [left.remove(at: start)]
        while !left.isEmpty {
            let next = left.indices.min { d(left[$0], path.last!) < d(left[$1], path.last!) }!
            path.append(left.remove(at: next))
        }
        return path
    }
}
