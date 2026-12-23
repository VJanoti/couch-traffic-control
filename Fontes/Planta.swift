import SwiftUI

/// Desenho técnico de um modelo, visto de cima e de lado, a partir das medidas do catálogo.
struct Planta: View {
    let modelo: Modelo

    private static let papel = Color(red: 0.16, green: 0.24, blue: 0.33)
    private static let traco = Color(red: 0.86, green: 0.90, blue: 0.94)

    var body: some View {
        Canvas { c, tamanho in Self.desenhar(modelo, em: &c, tamanho) }
            .background(Self.papel)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel("Desenho do \(modelo.nome), com \(Self.metros(modelo.comprimento)) de comprimento e \(Self.metros(modelo.envergadura)) de envergadura")
    }

    static func metros(_ v: Double) -> String { "\(Int(v.rounded())) m" }

    /// Lado do quadriculado, em metros.
    static func quadro(_ m: Modelo) -> Double { m.comprimento > 25 ? 10 : 5 }

    private static func desenhar(_ m: Modelo, em c: inout GraphicsContext, _ t: CGSize) {
        let f = Forma(m)
        let esquerda = 18.0, direita = 58.0, cima = 18.0, baixo = 46.0, vao = 26.0
        let escala = min((t.width - esquerda - direita) / m.comprimento,
                         (t.height - cima - baixo - vao) / (m.envergadura + f.alturaLado))
        let largura = m.comprimento * escala, alto = (m.envergadura + f.alturaLado) * escala + vao
        let x0 = esquerda + (t.width - esquerda - direita - largura) / 2, y0 = cima + (t.height - cima - baixo - alto) / 2
        let meio = y0 + m.envergadura / 2 * escala
        let ventre = y0 + m.envergadura * escala + vao + f.acimaDoVentre * escala

        // Quadriculado alinhado ao nariz e ao eixo do avião.
        let q = quadro(m) * escala
        var grade = Path()
        for i in Int(-x0 / q)...Int((t.width - x0) / q) { let x = x0 + Double(i) * q; grade.move(to: .init(x: x, y: 0)); grade.addLine(to: .init(x: x, y: t.height)) }
        for i in Int(-meio / q)...Int((t.height - meio) / q) { let y = meio + Double(i) * q; grade.move(to: .init(x: 0, y: y)); grade.addLine(to: .init(x: t.width, y: y)) }
        c.stroke(grade, with: .color(traco.opacity(0.09)), lineWidth: 1)

        func camada(_ pecas: [Forma.Peca], _ y: Double) {
            let para = CGAffineTransform(translationX: x0, y: y).scaledBy(x: escala, y: escala)
            for p in pecas {
                let d = p.caminho.applying(para)
                switch p.tipo {
                case .chapa:
                    c.fill(d, with: .color(papel))
                    c.fill(d, with: .color(traco.opacity(0.10)))
                    c.stroke(d, with: .color(traco), style: .init(lineWidth: 1.2, lineJoin: .round))
                case .linha: c.stroke(d, with: .color(traco.opacity(0.8)), lineWidth: 1)
                case .janelas: c.stroke(d, with: .color(traco.opacity(0.75)), style: .init(lineWidth: 1.6, dash: [1.6, 2.4]))
                }
            }
        }
        camada(f.deCima, meio)
        camada(f.deLado, ventre)

        // Cotas
        let cota = GraphicsContext.Shading.color(traco.opacity(0.7))
        func texto(_ s: String) -> Text { Text(s).font(.system(size: 12, weight: .medium)).foregroundStyle(traco) }
        let yc = ventre + f.abaixoDoVentre * escala + 16, xc = x0 + largura + 16
        var linhas = Path()
        linhas.move(to: .init(x: x0, y: yc)); linhas.addLine(to: .init(x: x0 + largura, y: yc))
        for x in [x0, x0 + largura] { linhas.move(to: .init(x: x, y: yc - 5)); linhas.addLine(to: .init(x: x, y: yc + 5)) }
        let topo = meio - m.envergadura / 2 * escala, fundo = meio + m.envergadura / 2 * escala
        linhas.move(to: .init(x: xc, y: topo)); linhas.addLine(to: .init(x: xc, y: fundo))
        for y in [topo, fundo] { linhas.move(to: .init(x: xc - 5, y: y)); linhas.addLine(to: .init(x: xc + 5, y: y)) }
        c.stroke(linhas, with: cota, lineWidth: 1)
        c.draw(texto(metros(m.comprimento)), at: .init(x: x0 + largura / 2, y: yc + 12))
        c.draw(texto(metros(m.envergadura)), at: .init(x: xc + 8, y: meio), anchor: .leading)
    }
}

/// As peças de um avião em metros: x cresce do nariz para a cauda e y para baixo. Na vista de lado, y = 0 é o ventre.
struct Forma {
    enum Tipo { case chapa, linha, janelas }
    struct Peca { var caminho: Path; var tipo = Tipo.chapa }

    private(set) var deCima: [Peca] = []
    private(set) var deLado: [Peca] = []
    /// Quanto o desenho de lado sobe acima e desce abaixo do ventre.
    private(set) var acimaDoVentre = 0.0
    private(set) var abaixoDoVentre = 0.0
    var alturaLado: Double { acimaDoVentre + abaixoDoVentre }

    private let m: Modelo
    private var comp: Double { m.comprimento }
    private var meia: Double { m.envergadura / 2 }
    private var tangente: Double { tan(m.enflechamento * .pi / 180) }

    init(_ modelo: Modelo) {
        m = modelo
        montarCima()
        montarLado()
        let limites = deLado.map(\.caminho.boundingRect)
        acimaDoVentre = -(limites.map(\.minY).min() ?? 0)
        abaixoDoVentre = max(0, limites.map(\.maxY).max() ?? 0)
    }

    private static func poligono(_ p: [(Double, Double)]) -> Path {
        var c = Path()
        c.addLines(p.map { CGPoint(x: $0.0, y: $0.1) })
        c.closeSubpath()
        return c
    }

    /// Borda da frente da asa a uma distância `y` do eixo.
    private func frente(_ y: Double) -> Double { m.asa * comp + max(0, y - m.largura / 2) * tangente }

    // MARK: De cima

    private mutating func montarCima() {
        let corpo = [Peca(caminho: corpoDeCima)] + (m.corpo == .corcova ? [Peca(caminho: corcovaDeCima, tipo: .linha)] : [])
        let asas = [1.0, -1].map { Peca(caminho: asaDeCima($0)) }
        let estabilizador = [1.0, -1].map { Peca(caminho: estabilizadorDeCima($0)) }
        let motores = motoresDeCima
        let fim = m.caudaT ? comp : comp * 0.965
        let deriva = Path { p in p.move(to: .init(x: fim - m.deriva * 1.15, y: 0)); p.addLine(to: .init(x: fim, y: 0)) }
        if m.asaAlta {
            deCima = corpo + motores + [Peca(caminho: asaInteiraDeCima)]
        } else if m.motor == .helice {
            deCima = asas + motores + corpo
        } else {
            deCima = motores + asas + corpo
        }
        deCima = m.caudaT ? deCima + [Peca(caminho: deriva, tipo: .linha)] + estabilizador : estabilizador + deCima + [Peca(caminho: deriva, tipo: .linha)]
        deCima += helicesDeCima
    }

    private var corpoDeCima: Path {
        let r = m.largura / 2, n = m.largura * 1.5, fim = comp * 0.66
        return Path { p in
            p.move(to: .init(x: 0, y: 0))
            p.addCurve(to: .init(x: n, y: -r), control1: .init(x: 0, y: -r * 0.62), control2: .init(x: n * 0.42, y: -r))
            p.addLine(to: .init(x: fim, y: -r))
            p.addCurve(to: .init(x: comp, y: -r * 0.1), control1: .init(x: comp * 0.8, y: -r), control2: .init(x: comp * 0.93, y: -r * 0.42))
            p.addLine(to: .init(x: comp, y: r * 0.1))
            p.addCurve(to: .init(x: fim, y: r), control1: .init(x: comp * 0.93, y: r * 0.42), control2: .init(x: comp * 0.8, y: r))
            p.addLine(to: .init(x: n, y: r))
            p.addCurve(to: .init(x: 0, y: 0), control1: .init(x: n * 0.42, y: r), control2: .init(x: 0, y: r * 0.62))
            p.closeSubpath()
        }
    }

    private var corcovaDeCima: Path {
        let r = m.largura * 0.3
        return Path { p in
            p.move(to: .init(x: comp * 0.035, y: 0))
            p.addCurve(to: .init(x: comp * 0.12, y: -r), control1: .init(x: comp * 0.035, y: -r * 0.8), control2: .init(x: comp * 0.07, y: -r))
            p.addLine(to: .init(x: comp * 0.27, y: -r))
            p.addQuadCurve(to: .init(x: comp * 0.38, y: 0), control: .init(x: comp * 0.35, y: -r))
            p.addQuadCurve(to: .init(x: comp * 0.27, y: r), control: .init(x: comp * 0.35, y: r))
            p.addLine(to: .init(x: comp * 0.12, y: r))
            p.addCurve(to: .init(x: comp * 0.035, y: 0), control1: .init(x: comp * 0.07, y: r), control2: .init(x: comp * 0.035, y: r * 0.8))
        }
    }

    /// Contorno de uma asa, da raiz à ponta e de volta.
    private func contornoAsa(_ lado: Double) -> [(Double, Double)] {
        let r = m.largura / 2, dentro = m.asaAlta ? 0 : r * 0.6, atras = frente(r) + m.cordaRaiz, ponta = frente(meia)
        var p = [(frente(r), dentro * lado), (frente(r), r * lado)]
        if m.ponta == .inclinada {
            // As pontas inclinadas apontam mais para trás que o resto da asa.
            let y = meia * 0.93, x = frente(y)
            p += [(x, y * lado), (x + (meia - y) * (tangente * 1.9 + 0.35), meia * lado), (x + (meia - y) * (tangente * 1.9 + 0.35) + m.cordaPonta * 0.35, meia * lado)]
        } else {
            p += [(ponta, meia * lado), (ponta + m.cordaPonta, meia * lado)]
        }
        if m.enflechamento > 15 {
            // Perto do corpo, a borda de trás dos jatos é quase reta.
            let y = meia * 0.36, t = (y - r) / (meia - r)
            let reta = atras + (ponta + m.cordaPonta - atras) * t
            p.append((min(reta, atras + (y - r) * 0.12), y * lado))
        }
        return p + [(atras, r * lado), (atras, dentro * lado)]
    }

    private func asaDeCima(_ lado: Double) -> Path { Self.poligono(contornoAsa(lado)) }

    /// Asa alta: uma peça só, por cima do corpo.
    private var asaInteiraDeCima: Path {
        let x = m.asa * comp, reta = meia * 0.4, recuo = (meia - reta) * tangente, fim = x + recuo + m.cordaPonta
        return Self.poligono([(x, 0), (x, -reta), (x + recuo, -meia), (fim, -meia), (x + m.cordaRaiz, -reta), (x + m.cordaRaiz, reta), (fim, meia), (x + recuo, meia), (x, reta)])
    }

    private func estabilizadorDeCima(_ lado: Double) -> Path {
        let jato = m.enflechamento > 15, vao = m.envergadura * (m.caudaT ? 0.15 : m.porte == .grande ? 0.165 : 0.18)
        let raiz = m.cordaRaiz * (jato ? 0.52 : 0.7), ponta = raiz * (jato ? 0.38 : 0.6)
        let x = (m.caudaT ? comp : comp * 0.95) - raiz, recuo = vao * (jato ? tangente * 1.05 : 0.12), dentro = m.caudaT ? 0 : m.largura * 0.1
        return Self.poligono([(x, dentro * lado), (x + recuo, vao * lado), (x + recuo + ponta, vao * lado), (x + raiz, dentro * lado)])
    }

    private static func nacele(x: Double, y: Double, comprimento l: Double, diametro d: Double) -> Path {
        let r = d / 2
        return Path { p in
            p.move(to: .init(x: x, y: y - r * 0.82))
            p.addQuadCurve(to: .init(x: x + l * 0.3, y: y - r), control: .init(x: x + l * 0.06, y: y - r))
            p.addCurve(to: .init(x: x + l, y: y - r * 0.5), control1: .init(x: x + l * 0.6, y: y - r), control2: .init(x: x + l * 0.85, y: y - r * 0.75))
            p.addLine(to: .init(x: x + l, y: y + r * 0.5))
            p.addCurve(to: .init(x: x + l * 0.3, y: y + r), control1: .init(x: x + l * 0.85, y: y + r * 0.75), control2: .init(x: x + l * 0.6, y: y + r))
            p.addQuadCurve(to: .init(x: x, y: y + r * 0.82), control: .init(x: x + l * 0.06, y: y + r))
            p.closeSubpath()
        }
    }

    /// Começo de cada motor, com quanto ele avança à frente da asa.
    private func inicioMotor(_ fracao: Double) -> Double {
        frente(fracao * meia) - m.motorComprimento * (m.motor == .helice ? 0.5 : 0.72)
    }

    private var inicioMotorNaCauda: Double { comp * 0.66 }

    private var motoresDeCima: [Peca] {
        if m.motor == .naCauda {
            let y = m.largura / 2 + m.motorDiametro * 0.62
            return [y, -y].map { Peca(caminho: Self.nacele(x: inicioMotorNaCauda, y: $0, comprimento: m.motorComprimento, diametro: m.motorDiametro)) }
        }
        return m.motores.flatMap { f in
            [1.0, -1].map { Peca(caminho: Self.nacele(x: inicioMotor(f), y: f * meia * $0, comprimento: m.motorComprimento, diametro: m.motorDiametro)) }
        }
    }

    private var raioHelice: Double { m.comprimento > 20 ? 1.95 : 1.3 }

    private static func helice(x: Double, y: Double, raio r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r * 0.09, y: y - r, width: r * 0.18, height: r * 2))
    }

    private var helicesDeCima: [Peca] {
        switch m.motor {
        case .helice: m.motores.flatMap { f in [1.0, -1].map { Peca(caminho: Self.helice(x: inicioMotor(f), y: f * meia * $0, raio: raioHelice)) } }
        case .heliceNoNariz: [Peca(caminho: Self.helice(x: 0, y: 0, raio: raioHelice))]
        default: []
        }
    }

    // MARK: De lado

    private var alturaAsa: Double { m.asaAlta ? -m.altura * 0.97 : -m.altura * 0.2 }

    private mutating func montarLado() {
        var p = [Peca(caminho: derivaDeLado)]
        if m.degrau { p.append(Peca(caminho: degrauDeLado)) }
        p.append(Peca(caminho: corpoDeLado))
        p += janelas
        if !m.caudaT { p.append(Peca(caminho: estabilizadorDeLado)) }
        let asa = asaDeLado, motores = motoresDeLado
        // O motor mais perto de quem olha é o da ponta, que fica por cima.
        p += m.asaAlta ? motores + [asa] : [asa] + motores
        if m.caudaT { p.append(Peca(caminho: estabilizadorDeLado)) }
        if m.motor == .heliceNoNariz { p.append(Peca(caminho: Self.helice(x: 0, y: -m.altura * 0.45, raio: raioHelice))) }
        if m.motor == .helice { p.append(Peca(caminho: Self.helice(x: inicioMotor(m.motores[0]), y: yMotor(m.motores[0]), raio: raioHelice))) }
        deLado = p
    }

    private var corpoDeLado: Path {
        let h = m.altura, n = m.largura * 1.5, bico = -h * 0.4, teto = m.corpo == .corcova ? -h * 0.84 : -h
        return Path { p in
            p.move(to: .init(x: 0, y: bico))
            if m.corpo == .corcova {
                p.addCurve(to: .init(x: comp * 0.095, y: -h), control1: .init(x: comp * 0.012, y: -h * 0.68), control2: .init(x: comp * 0.055, y: -h * 0.97))
                p.addLine(to: .init(x: comp * 0.26, y: -h))
                p.addCurve(to: .init(x: comp * 0.38, y: teto), control1: .init(x: comp * 0.31, y: -h), control2: .init(x: comp * 0.33, y: teto))
            } else {
                p.addCurve(to: .init(x: n, y: teto), control1: .init(x: n * 0.06, y: -h * 0.66), control2: .init(x: n * 0.48, y: teto * 0.99))
            }
            p.addLine(to: .init(x: comp * 0.8, y: teto))
            p.addQuadCurve(to: .init(x: comp, y: teto * 0.84), control: .init(x: comp * 0.92, y: teto * 0.99))
            p.addLine(to: .init(x: comp, y: teto * 0.72))
            p.addCurve(to: .init(x: comp * 0.64, y: 0), control1: .init(x: comp * 0.88, y: teto * 0.42), control2: .init(x: comp * 0.76, y: 0))
            p.addLine(to: .init(x: n, y: 0))
            p.addCurve(to: .init(x: 0, y: bico), control1: .init(x: n * 0.45, y: 0), control2: .init(x: 0, y: bico * 0.45))
            p.closeSubpath()
        }
    }

    private var janelas: [Peca] {
        func fileira(_ a: Double, _ b: Double, _ y: Double) -> Peca {
            Peca(caminho: Path { p in p.move(to: .init(x: comp * a, y: -m.altura * y)); p.addLine(to: .init(x: comp * b, y: -m.altura * y)) }, tipo: .janelas)
        }
        // Janela dos pilotos
        let h = m.altura, l = m.largura, alto = m.corpo == .corcova ? 0.86 : m.corpo == .doisAndares ? 0.56 : 0.72, x = m.corpo == .corcova ? comp * 0.045 : l * 0.42
        let cabine = Peca(caminho: Self.poligono([(x, -h * alto), (x + l * 0.17, -h * (alto + 0.09)), (x + l * 0.42, -h * (alto + 0.09)), (x + l * 0.42, -h * alto)]), tipo: .linha)
        switch m.corpo {
        case .corcova: return [cabine, fileira(0.12, 0.29, 0.86), fileira(0.07, 0.84, 0.56)]
        case .doisAndares: return [cabine, fileira(0.13, 0.8, 0.77), fileira(0.12, 0.83, 0.48)]
        case .comum: return [cabine, m.porte == .pequeno && comp < 20 ? fileira(0.27, 0.56, 0.62) : fileira(0.13, 0.84, 0.62)]
        }
    }

    private var baseDeriva: (x: Double, corda: Double) {
        let corda = m.deriva * (m.enflechamento > 15 ? 0.95 : 0.85)
        // Na cauda em T, o topo inclinado para trás termina junto com o avião.
        return (m.caudaT ? comp - m.deriva * 0.78 - corda * 0.62 : comp * 0.955 - corda, corda)
    }

    private var tetoTraseiro: Double { m.corpo == .corcova ? -m.altura * 0.84 : -m.altura }

    private var derivaDeLado: Path {
        let b = baseDeriva, inclina = m.deriva * (m.enflechamento > 15 || m.caudaT ? 0.78 : 0.45), y = tetoTraseiro
        let corda = b.corda * (m.caudaT ? 0.62 : 0.38)
        return Self.poligono([(b.x, y * 0.85), (b.x, y), (b.x + inclina, y - m.deriva), (b.x + inclina + corda, y - m.deriva), (b.x + b.corda, y * 0.85)])
    }

    private var degrauDeLado: Path {
        let b = baseDeriva, y = tetoTraseiro, sobe = m.deriva * 0.27
        return Self.poligono([(b.x - m.deriva * 0.75, y), (b.x + sobe * 0.78, y - sobe), (b.x + sobe * 0.78, y * 0.95), (b.x - m.deriva * 0.75, y * 0.95)])
    }

    private var estabilizadorDeLado: Path {
        let raiz = m.cordaRaiz * (m.enflechamento > 15 ? 0.52 : 0.7)
        if m.caudaT {
            let fundo = max(raiz, baseDeriva.corda * 0.62)
            return Path(roundedRect: CGRect(x: comp - fundo, y: tetoTraseiro - m.deriva - 0.14, width: fundo, height: 0.28), cornerRadius: 0.14)
        }
        let x = comp * 0.95 - raiz, y = tetoTraseiro * 0.74, vao = m.envergadura * 0.17, recuo = vao * tangente * 1.05
        return Self.poligono([(x, y), (x + recuo, y - vao * 0.1), (x + recuo + raiz * 0.38, y - vao * 0.1), (x + raiz, y + m.altura * 0.04)])
    }

    private var asaDeLado: Peca {
        let x = m.asa * comp, y = alturaAsa
        if m.asaAlta {
            return Peca(caminho: Path(roundedRect: CGRect(x: x, y: y - m.altura * 0.1, width: m.cordaRaiz, height: m.altura * 0.13), cornerRadius: m.altura * 0.06))
        }
        let sobe = meia * 0.085, ponta = frente(meia), fim = ponta + m.cordaPonta
        var p = [(x, y), (ponta, y - sobe)]
        switch m.ponta {
        case .dobrada: p += [(ponta + m.cordaPonta * 0.8, y - sobe - meia * 0.12), (fim + m.cordaPonta * 0.35, y - sobe - meia * 0.12)]
        case .dividida: p += [(ponta + m.cordaPonta * 0.8, y - sobe - meia * 0.12), (fim + m.cordaPonta * 0.35, y - sobe - meia * 0.12), (fim, y - sobe), (fim + m.cordaPonta * 0.4, y - sobe + meia * 0.05)]
        case .reta, .inclinada: break
        }
        p += [(fim, y - sobe + m.altura * 0.03), (x + m.cordaRaiz, y + m.altura * 0.07), (x + m.cordaRaiz * 0.3, y + m.altura * 0.1)]
        return Peca(caminho: Self.poligono(p))
    }

    private func yMotor(_ f: Double) -> Double {
        let asa = alturaAsa - (m.asaAlta ? 0 : f * meia * 0.085)
        return m.motor == .helice ? asa + (m.asaAlta ? m.motorDiametro * 0.3 : 0) : asa + m.motorDiametro * 0.62
    }

    private var motoresDeLado: [Peca] {
        if m.motor == .naCauda {
            return [Peca(caminho: Self.nacele(x: inicioMotorNaCauda, y: -m.altura * 0.78, comprimento: m.motorComprimento, diametro: m.motorDiametro))]
        }
        return m.motores.map { Peca(caminho: Self.nacele(x: inicioMotor($0), y: yMotor($0), comprimento: m.motorComprimento, diametro: m.motorDiametro)) }
    }
}
