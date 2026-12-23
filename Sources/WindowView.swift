import SwiftUI

/// The selected aircraft and, while it is in the area shaded on the map, a picture of where it is from the window.
struct WindowView: View {
    @EnvironmentObject var monitor: Monitor
    let aircraft: Aircraft
    private let width: CGFloat = 322

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(Phrases.name(aircraft)).font(.headline)
                Spacer()
                Button { monitor.select(nil) } label: {
                    Image(systemName: "xmark").foregroundStyle(.secondary).padding(4).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Close")
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            TimelineView(.periodic(from: .now, by: 1)) { time in
                VStack(alignment: .leading, spacing: 0) { sight(at: time.date) }
            }
            Divider()
            FlightCard(aircraft: aircraft).padding(12)
        }
        .frame(width: width, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder private func sight(at now: Date) -> some View {
        let window = monitor.settings.window
        if let a = monitor.selected(at: now), let s = window.sightings(of: a, at: [0]).first {
            let inSector = window.inSector(s)
            if inSector {
                // The aircraft moves between one reading and the next, so its position is estimated on every frame.
                TimelineView(.animation(minimumInterval: 1 / 15)) { time in
                    WindowPicture(aircraft: monitor.selected(at: time.date) ?? a, window: window, width: width, now: time.date)
                }
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                if inSector { Text(Phrases.whereToLook(s, window)).font(.headline) }
                Text(Phrases.movement(a, window)).font(.callout).foregroundStyle(.secondary)
            }
            .monospacedDigit().fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.top, inSector ? 12 : 0).padding(.bottom, 12)
        } else {
            Text("No signal from this aircraft right now.").font(.callout).foregroundStyle(.secondary)
                .padding(.horizontal, 12).padding(.bottom, 12)
        }
    }
}

struct WindowPicture: View {
    let aircraft: Aircraft
    let window: SkyWindow
    let width: CGFloat
    let now: Date

    var body: some View {
        ZStack {
            Landscape(scene: scene).equatable()
            Canvas { g, _ in draw(&g) }
        }
        .frame(width: width, height: scene.size.height)
    }

    private var scene: WindowScene {
        WindowScene(width: width, viewWidth: window.width, minElevation: window.minElevation, maxElevation: window.maxElevation,
                    daylight: window.location.map { Daylight(at: $0, now) } ?? .day)
    }

    private func draw(_ g: inout GraphicsContext) {
        // One point per second, for the next 30 seconds.
        let path = window.sightings(of: aircraft, at: (0...30).map(Double.init))
        guard let s = path.first else { return }
        func point(_ s: Sighting) -> CGPoint {
            // Above or below the window, it sticks to the closest edge.
            scene.point(Geo.difference(s.azimuth, window.heading), min(window.maxElevation, max(0, s.elevation)))
        }
        let c = point(s), radius = WindowScene.radius

        // Starts at the edge of the circle.
        var trail = Path()
        for p in path.prefix(while: window.inSector).map(point) where hypot(p.x - c.x, p.y - c.y) > radius + 3 {
            if trail.isEmpty { trail.move(to: p) } else { trail.addLine(to: p) }
        }
        g.stroke(trail, with: .color(.white), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [2, 5]))

        let ring = Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
        g.stroke(ring, with: .color(Color(red: 0.09, green: 0.20, blue: 0.30).opacity(0.45)), lineWidth: 5)
        g.stroke(ring, with: .color(.white), lineWidth: 2.5)

        // The drawing points right and stays level: the dotted line already shows whether it goes up or down in the sky.
        // Below 0.05° per second it is not going to either side, and the slack keeps the drawing from flipping back and forth.
        let goesLeft = Geo.difference(path[1].azimuth, s.azimuth) < -0.05
        var a = g
        a.opacity = window.sees(s) ? 1 : 0.55
        a.translateBy(x: c.x, y: c.y)
        a.scaleBy(x: goesLeft ? -0.52 : 0.52, y: 0.52)
        for part in Self.profile {
            a.fill(part, with: .color(.white))
            a.stroke(part, with: .color(Color(red: 0.14, green: 0.26, blue: 0.37)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
    }

    /// Aircraft from the side: fin, body, wing and tailplane.
    private static let profile: [Path] = [
        polygon([(-29, -3), (-34, -16), (-28, -16), (-17, -4)]),
        Path { p in
            p.move(to: CGPoint(x: -30, y: -2))
            p.addCurve(to: CGPoint(x: 19, y: -4.5), control1: CGPoint(x: -27, y: -4), control2: CGPoint(x: -20, y: -4.5))
            p.addCurve(to: CGPoint(x: 32, y: 0.5), control1: CGPoint(x: 27, y: -4.5), control2: CGPoint(x: 32, y: -1.5))
            p.addCurve(to: CGPoint(x: 18, y: 4.5), control1: CGPoint(x: 32, y: 3), control2: CGPoint(x: 26, y: 4.5))
            p.addLine(to: CGPoint(x: -14, y: 4.5))
            p.addCurve(to: CGPoint(x: -30, y: -2), control1: CGPoint(x: -22, y: 3.5), control2: CGPoint(x: -28, y: 1))
            p.closeSubpath()
        },
        polygon([(8, 1), (-11, 13), (-17, 13), (-6, 1)]),
        polygon([(-22, -1), (-31, 4), (-35, 4), (-29, -1)]),
    ]

    private static func polygon(_ points: [(Double, Double)]) -> Path {
        Path { p in
            p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            p.closeSubpath()
        }
    }
}

/// Turns angles into points of the picture. A degree has the same size across and up.
struct WindowScene: Equatable {
    let width: CGFloat
    /// Horizontal width of the view, in degrees.
    let viewWidth: Double
    let minElevation: Double
    let maxElevation: Double
    let daylight: Daylight

    /// Radius of the circle around the aircraft.
    static let radius: CGFloat = 22
    /// Wall around the opening, wide enough for the circle not to be cut in the corners.
    static let margin: CGFloat = radius + 4
    /// Degrees drawn below the horizon.
    static let ground = 4.0

    private var scale: CGFloat { min((width - Self.margin * 2) / viewWidth, width * 0.7 / (maxElevation + Self.ground)) }

    /// The opening of the window, without the frame.
    var opening: CGRect {
        let w = viewWidth * scale
        return CGRect(x: (width - w) / 2, y: Self.margin, width: w, height: (maxElevation + Self.ground) * scale)
    }

    var size: CGSize { CGSize(width: width, height: opening.maxY + 12) }

    /// `side` is counted from the middle of the window, positive to the right.
    func point(_ side: Double, _ elevation: Double) -> CGPoint {
        CGPoint(x: opening.midX + side * scale, y: opening.minY + (maxElevation - elevation) * scale)
    }
}

/// Sky, buildings and frame. The outline of the buildings is made up, but the sky starts exactly at the angle in the settings.
struct Landscape: View, Equatable {
    let scene: WindowScene

    private struct Palette {
        let sky: [Color], far: Color, near: Color, lights: Color, wall: Color, frame: Color

        init(_ d: Daylight) {
            func color(_ hex: Int) -> Color {
                Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
            }
            switch d {
            case .day:
                (wall, frame) = (color(0xB5B0A6), color(0xF5F2ED))
                (sky, far, near, lights) = ([0x3D8ABF, 0x9ECCE6, 0xDBEDF2].map(color), color(0x8CA6B8), color(0x576E82), color(0x7D8F9E))
            case .twilight:
                (wall, frame) = (color(0x857B88), color(0xD9CDD0))
                (sky, far, near, lights) = ([0x40537F, 0xC98F86, 0xF3C891].map(color), color(0x8C7180), color(0x4B4358), color(0xE9B877))
            case .night:
                (wall, frame) = (color(0x3A3D45), color(0x8A8D96))
                (sky, far, near, lights) = ([0x0B1426, 0x1B2A45, 0x3A4560].map(color), color(0x26324A), color(0x131B2B), color(0xD9BD7C))
            }
        }
    }

    var body: some View {
        Canvas { g, size in
            let opening = scene.opening, palette = Palette(scene.daylight)
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.wall))
            g.fill(Path(opening.insetBy(dx: -5, dy: -5)), with: .color(palette.frame))
            var c = g
            c.clip(to: Path(opening))
            c.fill(Path(opening), with: .linearGradient(
                Gradient(stops: [.init(color: palette.sky[0], location: 0), .init(color: palette.sky[1], location: 0.65), .init(color: palette.sky[2], location: 1)]),
                startPoint: CGPoint(x: opening.midX, y: opening.minY), endPoint: CGPoint(x: opening.midX, y: opening.maxY)))
            if scene.minElevation > 0 {
                // The background is solid up to the angle where the sky starts, so nothing behind the buildings seems to be in open sky.
                let top = scene.point(0, scene.minElevation).y
                c.fill(Path(CGRect(x: opening.minX, y: top, width: opening.width, height: opening.maxY - top)), with: .color(palette.far))
            }
            drawBuildings(c, palette)
            g.stroke(Path(opening), with: .color(Color(red: 0.56, green: 0.55, blue: 0.52)), lineWidth: 1)
        }
    }

    private func drawBuildings(_ c: GraphicsContext, _ palette: Palette) {
        // Fixed seed, so the buildings are always the same.
        var seed = 71
        func random() -> Double { seed = seed * 16_807 % 2_147_483_647; return Double(seed) / 2_147_483_647 }
        let opening = scene.opening
        var x = opening.minX
        while x < opening.maxX {
            let w = 8 + random() * 15, top = scene.point(0, scene.minElevation * (0.35 + random() * 0.57)).y
            c.fill(Path(CGRect(x: x, y: top, width: w + 0.5, height: opening.maxY - top)), with: .color(palette.near))
            for lightX in stride(from: x + 3, to: x + w - 3, by: 4) {
                for lightY in stride(from: top + 3, to: opening.maxY, by: 5) where random() > 0.5 {
                    c.fill(Path(CGRect(x: lightX, y: lightY, width: 1.6, height: 2.2)), with: .color(palette.lights))
                }
            }
            x += w
        }
    }
}
