import Foundation

struct Ponto: Codable, Equatable {
    var lat: Double
    var lon: Double
}

/// O pedaço de céu que a janela enxerga.
struct Janela: Codable, Equatable {
    var ponto: Ponto?
    /// Azimute do meio da vista, em graus a partir do norte.
    var direcao: Double = 0
    /// Largura horizontal da vista, em graus.
    var abertura: Double = 100
    /// Abaixo deste ângulo, prédios e morros tampam o céu.
    var elevacaoMinima: Double = 10
    /// Acima deste ângulo, o batente ou a laje tampam o céu.
    var elevacaoMaxima: Double = 70
    /// Altitude da janela acima do nível do mar, em metros.
    var altitude: Double = 780
    /// Distância máxima em que ainda vale a pena olhar, em km.
    var alcanceKm: Double = 30
}

struct Aviao: Identifiable, Equatable {
    var id: String
    var voo: String
    var matricula: String
    var tipo: String
    var ponto: Ponto
    /// Metros acima do nível do mar.
    var altitude: Double
    /// Metros por segundo. Nil quando o avião não transmitiu.
    var velocidade: Double?
    var rumo: Double?
    var razaoVertical: Double
    /// Segundos desde que esta posição foi transmitida.
    var idade: Double
    /// Nome do modelo como a rede escreve, por exemplo "AIRBUS A-320".
    var descricao = ""
    /// Rumo ajustado no piloto automático, a partir do norte verdadeiro. Nil quando o avião segue a rota programada, que ignora este ajuste.
    var rumoSelecionado: Double?
    /// Rumo em que a curva de agora deve terminar.
    var curvaPara: Double?
    /// Caminho de quem já passou por aqui, de 10 em 10 segundos. Nil quando não há rota conhecida.
    var rota: [Posicao]?

    var ehJumbo: Bool { tipo.hasPrefix("B74") || tipo == "BLCF" }
    var ehA380: Bool { tipo.hasPrefix("A38") }
}

struct Visada: Equatable {
    var azimute: Double
    var elevacao: Double
    var distanciaKm: Double
}

struct Passagem: Equatable {
    /// Segundos até entrar na vista. Zero quando já está nela.
    var entra: Double
    var duracao: Double
    /// Verdadeiro quando o avião continua visível no fim do período calculado.
    var continua: Bool
    var naEntrada: Visada
    var naSaida: Visada
    var menorDistanciaKm: Double
    var maiorElevacao: Double
}

enum Geo {
    static let raioTerra = 6_371_000.0
    /// A refração do ar curva a luz e equivale a uma Terra 7/6 maior.
    static let raioOptico = raioTerra * 7 / 6

    static func rad(_ g: Double) -> Double { g * .pi / 180 }
    static func graus(_ r: Double) -> Double { r * 180 / .pi }

    static func normalizar(_ g: Double) -> Double {
        let r = g.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    /// Diferença entre dois azimutes, de -180 a 180. Positiva quando `a` está à direita de `b`.
    static func diferenca(_ a: Double, _ b: Double) -> Double {
        let d = normalizar(a - b)
        return d > 180 ? d - 360 : d
    }

    static func distancia(_ a: Ponto, _ b: Ponto) -> Double {
        let dLat = rad(b.lat - a.lat), dLon = rad(b.lon - a.lon)
        let h = pow(sin(dLat / 2), 2) + cos(rad(a.lat)) * cos(rad(b.lat)) * pow(sin(dLon / 2), 2)
        return 2 * raioTerra * asin(min(1, sqrt(h)))
    }

    static func azimute(de a: Ponto, para b: Ponto) -> Double {
        let dLon = rad(b.lon - a.lon)
        let y = sin(dLon) * cos(rad(b.lat))
        let x = cos(rad(a.lat)) * sin(rad(b.lat)) - sin(rad(a.lat)) * cos(rad(b.lat)) * cos(dLon)
        return normalizar(graus(atan2(y, x)))
    }

    static func destino(_ p: Ponto, rumo: Double, metros: Double) -> Ponto {
        let d = metros / raioTerra, r = rad(rumo), lat = rad(p.lat)
        let lat2 = asin(sin(lat) * cos(d) + cos(lat) * sin(d) * cos(r))
        let lon2 = rad(p.lon) + atan2(sin(r) * sin(d) * cos(lat), cos(d) - sin(lat) * sin(lat2))
        return Ponto(lat: graus(lat2), lon: graus(lon2))
    }

    static func visada(de p: Ponto, altitude: Double, para alvo: Ponto, altitudeAlvo: Double) -> Visada {
        let d = distancia(p, alvo)
        let desnivel = altitudeAlvo - altitude - d * d / (2 * raioOptico)
        return Visada(azimute: azimute(de: p, para: alvo),
                      elevacao: graus(atan2(desnivel, max(d, 1))),
                      distanciaKm: sqrt(d * d + desnivel * desnivel) / 1000)
    }
}

/// Caminho previsto: a rota conhecida, quando existe; senão, curva até `curvaPara`; senão, linha reta.
struct Trajeto {
    private var ponto: Ponto, rumo: Double, t = 0.0
    private var altitude: Double, razao: Double
    private let velocidade: Double, alvo: Double, giro: Double, rota: [Posicao]

    init?(_ a: Aviao) {
        guard let v = a.velocidade, let r = a.rumo else { return nil }
        velocidade = v; altitude = a.altitude; razao = a.razaoVertical; rota = a.rota ?? []
        if rota.count > 1 {
            // Depois do fim da rota, segue reto a partir dela.
            let u = rota[rota.count - 1], w = rota[rota.count - 2]
            ponto = u.ponto; altitude = u.altitude; razao = 0; t = Double(rota.count - 1) * Rotas.passo
            rumo = u.ponto == w.ponto ? r : Geo.azimute(de: w.ponto, para: u.ponto); alvo = rumo
        } else {
            ponto = a.ponto; rumo = r; alvo = a.curvaPara ?? r
        }
        // Graus por segundo numa curva com 25° de inclinação, a usual em jatos.
        giro = Geo.graus(9.81 * tan(Geo.rad(25)) / max(v, 40))
    }

    /// Posição `s` segundos depois da transmissão. `s` precisa crescer a cada chamada.
    mutating func ate(_ s: Double) -> Posicao {
        let q = s / Rotas.passo, k = Int(q)
        if k + 1 < rota.count {
            let a = rota[k], b = rota[k + 1], f = q - Double(k)
            return Posicao(ponto: Ponto(lat: a.ponto.lat + (b.ponto.lat - a.ponto.lat) * f, lon: a.ponto.lon + (b.ponto.lon - a.ponto.lon) * f),
                           altitude: a.altitude + (b.altitude - a.altitude) * f)
        }
        while t < s {
            let falta = Geo.diferenca(alvo, rumo), dt = falta == 0 ? s - t : min(1, s - t)
            rumo = abs(falta) <= giro * dt ? alvo : Geo.normalizar(rumo + (falta > 0 ? giro : -giro) * dt)
            ponto = Geo.destino(ponto, rumo: rumo, metros: velocidade * dt)
            t += dt
        }
        // Subida e descida raramente se mantêm por muito tempo.
        return Posicao(ponto: ponto, altitude: min(13_500, max(0, altitude + razao * min(s, 180))))
    }
}

enum Curva {
    /// O rumo selecionado vem da bússola, que em São Paulo aponta 21,5° a oeste do norte verdadeiro (medido em voos reais em 22/12/2026).
    /// A diferença muda com o lugar: longe daqui o rumo selecionado é ignorado.
    static func verdadeiro(_ magnetico: Double, em p: Ponto) -> Double? {
        Geo.distancia(p, Ponto(lat: -23.55, lon: -46.63)) < 400_000 ? Geo.normalizar(magnetico - 21.5) : nil
    }

    /// Marca os aviões que começaram a virar para o rumo selecionado, ou que acabaram de receber um rumo novo.
    /// Fora desses casos o ajuste costuma ser antigo e piora a previsão.
    static func marcar(_ novos: [Aviao], antes: [Aviao], passaram s: Double) -> [Aviao] {
        guard s <= 40 else { return novos }
        let antigos = Dictionary(antes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return novos.map { a in
            guard let alvo = a.rumoSelecionado, let rumo = a.rumo, let antigo = antigos[a.id], let rumoAntigo = antigo.rumo else { return a }
            let falta = Geo.diferenca(alvo, rumo), dt = s + antigo.idade - a.idade
            guard abs(falta) >= 5 else { return a }
            var b = a
            if dt < 2 { b.curvaPara = antigo.curvaPara; return b } // a mesma posição, lida de novo
            let giro = Geo.diferenca(rumo, rumoAntigo) / dt
            let ajusteNovo = antigo.rumoSelecionado.map { abs(Geo.diferenca(alvo, $0)) > 3 } ?? false
            if ajusteNovo || (giro * falta > 0 && abs(giro) > 0.25) { b.curvaPara = alvo }
            return b
        }
    }
}

extension Janela {
    func enxerga(_ v: Visada) -> Bool {
        abs(Geo.diferenca(v.azimute, direcao)) <= abertura / 2
            && v.elevacao >= elevacaoMinima && v.elevacao <= elevacaoMaxima
            && v.distanciaKm <= alcanceKm
    }

    func visada(_ a: Aviao) -> Visada? {
        ponto.map { Geo.visada(de: $0, altitude: altitude, para: a.ponto, altitudeAlvo: a.altitude) }
    }

    /// Projeta o avião pelo caminho previsto e devolve a primeira passagem pela vista nos próximos `horizonte` segundos.
    func passagem(de a: Aviao, horizonte: Double, passo: Double = 2) -> Passagem? {
        guard let p = ponto else { return nil }
        // Sem rumo ou velocidade só dá para dizer onde ele está agora.
        var trajeto = Trajeto(a)
        let previsivel = trajeto != nil
        let fim = previsivel ? horizonte : 0
        var inicio: (t: Double, v: Visada)?
        var ultima: (t: Double, v: Visada)?
        var menor = Double.infinity, maior = -90.0
        var t = 0.0
        while true {
            let decorrido = previsivel ? t + a.idade : 0
            let pos = trajeto?.ate(decorrido) ?? Posicao(ponto: a.ponto, altitude: a.altitude)
            let v = Geo.visada(de: p, altitude: altitude, para: pos.ponto, altitudeAlvo: pos.altitude)
            if enxerga(v) {
                if inicio == nil { inicio = (t, v) }
                ultima = (t, v)
                menor = min(menor, v.distanciaKm)
                maior = max(maior, v.elevacao)
            } else if inicio != nil {
                break
            }
            // Depois de entrar na vista, segue até a saída mesmo além do horizonte.
            if t >= fim && (inicio == nil || !previsivel || t >= fim + 900) { break }
            t += passo
        }
        guard let i = inicio, let u = ultima else { return nil }
        return Passagem(entra: i.t, duracao: u.t - i.t, continua: !previsivel || t >= fim + 900,
                        naEntrada: i.v, naSaida: u.v, menorDistanciaKm: menor, maiorElevacao: maior)
    }
}
