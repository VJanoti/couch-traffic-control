import Foundation

/// Um modelo que dá para escolher, com o que é preciso para desenhá-lo. Medidas em metros.
struct Modelo: Identifiable {
    enum Porte: String, CaseIterable { case grande = "Grandes", medio = "Médios", pequeno = "Pequenos" }
    enum Corpo { case comum, corcova, doisAndares }
    enum Ponta { case reta, dobrada, dividida, inclinada }
    enum Motor { case jato, helice, heliceNoNariz, naCauda }

    var id: String
    var nome: String
    var porte: Porte
    /// Códigos que a rede usa para as versões deste modelo.
    var codigos: [String]
    var resumo: String
    /// Versão a que as medidas se referem.
    var versao: String
    var comprimento: Double
    var envergadura: Double

    var corpo = Corpo.comum
    var largura: Double
    var altura: Double
    /// Onde a asa começa, em fração do comprimento a partir do nariz.
    var asa: Double
    var cordaRaiz: Double
    var cordaPonta: Double
    /// Graus que a borda da frente da asa aponta para trás.
    var enflechamento: Double
    var ponta = Ponta.reta
    var asaAlta = false
    var motor = Motor.jato
    /// Distância de cada motor ao meio do avião, em fração de meia asa.
    var motores: [Double]
    var motorDiametro: Double
    var motorComprimento: Double
    /// Altura da cauda acima do corpo.
    var deriva: Double
    var caudaT = false
    /// O degrau na base da cauda que distingue o 737.
    var degrau = false
}

/// Os modelos e as companhias vistos em volta de São Paulo no histórico.
enum Catalogo {
    static let modelos: [Modelo] = [
        Modelo(id: "747", nome: "Boeing 747", porte: .grande, codigos: ["B741", "B742", "B743", "B744", "B748", "B74D", "B74R", "B74S", "BLCF"],
               resumo: "Quatro motores e a corcova do segundo andar na frente.",
               versao: "747-8", comprimento: 76.3, envergadura: 68.4, corpo: .corcova, largura: 6.5, altura: 7.8, asa: 0.29, cordaRaiz: 16, cordaPonta: 3.6,
               enflechamento: 40, ponta: .inclinada, motores: [0.34, 0.61], motorDiametro: 3.1, motorComprimento: 5.8, deriva: 9.8),
        Modelo(id: "A380", nome: "Airbus A380", porte: .grande, codigos: ["A388", "A389", "A38F"],
               resumo: "O maior avião de passageiros do mundo. Quatro motores e dois andares de ponta a ponta.",
               versao: "A380-800", comprimento: 72.7, envergadura: 79.8, corpo: .doisAndares, largura: 7.1, altura: 8.4, asa: 0.27, cordaRaiz: 19, cordaPonta: 4,
               enflechamento: 37, motores: [0.37, 0.64], motorDiametro: 3.7, motorComprimento: 6, deriva: 13.5),
        Modelo(id: "777", nome: "Boeing 777", porte: .grande, codigos: ["B772", "B77L", "B773", "B77W", "B778", "B779"],
               resumo: "Dois motores enormes, corpo comprido e o fim da cauda achatado como uma lâmina.",
               versao: "777-300ER", comprimento: 73.9, envergadura: 64.8, largura: 6.2, altura: 6.2, asa: 0.33, cordaRaiz: 14, cordaPonta: 2.8,
               enflechamento: 34, ponta: .inclinada, motores: [0.3], motorDiametro: 4, motorComprimento: 7, deriva: 9.4),
        Modelo(id: "A350", nome: "Airbus A350", porte: .grande, codigos: ["A359", "A35K"],
               resumo: "Dois motores, pontas das asas curvadas para cima e um contorno preto nas janelas dos pilotos.",
               versao: "A350-900", comprimento: 66.8, envergadura: 64.8, largura: 6, altura: 6.1, asa: 0.31, cordaRaiz: 13, cordaPonta: 2.6,
               enflechamento: 35, ponta: .inclinada, motores: [0.32], motorDiametro: 3.7, motorComprimento: 6, deriva: 9.2),
        Modelo(id: "787", nome: "Boeing 787", porte: .grande, codigos: ["B788", "B789", "B78X"],
               resumo: "Dois motores com a borda de trás serrilhada e asas finas que se curvam para cima em voo.",
               versao: "787-9", comprimento: 62.8, envergadura: 60.1, largura: 5.8, altura: 5.9, asa: 0.31, cordaRaiz: 12, cordaPonta: 2.2,
               enflechamento: 35, ponta: .inclinada, motores: [0.33], motorDiametro: 3.4, motorComprimento: 5.6, deriva: 9),
        Modelo(id: "A330", nome: "Airbus A330", porte: .grande, codigos: ["A332", "A333"],
               resumo: "Dois motores e asas longas com a ponta dobrada para cima.",
               versao: "A330-200", comprimento: 58.8, envergadura: 60.3, largura: 5.6, altura: 5.6, asa: 0.3, cordaRaiz: 11, cordaPonta: 2.6,
               enflechamento: 32, ponta: .dobrada, motores: [0.31], motorDiametro: 3, motorComprimento: 6, deriva: 8.9),
        Modelo(id: "A330neo", nome: "Airbus A330neo", porte: .grande, codigos: ["A338", "A339"],
               resumo: "O A330 com motores maiores e as pontas das asas numa curva contínua.",
               versao: "A330-900", comprimento: 63.7, envergadura: 64, largura: 5.6, altura: 5.6, asa: 0.32, cordaRaiz: 11, cordaPonta: 2.4,
               enflechamento: 32, ponta: .inclinada, motores: [0.29], motorDiametro: 3.5, motorComprimento: 6, deriva: 8.7),
        Modelo(id: "767", nome: "Boeing 767", porte: .grande, codigos: ["B762", "B763", "B764"],
               resumo: "Dois motores e corpo mais fino que o dos outros aviões grandes. Muitos dos que passam por aqui levam carga.",
               versao: "767-300ER", comprimento: 54.9, envergadura: 47.6, largura: 5, altura: 5.4, asa: 0.3, cordaRaiz: 9.5, cordaPonta: 2.3,
               enflechamento: 34, motores: [0.33], motorDiametro: 2.9, motorComprimento: 5.6, deriva: 8),

        Modelo(id: "A321", nome: "Airbus A321", porte: .medio, codigos: ["A321", "A21N"],
               resumo: "O A320 esticado: mesmas asas, corpo mais comprido.",
               versao: "A321", comprimento: 44.5, envergadura: 35.8, largura: 3.95, altura: 4.1, asa: 0.36, cordaRaiz: 6.8, cordaPonta: 1.6,
               enflechamento: 27, ponta: .dobrada, motores: [0.32], motorDiametro: 2.4, motorComprimento: 4.4, deriva: 5.9),
        Modelo(id: "A320", nome: "Airbus A320", porte: .medio, codigos: ["A320", "A20N"],
               resumo: "Dois motores e nariz arredondado. A cauda sobe direto do corpo, sem o degrau do 737.",
               versao: "A320", comprimento: 37.6, envergadura: 35.8, largura: 3.95, altura: 4.1, asa: 0.32, cordaRaiz: 6.8, cordaPonta: 1.6,
               enflechamento: 27, ponta: .dobrada, motores: [0.32], motorDiametro: 2.4, motorComprimento: 4.4, deriva: 5.9),
        Modelo(id: "A319", nome: "Airbus A319", porte: .medio, codigos: ["A319", "A19N"],
               resumo: "O A320 encurtado: mesmas asas, corpo mais curto.",
               versao: "A319", comprimento: 33.8, envergadura: 35.8, largura: 3.95, altura: 4.1, asa: 0.3, cordaRaiz: 6.8, cordaPonta: 1.6,
               enflechamento: 27, ponta: .dobrada, motores: [0.32], motorDiametro: 2.4, motorComprimento: 4.4, deriva: 5.9),
        Modelo(id: "737", nome: "Boeing 737", porte: .medio, codigos: ["B733", "B734", "B735", "B736", "B737", "B738", "B739"],
               resumo: "Dois motores rentes ao chão, nariz pontudo e um degrau na base da cauda.",
               versao: "737-800", comprimento: 39.5, envergadura: 35.8, largura: 3.8, altura: 4, asa: 0.33, cordaRaiz: 7.2, cordaPonta: 1.5,
               enflechamento: 28, ponta: .dobrada, motores: [0.27], motorDiametro: 2.1, motorComprimento: 4.2, deriva: 6.8, degrau: true),
        Modelo(id: "737 MAX", nome: "Boeing 737 MAX", porte: .medio, codigos: ["B37M", "B38M", "B39M", "B3XM"],
               resumo: "O 737 com motores maiores e a ponta das asas dividida em duas.",
               versao: "737 MAX 8", comprimento: 39.5, envergadura: 35.9, largura: 3.8, altura: 4, asa: 0.33, cordaRaiz: 7.2, cordaPonta: 1.5,
               enflechamento: 28, ponta: .dividida, motores: [0.27], motorDiametro: 2.5, motorComprimento: 4.4, deriva: 6.8, degrau: true),
        Modelo(id: "195-E2", nome: "Embraer 195-E2", porte: .medio, codigos: ["E290", "E295"],
               resumo: "Motores grandes para o tamanho e asas finas, sem a ponta dobrada. Aqui, é sempre da Azul.",
               versao: "E195-E2", comprimento: 41.5, envergadura: 35.1, largura: 3, altura: 3.4, asa: 0.35, cordaRaiz: 6, cordaPonta: 1.2,
               enflechamento: 27, ponta: .inclinada, motores: [0.28], motorDiametro: 2.3, motorComprimento: 3.9, deriva: 5.6),
        Modelo(id: "E190/195", nome: "Embraer 190 e 195", porte: .medio, codigos: ["E190", "E195"],
               resumo: "Corpo fino, dois motores sob as asas e a ponta das asas dobrada para cima.",
               versao: "E195", comprimento: 38.7, envergadura: 28.7, largura: 3, altura: 3.4, asa: 0.35, cordaRaiz: 5.6, cordaPonta: 1.4,
               enflechamento: 26, ponta: .dobrada, motores: [0.32], motorDiametro: 1.8, motorComprimento: 3.8, deriva: 5.4),

        Modelo(id: "ATR", nome: "ATR 72", porte: .pequeno, codigos: ["AT72", "AT73", "AT75", "AT76"],
               resumo: "Duas hélices, asa em cima do corpo e cauda em T.",
               versao: "ATR 72-600", comprimento: 27.2, envergadura: 27.1, largura: 2.9, altura: 2.8, asa: 0.42, cordaRaiz: 2.7, cordaPonta: 1.5,
               enflechamento: 2, asaAlta: true, motor: .helice, motores: [0.3], motorDiametro: 1.1, motorComprimento: 4.2, deriva: 4.3, caudaT: true),
        Modelo(id: "Phenom 300", nome: "Embraer Phenom 300", porte: .pequeno, codigos: ["E55P"],
               resumo: "Jato executivo. Dois motores presos atrás e cauda em T.",
               versao: "Phenom 300", comprimento: 15.6, envergadura: 15.9, largura: 1.7, altura: 1.8, asa: 0.42, cordaRaiz: 3, cordaPonta: 0.9,
               enflechamento: 25, ponta: .dobrada, motor: .naCauda, motores: [], motorDiametro: 1, motorComprimento: 2.6, deriva: 2.6, caudaT: true),
        Modelo(id: "Phenom 100", nome: "Embraer Phenom 100", porte: .pequeno, codigos: ["E50P"],
               resumo: "Parecido com o Phenom 300, mais curto e com as asas quase retas.",
               versao: "Phenom 100", comprimento: 12.8, envergadura: 12.3, largura: 1.6, altura: 1.7, asa: 0.42, cordaRaiz: 2.3, cordaPonta: 0.9,
               enflechamento: 5, motor: .naCauda, motores: [], motorDiametro: 0.9, motorComprimento: 2.1, deriva: 2.2, caudaT: true),
        Modelo(id: "King Air", nome: "King Air 200 e 350", porte: .pequeno, codigos: ["BE20", "BE30", "B350"],
               resumo: "Turboélice executivo. Duas hélices, asa embaixo do corpo e cauda em T.",
               versao: "King Air 200", comprimento: 13.4, envergadura: 16.6, largura: 1.5, altura: 1.7, asa: 0.34, cordaRaiz: 2.3, cordaPonta: 0.9,
               enflechamento: 4, motor: .helice, motores: [0.31], motorDiametro: 0.8, motorComprimento: 2.9, deriva: 2.4, caudaT: true),
        Modelo(id: "Caravan", nome: "Cessna Caravan", porte: .pequeno, codigos: ["C208"],
               resumo: "Uma hélice no nariz, asa em cima do corpo e rodas fixas.",
               versao: "Caravan 208", comprimento: 11.5, envergadura: 15.9, largura: 1.6, altura: 1.7, asa: 0.3, cordaRaiz: 2, cordaPonta: 1.2,
               enflechamento: 2, asaAlta: true, motor: .heliceNoNariz, motores: [], motorDiametro: 0, motorComprimento: 0, deriva: 2.1),
    ]

    private static let porCodigo = Dictionary(uniqueKeysWithValues: modelos.flatMap { m in m.codigos.map { ($0, m) } })

    static func modelo(_ codigo: String) -> Modelo? { porCodigo[codigo] }

    struct Companhia: Identifiable {
        var id: String { nome }
        var nome: String
        var voos: Int
        /// Modelos com que ela passou por aqui, do mais visto ao menos visto.
        var modelos: [String]
    }

    static let companhias: [Companhia] = {
        var tipos: [String: [String: Int]] = [:]
        for (sigla, t) in Frequencia.companhias {
            guard let nome = Texto.companhias[sigla] else { continue }
            tipos[nome, default: [:]].merge(t, uniquingKeysWith: +)
        }
        return tipos.map { nome, t in
            var porModelo: [String: Int] = [:]
            for (codigo, n) in t { if let m = modelo(codigo) { porModelo[m.id, default: 0] += n } }
            return Companhia(nome: nome, voos: t.values.reduce(0, +),
                             modelos: porModelo.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key))
        }
        .sorted { ($1.voos, $0.nome) < ($0.voos, $1.nome) }
    }()
}

extension Modelo {
    var voos: Int { codigos.reduce(0) { $0 + (Frequencia.modelos[$1] ?? 0) } }
}

extension Texto {
    /// "uns 230 por dia". Menos de um por dia: "2 vezes em 3 dias".
    static func frequencia(_ voos: Int) -> String {
        let porDia = Double(voos) / Double(Frequencia.dias)
        if porDia >= 20 { return "uns \(Int((porDia / 10).rounded()) * 10) por dia" }
        if porDia >= 1.5 { return "uns \(Int(porDia.rounded())) por dia" }
        if porDia >= 1 { return "cerca de 1 por dia" }
        return voos == 0 ? "nenhum em \(Frequencia.dias) dias" : "\(voos) \(voos == 1 ? "vez" : "vezes") em \(Frequencia.dias) dias"
    }

    static func raridade(_ voos: Int) -> String {
        switch Double(voos) / Double(Frequencia.dias) {
        case 40...: "Muito comum"
        case 10..<40: "Comum"
        case 1..<10: "Pouco comum"
        default: "Raro"
        }
    }
}
