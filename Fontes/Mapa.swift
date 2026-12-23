import MapKit
import SwiftUI

/// Pedido para o mapa mostrar uma região. Cada pedido novo tem outro id.
struct Quadro: Equatable {
    var regiao: MKCoordinateRegion
    let id = UUID()
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
}

/// Mapa nativo com o setor da vista desenhado por ele e os ícones numa camada por cima.
/// Os ícones não são anotações porque basta uma no mapa para os nomes de ruas e as placas piscarem.
struct Mapa: NSViewRepresentable {
    let janela: Janela
    let avioes: [Aviao]
    let interessa: (Aviao) -> Bool
    let quadro: Quadro
    let marcando: Bool
    let aoClicar: (Ponto) -> Void

    func makeCoordinator() -> Pintor { Pintor() }

    func makeNSView(context: Context) -> MKMapView {
        let m = MKMapView()
        m.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .flat)
        m.isRotateEnabled = false
        m.isPitchEnabled = false
        m.showsZoomControls = true
        m.showsScale = true
        m.delegate = context.coordinator
        let clique = NSClickGestureRecognizer(target: context.coordinator, action: #selector(Pintor.clicou))
        clique.delaysPrimaryMouseButtonEvents = false
        m.addGestureRecognizer(clique)
        context.coordinator.clique = clique
        let icones = context.coordinator.icones
        icones.frame = m.bounds
        icones.autoresizingMask = [.width, .height]
        icones.mapa = m
        m.addSubview(icones)
        #if TESTE
        Foto.preparar(m)
        #endif
        return m
    }

    func updateNSView(_ m: MKMapView, context: Context) {
        let p = context.coordinator
        p.aoClicar = aoClicar
        p.clique?.isEnabled = marcando
        p.enquadrar(quadro, m)
        p.pintar(janela, m)
        p.pintar(avioes, janela, interessa, m)
    }
}

@MainActor final class Pintor: NSObject, MKMapViewDelegate {
    var aoClicar: (Ponto) -> Void = { _ in }
    var clique: NSClickGestureRecognizer?
    private var quadro: Quadro?
    private var janela: Janela?
    private var setor: MKPolygon?
    let icones = Icones()

    @objc func clicou(_ g: NSClickGestureRecognizer) {
        guard let m = g.view as? MKMapView else { return }
        let c = m.convert(g.location(in: m), toCoordinateFrom: m)
        aoClicar(Ponto(lat: c.latitude, lon: c.longitude))
    }

    func enquadrar(_ q: Quadro, _ m: MKMapView) {
        guard q != quadro else { return }
        m.setRegion(q.regiao, animated: quadro != nil)
        quadro = q
    }

    func pintar(_ j: Janela, _ m: MKMapView) {
        guard j != janela else { return }
        janela = j
        guard let p = j.ponto else {
            if let s = setor { m.removeOverlay(s); setor = nil }
            icones.tirar("janela")
            return
        }
        let arco = (0...60).map { Geo.destino(p, rumo: j.direcao + j.abertura * (Double($0) / 60 - 0.5), metros: j.alcanceKm * 1000).coord }
        let novo = MKPolygon(coordinates: [p.coord] + arco, count: arco.count + 1)
        // O novo entra antes de o velho sair, para o setor nunca sumir.
        m.addOverlay(novo, level: .aboveLabels)
        if let s = setor { m.removeOverlay(s) }
        setor = novo
        icones.por("janela", p.coord, Desenho(tipo: .janela, rotulo: "Sua janela"))
    }

    func pintar(_ avioes: [Aviao], _ j: Janela, _ interessa: (Aviao) -> Bool, _ m: MKMapView) {
        icones.manter(Set(avioes.map(\.id)).union(["janela"]))
        for a in avioes {
            let grande = a.ehJumbo || a.ehA380
            let naVista = j.visada(a).map(j.enxerga) ?? false
            icones.por(a.id, a.ponto.coord, Desenho(tipo: grande ? .grande : naVista ? .naVista : .comum,
                                                    rotulo: grande || (naVista && interessa(a)) ? Texto.nome(a) : "",
                                                    rumo: Int(((a.rumo ?? 0) / 5).rounded()) * 5))
        }
    }

    /// Chamado a cada quadro enquanto o mapa se move.
    func mapViewDidChangeVisibleRegion(_ m: MKMapView) { icones.posicionar() }

    func mapView(_ m: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        #if TESTE
        if let r = Foto.renderer(overlay) { return r }
        #endif
        let r = MKPolygonRenderer(overlay: overlay)
        r.fillColor = NSColor(red: 0.55, green: 0.68, blue: 0.80, alpha: 0.28)
        r.strokeColor = NSColor.white.withAlphaComponent(0.75)
        r.lineWidth = 1.5
        return r
    }
}

/// Ícones sobre o mapa, cada um numa CALayer presa a uma coordenada.
@MainActor final class Icones: NSView {
    weak var mapa: MKMapView?
    private var itens: [String: (camada: CALayer, coord: CLLocationCoordinate2D, desenho: Desenho)] = [:]

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    /// Cliques e gestos passam direto para o mapa.
    override func hitTest(_ p: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        posicionar()
    }

    func por(_ id: String, _ c: CLLocationCoordinate2D, _ d: Desenho) {
        semAnimar {
            let camada = itens[id]?.camada ?? CALayer()
            if itens[id]?.desenho != d {
                let escala = window?.backingScaleFactor ?? 2, i = d.imagem
                camada.bounds = CGRect(origin: .zero, size: i.size)
                camada.contentsScale = escala
                camada.contents = i.layerContents(forContentsScale: escala)
                camada.zPosition = d.tipo == .comum ? 0 : 1
            }
            if camada.superlayer == nil { layer?.addSublayer(camada) }
            itens[id] = (camada, c, d)
            colocar(camada, c)
        }
    }

    func tirar(_ id: String) { itens.removeValue(forKey: id)?.camada.removeFromSuperlayer() }

    func manter(_ ids: Set<String>) { itens.keys.filter { !ids.contains($0) }.forEach(tirar) }

    func posicionar() { semAnimar { itens.values.forEach { colocar($0.camada, $0.coord) } } }

    private func colocar(_ camada: CALayer, _ c: CLLocationCoordinate2D) {
        guard let mapa else { return }
        camada.position = mapa.convert(c, toPointTo: self)
    }

    private func semAnimar(_ f: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        f()
        CATransaction.commit()
    }
}

/// Ícone com o rótulo embaixo, numa imagem só.
struct Desenho: Hashable {
    enum Tipo { case janela, grande, naVista, comum }
    var tipo: Tipo
    var rotulo = ""
    var rumo = 0

    @MainActor private static var prontas: [Desenho: NSImage] = [:]

    @MainActor var imagem: NSImage {
        if let i = Self.prontas[self] { return i }
        if Self.prontas.count > 600 { Self.prontas = [:] }
        let i = desenhar()
        Self.prontas[self] = i
        return i
    }

    private func desenhar() -> NSImage {
        let raio: CGFloat = tipo == .grande ? 17 : 11
        let sombra = NSShadow()
        sombra.shadowColor = .black
        sombra.shadowBlurRadius = 3
        let texto = NSAttributedString(string: rotulo, attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.white, .shadow: sombra])
        let t = rotulo.isEmpty ? .zero : texto.size()
        // O centro da imagem é o ponto no mapa, então sobra em cima o mesmo espaço do rótulo embaixo.
        let tam = NSSize(width: max(raio * 2, t.width + 6), height: raio * 2 + t.height * 2)
        return NSImage(size: tam, flipped: false) { q in
            let c = NSPoint(x: q.midX, y: q.midY)
            texto.draw(at: NSPoint(x: c.x - t.width / 2, y: c.y - raio - t.height + 2))
            if tipo == .janela {
                let bola = NSBezierPath(ovalIn: NSRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12))
                #if TESTE
                NSColor(red: 1, green: 0, blue: 1, alpha: 1).setFill()
                #else
                NSColor.white.setFill()
                #endif
                bola.fill()
                NSColor(red: 0.2, green: 0.32, blue: 0.44, alpha: 1).setStroke()
                bola.lineWidth = 3
                bola.stroke()
                return true
            }
            let cor = tipo == .grande ? NSColor(red: 0.93, green: 0.80, blue: 0.52, alpha: 1) : NSColor.white.withAlphaComponent(tipo == .naVista ? 1 : 0.92)
            let conf = NSImage.SymbolConfiguration(pointSize: tipo == .grande ? 24 : 13, weight: tipo == .grande ? .bold : .regular).applying(.init(paletteColors: [cor]))
            guard let av = NSImage(systemSymbolName: "airplane", accessibilityDescription: nil)?.withSymbolConfiguration(conf) else { return true }
            sombra.set()
            let giro = NSAffineTransform()
            giro.translateX(by: c.x, yBy: c.y)
            giro.rotate(byDegrees: CGFloat(90 - rumo))
            giro.concat()
            av.draw(in: NSRect(x: -av.size.width / 2, y: -av.size.height / 2, width: av.size.width, height: av.size.height))
            return true
        }
    }
}

extension Ponto {
    var coord: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}
