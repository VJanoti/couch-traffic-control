import MapKit
import ServiceManagement
import SwiftUI

/// Clicar no app já aberto traz o mapa de volta.
final class Delegado: NSObject, NSApplicationDelegate {
    static var abrirMapa: () -> Void = {}

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        Self.abrirMapa()
        return false
    }

    /// Fechar o mapa não encerra o app, que continua vigiando pela barra de menu.
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }
}

@main
struct JanelaDoCeuApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado
    @State private var monitor = Monitor()

    var body: some Scene {
        Window("Janela do Céu", id: "mapa") {
            TelaMapa().environmentObject(monitor).frame(minWidth: 860, minHeight: 620)
                .tint(Color(red: 0.42, green: 0.54, blue: 0.65))
        }
        .defaultSize(width: 1080, height: 720)
        .defaultLaunchBehavior(monitor.ajustes.janela.ponto == nil ? .presented : .suppressed)

        MenuBarExtra {
            MenuBarra().environmentObject(monitor)
        } label: {
            IconeBarra().environmentObject(monitor)
        }
    }
}

struct IconeBarra: View {
    @EnvironmentObject var monitor: Monitor
    @Environment(\.openWindow) private var abrir

    var body: some View {
        HStack {
            Image(systemName: "airplane")
            if let p = monitor.confirmados.first {
                Text(Texto.modelo(p.aviao) + (p.passagem.entra < 5 ? " agora" : " " + Texto.tempo(p.passagem.entra)))
            }
        }
        .onAppear {
            Delegado.abrirMapa = {
                abrir(id: "mapa")
                NSApp.windows.first { $0.title == "Janela do Céu" && $0.isMiniaturized }?.deminiaturize(nil)
                #if !TESTE
                NSApp.activate(ignoringOtherApps: true)
                #endif
            }
            #if TESTE
            Foto.agendar(monitor)
            #endif
        }
    }
}

struct MenuBarra: View {
    @EnvironmentObject var monitor: Monitor
    @State private var iniciaComMac = SMAppService.mainApp.status == .enabled

    var body: some View {
        if monitor.salvos.janela.ponto == nil {
            Text("Marque a sua janela no mapa")
        } else if monitor.confirmados.isEmpty {
            Text(monitor.erro ?? "Nada a caminho da sua janela")
        } else {
            ForEach(monitor.confirmados.prefix(6)) { Text(Texto.titulo($0.aviao, $0.passagem)) }
        }
        Divider()
        Button("Abrir mapa") { Delegado.abrirMapa() }
        Button("Testar aviso") { monitor.testarAviso() }
        Toggle("Abrir ao ligar o Mac", isOn: $iniciaComMac)
            .onChange(of: iniciaComMac) { _, liga in
                do { try liga ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
                catch { iniciaComMac = SMAppService.mainApp.status == .enabled }
            }
        Divider()
        Button("Sair") { NSApp.terminate(nil) }
    }
}

struct TelaMapa: View {
    enum Marcando { case nada, posicao, direcao }

    @EnvironmentObject var monitor: Monitor
    @State private var quadro = Quadro(regiao: TelaMapa.saoPaulo)
    @State private var marcando = Marcando.nada
    @State private var busca = ""
    @State private var buscaSemResultado = false
    @State private var escolhendo = false

    static let saoPaulo = MKCoordinateRegion(center: .init(latitude: -23.56, longitude: -46.65),
                                             latitudinalMeters: 45_000, longitudinalMeters: 45_000)

    private var janela: Janela { monitor.ajustes.janela }

    var body: some View {
        HStack(spacing: 0) {
            painel.frame(width: 310)
            Divider()
            mapa
        }
        .onAppear {
            if janela.ponto == nil { marcando = .posicao } else { verVista() }
        }
        .task { await monitor.conferirPermissao() }
        .sheet(isPresented: $escolhendo) { Escolha(ajustes: $monitor.ajustes) }
    }

    // MARK: Mapa

    private var mapa: some View {
        Mapa(janela: janela, avioes: monitor.avioes, interessa: monitor.interessa, quadro: quadro,
             marcando: marcando != .nada, aoClicar: marcar)
            .overlay(alignment: .top) {
                if marcando != .nada {
                    Text(marcando == .posicao ? "Aproxime o mapa e clique onde fica a sua janela"
                                              : "Clique em algo que vc vê bem no meio da janela")
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        .padding(.top, 14)
                }
            }
    }

    private func marcar(_ p: Ponto) {
        if marcando == .posicao {
            monitor.ajustes.janela.ponto = p
            marcando = .direcao
            monitor.lerAgora()
        } else if let origem = janela.ponto {
            monitor.ajustes.janela.direcao = Geo.normalizar(Geo.azimute(de: origem, para: p).rounded())
            marcando = .nada
            verVista()
        }
    }

    private func verVista() {
        guard let p = janela.ponto else { return }
        let centro = Geo.destino(p, rumo: janela.direcao, metros: janela.alcanceKm * 500)
        quadro = Quadro(regiao: .init(center: centro.coord, latitudinalMeters: janela.alcanceKm * 2400,
                                      longitudinalMeters: janela.alcanceKm * 2400))
    }

    private func buscar() {
        guard !busca.isEmpty else { return }
        let pedido = MKLocalSearch.Request()
        pedido.naturalLanguageQuery = busca
        pedido.region = Self.saoPaulo
        Task {
            guard let lugar = try? await MKLocalSearch(request: pedido).start().mapItems.first else {
                buscaSemResultado = true
                return
            }
            buscaSemResultado = false
            marcando = .posicao
            quadro = Quadro(regiao: .init(center: lugar.location.coordinate, latitudinalMeters: 250, longitudinalMeters: 250))
        }
    }

    // MARK: Painel

    private var painel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Altura fixa: a lista muda a cada leitura e não pode empurrar os controles.
            aCaminho.padding(18).frame(height: 176, alignment: .topLeading).clipped()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ajustesJanela
                    ajustesAviso
                }
                .padding(18)
            }
            Divider()
            barraSalvar.padding(.horizontal, 18).padding(.top, 12)
            rodape.padding(.horizontal, 18).padding(.vertical, 10)
        }
    }

    private var aCaminho: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("A caminho").font(.headline)
            if janela.ponto == nil {
                Text("Marque a sua janela no mapa para começar.").foregroundStyle(.secondary)
            } else if monitor.previstos.isEmpty {
                Text("Nada previsto para os próximos \(monitor.ajustes.antecedenciaMin) min.").foregroundStyle(.secondary)
            }
            ForEach(monitor.previstos.prefix(monitor.previstos.count > 2 ? 1 : 2)) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text(Texto.titulo(p.aviao, p.passagem)).fontWeight(.medium)
                    Text(Texto.detalhe(p.aviao, p.passagem, janela)).font(.callout).foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if monitor.previstos.count > 2 {
                Text("E mais \(monitor.previstos.count - 1).").font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var ajustesJanela: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sua janela").font(.headline)
            TextField("Buscar endereço", text: $busca).textFieldStyle(.roundedBorder).onSubmit(buscar)
            if buscaSemResultado { Text("Endereço não encontrado.").font(.callout).foregroundStyle(.secondary) }
            HStack {
                Button(marcando == .posicao ? "Cancelar" : "Marcar posição") {
                    marcando = marcando == .posicao ? .nada : .posicao
                }
                Button(marcando == .direcao ? "Cancelar" : "Marcar direção") {
                    marcando = marcando == .direcao ? .nada : .direcao
                }
                .disabled(janela.ponto == nil)
            }
            regua("Direção", $monitor.ajustes.janela.direcao, 0...359, "\(Int(janela.direcao))° \(rosa(janela.direcao))")
            regua("Largura da vista", $monitor.ajustes.janela.abertura, 20...180, "\(Int(janela.abertura))°")
            regua("Céu começa em", $monitor.ajustes.janela.elevacaoMinima, 0...45, "\(Int(janela.elevacaoMinima))°")
                .help("Ângulo acima do horizonte em que acabam os prédios. Um punho com o braço esticado mede cerca de 10°.")
            regua("Céu termina em", $monitor.ajustes.janela.elevacaoMaxima, 46...90, "\(Int(janela.elevacaoMaxima))°")
                .help("Ângulo em que o batente ou a laje de cima tampam o céu.")
            regua("Alcance", $monitor.ajustes.janela.alcanceKm, 5...60, "\(Int(janela.alcanceKm)) km")
            regua("Altitude da janela", $monitor.ajustes.janela.altitude, 0...1600, "\(Int(janela.altitude)) m")
                .help("São Paulo fica a uns 760 m do nível do mar. Some 3 m por andar.")
        }
    }

    private var ajustesAviso: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Avisos").font(.headline)
            escolhidos("Modelos", Catalogo.modelos.filter { monitor.ajustes.modelos.contains($0.id) }.map(\.nome))
            escolhidos("Companhias", monitor.ajustes.companhias.sorted())
            Button("Escolher modelos e companhias") { escolhendo = true }
            Toggle("Todos os aviões, para testar", isOn: $monitor.ajustes.avisarTodos)
            Stepper("Avisar \(monitor.ajustes.antecedenciaMin) min antes", value: $monitor.ajustes.antecedenciaMin, in: 1...10)
            Button("Testar aviso") { monitor.testarAviso() }
            Text(textoPermissao ?? "Se o teste não aparecer na tela, o modo Foco do Mac pode estar segurando o aviso.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func escolhidos(_ titulo: String, _ nomes: [String]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
            Text(nomes.isEmpty ? "Nenhum\(titulo == "Companhias" ? "a" : "")" : nomes.prefix(4).joined(separator: ", ") + (nomes.count > 4 ? " e mais \(nomes.count - 4)" : ""))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var barraSalvar: some View {
        HStack {
            Button("Salvar") { monitor.salvar() }
                .buttonStyle(.borderedProminent).keyboardShortcut("s").disabled(!monitor.temMudancas)
            if monitor.temMudancas {
                Button("Descartar") {
                    monitor.descartar()
                    marcando = .nada
                    verVista()
                }
            } else if janela.ponto != nil {
                Text("Ajustes salvos").font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(height: 24)
    }

    private var textoPermissao: String? {
        switch monitor.permissao {
        case .verificando, .liberada: nil
        case .semResposta: "O Mac ainda não recebeu a sua permissão para mostrar os avisos."
        case .bloqueada: "Os avisos estão bloqueados nos Ajustes do Sistema."
        case .semFaixa: "Os avisos estão permitidos, mas sem faixa na tela. Mude o estilo nos Ajustes do Sistema."
        case .falhou(let e): "O Mac recusou o aviso: \(e)"
        }
    }

    private var rodape: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let e = monitor.erro {
                Text("\(e). Tentando de novo.")
            } else if let u = monitor.ultimaLeitura {
                Text("\(monitor.avioes.count) aviões na região às \(u.formatted(date: .omitted, time: .standard))")
            } else {
                Text(janela.ponto == nil ? "Sem posição marcada" : "Buscando voos")
            }
            Text("Dados: [adsb.fi](https://adsb.fi) e [adsb.lol](https://adsb.lol)")
        }
        .font(.callout).foregroundStyle(.secondary)
    }

    private func regua(_ nome: String, _ valor: Binding<Double>, _ faixa: ClosedRange<Double>, _ texto: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(nome); Spacer(); Text(texto).foregroundStyle(.secondary).monospacedDigit() }
            Slider(value: Binding(get: { valor.wrappedValue }, set: { valor.wrappedValue = $0.rounded() }), in: faixa)
                .controlSize(.small)
        }
    }

    private func rosa(_ g: Double) -> String {
        ["N", "NE", "L", "SE", "S", "SO", "O", "NO"][Int((g / 45).rounded()) % 8]
    }
}
