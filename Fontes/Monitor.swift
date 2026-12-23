import Foundation
import UserNotifications

struct Ajustes: Codable, Equatable {
    var janela = Janela()
    var avisar747 = true
    var avisarA380 = true
    /// Para calibrar a janela sem esperar um 747.
    var avisarTodos = false
    var antecedenciaMin = 5
}

enum Permissao: Equatable {
    case verificando, liberada, semResposta, bloqueada, semFaixa
    case falhou(String)
}

@MainActor
final class Monitor: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    /// O que está na tela. Os avisos seguem `salvos`.
    @Published var ajustes: Ajustes { didSet { if ajustes != oldValue { guardar(ajustes, "rascunho"); recalcular() } } }
    @Published private(set) var salvos: Ajustes
    @Published private(set) var avioes: [Aviao] = []
    @Published private(set) var previstos: [Previsto] = []
    /// Previsão com os ajustes salvos: alimenta os avisos e a barra de menu.
    @Published private(set) var confirmados: [Previsto] = []
    @Published private(set) var ultimaLeitura: Date?
    @Published private(set) var erro: String?
    @Published private(set) var permissao = Permissao.verificando

    private var vigia = Vigia()
    private let rotas = Rotas.doApp()
    private var laco: Task<Void, Never>?
    private let guarda: UserDefaults
    private var atividade: NSObjectProtocol?

    override init() {
        // JANELA_TESTE separa os ajustes de teste dos ajustes de verdade.
        guarda = ProcessInfo.processInfo.environment["JANELA_TESTE"].flatMap { UserDefaults(suiteName: $0) } ?? .standard
        let g = guarda
        func abrir(_ chave: String) -> Ajustes? { g.data(forKey: chave).flatMap { try? JSONDecoder().decode(Ajustes.self, from: $0) } }
        salvos = abrir("ajustes") ?? Ajustes()
        ajustes = abrir("rascunho") ?? abrir("ajustes") ?? Ajustes()
        super.init()
        UNUserNotificationCenter.current().delegate = self
        // Sem isto o macOS espaça as leituras quando a janela do app está fechada.
        atividade = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Vigiar voos")
        laco = Task { [weak self] in
            await self?.pedirPermissao()
            while !Task.isCancelled {
                guard let self else { return }
                await self.ler()
                try? await Task.sleep(for: .seconds(self.intervalo))
            }
        }
    }

    func interessa(_ a: Aviao) -> Bool { interessa(a, ajustes) }

    private func interessa(_ a: Aviao, _ s: Ajustes) -> Bool {
        s.avisarTodos || (s.avisar747 && a.ehJumbo) || (s.avisarA380 && a.ehA380)
    }

    var temMudancas: Bool { ajustes != salvos }

    func salvar() {
        salvos = ajustes
        guardar(salvos, "ajustes")
        vigia = Vigia()
        recalcular()
    }

    func descartar() { ajustes = salvos }

    private var intervalo: Double {
        ajustes.janela.ponto == nil ? 3 : avioes.contains(where: interessa) ? 10 : 30
    }

    func lerAgora() { Task { await ler() } }

    private func ler() async {
        guard let p = ajustes.janela.ponto else { return }
        // Até onde um jato a 270 m/s pode estar e ainda chegar dentro da antecedência; 40 km cobrem o arredondamento.
        let metros = Double(ajustes.antecedenciaMin) * 60 * 270 + ajustes.janela.alcanceKm * 1000 + 40_000
        do {
            let novos = try await Voos.buscar(perto: p, raioMn: min(250, Int(metros / 1852))), agora = Date.now
            let marcados = Curva.marcar(novos, antes: avioes, passaram: ultimaLeitura.map(agora.timeIntervalSince) ?? .infinity)
            avioes = rotas?.aplicar(marcados) ?? marcados
            ultimaLeitura = agora
            erro = nil
            recalcular()
            avisar()
        } catch {
            self.erro = error.localizedDescription
        }
    }

    private func recalcular() {
        previstos = prever(ajustes)
        confirmados = temMudancas ? prever(salvos) : previstos
    }

    private func prever(_ s: Ajustes) -> [Previsto] {
        avioes.filter { interessa($0, s) }
            .compactMap { a in s.janela.passagem(de: a, horizonte: Double(s.antecedenciaMin) * 60).map { Previsto(aviao: a, passagem: $0) } }
            .sorted { $0.passagem.entra < $1.passagem.entra }
    }

    private func avisar() {
        for p in vigia.avaliar(confirmados, em: .now) {
            notificar(Texto.titulo(p.aviao, p.passagem), Texto.detalhe(p.aviao, p.passagem, salvos.janela), id: p.id)
        }
    }

    func testarAviso() {
        notificar("A380 da Emirates na sua janela em 4 min",
                  "Exemplo de aviso. Aparece à esquerda, 25° acima do horizonte e some à direita.", id: "exemplo")
    }

    private func notificar(_ titulo: String, _ corpo: String, id: String) {
        let c = UNMutableNotificationContent()
        c.title = titulo
        c.body = corpo
        c.sound = .default
        // Mesmo id: o segundo aviso do avião substitui o primeiro.
        let pedido = UNNotificationRequest(identifier: id, content: c, trigger: nil)
        Task {
            do {
                try await UNUserNotificationCenter.current().add(pedido)
                await conferirPermissao()
            } catch { permissao = .falhou(error.localizedDescription) }
        }
    }

    private func pedirPermissao() async {
        #if !TESTE
        do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
        catch { permissao = .falhou(error.localizedDescription) }
        #endif
        await conferirPermissao()
        if ProcessInfo.processInfo.environment["JANELA_DIAG"] != nil {
            let s = await UNUserNotificationCenter.current().notificationSettings()
            print("rotas:", rotas?.pontos ?? 0, "pontos")
            print("permissao:", permissao, "| status", s.authorizationStatus.rawValue, "alerta", s.alertSetting.rawValue, "estilo", s.alertStyle.rawValue, "som", s.soundSetting.rawValue)
            for n in await UNUserNotificationCenter.current().deliveredNotifications() { print("já na Central:", n.date, "|", n.request.content.title, "|", n.request.content.body) }
            testarAviso()
            try? await Task.sleep(for: .seconds(2))
            let entregues = await UNUserNotificationCenter.current().deliveredNotifications()
            print("depois do envio:", permissao, "| na Central:", entregues.map { "\($0.request.identifier) \($0.date)" }, "| pediu faixa:", pediuFaixa)
            exit(0)
        }
    }

    func conferirPermissao() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        switch s.authorizationStatus {
        case .denied: if case .falhou = permissao {} else { permissao = .bloqueada }
        case .notDetermined: if case .falhou = permissao {} else { permissao = .semResposta }
        default: permissao = s.alertSetting == .disabled || s.alertStyle == .none ? .semFaixa : .liberada
        }
    }

    private var pediuFaixa = 0

    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        await MainActor.run { pediuFaixa += 1 }
        return [.banner, .list, .sound]
    }

    private func guardar(_ s: Ajustes, _ chave: String) {
        if let d = try? JSONEncoder().encode(s) { guarda.set(d, forKey: chave) }
    }
}
