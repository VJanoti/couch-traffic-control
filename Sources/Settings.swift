import Foundation

struct Settings: Codable, Equatable {
    var window = SkyWindow()
    /// `id` of the catalog models that trigger an alert.
    var models: Set<String> = ["747", "A380"]
    /// Names of the airlines that trigger an alert, whatever the model.
    var airlines: Set<String> = []
    /// To calibrate the window without waiting for a 747.
    var alertAll = false
    var minutesBefore = 5
    /// Feet above sea level. Nil alerts at any altitude, and is what settings saved before this option read as.
    var maxAltitudeFeet: Double?

    func wants(_ a: Aircraft) -> Bool {
        alertAll || Catalog.model(a.type).map { models.contains($0.id) } ?? false
            || Airlines.name(a.callsign).map(airlines.contains) ?? false
    }

    /// What counts is the altitude on entering the view, not the current one.
    func allows(_ p: Pass) -> Bool { maxAltitudeFeet.map { p.entryAltitude < $0 * 0.3048 } ?? true }
}

extension Settings {
    /// What the app saved before December 23, 2026, when its code was in Portuguese.
    private struct Legacy: Decodable {
        struct Window: Decodable { var ponto: Coordinate?; var direcao, abertura, elevacaoMinima, elevacaoMaxima, altitude, alcanceKm: Double }
        var janela: Window
        var avisarTodos: Bool
        var antecedenciaMin: Int
        var modelos, companhias: Set<String>?
        // The first version only knew these two.
        var avisar747, avisarA380: Bool?
    }

    init?(legacy data: Data) {
        guard let l = try? JSONDecoder().decode(Legacy.self, from: data) else { return nil }
        let w = l.janela
        window = SkyWindow(location: w.ponto, heading: w.direcao, width: w.abertura, minElevation: w.elevacaoMinima,
                           maxElevation: w.elevacaoMaxima, altitude: w.altitude, rangeKm: w.alcanceKm)
        alertAll = l.avisarTodos
        minutesBefore = l.antecedenciaMin
        airlines = l.companhias ?? []
        models = l.modelos ?? Set((l.avisar747 ?? true ? ["747"] : []) + (l.avisarA380 ?? true ? ["A380"] : []))
    }
}
