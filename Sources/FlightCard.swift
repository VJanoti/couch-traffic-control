import SwiftUI

/// Route, registration, altitude and speed of the selected aircraft, as of its last reading.
struct FlightCard: View {
    let aircraft: Aircraft
    @State private var route = FlightRoute.Lookup.searching

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
            row("Usual route", Phrases.route(route))
            row("Registration", aircraft.registration.isEmpty ? "Not available" : aircraft.registration)
            row("Altitude", Phrases.altitude(aircraft))
            row("Speed", aircraft.speed.map(Phrases.speed) ?? "Not available")
        }
        .font(.callout).monospacedDigit()
        .task(id: aircraft.callsign) {
            route = .searching
            while !Task.isCancelled {
                let answer = await FlightRoute.fetch(aircraft.callsign)
                // Another aircraft may have been selected before the answer came.
                if Task.isCancelled { return }
                route = answer
                guard answer == .failed else { return }
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary).fixedSize()
            Text(value).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
