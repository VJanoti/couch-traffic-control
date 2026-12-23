import Foundation

struct Ajustes: Codable, Equatable {
    var janela = Janela()
    /// `id` dos modelos do catálogo que geram aviso.
    var modelos: Set<String> = ["747", "A380"]
    /// Nomes das companhias que geram aviso, em qualquer modelo.
    var companhias: Set<String> = []
    /// Para calibrar a janela sem esperar um 747.
    var avisarTodos = false
    var antecedenciaMin = 5

    func interessa(_ a: Aviao) -> Bool {
        avisarTodos || Catalogo.modelo(a.tipo).map { modelos.contains($0.id) } ?? false
            || Texto.companhia(a.voo).map(companhias.contains) ?? false
    }
}

extension Ajustes {
    /// A primeira versão guardava uma chave para o 747 e outra para o A380.
    private enum Antigas: String, CodingKey { case avisar747, avisarA380 }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self), antigas = try d.container(keyedBy: Antigas.self)
        janela = try c.decode(Janela.self, forKey: .janela)
        avisarTodos = try c.decode(Bool.self, forKey: .avisarTodos)
        antecedenciaMin = try c.decode(Int.self, forKey: .antecedenciaMin)
        companhias = try c.decodeIfPresent(Set<String>.self, forKey: .companhias) ?? []
        if let m = try c.decodeIfPresent(Set<String>.self, forKey: .modelos) {
            modelos = m
        } else {
            modelos = []
            if try antigas.decodeIfPresent(Bool.self, forKey: .avisar747) ?? true { modelos.insert("747") }
            if try antigas.decodeIfPresent(Bool.self, forKey: .avisarA380) ?? true { modelos.insert("A380") }
        }
    }
}
