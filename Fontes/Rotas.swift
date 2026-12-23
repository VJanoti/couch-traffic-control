import Foundation

struct Posicao: Equatable {
    var ponto: Ponto
    var altitude: Double
}

/// Caminhos que outros aviões fizeram em volta de São Paulo, tirados do histórico do adsb.lol (licença ODbL).
/// Prevê para onde um avião vai pelo que fizeram os que passaram no mesmo lugar, rumo e altitude.
struct Rotas {
    /// Segundos entre um ponto e o seguinte, no arquivo e na previsão.
    static let passo = 10.0
    static let centro = Ponto(lat: -23.55, lon: -46.63)
    private static let kmLat = 111.195, kmLon = 111.195 * cos(Geo.rad(centro.lat))
    private static let celula = 2.0

    // Um valor por ponto; trajetos em sequência. Posição em km a partir do centro, altitude em metros.
    private var x: [Double] = [], y: [Double] = [], z: [Double] = [], rumo: [Double] = [], vel: [Double] = []
    /// Índice do último ponto do trajeto.
    private var fim: [Int] = []
    private var grade: [Int: [Int]] = [:]

    var pontos: Int { x.count }

    /// Arquivo: trios de Int16 (leste e norte em dezenas de metros, altitude em metros); um trio de -32768 separa os trajetos.
    init(_ dados: Data) {
        let v = dados.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        var inicio = 0
        func fechar(_ s: inout Rotas) {
            let n = s.x.count
            guard n - inicio > 1 else { return }
            for i in inicio..<n {
                let a = max(inicio, i - 1), b = min(n - 1, i + 1)
                let dx = s.x[b] - s.x[a], dy = s.y[b] - s.y[a]
                s.rumo.append(Geo.normalizar(Geo.graus(atan2(dx, dy))))
                s.vel.append(hypot(dx, dy) * 1000 / (Double(b - a) * Self.passo))
                s.fim.append(n - 1)
                s.grade[Self.chave(s.x[i], s.y[i]), default: []].append(i)
            }
            inicio = n
        }
        for i in stride(from: 0, to: v.count - 2, by: 3) {
            if v[i] == .min { fechar(&self); continue }
            x.append(Double(v[i]) / 100); y.append(Double(v[i + 1]) / 100); z.append(Double(v[i + 2]))
        }
        fechar(&self)
    }

    static func doApp() -> Rotas? {
        Bundle.main.url(forResource: "rotas", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }.map(Rotas.init)
    }

    private static func chave(_ x: Double, _ y: Double) -> Int { Int((x / celula).rounded(.down)) * 10_000 + Int((y / celula).rounded(.down)) }

    /// Dá uma rota a cada avião que não está numa curva já conhecida: nesse caso a curva acerta mais.
    func aplicar(_ avioes: [Aviao]) -> [Aviao] {
        avioes.map { var a = $0; if a.curvaPara == nil { a.rota = prever(a) }; return a }
    }

    /// Posições de 10 em 10 segundos a partir da transmissão, por cinco minutos. Nil quando menos de três aviões passaram por ali.
    func prever(_ a: Aviao) -> [Posicao]? {
        guard let v = a.velocidade, v > 40, let r = a.rumo else { return nil }
        let px = (a.ponto.lon - Self.centro.lon) * Self.kmLon, py = (a.ponto.lat - Self.centro.lat) * Self.kmLat
        guard abs(px) < 150, abs(py) < 150 else { return nil }
        // O ponto mais parecido de cada trajeto.
        var melhores: [Int: (nota: Double, i: Int)] = [:]
        for cx in -1...1 { for cy in -1...1 {
            for i in grade[Self.chave(px + Double(cx) * Self.celula, py + Double(cy) * Self.celula)] ?? [] where fim[i] - i >= 6 {
                let d = hypot(x[i] - px, y[i] - py), dz = abs(z[i] - a.altitude), dr = abs(Geo.diferenca(rumo[i], r))
                guard d < 2, dr < 12, dz < 450, abs(vel[i] / v - 1) < 0.35 else { continue }
                let nota = d + dr / 5 + dz / 300
                if nota < melhores[fim[i]]?.nota ?? .infinity { melhores[fim[i]] = (nota, i) }
            }
        } }
        let escolhidos = melhores.values.sorted { ($0.nota, $0.i) < ($1.nota, $1.i) }.prefix(7).map(\.i)
        guard escolhidos.count >= 3 else { return nil }
        let caminhos = escolhidos.map { deslocamento(de: $0, velocidade: v) }
        // Fica com o caminho mais próximo de todos os outros, em vez da média, que cairia no meio de uma bifurcação.
        let notas = caminhos.map { c in caminhos.reduce(0) { s, o in s + [6, 12, 18].reduce(0) { $0 + hypot(c[$1].x - o[$1].x, c[$1].y - o[$1].y) } } }
        let c = caminhos[notas.indices.min { notas[$0] < notas[$1] }!]
        return c.map { Posicao(ponto: Ponto(lat: a.ponto.lat + $0.y / Self.kmLat, lon: a.ponto.lon + $0.x / Self.kmLon), altitude: max(0, a.altitude + $0.z)) }
    }

    /// Quanto o avião que passou no ponto `i` andou depois, no ritmo de um avião a `v` m/s.
    private func deslocamento(de i: Int, velocidade v: Double) -> [(x: Double, y: Double, z: Double)] {
        let u = fim[i], ritmo = v / vel[i]
        return (0...30).map { n in
            let q = Double(i) + Double(n) * ritmo
            if q >= Double(u) {
                // Fim do trajeto: perto do chão pousou; no alto saiu da área e segue reto.
                let resto = z[u] < 1500 ? 0 : q - Double(u)
                return (x[u] + (x[u] - x[u - 1]) * resto - x[i], y[u] + (y[u] - y[u - 1]) * resto - y[i], z[u] - z[i])
            }
            let k = Int(q), f = q - Double(k)
            return (x[k] + (x[k + 1] - x[k]) * f - x[i], y[k] + (y[k + 1] - y[k]) * f - y[i], z[k] + (z[k + 1] - z[k]) * f - z[i])
        }
    }
}
