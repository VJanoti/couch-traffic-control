import Foundation

/// A model you can choose, with what it takes to draw it. Measurements in meters.
struct AircraftModel: Identifiable {
    enum Size: String, CaseIterable { case large = "Large", medium = "Medium", small = "Small" }
    enum Body { case regular, hump, twoDecks }
    enum Tip { case straight, folded, split, raked }
    enum Engine { case jet, propeller, noseProp, tailMounted }

    /// Saved in the settings, so it cannot change.
    var id: String
    var name: String
    var size: Size
    /// Codes the network uses for the versions of this model.
    var codes: [String]
    var summary: String
    /// Version the measurements refer to.
    var version: String
    var length: Double
    var wingspan: Double

    var body = Body.regular
    var bodyWidth: Double
    var bodyHeight: Double
    /// Where the wing starts, as a fraction of the length from the nose.
    var wingStart: Double
    var rootChord: Double
    var tipChord: Double
    /// Degrees the leading edge of the wing points back.
    var sweep: Double
    var tip = Tip.straight
    var highWing = false
    var engine = Engine.jet
    /// Distance from each engine to the middle of the aircraft, as a fraction of half the wingspan.
    var engines: [Double]
    var engineDiameter: Double
    var engineLength: Double
    /// Height of the tail above the body.
    var fin: Double
    var tTail = false
    /// The step at the base of the tail that gives the 737 away.
    var finStep = false
}

enum Catalog {
    static let models: [AircraftModel] = [
        AircraftModel(id: "747", name: "Boeing 747", size: .large, codes: ["B741", "B742", "B743", "B744", "B748", "B74D", "B74R", "B74S", "BLCF"],
                      summary: "Four engines and the hump of the upper deck at the front.",
                      version: "747-8", length: 76.3, wingspan: 68.4, body: .hump, bodyWidth: 6.5, bodyHeight: 7.8, wingStart: 0.29, rootChord: 16, tipChord: 3.6,
                      sweep: 40, tip: .raked, engines: [0.34, 0.61], engineDiameter: 3.1, engineLength: 5.8, fin: 9.8),
        AircraftModel(id: "A380", name: "Airbus A380", size: .large, codes: ["A388", "A389", "A38F"],
                      summary: "The largest passenger aircraft in the world. Four engines and two full decks.",
                      version: "A380-800", length: 72.7, wingspan: 79.8, body: .twoDecks, bodyWidth: 7.1, bodyHeight: 8.4, wingStart: 0.27, rootChord: 19, tipChord: 4,
                      sweep: 37, engines: [0.37, 0.64], engineDiameter: 3.7, engineLength: 6, fin: 13.5),
        AircraftModel(id: "777", name: "Boeing 777", size: .large, codes: ["B772", "B77L", "B773", "B77W", "B778", "B779"],
                      summary: "Two huge engines, a long body and a tail that ends flat like a blade.",
                      version: "777-300ER", length: 73.9, wingspan: 64.8, bodyWidth: 6.2, bodyHeight: 6.2, wingStart: 0.33, rootChord: 14, tipChord: 2.8,
                      sweep: 34, tip: .raked, engines: [0.3], engineDiameter: 4, engineLength: 7, fin: 9.4),
        AircraftModel(id: "A350", name: "Airbus A350", size: .large, codes: ["A359", "A35K"],
                      summary: "Two engines, wingtips that curve up and a black mask around the cockpit windows.",
                      version: "A350-900", length: 66.8, wingspan: 64.8, bodyWidth: 6, bodyHeight: 6.1, wingStart: 0.31, rootChord: 13, tipChord: 2.6,
                      sweep: 35, tip: .raked, engines: [0.32], engineDiameter: 3.7, engineLength: 6, fin: 9.2),
        AircraftModel(id: "787", name: "Boeing 787", size: .large, codes: ["B788", "B789", "B78X"],
                      summary: "Two engines with a serrated rear edge and slender wings that bend up in flight.",
                      version: "787-9", length: 62.8, wingspan: 60.1, bodyWidth: 5.8, bodyHeight: 5.9, wingStart: 0.31, rootChord: 12, tipChord: 2.2,
                      sweep: 35, tip: .raked, engines: [0.33], engineDiameter: 3.4, engineLength: 5.6, fin: 9),
        AircraftModel(id: "A340", name: "Airbus A340", size: .large, codes: ["A342", "A343", "A345", "A346"],
                      summary: "Four small engines under long wings, on a body as slim as the A330.",
                      version: "A340-300", length: 63.7, wingspan: 60.3, bodyWidth: 5.6, bodyHeight: 5.6, wingStart: 0.32, rootChord: 11, tipChord: 2.6,
                      sweep: 32, tip: .folded, engines: [0.31, 0.63], engineDiameter: 2.4, engineLength: 4.8, fin: 8.6),
        AircraftModel(id: "A330", name: "Airbus A330", size: .large, codes: ["A332", "A333"],
                      summary: "Two engines and long wings with folded tips.",
                      version: "A330-200", length: 58.8, wingspan: 60.3, bodyWidth: 5.6, bodyHeight: 5.6, wingStart: 0.3, rootChord: 11, tipChord: 2.6,
                      sweep: 32, tip: .folded, engines: [0.31], engineDiameter: 3, engineLength: 6, fin: 8.9),
        AircraftModel(id: "A330neo", name: "Airbus A330neo", size: .large, codes: ["A338", "A339"],
                      summary: "The A330 with bigger engines and wingtips in one continuous curve.",
                      version: "A330-900", length: 63.7, wingspan: 64, bodyWidth: 5.6, bodyHeight: 5.6, wingStart: 0.32, rootChord: 11, tipChord: 2.4,
                      sweep: 32, tip: .raked, engines: [0.29], engineDiameter: 3.5, engineLength: 6, fin: 8.7),
        AircraftModel(id: "767", name: "Boeing 767", size: .large, codes: ["B762", "B763", "B764"],
                      summary: "Two engines and a slimmer body than the other large aircraft. Many of them carry cargo.",
                      version: "767-300ER", length: 54.9, wingspan: 47.6, bodyWidth: 5, bodyHeight: 5.4, wingStart: 0.3, rootChord: 9.5, tipChord: 2.3,
                      sweep: 34, engines: [0.33], engineDiameter: 2.9, engineLength: 5.6, fin: 8),
        AircraftModel(id: "A300", name: "Airbus A300", size: .large, codes: ["A30B", "A306"],
                      summary: "Two engines and a wide, short body. The ones still flying mostly carry cargo.",
                      version: "A300-600", length: 54.1, wingspan: 44.8, bodyWidth: 5.6, bodyHeight: 5.6, wingStart: 0.31, rootChord: 9.8, tipChord: 2.6,
                      sweep: 30, engines: [0.35], engineDiameter: 2.8, engineLength: 5.6, fin: 8.6),

        AircraftModel(id: "757", name: "Boeing 757", size: .medium, codes: ["B752", "B753"],
                      summary: "Long, thin body on tall landing gear, with two big engines for its size.",
                      version: "757-200", length: 47.3, wingspan: 38, bodyWidth: 3.8, bodyHeight: 4, wingStart: 0.33, rootChord: 8.2, tipChord: 1.7,
                      sweep: 27, engines: [0.34], engineDiameter: 2.7, engineLength: 5, fin: 7),
        AircraftModel(id: "A321", name: "Airbus A321", size: .medium, codes: ["A321", "A21N"],
                      summary: "The stretched A320: same wings, longer body.",
                      version: "A321", length: 44.5, wingspan: 35.8, bodyWidth: 3.95, bodyHeight: 4.1, wingStart: 0.36, rootChord: 6.8, tipChord: 1.6,
                      sweep: 27, tip: .folded, engines: [0.32], engineDiameter: 2.4, engineLength: 4.4, fin: 5.9),
        AircraftModel(id: "A320", name: "Airbus A320", size: .medium, codes: ["A320", "A20N"],
                      summary: "Two engines and a rounded nose. The tail rises straight from the body, without the step of the 737.",
                      version: "A320", length: 37.6, wingspan: 35.8, bodyWidth: 3.95, bodyHeight: 4.1, wingStart: 0.32, rootChord: 6.8, tipChord: 1.6,
                      sweep: 27, tip: .folded, engines: [0.32], engineDiameter: 2.4, engineLength: 4.4, fin: 5.9),
        AircraftModel(id: "A319", name: "Airbus A319", size: .medium, codes: ["A319", "A19N"],
                      summary: "The shortened A320: same wings, shorter body.",
                      version: "A319", length: 33.8, wingspan: 35.8, bodyWidth: 3.95, bodyHeight: 4.1, wingStart: 0.3, rootChord: 6.8, tipChord: 1.6,
                      sweep: 27, tip: .folded, engines: [0.32], engineDiameter: 2.4, engineLength: 4.4, fin: 5.9),
        AircraftModel(id: "737", name: "Boeing 737", size: .medium, codes: ["B733", "B734", "B735", "B736", "B737", "B738", "B739"],
                      summary: "Two engines close to the ground, a pointed nose and a step at the base of the tail.",
                      version: "737-800", length: 39.5, wingspan: 35.8, bodyWidth: 3.8, bodyHeight: 4, wingStart: 0.33, rootChord: 7.2, tipChord: 1.5,
                      sweep: 28, tip: .folded, engines: [0.27], engineDiameter: 2.1, engineLength: 4.2, fin: 6.8, finStep: true),
        AircraftModel(id: "737 MAX", name: "Boeing 737 MAX", size: .medium, codes: ["B37M", "B38M", "B39M", "B3XM"],
                      summary: "The 737 with bigger engines and wingtips split in two.",
                      version: "737 MAX 8", length: 39.5, wingspan: 35.9, bodyWidth: 3.8, bodyHeight: 4, wingStart: 0.33, rootChord: 7.2, tipChord: 1.5,
                      sweep: 28, tip: .split, engines: [0.27], engineDiameter: 2.5, engineLength: 4.4, fin: 6.8, finStep: true),
        AircraftModel(id: "A220", name: "Airbus A220", size: .medium, codes: ["BCS1", "BCS3"],
                      summary: "Two big engines on a slim body, with a pointed tail and tips that curve up.",
                      version: "A220-300", length: 38.7, wingspan: 35.1, bodyWidth: 3.5, bodyHeight: 3.7, wingStart: 0.34, rootChord: 6.4, tipChord: 1.3,
                      sweep: 27, tip: .raked, engines: [0.29], engineDiameter: 2.4, engineLength: 4, fin: 6),
        AircraftModel(id: "195-E2", name: "Embraer E2", size: .medium, codes: ["E290", "E295"],
                      summary: "Big engines for its size and slender wings, without folded tips.",
                      version: "E195-E2", length: 41.5, wingspan: 35.1, bodyWidth: 3, bodyHeight: 3.4, wingStart: 0.35, rootChord: 6, tipChord: 1.2,
                      sweep: 27, tip: .raked, engines: [0.28], engineDiameter: 2.3, engineLength: 3.9, fin: 5.6),
        AircraftModel(id: "E190/195", name: "Embraer 190 and 195", size: .medium, codes: ["E190", "E195"],
                      summary: "Slim body, two engines under the wings and folded wingtips.",
                      version: "E195", length: 38.7, wingspan: 28.7, bodyWidth: 3, bodyHeight: 3.4, wingStart: 0.35, rootChord: 5.6, tipChord: 1.4,
                      sweep: 26, tip: .folded, engines: [0.32], engineDiameter: 1.8, engineLength: 3.8, fin: 5.4),
        AircraftModel(id: "E170/175", name: "Embraer 170 and 175", size: .medium, codes: ["E170", "E75L", "E75S"],
                      summary: "The shorter sibling of the Embraer 190. A regular on short flights in the US and Europe.",
                      version: "E175", length: 31.7, wingspan: 26, bodyWidth: 3, bodyHeight: 3.4, wingStart: 0.33, rootChord: 5.2, tipChord: 1.4,
                      sweep: 26, tip: .folded, engines: [0.33], engineDiameter: 1.6, engineLength: 3.4, fin: 5.2),
        AircraftModel(id: "CRJ", name: "Bombardier CRJ", size: .medium, codes: ["CRJ1", "CRJ2", "CRJ7", "CRJ9", "CRJX"],
                      summary: "Long, thin body, two engines at the back and a T-tail.",
                      version: "CRJ900", length: 36.2, wingspan: 24.9, bodyWidth: 2.7, bodyHeight: 2.7, wingStart: 0.41, rootChord: 5, tipChord: 1.2,
                      sweep: 27, tip: .folded, engine: .tailMounted, engines: [], engineDiameter: 1.6, engineLength: 4, fin: 4.2, tTail: true),

        AircraftModel(id: "E145", name: "Embraer 135 and 145", size: .small, codes: ["E135", "E145", "E45X"],
                      summary: "Pencil-thin body with a pointed nose, two engines at the back and a T-tail.",
                      version: "ERJ145", length: 29.9, wingspan: 20, bodyWidth: 2.3, bodyHeight: 2.3, wingStart: 0.42, rootChord: 4.2, tipChord: 1.1,
                      sweep: 23, engine: .tailMounted, engines: [], engineDiameter: 1.5, engineLength: 3.8, fin: 3.6, tTail: true),
        AircraftModel(id: "Dash 8", name: "Dash 8", size: .small, codes: ["DH8A", "DH8B", "DH8C", "DH8D"],
                      summary: "Two propellers, wing on top of the body and a T-tail. Longer and thinner than the ATR.",
                      version: "Dash 8 Q400", length: 32.8, wingspan: 28.4, bodyWidth: 2.7, bodyHeight: 2.7, wingStart: 0.42, rootChord: 2.9, tipChord: 1.4,
                      sweep: 2, highWing: true, engine: .propeller, engines: [0.31], engineDiameter: 1.2, engineLength: 5, fin: 4.2, tTail: true),
        AircraftModel(id: "ATR", name: "ATR 42 and 72", size: .small, codes: ["AT43", "AT45", "AT46", "AT72", "AT73", "AT75", "AT76"],
                      summary: "Two propellers, wing on top of the body and a T-tail.",
                      version: "ATR 72-600", length: 27.2, wingspan: 27.1, bodyWidth: 2.9, bodyHeight: 2.8, wingStart: 0.42, rootChord: 2.7, tipChord: 1.5,
                      sweep: 2, highWing: true, engine: .propeller, engines: [0.3], engineDiameter: 1.1, engineLength: 4.2, fin: 4.3, tTail: true),
        AircraftModel(id: "Phenom 300", name: "Embraer Phenom 300", size: .small, codes: ["E55P"],
                      summary: "Business jet. Two engines at the back and a T-tail.",
                      version: "Phenom 300", length: 15.6, wingspan: 15.9, bodyWidth: 1.7, bodyHeight: 1.8, wingStart: 0.42, rootChord: 3, tipChord: 0.9,
                      sweep: 25, tip: .folded, engine: .tailMounted, engines: [], engineDiameter: 1, engineLength: 2.6, fin: 2.6, tTail: true),
        AircraftModel(id: "Phenom 100", name: "Embraer Phenom 100", size: .small, codes: ["E50P"],
                      summary: "Looks like the Phenom 300, but shorter and with almost straight wings.",
                      version: "Phenom 100", length: 12.8, wingspan: 12.3, bodyWidth: 1.6, bodyHeight: 1.7, wingStart: 0.42, rootChord: 2.3, tipChord: 0.9,
                      sweep: 5, engine: .tailMounted, engines: [], engineDiameter: 0.9, engineLength: 2.1, fin: 2.2, tTail: true),
        AircraftModel(id: "King Air", name: "King Air 200 and 350", size: .small, codes: ["BE20", "BE30", "B350"],
                      summary: "Business turboprop. Two propellers, wing under the body and a T-tail.",
                      version: "King Air 200", length: 13.4, wingspan: 16.6, bodyWidth: 1.5, bodyHeight: 1.7, wingStart: 0.34, rootChord: 2.3, tipChord: 0.9,
                      sweep: 4, engine: .propeller, engines: [0.31], engineDiameter: 0.8, engineLength: 2.9, fin: 2.4, tTail: true),
        AircraftModel(id: "Caravan", name: "Cessna Caravan", size: .small, codes: ["C208"],
                      summary: "One propeller on the nose, wing on top of the body and fixed wheels.",
                      version: "Caravan 208", length: 11.5, wingspan: 15.9, bodyWidth: 1.6, bodyHeight: 1.7, wingStart: 0.3, rootChord: 2, tipChord: 1.2,
                      sweep: 2, highWing: true, engine: .noseProp, engines: [], engineDiameter: 0, engineLength: 0, fin: 2.1),
    ]

    private static let byCode = Dictionary(uniqueKeysWithValues: models.flatMap { m in m.codes.map { ($0, m) } })

    static func model(_ code: String) -> AircraftModel? { byCode[code] }
}
