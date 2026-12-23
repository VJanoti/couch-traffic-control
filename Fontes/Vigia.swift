import Foundation

struct Previsto: Identifiable {
    var aviao: Aviao
    var passagem: Passagem
    var id: String { aviao.id }
}

/// Decide quando avisar: uma vez quando a passagem está prevista e outra quando o avião entra na vista.
struct Vigia {
    /// Leituras seguidas que precisam prever a passagem antes do primeiro aviso. Filtra aviões no meio de uma curva.
    var confirmacoes = 2

    /// Graus de mudança de rumo entre leituras a partir dos quais a contagem recomeça. Nil ignora curvas.
    var curvaMaxima: Double?

    private struct Estado { var seguidas = 0; var rumo: Double?; var previa: Date?; var agora: Date?; var visto = Date.distantPast }
    private var estados: [String: Estado] = [:]

    init(confirmacoes: Int = 2, curvaMaxima: Double? = nil) { self.confirmacoes = confirmacoes; self.curvaMaxima = curvaMaxima }

    mutating func avaliar(_ previstos: [Previsto], em agora: Date) -> [Previsto] {
        estados = estados.filter { agora.timeIntervalSince($0.value.visto) < 1800 }
        let ids = Set(previstos.map(\.id))
        for k in estados.keys where !ids.contains(k) { estados[k]!.seguidas = 0 }
        return previstos.filter { p in
            var e = estados[p.id] ?? Estado()
            defer { estados[p.id] = e }
            e.visto = agora
            if let c = curvaMaxima, let r = p.aviao.rumo, let antes = e.rumo, abs(Geo.diferenca(r, antes)) > c { e.seguidas = 0 }
            e.rumo = p.aviao.rumo
            e.seguidas += 1
            if e.agora != nil { return false }
            if p.passagem.entra < 5 { e.agora = agora; return true }
            guard e.previa == nil, e.seguidas >= confirmacoes else { return false }
            e.previa = agora
            return true
        }
    }
}
