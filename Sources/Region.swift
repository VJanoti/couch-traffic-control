import Foundation

/// Extra data for an area: the routes aircraft fly there and how often each model and airline shows up.
/// It is optional. Anywhere else the app predicts turns and straight lines, and shows no frequencies.
struct Region: Decodable, Equatable {
    /// How far from the center, in km, the data still helps.
    static let reach = 100.0

    var name: String
    var center: Coordinate
    /// For example "Dec 19 to 21, 2026".
    var period: String
    var days: Int
    /// Flights that came this close to the center were counted.
    var radiusKm: Int
    /// Flights by aircraft type code. The empty code is for flights whose type the network did not know.
    var models: [String: Int]
    /// Flights by airline code and aircraft type code.
    var airlines: [String: [String: Int]]

    /// Folder with `region.json` and `routes.bin`.
    var folder: URL?
    private enum CodingKeys: CodingKey { case name, center, period, days, radiusKm, models, airlines }

    static func load(_ folder: URL) -> Region? {
        guard let d = try? Data(contentsOf: folder.appending(path: "region.json")), var r = try? JSONDecoder().decode(Region.self, from: d) else { return nil }
        r.folder = folder
        return r
    }

    /// Every region that ships with the app.
    static let all: [Region] = {
        guard let u = Bundle.main.url(forResource: "Regions", withExtension: nil) else { return [] }
        return ((try? FileManager.default.contentsOfDirectory(at: u, includingPropertiesForKeys: nil)) ?? []).compactMap(load).sorted { $0.name < $1.name }
    }()

    static func around(_ c: Coordinate, in regions: [Region] = all) -> Region? {
        regions.map { ($0, Geo.distance(c, $0.center)) }.filter { $0.1 <= reach * 1000 }.min { $0.1 < $1.1 }?.0
    }

    func routes() -> Routes? {
        folder.flatMap { try? Data(contentsOf: $0.appending(path: "routes.bin")) }.map { Routes($0, center: center) }
    }

    func flights(_ m: AircraftModel) -> Int { m.codes.reduce(0) { $0 + (models[$1] ?? 0) } }

    struct Traffic: Equatable { var flights = 0; var models: [String] = [] }

    /// Flights per airline name, with the models it flew here, most seen first.
    func traffic() -> [String: Traffic] {
        var types: [String: [String: Int]] = [:]
        for (code, t) in airlines { if let name = Airlines.names[code] { types[name, default: [:]].merge(t, uniquingKeysWith: +) } }
        return types.mapValues { t in
            var byModel: [String: Int] = [:]
            for (code, n) in t { if let m = Catalog.model(code) { byModel[m.id, default: 0] += n } }
            return Traffic(flights: t.values.reduce(0, +), models: byModel.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key))
        }
    }
}
