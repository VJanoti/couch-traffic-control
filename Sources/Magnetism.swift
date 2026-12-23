import Foundation

/// Angle between magnetic and true north anywhere on Earth, from NOAA's World Magnetic Model 2025 (public domain).
/// Autopilots are set to magnetic headings, while positions and tracks use true north. The model is valid until the end of 2029.
enum Magnetism {
    static func trueHeading(_ magnetic: Double, at c: Coordinate, year: Double = currentYear) -> Double {
        Geo.normalize(magnetic + declination(at: c, year: year))
    }

    static var currentYear: Double { 1970 + Date.now.timeIntervalSince1970 / (365.25 * 86_400) }

    /// Degrees from true to magnetic north, at sea level. Positive to the east.
    static func declination(at c: Coordinate, year: Double, altitudeKm: Double = 0) -> Double {
        let lat = Geo.radians(max(-89.99, min(89.99, c.lat))), lon = Geo.radians(c.lon), years = year - 2025
        // From the WGS 84 ellipsoid to a sphere.
        let a = 6378.137, e2 = 0.00669437999014, v = a / sqrt(1 - e2 * sin(lat) * sin(lat))
        let p = (v + altitudeKm) * cos(lat), z = (v * (1 - e2) + altitudeKm) * sin(lat)
        let r = hypot(p, z), spherical = asin(z / r), cosT = sin(spherical), sinT = cos(spherical)

        let size = coefficients.count + 1
        var P = [[Double]](repeating: .init(repeating: 0, count: size), count: size), dP = P, S = P
        P[0][0] = 1; S[0][0] = 1
        var north = 0.0, east = 0.0, down = 0.0
        for n in 1..<size {
            let scale = pow(6371.2 / r, Double(n + 2))
            for m in 0...n {
                if m == n {
                    P[n][n] = sinT * P[n - 1][n - 1]
                    dP[n][n] = sinT * dP[n - 1][n - 1] + cosT * P[n - 1][n - 1]
                } else {
                    let k = n > 1 ? Double((n - 1) * (n - 1) - m * m) / Double((2 * n - 1) * (2 * n - 3)) : 0
                    P[n][m] = cosT * P[n - 1][m] - (n > 1 ? k * P[n - 2][m] : 0)
                    dP[n][m] = cosT * dP[n - 1][m] - sinT * P[n - 1][m] - (n > 1 ? k * dP[n - 2][m] : 0)
                }
                S[n][m] = m == 0 ? S[n - 1][0] * Double(2 * n - 1) / Double(n)
                    : S[n][m - 1] * sqrt(Double((n - m + 1) * (m == 1 ? 2 : 1)) / Double(n + m))
                let q = coefficients[n - 1][m], g = (q.g + years * q.dg) * S[n][m], h = (q.h + years * q.dh) * S[n][m], angle = Double(m) * lon
                let along = g * cos(angle) + h * sin(angle)
                north += scale * along * dP[n][m]
                east += scale * Double(m) * (g * sin(angle) - h * cos(angle)) * P[n][m] / sinT
                down -= scale * Double(n + 1) * along * P[n][m]
            }
        }
        let tilt = spherical - lat
        return Geo.degrees(atan2(east, north * cos(tilt) - down * sin(tilt)))
    }

    /// One row per degree, one entry per order: g and h in nT, then their change per year.
    private static let coefficients: [[(g: Double, h: Double, dg: Double, dh: Double)]] = [
        [(-29351.8, 0, 12, 0), (-1410.8, 4545.4, 9.7, -21.5)],
        [(-2556.6, 0, -11.6, 0), (2951.1, -3133.6, -5.2, -27.7), (1649.3, -815.1, -8, -12.1)],
        [(1361, 0, -1.3, 0), (-2404.1, -56.6, -4.2, 4), (1243.8, 237.5, 0.4, -0.3), (453.6, -549.5, -15.6, -4.1)],
        [(895, 0, -1.6, 0), (799.5, 278.6, -2.4, -1.1), (55.7, -133.9, -6, 4.1), (-281.1, 212, 5.6, 1.6), (12.1, -375.6, -7, -4.4)],
        [(-233.2, 0, 0.6, 0), (368.9, 45.4, 1.4, -0.5), (187.2, 220.2, 0, 2.2), (-138.7, -122.9, 0.6, 0.4), (-142, 43, 2.2, 1.7), (20.9, 106.1, 0.9, 1.9)],
        [(64.4, 0, -0.2, 0), (63.8, -18.4, -0.4, 0.3), (76.9, 16.8, 0.9, -1.6), (-115.7, 48.8, 1.2, -0.4), (-40.9, -59.8, -0.9, 0.9), (14.9, 10.9, 0.3, 0.7), (-60.7, 72.7, 0.9, 0.9)],
        [(79.5, 0, -0, 0), (-77, -48.9, -0.1, 0.6), (-8.8, -14.4, -0.1, 0.5), (59.3, -1, 0.5, -0.8), (15.8, 23.4, -0.1, 0), (2.5, -7.4, -0.8, -1), (-11.1, -25.1, -0.8, 0.6), (14.2, -2.3, 0.8, -0.2)],
        [(23.2, 0, -0.1, 0), (10.8, 7.1, 0.2, -0.2), (-17.5, -12.6, 0, 0.5), (2, 11.4, 0.5, -0.4), (-21.7, -9.7, -0.1, 0.4), (16.9, 12.7, 0.3, -0.5), (15, 0.7, 0.2, -0.6), (-16.8, -5.2, -0, 0.3), (0.9, 3.9, 0.2, 0.2)],
        [(4.6, 0, -0, 0), (7.8, -24.8, -0.1, -0.3), (3, 12.2, 0.1, 0.3), (-0.2, 8.3, 0.3, -0.3), (-2.5, -3.3, -0.3, 0.3), (-13.1, -5.2, 0, 0.2), (2.4, 7.2, 0.3, -0.1), (8.6, -0.6, -0.1, -0.2), (-8.7, 0.8, 0.1, 0.4), (-12.9, 10, -0.1, 0.1)],
        [(-1.3, 0, 0.1, 0), (-6.4, 3.3, 0, 0), (0.2, 0, 0.1, -0), (2, 2.4, 0.1, -0.2), (-1, 5.3, -0, 0.1), (-0.6, -9.1, -0.3, -0.1), (-0.9, 0.4, 0, 0.1), (1.5, -4.2, -0.1, 0), (0.9, -3.8, -0.1, -0.1), (-2.7, 0.9, -0, 0.2), (-3.9, -9.1, -0, -0)],
        [(2.9, 0, 0, 0), (-1.5, 0, -0, -0), (-2.5, 2.9, 0, 0.1), (2.4, -0.6, 0, -0), (-0.6, 0.2, 0, 0.1), (-0.1, 0.5, -0.1, -0), (-0.6, -0.3, 0, -0), (-0.1, -1.2, -0, 0.1), (1.1, -1.7, -0.1, -0), (-1, -2.9, -0.1, 0), (-0.2, -1.8, -0.1, 0), (2.6, -2.3, -0.1, 0)],
        [(-2, 0, 0, 0), (-0.2, -1.3, 0, -0), (0.3, 0.7, -0, 0), (1.2, 1, -0, -0.1), (-1.3, -1.4, -0, 0.1), (0.6, -0, -0, -0), (0.6, 0.6, 0.1, -0), (0.5, -0.1, -0, -0), (-0.1, 0.8, 0, 0), (-0.4, 0.1, 0, -0), (-0.2, -1, -0.1, -0), (-1.3, 0.1, -0, 0), (-0.7, 0.2, -0.1, -0.1)],
    ]
}
