import Foundation

/// How bright the sky is, from the height of the sun. Twilight covers both dawn and dusk.
enum Daylight {
    case day, twilight, night

    init(at p: Coordinate, _ date: Date) {
        let sun = Self.sunElevation(at: p, date)
        self = sun > 8 ? .day : sun > -6 ? .twilight : .night
    }

    /// Degrees of the sun above the horizon. Approximate formula, off by much less than a degree.
    static func sunElevation(at p: Coordinate, _ date: Date) -> Double {
        let d = date.timeIntervalSince1970 / 86_400 - 10_957.5 // days since January 1, 2000, at noon UTC
        let g = Geo.radians(357.529 + 0.98560028 * d)
        let l = Geo.radians(280.459 + 0.98564736 * d + 1.915 * sin(g) + 0.020 * sin(2 * g))
        let tilt = Geo.radians(23.439), lat = Geo.radians(p.lat)
        let declination = asin(sin(tilt) * sin(l))
        let hour = Geo.radians(280.46062 + 360.98564737 * d + p.lon) - atan2(cos(tilt) * sin(l), cos(l))
        return Geo.degrees(asin(sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(hour)))
    }
}
