import Foundation
import UserNotifications

enum Permission: Equatable {
    case checking, granted, unanswered, blocked, noBanner
    case failed(String)
}

@MainActor
final class Monitor: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    /// What is on screen. Alerts follow `saved`.
    @Published var settings: Settings { didSet { if settings != oldValue { store(settings, "draft"); findRegion(); recalculate() } } }
    @Published private(set) var saved: Settings
    @Published private(set) var aircraft: [Aircraft] = []
    @Published private(set) var forecasts: [Forecast] = []
    /// Forecasts with the saved settings: they feed the alerts and the menu bar.
    @Published private(set) var confirmed: [Forecast] = []
    @Published private(set) var lastRead: Date?
    @Published private(set) var error: String?
    @Published private(set) var permission = Permission.checking
    /// Extra data for the area of the window, when there is any.
    @Published private(set) var region: Region?
    /// The aircraft clicked on the map or on the list, as of the last reading that had it.
    @Published private(set) var selected: Aircraft?

    private var routes: Routes?
    private var watcher = Watcher()
    private var loop: Task<Void, Never>?
    private let defaults: UserDefaults
    private var activity: NSObjectProtocol?

    override init() {
        // SKY_TEST_SUITE keeps test settings apart from the real ones.
        defaults = ProcessInfo.processInfo.environment["SKY_TEST_SUITE"].flatMap { UserDefaults(suiteName: $0) } ?? .standard
        let d = defaults
        func open(_ key: String, legacy: String) -> Settings? {
            d.data(forKey: key).flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? d.data(forKey: legacy).flatMap(Settings.init(legacy:))
        }
        let current = open("settings", legacy: "ajustes")
        saved = current ?? Settings()
        settings = open("draft", legacy: "rascunho") ?? current ?? Settings()
        super.init()
        findRegion()
        UNUserNotificationCenter.current().delegate = self
        // Without this, macOS spaces out the readings when the app window is closed.
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching flights")
        loop = Task { [weak self] in
            await self?.askPermission()
            while !Task.isCancelled {
                guard let self else { return }
                await self.read()
                try? await Task.sleep(for: .seconds(self.interval))
            }
        }
    }

    private func findRegion() {
        let r = settings.window.location.flatMap { Region.around($0) }
        guard r != region else { return }
        region = r
        routes = r?.routes()
    }

    func wants(_ a: Aircraft) -> Bool { settings.wants(a) }

    var hasChanges: Bool { settings != saved }

    func save() {
        saved = settings
        store(saved, "settings")
        watcher = Watcher()
        recalculate()
    }

    func discard() { settings = saved }

    private var interval: Double {
        settings.window.location == nil ? 3 : aircraft.contains(where: wants) ? 10 : 30
    }

    func readNow() { Task { await read() } }

    func select(_ id: String?) { selected = aircraft.first { $0.id == id } }

    /// The selected aircraft with the age its position has at `now`. Nil without a signal, or when the position is too old to predict from.
    func selected(at now: Date) -> Aircraft? {
        guard var a = selected, let lastRead, aircraft.contains(where: { $0.id == a.id }) else { return nil }
        a.age += max(0, now.timeIntervalSince(lastRead))
        return a.age <= 90 ? a : nil
    }

    private func read() async {
        guard let p = settings.window.location else { return }
        // How far a jet at 270 m/s can be and still arrive in time; 40 km cover the rounding of the center.
        let meters = Double(settings.minutesBefore) * 60 * 270 + settings.window.rangeKm * 1000 + 40_000
        do {
            let new = try await Flights.fetch(near: p, radiusNm: min(250, Int(meters / 1852))), now = Date.now
            let marked = Turn.mark(new, before: aircraft, elapsed: lastRead.map(now.timeIntervalSince) ?? .infinity)
            aircraft = routes?.apply(marked) ?? marked
            lastRead = now
            if let a = aircraft.first(where: { $0.id == selected?.id }) { selected = a }
            error = nil
            recalculate()
            alert()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func recalculate() {
        forecasts = predict(settings)
        confirmed = hasChanges ? predict(saved) : forecasts
    }

    private func predict(_ s: Settings) -> [Forecast] {
        aircraft.filter(s.wants)
            .compactMap { a in s.window.pass(of: a, horizon: Double(s.minutesBefore) * 60).map { Forecast(aircraft: a, pass: $0) } }
            .filter { s.allows($0.pass) }
            .sorted { $0.pass.entersIn < $1.pass.entersIn }
    }

    private func alert() {
        for f in watcher.evaluate(confirmed, at: .now) {
            notify(Phrases.title(f.aircraft, f.pass), Phrases.detail(f.aircraft, f.pass, saved.window), id: f.id)
        }
    }

    func testAlert() {
        notify("Emirates A380 in your window in 4 min",
               "This is a test. Appears on the left, 25° above the horizon, and leaves on the right.", id: "test")
    }

    private func notify(_ title: String, _ body: String, id: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        // Same id: the second alert for an aircraft replaces the first.
        let request = UNNotificationRequest(identifier: id, content: c, trigger: nil)
        Task {
            do {
                try await UNUserNotificationCenter.current().add(request)
                await checkPermission()
            } catch { permission = .failed(error.localizedDescription) }
        }
    }

    private func askPermission() async {
        do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
        catch { permission = .failed(error.localizedDescription) }
        await checkPermission()
    }

    func checkPermission() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        switch s.authorizationStatus {
        case .denied: if case .failed = permission {} else { permission = .blocked }
        case .notDetermined: if case .failed = permission {} else { permission = .unanswered }
        default: permission = s.alertSetting == .disabled || s.alertStyle == .none ? .noBanner : .granted
        }
    }

    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    private func store(_ s: Settings, _ key: String) {
        if let d = try? JSONEncoder().encode(s) { defaults.set(d, forKey: key) }
    }
}
