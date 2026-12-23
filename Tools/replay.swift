import Foundation
// Replays a recording of real flights and compares predictions on the same data: straight line, with turns, and with turns and routes.
// Usage: replay <folder> <latitude> <longitude> <window altitude in m> <minutes before> [Regions/city]. The folder has one <unix seconds>-a.json (adsb.fi) and,
// optionally, one <unix seconds>-b.json (adsb.lol) every 10 s.
// It uses 36 windows: 9 points on a 15 km grid around the given point, each one facing north, east, south and west.
@main struct Replay {
    struct Early { var t: Double; var arrival: Double }

    static func main() {
        let a = CommandLine.arguments, folder = URL(fileURLWithPath: a[1]), p = Coordinate(lat: Double(a[2])!, lon: Double(a[3])!)
        let altitude = Double(a[4])!, horizon = Double(a[5])! * 60
        var windows: [SkyWindow] = []
        for dy in [-0.14, 0, 0.14] { for dx in [-0.15, 0, 0.15] { for d in [0.0, 90, 180, 270] {
            windows.append(SkyWindow(location: Coordinate(lat: p.lat + dy, lon: p.lon + dx), heading: d, width: 90, altitude: altitude))
        } } }
        let names = (try! FileManager.default.contentsOfDirectory(atPath: folder.path)).filter { $0.hasSuffix(".json") }
        let times = Set(names.map { Int($0.prefix { $0 != "-" })! }).sorted()
        let readings: [(t: Double, aircraft: [Aircraft])] = times.map { t in
            let r = ["a", "b"].compactMap { try? Data(contentsOf: folder.appendingPathComponent("\(t)-\($0).json")) }.compactMap(Flights.parse)
            return (Double(t - times[0]), Flights.merge(r))
        }
        let end = readings.last!.t
        print("\(readings.count) readings in \(Int(end / 60)) min, alerts \(Int(horizon / 60)) min before")

        var turns = readings
        for i in readings.indices.dropFirst() { turns[i].aircraft = Turn.mark(readings[i].aircraft, before: turns[i - 1].aircraft, elapsed: readings[i].t - readings[i - 1].t) }
        var cases = [("Straight line", readings), ("With turns", turns)]
        if a.count > 6, let routes = Region.load(URL(fileURLWithPath: a[6]))?.routes() {
            cases.append(("With turns and routes", turns.map { ($0.t, routes.apply($0.aircraft)) }))
        }
        print("prediction | early alerts | confirmed | passes announced early | median notice")
        for (label, readings) in cases {
            let forecasts = readings.map { r in windows.map { w in r.aircraft.compactMap { x in w.pass(of: x, horizon: horizon).map { Forecast(aircraft: x, pass: $0) } } } }
            // Real entry: first reading with the aircraft in view.
            var real: [String: Double] = [:]
            for (r, perWindow) in zip(readings, forecasts) { for (n, fs) in perWindow.enumerated() { for f in fs where f.pass.entersIn < 5 {
                if real["\(f.id)/\(n)"] == nil { real["\(f.id)/\(n)"] = r.t }
            } } }
            var watchers = windows.map { _ in Watcher() }, early: [String: Early] = [:]
            for (r, perWindow) in zip(readings, forecasts) { for (n, fs) in perWindow.enumerated() {
                for f in watchers[n].evaluate(fs, at: Date(timeIntervalSince1970: r.t)) where f.pass.entersIn >= 5 {
                    early["\(f.id)/\(n)"] = Early(t: r.t, arrival: r.t + f.pass.entersIn)
                }
            } }
            // Confirmed: entered up to 2 min after the predicted time. Deadlines after the end of the recording do not count.
            let due = early.filter { real[$0.key] != nil || $0.value.arrival + 120 < end }
            let right = due.filter { k, v in real[k].map { $0 >= v.t && $0 <= v.arrival + 120 } ?? false }
            // Passes in the first 60 s leave no time for an alert.
            let passes = real.filter { $0.value >= 60 }
            let notice = passes.compactMap { k, t in early[k].map { t - $0.t } }.filter { $0 > 0 }.sorted()
            print("\(label) | \(due.count) | \(right.count) (\(due.isEmpty ? 0 : right.count * 100 / due.count)%) | \(notice.count) of \(passes.count) | \(notice.isEmpty ? 0 : Int(notice[notice.count / 2])) s")
        }
    }
}
