import Foundation

struct Position: Equatable {
    var location: Coordinate
    var altitude: Double
}

/// Paths other aircraft flew over a region. Predicts where an aircraft is going from what the ones
/// that passed through the same place, heading and altitude did next.
struct Routes {
    /// Seconds between one point and the next, in the file and in the prediction.
    static let step = 10.0
    private static let kmPerLat = 111.195
    private static let cell = 2.0

    private let center: Coordinate, kmPerLon: Double
    // One value per point, one path after another. Position in km from the center, altitude in meters.
    private var x: [Double] = [], y: [Double] = [], z: [Double] = [], heading: [Double] = [], speed: [Double] = []
    /// Index of the last point of the path.
    private var end: [Int] = []
    private var grid: [Int: [Int]] = [:]

    var points: Int { x.count }

    /// File: Int16 triples (east and north in tens of meters, altitude in meters); a triple of -32768 separates paths.
    init(_ data: Data, center: Coordinate) {
        self.center = center
        kmPerLon = Self.kmPerLat * cos(Geo.radians(center.lat))
        let v = data.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        var start = 0
        func close(_ s: inout Routes) {
            let n = s.x.count
            guard n - start > 1 else { return }
            for i in start..<n {
                let a = max(start, i - 1), b = min(n - 1, i + 1)
                let dx = s.x[b] - s.x[a], dy = s.y[b] - s.y[a]
                s.heading.append(Geo.normalize(Geo.degrees(atan2(dx, dy))))
                s.speed.append(hypot(dx, dy) * 1000 / (Double(b - a) * Self.step))
                s.end.append(n - 1)
                s.grid[Self.key(s.x[i], s.y[i]), default: []].append(i)
            }
            start = n
        }
        for i in stride(from: 0, to: v.count - 2, by: 3) {
            if v[i] == .min { close(&self); continue }
            x.append(Double(v[i]) / 100); y.append(Double(v[i + 1]) / 100); z.append(Double(v[i + 2]))
        }
        close(&self)
    }

    private static func key(_ x: Double, _ y: Double) -> Int { Int((x / cell).rounded(.down)) * 10_000 + Int((y / cell).rounded(.down)) }

    /// Gives a route to every aircraft that is not in a known turn: in that case the turn is more accurate.
    func apply(_ aircraft: [Aircraft]) -> [Aircraft] {
        aircraft.map { var a = $0; if a.turningTo == nil { a.route = predict(a) }; return a }
    }

    /// Positions every 10 seconds from the transmission, for five minutes. Nil when fewer than three aircraft flew there.
    func predict(_ a: Aircraft) -> [Position]? {
        guard let v = a.speed, v > 40, let track = a.track else { return nil }
        let px = Geo.difference(a.location.lon, center.lon) * kmPerLon, py = (a.location.lat - center.lat) * Self.kmPerLat
        guard abs(px) < 150, abs(py) < 150 else { return nil }
        // The most similar point of each path.
        var best: [Int: (score: Double, i: Int)] = [:]
        for cx in -1...1 { for cy in -1...1 {
            for i in grid[Self.key(px + Double(cx) * Self.cell, py + Double(cy) * Self.cell)] ?? [] where end[i] - i >= 6 {
                let d = hypot(x[i] - px, y[i] - py), dz = abs(z[i] - a.altitude), dr = abs(Geo.difference(heading[i], track))
                guard d < 2, dr < 12, dz < 450, abs(speed[i] / v - 1) < 0.35 else { continue }
                let score = d + dr / 5 + dz / 300
                if score < best[end[i]]?.score ?? .infinity { best[end[i]] = (score, i) }
            }
        } }
        let chosen = best.values.sorted { ($0.score, $0.i) < ($1.score, $1.i) }.prefix(7).map(\.i)
        guard chosen.count >= 3 else { return nil }
        let paths = chosen.map { displacement(from: $0, speed: v) }
        // Keeps the path closest to all the others instead of the average, which would fall in the middle of a fork.
        let scores = paths.map { c in paths.reduce(0) { s, o in s + [6, 12, 18].reduce(0) { $0 + hypot(c[$1].x - o[$1].x, c[$1].y - o[$1].y) } } }
        let c = paths[scores.indices.min { scores[$0] < scores[$1] }!]
        // The altitude does not fork, so it is the median of all of them. A single aircraft may have climbed much faster or slower than usual.
        return c.indices.map { n in
            let rise = paths.map { $0[n].z }.sorted()[paths.count / 2]
            return Position(location: Coordinate(lat: a.location.lat + c[n].y / Self.kmPerLat, lon: a.location.lon + c[n].x / kmPerLon), altitude: max(0, a.altitude + rise))
        }
    }

    /// How far the aircraft that passed point `i` went next, at the pace of an aircraft flying at `v` m/s.
    private func displacement(from i: Int, speed v: Double) -> [(x: Double, y: Double, z: Double)] {
        let u = end[i], pace = v / speed[i]
        return (0...30).map { n in
            let q = Double(i) + Double(n) * pace
            if q >= Double(u) {
                // End of the path: near the ground it landed; higher up it left the area and keeps going straight.
                let rest = z[u] < 1500 ? 0 : q - Double(u)
                return (x[u] + (x[u] - x[u - 1]) * rest - x[i], y[u] + (y[u] - y[u - 1]) * rest - y[i], z[u] - z[i])
            }
            let k = Int(q), f = q - Double(k)
            return (x[k] + (x[k + 1] - x[k]) * f - x[i], y[k] + (y[k + 1] - y[k]) * f - y[i], z[k] + (z[k + 1] - z[k]) * f - z[i])
        }
    }
}
