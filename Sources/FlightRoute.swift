import Foundation

/// Origin, stops and destination registered for a callsign. It is the usual route of the flight, which can be out of date.
struct FlightRoute: Equatable {
    /// For example "Dubai (DXB)".
    var stops: [String]

    enum Lookup: Equatable { case searching, found(FlightRoute), unknown, failed }

    /// Nil when the callsign is not of an airline: private aircraft use their registration and have no route.
    static func url(_ callsign: String) -> URL? {
        guard callsign.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }), callsign.prefix(3).allSatisfy(\.isLetter),
              callsign.dropFirst(3).first?.isNumber == true else { return nil }
        return URL(string: "https://vrs-standing-data.adsb.lol/routes/\(callsign.prefix(2))/\(callsign).json")
    }

    /// Only sends the callsign.
    static func fetch(_ callsign: String) async -> Lookup {
        guard let url = url(callsign) else { return .unknown }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("couch-traffic-control/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else { return .failed }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return parse(data).map { .found($0) } ?? .unknown
        case 404: return .unknown
        default: return .failed
        }
    }

    static func parse(_ data: Data) -> FlightRoute? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let airports = root["_airports"] as? [[String: Any]], airports.count > 1 else { return nil }
        return FlightRoute(stops: airports.map { a in
            let code = [a["iata"], a["icao"]].compactMap { $0 as? String }.first { !$0.isEmpty } ?? "?"
            let city = a["location"] as? String ?? ""
            return city.isEmpty ? code : "\(city) (\(code))"
        })
    }
}
