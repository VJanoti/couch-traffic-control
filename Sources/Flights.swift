import Foundation

/// Reads positions from community ADS-B networks.
enum Flights {
    struct Failure: LocalizedError {
        var errorDescription: String? { "Neither flight source responded" }
    }

    /// The networks only get this point, rounded to half a degree (up to about 50 km), never the position of the window.
    static func roundedCenter(_ p: Coordinate) -> Coordinate {
        Coordinate(lat: (p.lat * 2).rounded() / 2, lon: (p.lon * 2).rounded() / 2)
    }

    static func fetch(near p: Coordinate, radiusNm: Int) async throws -> [Aircraft] {
        let c = roundedCenter(p)
        if let a = await read("https://opendata.adsb.fi/api/v2/lat/\(c.lat)/lon/\(c.lon)/dist/\(radiusNm)") { return a }
        // Backup: it adds only 1% more aircraft to the first one, so asking it every time is not worth it.
        if let b = await read("https://api.adsb.lol/v2/point/\(c.lat)/\(c.lon)/\(radiusNm)") { return b }
        throw Failure()
    }

    static func merge(_ responses: [[Aircraft]]) -> [Aircraft] {
        var best: [String: Aircraft] = [:]
        for var a in responses.joined() {
            guard let current = best[a.id] else { best[a.id] = a; continue }
            if current.type != "" && a.type == "" { a.type = current.type }
            if a.age < current.age && (a.speed != nil || current.speed == nil) {
                best[a.id] = a
            } else if current.type == "" {
                best[a.id]!.type = a.type
            }
        }
        return best.values.sorted { $0.id < $1.id }
    }

    private static func read(_ url: String) async -> [Aircraft]? {
        var request = URLRequest(url: URL(string: url)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
        request.setValue("couch-traffic-control/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return parse(data)
    }

    static func parse(_ data: Data) -> [Aircraft]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = (root["ac"] ?? root["aircraft"]) as? [[String: Any]] else { return nil }
        return list.compactMap(aircraft)
    }

    private static func aircraft(_ j: [String: Any]) -> Aircraft? {
        func number(_ k: String) -> Double? { (j[k] as? NSNumber)?.doubleValue }
        func text(_ k: String) -> String { (j[k] as? String ?? "").trimmingCharacters(in: .whitespaces) }
        // alt_baro is "ground" when the aircraft is on the ground.
        guard let hex = j["hex"] as? String, let lat = number("lat"), let lon = number("lon"),
              j["alt_baro"] as? String != "ground",
              let feet = number("alt_geom") ?? number("alt_baro") else { return nil }
        let age = number("seen_pos") ?? 0
        guard age < 90 else { return nil }
        let location = Coordinate(lat: lat, lon: lon)
        let followingRoute = (j["nav_modes"] as? [String])?.contains("lnav") ?? false
        return Aircraft(id: hex, callsign: text("flight"), registration: text("r"), type: text("t"),
                        location: location, altitude: feet * 0.3048,
                        speed: number("gs").map { $0 * 0.514444 },
                        track: number("track") ?? number("calc_track"),
                        verticalRate: (number("geom_rate") ?? number("baro_rate") ?? 0) * 0.3048 / 60,
                        age: age, description: text("desc"),
                        selectedHeading: followingRoute ? nil : number("nav_heading").map { Magnetism.trueHeading($0, at: location) })
    }
}
