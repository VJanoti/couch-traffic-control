import Foundation

/// Sentences for the alerts and the lists.
enum Phrases {
    private static let models = [
        "A388": "A380", "B748": "747-8", "B744": "747-400", "BLCF": "747 Dreamlifter",
        "A318": "A318", "A319": "A319", "A320": "A320", "A321": "A321", "A19N": "A319neo", "A20N": "A320neo", "A21N": "A321neo",
        "A306": "A300", "A310": "A310", "A332": "A330-200", "A333": "A330-300", "A338": "A330-800neo", "A339": "A330-900neo",
        "A342": "A340-200", "A343": "A340-300", "A345": "A340-500", "A346": "A340-600", "A359": "A350-900", "A35K": "A350-1000",
        "A3ST": "Beluga", "A337": "BelugaXL", "BCS1": "A220-100", "BCS3": "A220-300", "A124": "Antonov An-124",
        "B733": "737-300", "B734": "737-400", "B735": "737-500", "B736": "737-600", "B737": "737-700", "B738": "737-800", "B739": "737-900",
        "B37M": "737 MAX 7", "B38M": "737 MAX 8", "B39M": "737 MAX 9", "B3XM": "737 MAX 10",
        "B752": "757-200", "B753": "757-300", "B762": "767-200", "B763": "767-300", "B764": "767-400",
        "B772": "777-200", "B77L": "777-200LR", "B773": "777-300", "B77W": "777-300ER", "B778": "777-8", "B779": "777-9",
        "B788": "787-8", "B789": "787-9", "B78X": "787-10", "MD11": "MD-11", "DC10": "DC-10", "C130": "C-130 Hercules", "C30J": "C-130J Hercules", "C17": "C-17 Globemaster",
        "CRJ2": "CRJ200", "CRJ7": "CRJ700", "CRJ9": "CRJ900", "CRJX": "CRJ1000", "DH8A": "Dash 8-100", "DH8B": "Dash 8-200", "DH8C": "Dash 8-300", "DH8D": "Dash 8 Q400",
        "E135": "Embraer 135", "E145": "Embraer 145", "E170": "Embraer 170", "E75L": "Embraer 175", "E75S": "Embraer 175",
        "E190": "Embraer 190", "E195": "Embraer 195", "E290": "Embraer E190-E2", "E295": "Embraer E195-E2",
        "E50P": "Embraer Phenom 100", "E55P": "Embraer Phenom 300", "E545": "Embraer Praetor 500", "E550": "Embraer Praetor 600",
        "E110": "Embraer Bandeirante", "E120": "Embraer Brasilia", "E35L": "Embraer Legacy 600", "C390": "Embraer KC-390",
        "AT43": "ATR 42", "AT45": "ATR 42", "AT46": "ATR 42", "AT72": "ATR 72", "AT75": "ATR 72", "AT76": "ATR 72", "C208": "Cessna Caravan",
        "BE20": "Beechcraft King Air 200", "SR20": "Cirrus SR20", "P06T": "Tecnam P2006T",
    ]

    static func model(_ a: Aircraft) -> String {
        if let m = models[a.type] { return m }
        if a.is747 { return "747" }
        // The network writes the manufacturer in capitals: "ROBINSON R-44 Raven".
        guard !a.description.isEmpty else { return a.type.isEmpty ? "Aircraft" : a.type }
        return a.description.split(separator: " ").map { $0.count > 3 && $0.allSatisfy { $0.isLetter && $0.isUppercase } ? $0.capitalized : String($0) }.joined(separator: " ")
    }

    static func name(_ a: Aircraft) -> String {
        if let airline = Airlines.name(a.callsign) { return "\(airline) \(model(a))" }
        return "\(model(a)) \(a.callsign.isEmpty ? a.registration : a.callsign)"
    }

    static func time(_ s: Double) -> String {
        if s < 55 { return "\(max(5, Int((s / 5).rounded()) * 5)) s" }
        return "\(Int((s / 60).rounded())) min"
    }

    static func title(_ a: Aircraft, _ p: Pass) -> String {
        p.entersIn < 5 ? "\(name(a)) in your window now" : "\(name(a)) in your window in \(time(p.entersIn))"
    }

    static func side(_ azimuth: Double, _ w: SkyWindow) -> String {
        let d = Geo.difference(azimuth, w.heading) / (w.width / 2)
        return d < -0.33 ? "on the left" : d > 0.33 ? "on the right" : "in the middle"
    }

    static func detail(_ a: Aircraft, _ p: Pass, _ w: SkyWindow) -> String {
        let from = side(p.atEntry.azimuth, w), to = side(p.atExit.azimuth, w)
        let entry = Int(p.atEntry.elevation.rounded()), highest = Int(p.highestElevation.rounded())
        let start = "\(p.entersIn < 5 ? "It is" : "Appears") \(from), \(entry)° above the horizon"
        let rise = highest - entry < 3 ? "" : ", rises to \(highest)°"
        let finish = p.ongoing || to == from ? "" : ", and leaves \(to)"
        let lasts = p.ongoing || p.duration < 5 ? "" : " Visible for \(time(p.duration))."
        return "\(start)\(rise)\(finish).\(lasts) Closest point: \(Int(p.closestKm.rounded())) km."
    }

    /// Where to look right now. The side is relative to the width of the view, and the height is counted from the horizon, as in the alerts.
    static func whereToLook(_ s: Sighting, _ w: SkyWindow) -> String {
        let d = Geo.difference(s.azimuth, w.heading), share = abs(d) / (w.width / 2), side = d < 0 ? "left" : "right"
        let place = share < 0.1 ? "Right in the middle" : share > 0.8 ? "At the \(side) edge" : share < 0.4 ? "A little to the \(side)" : "To the \(side)"
        if s.elevation < w.minElevation { return "\(place), \(w.minElevation < 1 ? "below the horizon" : "behind the buildings")" }
        if s.elevation > w.maxElevation { return "\(place), above the window" }
        return "\(place), \(Int(s.elevation.rounded()))° above the horizon"
    }

    /// Which way the aircraft moves in the sky, and when it appears or leaves.
    static func movement(_ a: Aircraft, _ w: SkyWindow) -> String {
        let s = w.sightings(of: a, at: [0, 5])
        guard a.speed != nil, a.track != nil, s.count == 2 else { return "Last position received." }
        let turn = Geo.difference(s[1].azimuth, s[0].azimuth)
        let direction = !w.inSector(s[0]) ? "Outside the area shaded on the map."
            : abs(turn) >= 0.5 ? "Moving \(turn < 0 ? "left" : "right")."
            : s[1].distanceKm < s[0].distanceKm ? "Getting closer." : "Moving away."
        guard let p = w.pass(of: a, horizon: 300) else { return "\(direction) Not expected in your view in the next 5 min." }
        if p.entersIn > 0 { return "\(direction) Appears in \(time(p.entersIn))." }
        return p.ongoing ? direction : "\(direction) Leaves in \(time(p.duration))."
    }

    static func route(_ r: FlightRoute.Lookup) -> String {
        switch r {
        case .searching: "Searching"
        case .found(let route): route.stops.joined(separator: " → ")
        case .unknown: "Not registered"
        case .failed: "The route source did not respond"
        }
    }

    /// Altitude above sea level and, when it matters, how fast it changes.
    static func altitude(_ a: Aircraft) -> String {
        func feet(_ meters: Double) -> String {
            "\(Int((meters / 0.3048 / 100).rounded() * 100).formatted(.number.locale(Locale(identifier: "en_US")))) ft"
        }
        let perMinute = a.verticalRate * 60
        // Below 200 ft a minute it is practically level.
        guard abs(perMinute) >= 200 * 0.3048 else { return feet(a.altitude) }
        return "\(feet(a.altitude)), \(perMinute > 0 ? "climbing" : "descending") \(feet(abs(perMinute)))/min"
    }

    static func speed(_ metersPerSecond: Double) -> String {
        "\(Int((metersPerSecond * 3.6).rounded())) km/h (\(Int((metersPerSecond / 0.514444).rounded())) kt)"
    }

    /// "about 230 a day". Below one a day: "2 times in 3 days".
    static func frequency(_ flights: Int, days: Int) -> String {
        let daily = Double(flights) / Double(days)
        if daily >= 20 { return "about \(Int((daily / 10).rounded()) * 10) a day" }
        if daily >= 1 { return "about \(Int(daily.rounded())) a day" }
        return flights == 0 ? "none in \(days) days" : "\(flights == 1 ? "once" : "\(flights) times") in \(days) days"
    }

    static func rarity(_ flights: Int, days: Int) -> String {
        switch Double(flights) / Double(days) {
        case 40...: "Very common"
        case 10..<40: "Common"
        case 1..<10: "Uncommon"
        default: "Rare"
        }
    }
}
