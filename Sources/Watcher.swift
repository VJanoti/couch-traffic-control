import Foundation

struct Forecast: Identifiable {
    var aircraft: Aircraft
    var pass: Pass
    var id: String { aircraft.id }
}

/// Decides when to alert: once when the pass is predicted and again when the aircraft enters the view.
struct Watcher {
    /// Readings in a row that have to predict the pass before the first alert. Filters out aircraft in the middle of a turn.
    var confirmations = 2

    private struct State { var streak = 0; var early: Date?; var now: Date?; var seen = Date.distantPast }
    private var states: [String: State] = [:]

    init(confirmations: Int = 2) { self.confirmations = confirmations }

    mutating func evaluate(_ forecasts: [Forecast], at now: Date) -> [Forecast] {
        states = states.filter { now.timeIntervalSince($0.value.seen) < 1800 }
        let ids = Set(forecasts.map(\.id))
        for k in states.keys where !ids.contains(k) { states[k]!.streak = 0 }
        return forecasts.filter { f in
            var s = states[f.id] ?? State()
            defer { states[f.id] = s }
            s.seen = now
            s.streak += 1
            if s.now != nil { return false }
            if f.pass.entersIn < 5 { s.now = now; return true }
            guard s.early == nil, s.streak >= confirmations else { return false }
            s.early = now
            return true
        }
    }
}
