import SwiftUI

/// Technical drawing of a model, from above and from the side, based on the catalog measurements.
struct Blueprint: View {
    let model: AircraftModel

    private static let paper = Color(red: 0.16, green: 0.24, blue: 0.33)
    private static let ink = Color(red: 0.86, green: 0.90, blue: 0.94)

    var body: some View {
        Canvas { c, size in Self.draw(model, in: &c, size) }
            .background(Self.paper)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel("Drawing of the \(model.name), \(Self.meters(model.length)) long with a \(Self.meters(model.wingspan)) wingspan")
    }

    static func meters(_ v: Double) -> String { "\(Int(v.rounded())) m" }

    /// Side of each grid square, in meters.
    static func gridStep(_ m: AircraftModel) -> Double { m.length > 25 ? 10 : 5 }

    private static func draw(_ m: AircraftModel, in c: inout GraphicsContext, _ t: CGSize) {
        let f = Airframe(m)
        let left = 18.0, right = 58.0, top = 18.0, bottom = 46.0, gap = 26.0
        let scale = min((t.width - left - right) / m.length,
                         (t.height - top - bottom - gap) / (m.wingspan + f.sideHeight))
        let width = m.length * scale, height = (m.wingspan + f.sideHeight) * scale + gap
        let x0 = left + (t.width - left - right - width) / 2, y0 = top + (t.height - top - bottom - height) / 2
        let middle = y0 + m.wingspan / 2 * scale
        let belly = y0 + m.wingspan * scale + gap + f.aboveBelly * scale

        // Grid aligned with the nose and the axis of the aircraft.
        let q = gridStep(m) * scale
        var grid = Path()
        for i in Int(-x0 / q)...Int((t.width - x0) / q) { let x = x0 + Double(i) * q; grid.move(to: .init(x: x, y: 0)); grid.addLine(to: .init(x: x, y: t.height)) }
        for i in Int(-middle / q)...Int((t.height - middle) / q) { let y = middle + Double(i) * q; grid.move(to: .init(x: 0, y: y)); grid.addLine(to: .init(x: t.width, y: y)) }
        c.stroke(grid, with: .color(ink.opacity(0.09)), lineWidth: 1)

        func layer(_ parts: [Airframe.Part], _ y: Double) {
            let transform = CGAffineTransform(translationX: x0, y: y).scaledBy(x: scale, y: scale)
            for p in parts {
                let d = p.path.applying(transform)
                switch p.kind {
                case .panel:
                    c.fill(d, with: .color(paper))
                    c.fill(d, with: .color(ink.opacity(0.10)))
                    c.stroke(d, with: .color(ink), style: .init(lineWidth: 1.2, lineJoin: .round))
                case .line: c.stroke(d, with: .color(ink.opacity(0.8)), lineWidth: 1)
                case .windows: c.stroke(d, with: .color(ink.opacity(0.75)), style: .init(lineWidth: 1.6, dash: [1.6, 2.4]))
                }
            }
        }
        layer(f.fromAbove, middle)
        layer(f.fromSide, belly)

        // Dimensions
        let dimension = GraphicsContext.Shading.color(ink.opacity(0.7))
        func label(_ s: String) -> Text { Text(s).font(.system(size: 12, weight: .medium)).foregroundStyle(ink) }
        let yc = belly + f.belowBelly * scale + 16, xc = x0 + width + 16
        var lines = Path()
        lines.move(to: .init(x: x0, y: yc)); lines.addLine(to: .init(x: x0 + width, y: yc))
        for x in [x0, x0 + width] { lines.move(to: .init(x: x, y: yc - 5)); lines.addLine(to: .init(x: x, y: yc + 5)) }
        let upper = middle - m.wingspan / 2 * scale, lower = middle + m.wingspan / 2 * scale
        lines.move(to: .init(x: xc, y: upper)); lines.addLine(to: .init(x: xc, y: lower))
        for y in [upper, lower] { lines.move(to: .init(x: xc - 5, y: y)); lines.addLine(to: .init(x: xc + 5, y: y)) }
        c.stroke(lines, with: dimension, lineWidth: 1)
        c.draw(label(meters(m.length)), at: .init(x: x0 + width / 2, y: yc + 12))
        c.draw(label(meters(m.wingspan)), at: .init(x: xc + 8, y: middle), anchor: .leading)
    }
}

/// The parts of an aircraft in meters: x grows from nose to tail and y grows downwards. In the side view, y = 0 is the belly.
struct Airframe {
    enum Kind { case panel, line, windows }
    struct Part { var path: Path; var kind = Kind.panel }

    private(set) var fromAbove: [Part] = []
    private(set) var fromSide: [Part] = []
    /// How far the side view goes above and below the belly.
    private(set) var aboveBelly = 0.0
    private(set) var belowBelly = 0.0
    var sideHeight: Double { aboveBelly + belowBelly }

    private let m: AircraftModel
    private var length: Double { m.length }
    private var half: Double { m.wingspan / 2 }
    private var slope: Double { tan(m.sweep * .pi / 180) }

    init(_ model: AircraftModel) {
        m = model
        buildAbove()
        buildSide()
        let bounds = fromSide.map(\.path.boundingRect)
        aboveBelly = -(bounds.map(\.minY).min() ?? 0)
        belowBelly = max(0, bounds.map(\.maxY).max() ?? 0)
    }

    private static func polygon(_ p: [(Double, Double)]) -> Path {
        var c = Path()
        c.addLines(p.map { CGPoint(x: $0.0, y: $0.1) })
        c.closeSubpath()
        return c
    }

    /// Leading edge of the wing at a distance `y` from the axis.
    private func leadingEdge(_ y: Double) -> Double { m.wingStart * length + max(0, y - m.bodyWidth / 2) * slope }

    // MARK: From above

    private mutating func buildAbove() {
        let body = [Part(path: bodyFromAbove)] + (m.body == .hump ? [Part(path: humpFromAbove, kind: .line)] : [])
        let wings = [1.0, -1].map { Part(path: wingFromAbove($0)) }
        let stabilizer = [1.0, -1].map { Part(path: stabilizerFromAbove($0)) }
        let engines = enginesFromAbove
        let end = m.tTail ? length : length * 0.965
        let fin = Path { p in p.move(to: .init(x: end - m.fin * 1.15, y: 0)); p.addLine(to: .init(x: end, y: 0)) }
        if m.highWing {
            fromAbove = body + engines + [Part(path: wholeWingFromAbove)]
        } else if m.engine == .propeller {
            fromAbove = wings + engines + body
        } else {
            fromAbove = engines + wings + body
        }
        fromAbove = m.tTail ? fromAbove + [Part(path: fin, kind: .line)] + stabilizer : stabilizer + fromAbove + [Part(path: fin, kind: .line)]
        fromAbove += propellersFromAbove
    }

    private var bodyFromAbove: Path {
        let r = m.bodyWidth / 2, n = m.bodyWidth * 1.5, end = length * 0.66
        return Path { p in
            p.move(to: .init(x: 0, y: 0))
            p.addCurve(to: .init(x: n, y: -r), control1: .init(x: 0, y: -r * 0.62), control2: .init(x: n * 0.42, y: -r))
            p.addLine(to: .init(x: end, y: -r))
            p.addCurve(to: .init(x: length, y: -r * 0.1), control1: .init(x: length * 0.8, y: -r), control2: .init(x: length * 0.93, y: -r * 0.42))
            p.addLine(to: .init(x: length, y: r * 0.1))
            p.addCurve(to: .init(x: end, y: r), control1: .init(x: length * 0.93, y: r * 0.42), control2: .init(x: length * 0.8, y: r))
            p.addLine(to: .init(x: n, y: r))
            p.addCurve(to: .init(x: 0, y: 0), control1: .init(x: n * 0.42, y: r), control2: .init(x: 0, y: r * 0.62))
            p.closeSubpath()
        }
    }

    private var humpFromAbove: Path {
        let r = m.bodyWidth * 0.3
        return Path { p in
            p.move(to: .init(x: length * 0.035, y: 0))
            p.addCurve(to: .init(x: length * 0.12, y: -r), control1: .init(x: length * 0.035, y: -r * 0.8), control2: .init(x: length * 0.07, y: -r))
            p.addLine(to: .init(x: length * 0.27, y: -r))
            p.addQuadCurve(to: .init(x: length * 0.38, y: 0), control: .init(x: length * 0.35, y: -r))
            p.addQuadCurve(to: .init(x: length * 0.27, y: r), control: .init(x: length * 0.35, y: r))
            p.addLine(to: .init(x: length * 0.12, y: r))
            p.addCurve(to: .init(x: length * 0.035, y: 0), control1: .init(x: length * 0.07, y: r), control2: .init(x: length * 0.035, y: r * 0.8))
        }
    }

    /// Outline of a wing, from root to tip and back.
    private func wingOutline(_ side: Double) -> [(Double, Double)] {
        let r = m.bodyWidth / 2, inner = m.highWing ? 0 : r * 0.6, trailing = leadingEdge(r) + m.rootChord, tip = leadingEdge(half)
        var p = [(leadingEdge(r), inner * side), (leadingEdge(r), r * side)]
        if m.tip == .raked {
            // Raked tips point further back than the rest of the wing.
            let y = half * 0.93, x = leadingEdge(y)
            p += [(x, y * side), (x + (half - y) * (slope * 1.9 + 0.35), half * side), (x + (half - y) * (slope * 1.9 + 0.35) + m.tipChord * 0.35, half * side)]
        } else {
            p += [(tip, half * side), (tip + m.tipChord, half * side)]
        }
        if m.sweep > 15 {
            // Near the body, the trailing edge of jets is almost straight.
            let y = half * 0.36, t = (y - r) / (half - r)
            let straight = trailing + (tip + m.tipChord - trailing) * t
            p.append((min(straight, trailing + (y - r) * 0.12), y * side))
        }
        return p + [(trailing, r * side), (trailing, inner * side)]
    }

    private func wingFromAbove(_ side: Double) -> Path { Self.polygon(wingOutline(side)) }

    /// High wing: a single piece over the body.
    private var wholeWingFromAbove: Path {
        let x = m.wingStart * length, straight = half * 0.4, setback = (half - straight) * slope, end = x + setback + m.tipChord
        return Self.polygon([(x, 0), (x, -straight), (x + setback, -half), (end, -half), (x + m.rootChord, -straight), (x + m.rootChord, straight), (end, half), (x + setback, half), (x, straight)])
    }

    private func stabilizerFromAbove(_ side: Double) -> Path {
        let jet = m.sweep > 15, span = m.wingspan * (m.tTail ? 0.15 : m.size == .large ? 0.165 : 0.18)
        let root = m.rootChord * (jet ? 0.52 : 0.7), tip = root * (jet ? 0.38 : 0.6)
        let x = (m.tTail ? length : length * 0.95) - root, setback = span * (jet ? slope * 1.05 : 0.12), inner = m.tTail ? 0 : m.bodyWidth * 0.1
        return Self.polygon([(x, inner * side), (x + setback, span * side), (x + setback + tip, span * side), (x + root, inner * side)])
    }

    private static func nacelle(x: Double, y: Double, length l: Double, diameter d: Double) -> Path {
        let r = d / 2
        return Path { p in
            p.move(to: .init(x: x, y: y - r * 0.82))
            p.addQuadCurve(to: .init(x: x + l * 0.3, y: y - r), control: .init(x: x + l * 0.06, y: y - r))
            p.addCurve(to: .init(x: x + l, y: y - r * 0.5), control1: .init(x: x + l * 0.6, y: y - r), control2: .init(x: x + l * 0.85, y: y - r * 0.75))
            p.addLine(to: .init(x: x + l, y: y + r * 0.5))
            p.addCurve(to: .init(x: x + l * 0.3, y: y + r), control1: .init(x: x + l * 0.85, y: y + r * 0.75), control2: .init(x: x + l * 0.6, y: y + r))
            p.addQuadCurve(to: .init(x: x, y: y + r * 0.82), control: .init(x: x + l * 0.06, y: y + r))
            p.closeSubpath()
        }
    }

    /// Front of each engine, including how far it sticks out ahead of the wing.
    private func engineStart(_ fraction: Double) -> Double {
        leadingEdge(fraction * half) - m.engineLength * (m.engine == .propeller ? 0.5 : 0.72)
    }

    private var tailEngineStart: Double { length * (length > 20 ? 0.74 : 0.66) }

    private var enginesFromAbove: [Part] {
        if m.engine == .tailMounted {
            let y = m.bodyWidth / 2 + m.engineDiameter * 0.62
            return [y, -y].map { Part(path: Self.nacelle(x: tailEngineStart, y: $0, length: m.engineLength, diameter: m.engineDiameter)) }
        }
        return m.engines.flatMap { f in
            [1.0, -1].map { Part(path: Self.nacelle(x: engineStart(f), y: f * half * $0, length: m.engineLength, diameter: m.engineDiameter)) }
        }
    }

    private var propellerRadius: Double { m.length > 20 ? 1.95 : 1.3 }

    private static func propeller(x: Double, y: Double, radius r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r * 0.09, y: y - r, width: r * 0.18, height: r * 2))
    }

    private var propellersFromAbove: [Part] {
        switch m.engine {
        case .propeller: m.engines.flatMap { f in [1.0, -1].map { Part(path: Self.propeller(x: engineStart(f), y: f * half * $0, radius: propellerRadius)) } }
        case .noseProp: [Part(path: Self.propeller(x: 0, y: 0, radius: propellerRadius))]
        default: []
        }
    }

    // MARK: From the side

    private var wingHeight: Double { m.highWing ? -m.bodyHeight * 0.97 : -m.bodyHeight * 0.2 }

    private mutating func buildSide() {
        var p = [Part(path: finFromSide)]
        if m.finStep { p.append(Part(path: finStepFromSide)) }
        p.append(Part(path: bodyFromSide))
        p += windows
        if !m.tTail { p.append(Part(path: stabilizerFromSide)) }
        let wing = wingFromSide, engines = enginesFromSide
        // The engine closest to the viewer is the outer one, drawn on top.
        p += m.highWing ? engines + [wing] : [wing] + engines
        if m.tTail { p.append(Part(path: stabilizerFromSide)) }
        if m.engine == .noseProp { p.append(Part(path: Self.propeller(x: 0, y: -m.bodyHeight * 0.45, radius: propellerRadius))) }
        if m.engine == .propeller { p.append(Part(path: Self.propeller(x: engineStart(m.engines[0]), y: engineY(m.engines[0]), radius: propellerRadius))) }
        fromSide = p
    }

    private var bodyFromSide: Path {
        let h = m.bodyHeight, n = m.bodyWidth * 1.5, nose = -h * 0.4, roof = m.body == .hump ? -h * 0.84 : -h
        return Path { p in
            p.move(to: .init(x: 0, y: nose))
            if m.body == .hump {
                p.addCurve(to: .init(x: length * 0.095, y: -h), control1: .init(x: length * 0.012, y: -h * 0.68), control2: .init(x: length * 0.055, y: -h * 0.97))
                p.addLine(to: .init(x: length * 0.26, y: -h))
                p.addCurve(to: .init(x: length * 0.38, y: roof), control1: .init(x: length * 0.31, y: -h), control2: .init(x: length * 0.33, y: roof))
            } else {
                p.addCurve(to: .init(x: n, y: roof), control1: .init(x: n * 0.06, y: -h * 0.66), control2: .init(x: n * 0.48, y: roof * 0.99))
            }
            p.addLine(to: .init(x: length * 0.8, y: roof))
            p.addQuadCurve(to: .init(x: length, y: roof * 0.84), control: .init(x: length * 0.92, y: roof * 0.99))
            p.addLine(to: .init(x: length, y: roof * 0.72))
            p.addCurve(to: .init(x: length * 0.64, y: 0), control1: .init(x: length * 0.88, y: roof * 0.42), control2: .init(x: length * 0.76, y: 0))
            p.addLine(to: .init(x: n, y: 0))
            p.addCurve(to: .init(x: 0, y: nose), control1: .init(x: n * 0.45, y: 0), control2: .init(x: 0, y: nose * 0.45))
            p.closeSubpath()
        }
    }

    private var windows: [Part] {
        func row(_ a: Double, _ b: Double, _ y: Double) -> Part {
            Part(path: Path { p in p.move(to: .init(x: length * a, y: -m.bodyHeight * y)); p.addLine(to: .init(x: length * b, y: -m.bodyHeight * y)) }, kind: .windows)
        }
        // Cockpit window
        let h = m.bodyHeight, l = m.bodyWidth, level = m.body == .hump ? 0.86 : m.body == .twoDecks ? 0.56 : 0.72, x = m.body == .hump ? length * 0.045 : l * 0.42
        let cockpit = Part(path: Self.polygon([(x, -h * level), (x + l * 0.17, -h * (level + 0.09)), (x + l * 0.42, -h * (level + 0.09)), (x + l * 0.42, -h * level)]), kind: .line)
        switch m.body {
        case .hump: return [cockpit, row(0.12, 0.29, 0.86), row(0.07, 0.84, 0.56)]
        case .twoDecks: return [cockpit, row(0.13, 0.8, 0.77), row(0.12, 0.83, 0.48)]
        case .regular: return [cockpit, m.size == .small && length < 20 ? row(0.27, 0.56, 0.62) : row(0.13, 0.84, 0.62)]
        }
    }

    private var finBase: (x: Double, chord: Double) {
        let chord = m.fin * (m.sweep > 15 ? 0.95 : 0.85)
        // On a T-tail, the swept top ends together with the aircraft.
        return (m.tTail ? length - m.fin * 0.78 - chord * 0.62 : length * 0.955 - chord, chord)
    }

    private var rearRoof: Double { m.body == .hump ? -m.bodyHeight * 0.84 : -m.bodyHeight }

    private var finFromSide: Path {
        let b = finBase, lean = m.fin * (m.sweep > 15 || m.tTail ? 0.78 : 0.45), y = rearRoof
        let chord = b.chord * (m.tTail ? 0.62 : 0.38)
        return Self.polygon([(b.x, y * 0.85), (b.x, y), (b.x + lean, y - m.fin), (b.x + lean + chord, y - m.fin), (b.x + b.chord, y * 0.85)])
    }

    private var finStepFromSide: Path {
        let b = finBase, y = rearRoof, rise = m.fin * 0.27
        return Self.polygon([(b.x - m.fin * 0.75, y), (b.x + rise * 0.78, y - rise), (b.x + rise * 0.78, y * 0.95), (b.x - m.fin * 0.75, y * 0.95)])
    }

    private var stabilizerFromSide: Path {
        let root = m.rootChord * (m.sweep > 15 ? 0.52 : 0.7)
        if m.tTail {
            let depth = max(root, finBase.chord * 0.62)
            return Path(roundedRect: CGRect(x: length - depth, y: rearRoof - m.fin - 0.14, width: depth, height: 0.28), cornerRadius: 0.14)
        }
        let x = length * 0.95 - root, y = rearRoof * 0.74, span = m.wingspan * 0.17, setback = span * slope * 1.05
        return Self.polygon([(x, y), (x + setback, y - span * 0.1), (x + setback + root * 0.38, y - span * 0.1), (x + root, y + m.bodyHeight * 0.04)])
    }

    private var wingFromSide: Part {
        let x = m.wingStart * length, y = wingHeight
        if m.highWing {
            return Part(path: Path(roundedRect: CGRect(x: x, y: y - m.bodyHeight * 0.1, width: m.rootChord, height: m.bodyHeight * 0.13), cornerRadius: m.bodyHeight * 0.06))
        }
        let rise = half * 0.085, tip = leadingEdge(half), end = tip + m.tipChord
        var p = [(x, y), (tip, y - rise)]
        switch m.tip {
        case .folded: p += [(tip + m.tipChord * 0.8, y - rise - half * 0.12), (end + m.tipChord * 0.35, y - rise - half * 0.12)]
        case .split: p += [(tip + m.tipChord * 0.8, y - rise - half * 0.12), (end + m.tipChord * 0.35, y - rise - half * 0.12), (end, y - rise), (end + m.tipChord * 0.4, y - rise + half * 0.05)]
        case .straight, .raked: break
        }
        p += [(end, y - rise + m.bodyHeight * 0.03), (x + m.rootChord, y + m.bodyHeight * 0.07), (x + m.rootChord * 0.3, y + m.bodyHeight * 0.1)]
        return Part(path: Self.polygon(p))
    }

    private func engineY(_ f: Double) -> Double {
        let wing = wingHeight - (m.highWing ? 0 : f * half * 0.085)
        return m.engine == .propeller ? wing + (m.highWing ? m.engineDiameter * 0.3 : 0) : wing + m.engineDiameter * 0.62
    }

    private var enginesFromSide: [Part] {
        if m.engine == .tailMounted {
            return [Part(path: Self.nacelle(x: tailEngineStart, y: -m.bodyHeight * 0.78, length: m.engineLength, diameter: m.engineDiameter))]
        }
        return m.engines.map { Part(path: Self.nacelle(x: engineStart($0), y: engineY($0), length: m.engineLength, diameter: m.engineDiameter)) }
    }
}
