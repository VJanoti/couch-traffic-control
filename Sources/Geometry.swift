import Foundation

struct Coordinate: Codable, Equatable {
    var lat: Double
    var lon: Double
}

/// The patch of sky a window can see.
struct SkyWindow: Codable, Equatable {
    var location: Coordinate?
    /// Azimuth of the middle of the view, in degrees from true north.
    var heading: Double = 0
    /// Horizontal width of the view, in degrees.
    var width: Double = 100
    /// Below this angle, buildings and hills hide the sky.
    var minElevation: Double = 10
    /// Above this angle, the window frame or the slab hides the sky.
    var maxElevation: Double = 70
    /// Height of the window above sea level, in meters.
    var altitude: Double = 0
    /// How far away an aircraft is still worth looking at, in km.
    var rangeKm: Double = 30
}

struct Aircraft: Identifiable, Equatable {
    var id: String
    var callsign: String
    var registration: String
    var type: String
    var location: Coordinate
    /// Meters above sea level.
    var altitude: Double
    /// Meters per second. Nil when the aircraft did not transmit it.
    var speed: Double?
    /// Direction of travel, in degrees from true north.
    var track: Double?
    var verticalRate: Double
    /// Seconds since this position was transmitted.
    var age: Double
    /// Model name as the network writes it, for example "AIRBUS A-320".
    var description = ""
    /// Heading set on the autopilot, from true north. Nil when the aircraft is following its programmed route, which ignores this setting.
    var selectedHeading: Double?
    /// Heading at which the current turn should end.
    var turningTo: Double?
    /// Path of the aircraft that flew here before, one point every 10 seconds. Nil when no route is known.
    var route: [Position]?

    var is747: Bool { type.hasPrefix("B74") || type == "BLCF" }
    var isA380: Bool { type.hasPrefix("A38") }
}

/// Where to look to see something from the window.
struct Sighting: Equatable {
    var azimuth: Double
    var elevation: Double
    var distanceKm: Double
}

struct Pass: Equatable {
    /// Seconds until it enters the view. Zero when it is already there.
    var entersIn: Double
    var duration: Double
    /// True when the aircraft is still visible at the end of the calculated period.
    var ongoing: Bool
    var atEntry: Sighting
    var atExit: Sighting
    /// Predicted altitude on entering the view, in meters above sea level.
    var entryAltitude: Double
    var closestKm: Double
    var highestElevation: Double
}

enum Geo {
    static let earthRadius = 6_371_000.0
    /// Air bends light, which is equivalent to an Earth 7/6 larger.
    static let opticalRadius = earthRadius * 7 / 6

    static func radians(_ d: Double) -> Double { d * .pi / 180 }
    static func degrees(_ r: Double) -> Double { r * 180 / .pi }

    static func normalize(_ d: Double) -> Double {
        let r = d.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    /// Difference between two angles, from -180 to 180. Positive when `a` is to the right of `b`.
    static func difference(_ a: Double, _ b: Double) -> Double {
        let d = normalize(a - b)
        return d > 180 ? d - 360 : d
    }

    static func distance(_ a: Coordinate, _ b: Coordinate) -> Double {
        let dLat = radians(b.lat - a.lat), dLon = radians(b.lon - a.lon)
        let h = pow(sin(dLat / 2), 2) + cos(radians(a.lat)) * cos(radians(b.lat)) * pow(sin(dLon / 2), 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    static func azimuth(from a: Coordinate, to b: Coordinate) -> Double {
        let dLon = radians(b.lon - a.lon)
        let y = sin(dLon) * cos(radians(b.lat))
        let x = cos(radians(a.lat)) * sin(radians(b.lat)) - sin(radians(a.lat)) * cos(radians(b.lat)) * cos(dLon)
        return normalize(degrees(atan2(y, x)))
    }

    static func destination(_ p: Coordinate, heading: Double, meters: Double) -> Coordinate {
        let d = meters / earthRadius, r = radians(heading), lat = radians(p.lat)
        let lat2 = asin(sin(lat) * cos(d) + cos(lat) * sin(d) * cos(r))
        let lon2 = radians(p.lon) + atan2(sin(r) * sin(d) * cos(lat), cos(d) - sin(lat) * sin(lat2))
        return Coordinate(lat: degrees(lat2), lon: difference(degrees(lon2), 0))
    }

    static func sighting(from p: Coordinate, altitude: Double, to target: Coordinate, targetAltitude: Double) -> Sighting {
        let d = distance(p, target)
        let rise = targetAltitude - altitude - d * d / (2 * opticalRadius)
        return Sighting(azimuth: azimuth(from: p, to: target),
                        elevation: degrees(atan2(rise, max(d, 1))),
                        distanceKm: sqrt(d * d + rise * rise) / 1000)
    }
}

/// Predicted path: the known route when there is one, otherwise a turn to `turningTo`, otherwise a straight line.
struct Trajectory {
    private var location: Coordinate, heading: Double, t = 0.0
    private var altitude: Double, verticalRate: Double
    private let speed: Double, target: Double, turnRate: Double, route: [Position]
    /// It took off recently, so the climb should go on.
    private let departing: Bool

    /// Average climb of the aircraft that leave an airport, about 1,800 ft/min, and the seconds the current rate takes to get close to it.
    /// Measured on two hours of departures from São Paulo and checked on two others.
    private static let typicalClimb = 9.0, settling = 90.0

    init?(_ a: Aircraft) {
        guard let v = a.speed, let track = a.track else { return nil }
        speed = v; altitude = a.altitude; verticalRate = a.verticalRate; route = a.route ?? []
        departing = route.count < 2 && a.verticalRate > 2.5 && v >= 90 && a.altitude < 5_000
        if route.count > 1 {
            // Past the end of the route, it continues straight ahead.
            let last = route[route.count - 1], previous = route[route.count - 2]
            location = last.location; altitude = last.altitude; verticalRate = 0; t = Double(route.count - 1) * Routes.step
            heading = last.location == previous.location ? track : Geo.azimuth(from: previous.location, to: last.location); target = heading
        } else {
            location = a.location; heading = track; target = a.turningTo ?? track
        }
        // Degrees per second in a turn with a 25° bank, the usual one for jets.
        turnRate = Geo.degrees(9.81 * tan(Geo.radians(25)) / max(v, 40))
    }

    /// Position `s` seconds after the transmission. `s` has to grow with every call.
    mutating func at(_ s: Double) -> Position {
        let q = s / Routes.step, k = Int(q)
        if k + 1 < route.count {
            let a = route[k], b = route[k + 1], f = q - Double(k)
            return Position(location: Coordinate(lat: a.location.lat + (b.location.lat - a.location.lat) * f, lon: a.location.lon + (b.location.lon - a.location.lon) * f),
                            altitude: a.altitude + (b.altitude - a.altitude) * f)
        }
        while t < s {
            let left = Geo.difference(target, heading), dt = left == 0 ? s - t : min(1, s - t)
            heading = abs(left) <= turnRate * dt ? target : Geo.normalize(heading + (left > 0 ? turnRate : -turnRate) * dt)
            location = Geo.destination(location, heading: heading, meters: speed * dt)
            t += dt
        }
        // Descents and other climbs rarely last long.
        let climb = departing ? Self.typicalClimb * s + (verticalRate - Self.typicalClimb) * Self.settling * (1 - exp(-s / Self.settling)) : verticalRate * min(s, 180)
        return Position(location: location, altitude: min(13_500, max(0, altitude + climb)))
    }
}

enum Turn {
    /// Marks the aircraft that started turning to the selected heading, or that have just been given a new one.
    /// In any other case the setting is usually old and makes the prediction worse.
    static func mark(_ new: [Aircraft], before: [Aircraft], elapsed s: Double) -> [Aircraft] {
        guard s <= 40 else { return new }
        let old = Dictionary(before.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return new.map { a in
            guard let target = a.selectedHeading, let track = a.track, let previous = old[a.id], let oldTrack = previous.track else { return a }
            let left = Geo.difference(target, track), dt = s + previous.age - a.age
            guard abs(left) >= 5 else { return a }
            var b = a
            if dt < 2 { b.turningTo = previous.turningTo; return b } // the same position, read again
            let rate = Geo.difference(track, oldTrack) / dt
            let newSetting = previous.selectedHeading.map { abs(Geo.difference(target, $0)) > 3 } ?? false
            if newSetting || (rate * left > 0 && abs(rate) > 0.25) { b.turningTo = target }
            return b
        }
    }
}

extension SkyWindow {
    func sees(_ s: Sighting) -> Bool {
        inSector(s) && s.elevation >= minElevation && s.elevation <= maxElevation
    }

    /// Inside the area shaded on the map, even if buildings or the window frame hide it.
    func inSector(_ s: Sighting) -> Bool {
        abs(Geo.difference(s.azimuth, heading)) <= width / 2 && s.distanceKm <= rangeKm
    }

    func sighting(_ a: Aircraft) -> Sighting? {
        location.map { Geo.sighting(from: $0, altitude: altitude, to: a.location, targetAltitude: a.altitude) }
    }

    /// Where to look for the aircraft at each of the `times`, in seconds from now and in ascending order.
    /// Without track or speed, it stays at the last position.
    func sightings(of a: Aircraft, at times: [Double]) -> [Sighting] {
        guard let p = location else { return [] }
        var trajectory = Trajectory(a)
        return times.map { t in
            let position = trajectory?.at(t + a.age) ?? Position(location: a.location, altitude: a.altitude)
            return Geo.sighting(from: p, altitude: altitude, to: position.location, targetAltitude: position.altitude)
        }
    }

    /// Follows the predicted path and returns the first pass through the view in the next `horizon` seconds.
    func pass(of a: Aircraft, horizon: Double, step: Double = 2) -> Pass? {
        guard let p = location else { return nil }
        // Without track or speed, all we know is where it is now.
        var trajectory = Trajectory(a)
        let predictable = trajectory != nil
        let end = predictable ? horizon : 0
        var first: (t: Double, s: Sighting, altitude: Double)?
        var last: (t: Double, s: Sighting)?
        var closest = Double.infinity, highest = -90.0
        var t = 0.0
        while true {
            let elapsed = predictable ? t + a.age : 0
            let position = trajectory?.at(elapsed) ?? Position(location: a.location, altitude: a.altitude)
            let s = Geo.sighting(from: p, altitude: altitude, to: position.location, targetAltitude: position.altitude)
            if sees(s) {
                if first == nil { first = (t, s, position.altitude) }
                last = (t, s)
                closest = min(closest, s.distanceKm)
                highest = max(highest, s.elevation)
            } else if first != nil {
                break
            }
            // Once it is in view, follow it until it leaves, even past the horizon.
            if t >= end && (first == nil || !predictable || t >= end + 900) { break }
            t += step
        }
        guard let i = first, let u = last else { return nil }
        return Pass(entersIn: i.t, duration: u.t - i.t, ongoing: !predictable || t >= end + 900,
                    atEntry: i.s, atExit: u.s, entryAltitude: i.altitude, closestKm: closest, highestElevation: highest)
    }
}
