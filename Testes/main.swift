import Foundation

var falhas = 0
func confere(_ nome: String, _ ok: Bool, _ extra: Any = "") {
    print(ok ? "ok    " : "FALHOU", nome, ok ? "" : extra)
    if !ok { falhas += 1 }
}
func perto(_ a: Double, _ b: Double, _ tol: Double) -> Bool { abs(a - b) <= tol }

let gru = Ponto(lat: -23.4356, lon: -46.4731), cgh = Ponto(lat: -23.6261, lon: -46.6564)
confere("distância GRU-CGH ~28 km", perto(Geo.distancia(gru, cgh), 28_200, 500), Geo.distancia(gru, cgh))
confere("azimute GRU-CGH ~221°", perto(Geo.azimute(de: gru, para: cgh), 221.4, 1), Geo.azimute(de: gru, para: cgh))
let ida = Geo.destino(gru, rumo: 73, metros: 40_000)
confere("destino e distância batem", perto(Geo.distancia(gru, ida), 40_000, 1))
confere("destino e azimute batem", perto(Geo.azimute(de: gru, para: ida), 73, 0.01))
confere("diferença cruza o norte", perto(Geo.diferenca(10, 350), 20, 1e-9) && perto(Geo.diferenca(350, 10), -20, 1e-9))
let v = Geo.visada(de: gru, altitude: 800, para: Geo.destino(gru, rumo: 0, metros: 10_000), altitudeAlvo: 10_800)
confere("45° de elevação a 10 km", perto(v.elevacao, 45, 0.1), v)

// Janela virada para o norte; avião voa de oeste para leste 10 km ao norte, a 250 m/s.
var j = Janela(); j.ponto = gru; j.direcao = 0; j.abertura = 90
let base = Geo.destino(gru, rumo: 0, metros: 10_000)
func jumbo(_ p: Ponto, rumo: Double?, alt: Double = 5_800, idade: Double = 0) -> Aviao {
    Aviao(id: "x", voo: "UAE261", matricula: "A6", tipo: "A388", ponto: p, altitude: alt,
          velocidade: rumo == nil ? nil : 250, rumo: rumo, razaoVertical: 0, idade: idade)
}
let vindo = jumbo(Geo.destino(base, rumo: 270, metros: 60_000), rumo: 90)
let p = j.passagem(de: vindo, horizonte: 600)
confere("entra em ~200 s", p.map { perto($0.entra, 200, 5) } ?? false, p as Any)
confere("fica ~80 s", p.map { perto($0.duracao, 80, 5) } ?? false, p as Any)
confere("entra à esquerda e sai à direita", p.map { Texto.lado($0.naEntrada.azimute, j) == "à esquerda" && Texto.lado($0.naSaida.azimute, j) == "à direita" } ?? false)
confere("posição velha adianta a chegada", j.passagem(de: jumbo(vindo.ponto, rumo: 90, idade: 20), horizonte: 600).map { perto($0.entra, 180, 5) } ?? false)
confere("indo embora não avisa", j.passagem(de: jumbo(vindo.ponto, rumo: 270), horizonte: 600) == nil)
confere("fora do horizonte de aviso", j.passagem(de: vindo, horizonte: 120) == nil)
confere("atrás da janela não avisa", { var s = j; s.direcao = 180; return s.passagem(de: vindo, horizonte: 600) == nil }())
confere("baixo demais não avisa", j.passagem(de: jumbo(vindo.ponto, rumo: 90, alt: 1_500), horizonte: 600) == nil)
confere("alto demais não avisa", j.passagem(de: jumbo(Geo.destino(gru, rumo: 0, metros: 1_000), rumo: nil, alt: 9_000), horizonte: 600) == nil)
confere("longe demais não avisa", { var s = j; s.alcanceKm = 5; return s.passagem(de: vindo, horizonte: 600) == nil }())
confere("sem rumo, na vista: agora", j.passagem(de: jumbo(base, rumo: nil), horizonte: 600)?.entra == 0)
confere("sem posição marcada não calcula", Janela().passagem(de: vindo, horizonte: 600) == nil)

let json = #"{"ac":[{"hex":"a1","t":"A388","flight":"UAE261  ","lat":-23,"lon":-46,"alt_baro":35000,"gs":480,"track":10,"seen_pos":3},{"hex":"a2","t":"B748","lat":-23,"lon":-46,"alt_baro":"ground"},{"hex":"a3","lat":-23,"lon":-46,"alt_baro":100,"seen_pos":500}]}"#
let lidos = Voos.interpretar(Data(json.utf8)) ?? []
confere("lê o A380 e descarta solo e posição velha", lidos.map(\.id) == ["a1"], lidos)
confere("converte pés e nós", lidos.first.map { perto($0.altitude, 10_668, 1) && perto($0.velocidade!, 246.9, 0.1) } ?? false)
confere("reconhece modelos", lidos[0].ehA380 && !lidos[0].ehJumbo)
var semTipo = lidos[0]; semTipo.tipo = ""; semTipo.idade = 1
confere("junta fontes sem perder o modelo", Voos.juntar([lidos, [semTipo]]).map { [$0.tipo, "\($0.idade)"] } == [["A388", "1.0"]])
confere("arredonda o ponto enviado", Voos.centro(Ponto(lat: -23.5871, lon: -46.6823)) == Ponto(lat: -23.5, lon: -46.5))
// Curva para o rumo selecionado
var reto = vindo; reto.curvaPara = 90
confere("sem curva a fazer, linha reta", j.passagem(de: reto, horizonte: 600) == p)
var saindo = vindo; saindo.curvaPara = 270
confere("vai dar meia-volta: não avisa", j.passagem(de: saindo, horizonte: 600) == nil)
// Voa para o norte, longe da vista, e vira para leste: só a curva o traz para a janela.
var virando = jumbo(Geo.destino(Geo.destino(gru, rumo: 270, metros: 25_000), rumo: 0, metros: 3_000), rumo: 0)
confere("em linha reta não passaria", j.passagem(de: virando, horizonte: 60) == nil)
virando.curvaPara = 90
confere("a curva o traz para a vista", j.passagem(de: virando, horizonte: 90) != nil)
var tr = Trajeto(virando)!
let fimCurva = tr.ate(120).ponto, maisUm = tr.ate(121).ponto
confere("termina no rumo selecionado", perto(Geo.azimute(de: fimCurva, para: maisUm), 90, 0.5))
confere("anda na velocidade certa", perto(Geo.distancia(fimCurva, maisUm), 250, 1))
func lido(_ rumo: Double, sel: Double?, idade: Double = 0) -> Aviao { var a = jumbo(gru, rumo: rumo, idade: idade); a.rumoSelecionado = sel; return a }
func marca(_ antes: Aviao, _ agora: Aviao, _ s: Double = 10) -> Double? { Curva.marcar([agora], antes: [antes], passaram: s)[0].curvaPara }
confere("virando para o ajuste: curva", marca(lido(0, sel: 90), lido(10, sel: 90)) == 90)
confere("virando pelo norte", marca(lido(5, sel: 300), lido(355, sel: 300)) == 300)
confere("ajuste recém-mudado: curva", marca(lido(0, sel: 0), lido(0, sel: 90)) == 90)
confere("voando reto com ajuste antigo: ignora", marca(lido(0, sel: 90), lido(0, sel: 90)) == nil)
confere("virando para o outro lado: ignora", marca(lido(0, sel: 90), lido(350, sel: 90)) == nil)
confere("já no rumo: ignora", marca(lido(70, sel: 90), lido(88, sel: 90)) == nil)
confere("leitura antiga demais: ignora", marca(lido(0, sel: 90), lido(10, sel: 90), 60) == nil)
var emCurva = lido(10, sel: 90, idade: 2); emCurva.curvaPara = 90
confere("mesma posição lida de novo mantém a curva", marca(emCurva, lido(10, sel: 90, idade: 12)) == 90)
func navega(_ modos: String, _ lat: Double = -23.5) -> Double? {
    Voos.interpretar(Data(#"{"aircraft":[{"hex":"a1","lat":\#(lat),"lon":-46.5,"alt_baro":9000,"nav_heading":111.5,"nav_modes":[\#(modos)]}]}"#.utf8))?.first?.rumoSelecionado
}
confere("bússola vira norte verdadeiro", navega(#""autopilot""#) == 90)
confere("seguindo a rota programada: ignora", navega(#""autopilot","lnav""#) == nil)
confere("longe de São Paulo: ignora", navega("", 40) == nil)

// Rotas: três aviões vieram do oeste e viraram para o norte no mesmo lugar; um quarto seguiu reto.
var bruto: [Int16] = []
func trajeto(_ desvio: Int16, vira: Bool) {
    for i in 0..<40 {
        let k = Int16(i), reto = min(k, 20) * 250 - 5_000 // 2,5 km a cada 10 s
        bruto += vira ? [reto, desvio + max(0, k - 20) * 250, 3_000 - k * 20] : [k * 250 - 5_000, desvio, 3_000]
    }
    bruto += [.min, .min, .min]
}
trajeto(0, vira: true); trajeto(20, vira: true); trajeto(-20, vira: true); trajeto(5, vira: false)
let rotas = Rotas(bruto.withUnsafeBytes { Data($0) })
func emRota(_ lon: Double, _ lat: Double = -23.55, rumo: Double = 90) -> Aviao { jumbo(Ponto(lat: lat, lon: lon), rumo: rumo, alt: 2_900) }
let porOeste = emRota(-46.63 - 0.098) // 10 km a oeste do centro, 40 s antes da curva
let rotaPrevista = rotas.prever(porOeste)
confere("segue a maioria na curva", rotaPrevista.map { perto($0[10].ponto.lat, -23.55 + 15 / 111.195, 0.01) && perto($0[10].ponto.lon, -46.63, 0.01) } ?? false, rotaPrevista?[10] as Any)
confere("a rota começa no avião", rotaPrevista?[0].ponto == porOeste.ponto && rotaPrevista?[0].altitude == 2_900)
confere("desce junto com a rota", rotaPrevista.map { perto($0[10].altitude, 2_700, 5) } ?? false, rotaPrevista?[10] as Any)
confere("rumo contrário não tem rota", rotas.prever(emRota(-46.728, rumo: 270)) == nil)
confere("fora da área não tem rota", rotas.prever(emRota(-43.2, -22.9)) == nil)
confere("menos de três aviões não vira rota", rotas.prever(emRota(-46.63 + 0.147)) == nil)
var comRota = porOeste; comRota.rota = rotaPrevista
var tRota = Trajeto(comRota)!
confere("depois da rota segue reto", { let a = tRota.ate(300), b = tRota.ate(310); return perto(Geo.distancia(a.ponto, b.ponto), 2_500, 30) && perto(Geo.azimute(de: a.ponto, para: b.ponto), 0, 1) }())
confere("em curva conhecida não usa a rota", { var a = porOeste; a.curvaPara = 0; return rotas.aplicar([a, porOeste]).map { $0.rota != nil } == [false, true] }())

// Nomes
func chama(_ tipo: String, _ voo: String, _ desc: String = "") -> String { var a = vindo; a.tipo = tipo; a.voo = voo; a.descricao = desc; return Texto.nome(a) }
confere("nome comercial", [chama("B738", "GLO1642"), chama("B38M", "GLO1"), chama("A20N", "LAN762"), chama("E295", "AZU5031"), chama("A388", "UAE261"), chama("B742", "XYZ1")]
    == ["737-800 da Gol", "737 MAX 8 da Gol", "A320neo da LATAM", "Embraer E195-E2 da Azul", "A380 da Emirates", "747 XYZ1"])
confere("fora da tabela usa a descrição", chama("R44", "PRABC", "ROBINSON R-44 Raven") == "Robinson R-44 Raven PRABC")
confere("fabricante com duas palavras", chama("EC30", "PRABC", "AIRBUS HELICOPTERS EC-130") == "Airbus Helicopters EC-130 PRABC")
confere("sem descrição fica o código", chama("ZZZZ", "PRABC") == "ZZZZ PRABC" && chama("", "PRABC") == "Avião PRABC")

// Escolha de modelos e companhias
func voa(_ tipo: String, _ voo: String) -> Aviao { var a = vindo; a.tipo = tipo; a.voo = voo; return a }
func passa(_ modelos: Set<String>, _ companhias: Set<String>, _ tipo: String, _ voo: String) -> Bool {
    var s = Ajustes(); s.modelos = modelos; s.companhias = companhias
    return s.interessa(voa(tipo, voo))
}
confere("de fábrica avisa 747 e A380", ["B748", "B744", "BLCF", "A388"].allSatisfy { Ajustes().interessa(voa($0, "XYZ1")) } && !Ajustes().interessa(voa("B77W", "UAE1")))
confere("modelo marcado vale para todas as versões", passa(["777"], [], "B77W", "SWR92") && passa(["777"], [], "B77L", "ETH506") && !passa(["777"], [], "B789", "SWR92"))
confere("companhia marcada vale para qualquer modelo", passa([], ["Emirates"], "B77L", "UAE9CM") && passa([], ["Emirates"], "", "UAE261") && !passa([], ["Emirates"], "A388", "QFA1"))
confere("LATAM junta as siglas do grupo", ["TAM3456", "LAN750", "LAP1301", "ARE4000"].allSatisfy { passa([], ["LATAM"], "A320", $0) })
confere("basta um dos dois", passa(["747"], ["Gol"], "B738", "GLO1642") && passa(["747"], ["Gol"], "B748", "DLH506"))
confere("nada marcado não avisa", !passa([], [], "A388", "UAE261") && !passa([], [], "", ""))
confere("todos os aviões ignora a escolha", { var s = Ajustes(); s.modelos = []; s.avisarTodos = true; return s.interessa(voa("", "")) }())
confere("matrícula não vira companhia", Texto.companhia("PTBXY") == nil && Texto.companhia("PTB2204") == "Voepass" && Texto.companhia("TAM") == nil)
confere("ids e códigos sem repetição", Set(Catalogo.modelos.map(\.id)).count == Catalogo.modelos.count
    && Set(Catalogo.modelos.flatMap(\.codigos)).count == Catalogo.modelos.flatMap(\.codigos).count)
confere("só entra modelo visto nos dados", Catalogo.modelos.allSatisfy { $0.voos > 0 })
confere("companhias somam as siglas", Catalogo.companhias.first.map { $0.nome == "LATAM" && $0.voos > 1_900 } ?? false)
confere("frequência em palavras", [0, 1, 2, 4, 13, 148, 1116].map(Texto.frequencia)
    == ["nenhum em 3 dias", "1 vez em 3 dias", "2 vezes em 3 dias", "cerca de 1 por dia", "uns 4 por dia", "uns 50 por dia", "uns 370 por dia"], [0, 1, 2, 4, 13, 148, 1116].map(Texto.frequencia))
// Quem já usa o app não pode perder a janela nem a escolha.
func antigos(_ b747: Bool, _ a380: Bool) -> Ajustes? {
    try? JSONDecoder().decode(Ajustes.self, from: Data(#"{"janela":{"ponto":{"lat":-23.5,"lon":-46.6},"direcao":60,"abertura":67,"elevacaoMinima":18,"elevacaoMaxima":70,"altitude":601,"alcanceKm":25},"avisar747":\#(b747),"avisarA380":\#(a380),"avisarTodos":false,"antecedenciaMin":1}"#.utf8))
}
confere("lê os ajustes da primeira versão", antigos(true, false).map { $0.modelos == ["747"] && $0.companhias.isEmpty && $0.janela.direcao == 60 && $0.antecedenciaMin == 1 } ?? false)
confere("747 e A380 desligados continuam desligados", antigos(false, false)?.modelos == [])
var escolhidos = Ajustes(); escolhidos.modelos = ["787"]; escolhidos.companhias = ["TAP", "Gol"]
confere("guarda e lê a escolha", (try? JSONDecoder().decode(Ajustes.self, from: JSONEncoder().encode(escolhidos))) == escolhidos)

// Regra de aviso
let t0 = Date(timeIntervalSince1970: 0)
func previsto(_ entra: Double) -> [Previsto] {
    var q = p!; q.entra = entra
    return [Previsto(aviao: vindo, passagem: q)]
}
func avisos(_ leituras: [[Previsto]]) -> [Int] {
    var g = Vigia(confirmacoes: 2)
    return leituras.enumerated().map { g.avaliar($1, em: t0 + Double($0) * 10).count }
}
confere("avisa na segunda leitura seguida", avisos([previsto(200), previsto(190), previsto(180)]) == [0, 1, 0])
confere("previsão que some recomeça a contagem", avisos([previsto(200), [], previsto(180), previsto(170)]) == [0, 0, 0, 1])
confere("na vista avisa na hora", avisos([previsto(0), previsto(0)]) == [1, 0])
confere("prévia e depois na vista: dois avisos", avisos([previsto(30), previsto(20), previsto(0), previsto(0)]) == [0, 1, 1, 0])
confere("não repete a prévia depois da passagem", avisos([previsto(0), previsto(90), previsto(80)]) == [1, 0, 0])
print("Exemplo:", Texto.titulo(vindo, p!), "|", Texto.detalhe(vindo, p!, j))
print(falhas == 0 ? "\nTudo certo" : "\n\(falhas) falha(s)")
exit(falhas == 0 ? 0 : 1)
