import Foundation

/// Lê posições de redes comunitárias de ADS-B.
enum Voos {
    struct Falha: LocalizedError {
        var errorDescription: String? { "As duas fontes de voos não responderam" }
    }

    /// As redes recebem só este ponto arredondado para meio grau (cerca de 50 km), nunca a posição da janela.
    static func centro(_ p: Ponto) -> Ponto {
        Ponto(lat: (p.lat * 2).rounded() / 2, lon: (p.lon * 2).rounded() / 2)
    }

    static func buscar(perto p: Ponto, raioMn: Int) async throws -> [Aviao] {
        let c = centro(p)
        if let a = await ler("https://opendata.adsb.fi/api/v2/lat/\(c.lat)/lon/\(c.lon)/dist/\(raioMn)") { return a }
        // Reserva: acrescenta só 1% dos aviões à primeira, então não vale consultar sempre.
        if let b = await ler("https://api.adsb.lol/v2/point/\(c.lat)/\(c.lon)/\(raioMn)") { return b }
        throw Falha()
    }

    static func juntar(_ respostas: [[Aviao]]) -> [Aviao] {
        var melhor: [String: Aviao] = [:]
        for var a in respostas.joined() {
            guard let atual = melhor[a.id] else { melhor[a.id] = a; continue }
            if atual.tipo != "" && a.tipo == "" { a.tipo = atual.tipo }
            if a.idade < atual.idade && (a.velocidade != nil || atual.velocidade == nil) {
                melhor[a.id] = a
            } else if atual.tipo == "" {
                melhor[a.id]!.tipo = a.tipo
            }
        }
        return melhor.values.sorted { $0.id < $1.id }
    }

    private static func ler(_ url: String) async -> [Aviao]? {
        var req = URLRequest(url: URL(string: url)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
        req.setValue("janela-do-ceu/1.0", forHTTPHeaderField: "User-Agent")
        guard let (dados, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return interpretar(dados)
    }

    static func interpretar(_ dados: Data) -> [Aviao]? {
        guard let raiz = try? JSONSerialization.jsonObject(with: dados) as? [String: Any],
              let lista = (raiz["ac"] ?? raiz["aircraft"]) as? [[String: Any]] else { return nil }
        return lista.compactMap(aviao)
    }

    private static func aviao(_ j: [String: Any]) -> Aviao? {
        func num(_ k: String) -> Double? { (j[k] as? NSNumber)?.doubleValue }
        func txt(_ k: String) -> String { (j[k] as? String ?? "").trimmingCharacters(in: .whitespaces) }
        // alt_baro vem como "ground" quando o avião está no chão.
        guard let hex = j["hex"] as? String, let lat = num("lat"), let lon = num("lon"),
              j["alt_baro"] as? String != "ground",
              let pes = num("alt_geom") ?? num("alt_baro") else { return nil }
        let idade = num("seen_pos") ?? 0
        guard idade < 90 else { return nil }
        let ponto = Ponto(lat: lat, lon: lon)
        let seguindoRota = (j["nav_modes"] as? [String])?.contains("lnav") ?? false
        return Aviao(id: hex, voo: txt("flight"), matricula: txt("r"), tipo: txt("t"),
                     ponto: ponto, altitude: pes * 0.3048,
                     velocidade: num("gs").map { $0 * 0.514444 },
                     rumo: num("track") ?? num("calc_track"),
                     razaoVertical: (num("geom_rate") ?? num("baro_rate") ?? 0) * 0.3048 / 60,
                     idade: idade, descricao: txt("desc"),
                     rumoSelecionado: seguindoRota ? nil : num("nav_heading").flatMap { Curva.verdadeiro($0, em: ponto) })
    }
}

/// Frases do aviso e da lista.
enum Texto {
    static let companhias = [
        "UAE": "Emirates", "DLH": "Lufthansa", "BAW": "British Airways", "GTI": "Atlas Air", "CLX": "Cargolux",
        "ICV": "Cargolux Italia", "KAL": "Korean Air", "AAR": "Asiana", "SIA": "Singapore Airlines", "SQC": "Singapore Cargo",
        "QFA": "Qantas", "QTR": "Qatar Airways", "ETD": "Etihad", "UPS": "UPS", "CKS": "Kalitta Air", "CPA": "Cathay Pacific",
        "CAL": "China Airlines", "CCA": "Air China", "NCA": "Nippon Cargo", "ANA": "ANA", "MPH": "Martinair", "KLM": "KLM",
        "SVA": "Saudia", "THA": "Thai Airways", "GEC": "Lufthansa Cargo", "NWS": "National Airlines", "NCR": "National Airlines",
        "ABD": "Air Atlanta", "CSN": "China Southern", "GSS": "Global SuperTanker", "ABW": "AirBridgeCargo", "CJT": "Cargojet",
        "GLO": "Gol", "TAM": "LATAM", "LAN": "LATAM", "LPE": "LATAM", "LTG": "LATAM Cargo", "LCO": "LATAM Cargo",
        "AZU": "Azul", "ACN": "Azul Conecta", "PTB": "Voepass", "SID": "Sideral", "TTL": "Total", "ARG": "Aerolíneas Argentinas",
        "SKU": "SKY", "JAT": "JetSMART", "JES": "JetSMART", "AVA": "Avianca", "CMP": "Copa", "BOV": "Boliviana de Aviación", "AMX": "Aeroméxico",
        "AAL": "American Airlines", "DAL": "Delta", "UAL": "United", "ACA": "Air Canada", "FDX": "FedEx",
        "AFR": "Air France", "IBE": "Iberia", "AEA": "Air Europa", "TAP": "TAP", "ITY": "ITA Airways", "SWR": "Swiss", "THY": "Turkish Airlines",
        "ETH": "Ethiopian", "RAM": "Royal Air Maroc", "DTA": "TAAG", "SAA": "South African Airways", "ELY": "El Al",
        "LAP": "LATAM", "ARE": "LATAM", "LAE": "LATAM Cargo", "SKX": "SKY", "DWI": "Arajet", "TPA": "Avianca Cargo", "MAA": "MasAir",
        "LVL": "LEVEL", "WJA": "WestJet", "DAE": "DHL", "MWM": "Modern Logistics", "VJT": "VistaJet", "FAB": "Força Aérea Brasileira",
    ]

    /// Companhia do voo. Sem número depois da sigla, o código é a matrícula do avião: PTBXY não é Voepass.
    static func companhia(_ voo: String) -> String? {
        guard let n = voo.dropFirst(3).first, n.isNumber else { return nil }
        return companhias[String(voo.prefix(3))]
    }

    static let modelos = [
        "A388": "A380", "B748": "747-8", "B744": "747-400", "BLCF": "747 Dreamlifter",
        "A318": "A318", "A319": "A319", "A320": "A320", "A321": "A321", "A19N": "A319neo", "A20N": "A320neo", "A21N": "A321neo",
        "A306": "A300", "A310": "A310", "A332": "A330-200", "A333": "A330-300", "A338": "A330-800neo", "A339": "A330-900neo",
        "A342": "A340-200", "A343": "A340-300", "A345": "A340-500", "A346": "A340-600", "A359": "A350-900", "A35K": "A350-1000",
        "BCS1": "A220-100", "BCS3": "A220-300",
        "B733": "737-300", "B734": "737-400", "B735": "737-500", "B736": "737-600", "B737": "737-700", "B738": "737-800", "B739": "737-900",
        "B37M": "737 MAX 7", "B38M": "737 MAX 8", "B39M": "737 MAX 9", "B3XM": "737 MAX 10",
        "B752": "757-200", "B753": "757-300", "B762": "767-200", "B763": "767-300", "B764": "767-400",
        "B772": "777-200", "B77L": "777-200LR", "B773": "777-300", "B77W": "777-300ER", "B778": "777-8", "B779": "777-9",
        "B788": "787-8", "B789": "787-9", "B78X": "787-10", "MD11": "MD-11", "DC10": "DC-10",
        "E135": "Embraer 135", "E145": "Embraer 145", "E170": "Embraer 170", "E75L": "Embraer 175", "E75S": "Embraer 175",
        "E190": "Embraer 190", "E195": "Embraer 195", "E290": "Embraer E190-E2", "E295": "Embraer E195-E2",
        "E50P": "Embraer Phenom 100", "E55P": "Embraer Phenom 300", "E545": "Embraer Praetor 500", "E550": "Embraer Praetor 600",
        "E110": "Embraer Bandeirante", "E120": "Embraer Brasília", "E35L": "Embraer Legacy 600", "C390": "Embraer KC-390",
        "AT43": "ATR 42", "AT45": "ATR 42", "AT46": "ATR 42", "AT72": "ATR 72", "AT75": "ATR 72", "AT76": "ATR 72", "C208": "Cessna Caravan",
        "BE20": "Beechcraft King Air 200", "SR20": "Cirrus SR20", "P06T": "Tecnam P2006T",
    ]

    static func modelo(_ a: Aviao) -> String {
        if let m = modelos[a.tipo] { return m }
        if a.ehJumbo { return "747" }
        // A rede escreve o fabricante em maiúsculas: "ROBINSON R-44 Raven".
        guard !a.descricao.isEmpty else { return a.tipo.isEmpty ? "Avião" : a.tipo }
        return a.descricao.split(separator: " ").map { $0.count > 3 && $0.allSatisfy { $0.isLetter && $0.isUppercase } ? $0.capitalized : String($0) }.joined(separator: " ")
    }

    static func nome(_ a: Aviao) -> String {
        if let c = companhia(a.voo) { return "\(modelo(a)) da \(c)" }
        return a.voo.isEmpty ? "\(modelo(a)) \(a.matricula)" : "\(modelo(a)) \(a.voo)"
    }

    static func tempo(_ s: Double) -> String {
        if s < 55 { return "\(max(5, Int((s / 5).rounded()) * 5)) s" }
        return "\(Int((s / 60).rounded())) min"
    }

    static func titulo(_ a: Aviao, _ p: Passagem) -> String {
        p.entra < 5 ? "\(nome(a)) na sua janela agora" : "\(nome(a)) na sua janela em \(tempo(p.entra))"
    }

    static func lado(_ azimute: Double, _ j: Janela) -> String {
        let d = Geo.diferenca(azimute, j.direcao) / (j.abertura / 2)
        return d < -0.33 ? "à esquerda" : d > 0.33 ? "à direita" : "no meio"
    }

    static func detalhe(_ a: Aviao, _ p: Passagem, _ j: Janela) -> String {
        let de = lado(p.naEntrada.azimute, j), ate = lado(p.naSaida.azimute, j)
        let onde = "\(p.entra < 5 ? "Está" : "Aparece") \(de), \(Int(p.naEntrada.elevacao.rounded()))° acima do horizonte"
        let some = p.continua || ate == de ? "" : " e some \(ate)"
        let perto = "Menor distância: \(Int(p.menorDistanciaKm.rounded())) km."
        let dura = p.continua || p.duracao < 5 ? "" : " Fica visível por \(tempo(p.duracao))."
        return "\(onde)\(some).\(dura) \(perto)"
    }
}
