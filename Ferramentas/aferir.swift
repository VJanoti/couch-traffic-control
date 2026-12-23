import Foundation
// Repassa uma gravação de voos reais e compara regras de aviso sobre os mesmos dados, com e sem a curva para o rumo selecionado e as rotas conhecidas.
// Uso: aferir <pasta> <lat> <lon> <antecedência em s> <rotas.bin>. A pasta tem <segundos>-a.json (adsb.fi) e <segundos>-b.json (adsb.lol), uma dupla a cada 10 s.
// São 36 janelas: 9 pontos em grade de 15 km em volta do ponto dado, cada um olhando para N, L, S e O.
@main struct Aferir {
    struct Previa { var t: Double; var chegada: Double; var hex: String }

    static func main() {
        let a = CommandLine.arguments, pasta = URL(fileURLWithPath: a[1]), p = Ponto(lat: Double(a[2])!, lon: Double(a[3])!)
        var janelas: [Janela] = []
        for dy in [-0.14, 0, 0.14] { for dx in [-0.15, 0, 0.15] { for d in [0.0, 90, 180, 270] {
            var j = Janela(); j.ponto = Ponto(lat: p.lat + dy, lon: p.lon + dx); j.direcao = d; j.abertura = 90
            janelas.append(j)
        } } }
        let horizonte = Double(a[4])!
        let nomes = (try! FileManager.default.contentsOfDirectory(atPath: pasta.path)).filter { $0.hasSuffix(".json") }
        let tempos = Set(nomes.map { Int($0.prefix { $0 != "-" })! }).sorted()
        var soA = 0, soB = 0, ambas = 0
        let quadros: [(Double, [Aviao])] = tempos.map { t in
            let r = ["a", "b"].map { f in (try? Data(contentsOf: pasta.appendingPathComponent("\(t)-\(f).json"))).flatMap(Voos.interpretar) }
            let ia = Set((r[0] ?? []).map(\.id)), ib = Set((r[1] ?? []).map(\.id))
            soA += ia.subtracting(ib).count; soB += ib.subtracting(ia).count; ambas += ia.intersection(ib).count
            return (Double(t - tempos[0]), Voos.juntar(r.compactMap { $0 }))
        }
        let fim = quadros.last!.0
        print("\(quadros.count) leituras em \(Int(fim / 60)) min. Aviões por fonte: nas duas \(ambas), só adsb.fi \(soA), só adsb.lol \(soB)")

        var comCurva = quadros
        for i in quadros.indices.dropFirst() { comCurva[i].1 = Curva.marcar(quadros[i].1, antes: comCurva[i - 1].1, passaram: quadros[i].0 - quadros[i - 1].0) }
        print("Leituras em curva para o rumo selecionado: \(comCurva.flatMap(\.1).filter { $0.curvaPara != nil }.count), de \(Set(comCurva.flatMap(\.1).filter { $0.curvaPara != nil }.map(\.id)).count) aviões")
        let rotas = Rotas(try! Data(contentsOf: URL(fileURLWithPath: a[5])))
        let comRota = comCurva.map { ($0.0, rotas.aplicar($0.1)) }
        let perto = comRota.flatMap(\.1).filter { Geo.distancia($0.ponto, p) < 60_000 }
        print("A menos de 60 km, com rota conhecida: \(perto.filter { $0.rota != nil }.count * 100 / max(1, perto.count))%")
        for (rotulo, quadros) in [("Linha reta", quadros), ("Com a curva", comCurva), ("Com curva e rotas (atual)", comRota)] {
        print("\n\(rotulo)")
        // Entrada real: primeira leitura em que o avião está na vista. Quem já estava no começo não conta.
        let previsoes = quadros.map { (_, av) in janelas.map { j in av.compactMap { x in j.passagem(de: x, horizonte: horizonte).map { Previsto(aviao: x, passagem: $0) } } } }
        var reais: [String: Double] = [:]
        for (q, porJanela) in zip(quadros, previsoes) { for (n, ps) in porJanela.enumerated() { for x in ps where x.passagem.entra < 5 {
            let k = "\(x.id)/\(n)"; if reais[k] == nil { reais[k] = q.0 }
        } } }
        let regras: [(String, Int, Double?)] = [("1 leitura", 1, nil), ("2 leituras (atual)", 2, nil), ("3 leituras", 3, nil)]
        print("regra | avisos antecipados | confirmados | passagens avisadas antes | antecedência mediana")
        for (nome, c, curva) in regras {
            var vigias = janelas.map { _ in Vigia(confirmacoes: c, curvaMaxima: curva) }, previas: [String: Previa] = [:]
            for (q, porJanela) in zip(quadros, previsoes) { for (n, ps) in porJanela.enumerated() {
                for x in vigias[n].avaliar(ps, em: Date(timeIntervalSince1970: q.0)) where x.passagem.entra >= 5 {
                    previas["\(x.id)/\(n)"] = Previa(t: q.0, chegada: q.0 + x.passagem.entra, hex: x.id)
                }
            } }
            // Confirmado: entrou até 2 min depois da hora prevista. Prazo que passa do fim da gravação fica de fora.
            let vencidas = previas.filter { reais[$0.key] != nil || $0.value.chegada + 120 < fim }
            let certas = vencidas.filter { k, v in reais[k].map { $0 >= v.t && $0 <= v.chegada + 120 } ?? false }
            // Passagens nos primeiros 60 s não dão tempo a nenhuma regra.
            let alvo = reais.filter { $0.value >= 60 }
            let antes = alvo.compactMap { k, t in previas[k].map { t - $0.t } }.filter { $0 > 0 }.sorted()
            let pct = vencidas.isEmpty ? 0 : certas.count * 100 / vencidas.count
            print("\(nome) | \(vencidas.count) | \(certas.count) (\(pct)%) | \(antes.count) de \(alvo.count) | \(antes.isEmpty ? 0 : Int(antes[antes.count / 2])) s")
        }
        print("Aviões que passaram: \(Set(reais.keys.map { $0.prefix { $0 != "/" } }).count)")
        }
    }
}
