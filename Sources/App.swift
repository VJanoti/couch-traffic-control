import MapKit
import ServiceManagement
import SwiftUI

/// Clicking the app while it is already open brings the map back.
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var openMap: () -> Void = {}

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        Self.openMap()
        return false
    }

    /// Closing the map does not quit the app, which keeps watching from the menu bar.
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }
}

@main
struct CouchTrafficControlApp: App {
    static let name = "Couch Traffic Control"

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var monitor = Monitor()

    var body: some Scene {
        Window(Self.name, id: "map") {
            MapScreen().environmentObject(monitor).frame(minWidth: 860, minHeight: 620)
                .tint(Color(red: 0.42, green: 0.54, blue: 0.65))
        }
        .defaultSize(width: 1080, height: 720)
        .defaultLaunchBehavior(monitor.settings.window.location == nil ? .presented : .suppressed)

        MenuBarExtra {
            MenuBar().environmentObject(monitor)
        } label: {
            MenuBarIcon().environmentObject(monitor)
        }
    }
}

struct MenuBarIcon: View {
    @EnvironmentObject var monitor: Monitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack {
            Image(systemName: "airplane")
            if let f = monitor.confirmed.first {
                Text(Phrases.model(f.aircraft) + (f.pass.entersIn < 5 ? " now" : " " + Phrases.time(f.pass.entersIn)))
            }
        }
        .onAppear {
            AppDelegate.openMap = {
                openWindow(id: "map")
                NSApp.windows.first { $0.title == CouchTrafficControlApp.name && $0.isMiniaturized }?.deminiaturize(nil)
                #if !SNAPSHOT
                NSApp.activate(ignoringOtherApps: true)
                #endif
            }
            #if SNAPSHOT
            Snapshot.schedule(monitor)
            #endif
        }
    }
}

struct MenuBar: View {
    @EnvironmentObject var monitor: Monitor
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        if monitor.saved.window.location == nil {
            Text("Mark your window on the map")
        } else if monitor.confirmed.isEmpty {
            Text(monitor.error ?? "Nothing on its way to your window")
        } else {
            ForEach(monitor.confirmed.prefix(6)) { Text(Phrases.title($0.aircraft, $0.pass)) }
        }
        Divider()
        Button("Open map") { AppDelegate.openMap() }
        Button("Send a test alert") { monitor.testAlert() }
        Toggle("Open at login", isOn: $opensAtLogin)
            .onChange(of: opensAtLogin) { _, on in
                do { try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
                catch { opensAtLogin = SMAppService.mainApp.status == .enabled }
            }
        Divider()
        Button("Quit") { NSApp.terminate(nil) }
    }
}

struct MapScreen: View {
    enum Marking { case nothing, location, heading }

    @EnvironmentObject var monitor: Monitor
    @State private var frame = MapFrame(region: MapScreen.world)
    @State private var marking = Marking.nothing
    @State private var search = ""
    @State private var searchFailed = false
    @State private var picking = false

    static let world = MKCoordinateRegion(center: .init(latitude: 20, longitude: 0), span: .init(latitudeDelta: 110, longitudeDelta: 200))

    private var window: SkyWindow { monitor.settings.window }

    var body: some View {
        HStack(spacing: 0) {
            panel.frame(width: 310)
            Divider()
            map
        }
        .onAppear {
            if window.location == nil { marking = .location } else { showView() }
        }
        .task { await monitor.checkPermission() }
        .sheet(isPresented: $picking) { AlertPicker(settings: $monitor.settings, region: monitor.region) }
    }

    // MARK: Map

    private var map: some View {
        MapView(window: window, aircraft: monitor.aircraft, wants: monitor.wants, frame: frame,
                marking: marking != .nothing, onClick: mark, selected: monitor.selected?.id, onSelect: monitor.select)
            .overlay(alignment: .topTrailing) {
                if let a = monitor.selected, marking == .nothing { WindowView(aircraft: a).padding(14) }
            }
            .overlay(alignment: .top) {
                if marking != .nothing {
                    Text(marking == .location ? "Search for your address or zoom in, then click where your window is"
                                              : "Click something you can see right in the middle of your window")
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        .padding(.top, 14)
                }
            }
    }

    private func mark(_ p: Coordinate) {
        if marking == .location {
            monitor.settings.window.location = p
            marking = .heading
            monitor.readNow()
        } else if let origin = window.location {
            monitor.settings.window.heading = Geo.normalize(Geo.azimuth(from: origin, to: p).rounded())
            marking = .nothing
            showView()
        }
    }

    private func showView() {
        guard let p = window.location else { return }
        let center = Geo.destination(p, heading: window.heading, meters: window.rangeKm * 500)
        frame = MapFrame(region: .init(center: center.clLocation, latitudinalMeters: window.rangeKm * 2400,
                                       longitudinalMeters: window.rangeKm * 2400))
    }

    private func findAddress() {
        guard !search.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = search
        // Prefers results close to the current window, when there is one.
        if let p = window.location { request.region = .init(center: p.clLocation, latitudinalMeters: 45_000, longitudinalMeters: 45_000) }
        Task {
            guard let place = try? await MKLocalSearch(request: request).start().mapItems.first else {
                searchFailed = true
                return
            }
            searchFailed = false
            marking = .location
            frame = MapFrame(region: .init(center: place.location.coordinate, latitudinalMeters: 250, longitudinalMeters: 250))
        }
    }

    // MARK: Panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Fixed height: the list changes with every reading and must not push the controls around.
            onTheWay.padding(18).frame(height: 176, alignment: .topLeading).clipped()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    windowSettings
                    alertSettings
                }
                .padding(18)
            }
            Divider()
            saveBar.padding(.horizontal, 18).padding(.top, 12)
            footer.padding(.horizontal, 18).padding(.vertical, 10)
        }
    }

    private var onTheWay: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("On the way").font(.headline)
            if window.location == nil {
                Text("Mark your window on the map to get started.").foregroundStyle(.secondary)
            } else if monitor.forecasts.isEmpty {
                Text("Nothing expected in the next \(monitor.settings.minutesBefore) min.").foregroundStyle(.secondary)
            }
            ForEach(monitor.forecasts.prefix(monitor.forecasts.count > 2 ? 1 : 2)) { f in
                Button {
                    marking = .nothing
                    monitor.select(f.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Phrases.title(f.aircraft, f.pass)).fontWeight(.medium)
                        Text(Phrases.detail(f.aircraft, f.pass, window)).font(.callout).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).contentShape(Rectangle())
                }
                .buttonStyle(.plain).pointerStyle(.link).help("See it from your window")
            }
            if monitor.forecasts.count > 2 {
                Text("And \(monitor.forecasts.count - 1) more.").font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var windowSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your window").font(.headline)
            TextField("Search address and city", text: $search).textFieldStyle(.roundedBorder).onSubmit(findAddress)
            if searchFailed { Text("Address not found.").font(.callout).foregroundStyle(.secondary) }
            HStack {
                Button(marking == .location ? "Cancel" : "Mark location") {
                    marking = marking == .location ? .nothing : .location
                }
                Button(marking == .heading ? "Cancel" : "Mark direction") {
                    marking = marking == .heading ? .nothing : .heading
                }
                .disabled(window.location == nil)
            }
            slider("Direction", $monitor.settings.window.heading, 0...359, "\(Int(window.heading))° \(compass(window.heading))")
            slider("Width of the view", $monitor.settings.window.width, 20...180, "\(Int(window.width))°")
            slider("Sky starts at", $monitor.settings.window.minElevation, 0...45, "\(Int(window.minElevation))°")
                .help("Angle above the horizon where the buildings end. A fist at arm's length covers about 10°.")
            slider("Sky ends at", $monitor.settings.window.maxElevation, 46...90, "\(Int(window.maxElevation))°")
                .help("Angle where the window frame or the slab above hides the sky.")
            slider("Range", $monitor.settings.window.rangeKm, 5...60, "\(Int(window.rangeKm)) km")
            HStack {
                Text("Altitude above sea level")
                Spacer()
                TextField("Window altitude", value: $monitor.settings.window.altitude, format: .number.precision(.fractionLength(0)))
                    .labelsHidden().textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 70)
                Text("m").foregroundStyle(.secondary)
            }
            .help("The elevation of your city plus 3 m per floor. São Paulo, for example, is at about 760 m.")
        }
    }

    private var alertSettings: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Alerts").font(.headline)
            chosen("Models", Catalog.models.filter { monitor.settings.models.contains($0.id) }.map(\.name))
            chosen("Airlines", monitor.settings.airlines.sorted())
            Button("Choose models and airlines") { picking = true }
            Toggle("Every aircraft, for testing", isOn: $monitor.settings.alertAll)
            altitudeLimit
            Stepper("Alert \(monitor.settings.minutesBefore) min before", value: $monitor.settings.minutesBefore, in: 1...10)
            Button("Send a test alert") { monitor.testAlert() }
            Text(permissionText ?? "If the test does not show up, a Focus mode on your Mac may be holding the alert.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var altitudeLimit: some View {
        Toggle("Limit altitude", isOn: Binding(get: { monitor.settings.maxAltitudeFeet != nil },
                                               set: { monitor.settings.maxAltitudeFeet = $0 ? 10_000 : nil }))
            .help("Only alerts about aircraft that should enter your view below this altitude. It is counted from sea level, so include the elevation of your city.")
        if let feet = monitor.settings.maxAltitudeFeet {
            Stepper("Below \(Int(feet).formatted(.number.locale(Locale(identifier: "en_US")))) ft",
                    value: Binding(get: { feet }, set: { monitor.settings.maxAltitudeFeet = $0 }), in: 1_000...45_000, step: 1_000)
        }
    }

    private func chosen(_ title: String, _ names: [String]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(names.isEmpty ? "None" : names.prefix(4).joined(separator: ", ") + (names.count > 4 ? " and \(names.count - 4) more" : ""))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var saveBar: some View {
        HStack {
            Button("Save") { monitor.save() }
                .buttonStyle(.borderedProminent).keyboardShortcut("s").disabled(!monitor.hasChanges)
            if monitor.hasChanges {
                Button("Discard") {
                    monitor.discard()
                    marking = .nothing
                    showView()
                }
            } else if window.location != nil {
                Text("Settings saved").font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(height: 24)
    }

    private var permissionText: String? {
        switch monitor.permission {
        case .checking, .granted: nil
        case .unanswered: "Your Mac has not been allowed to show the alerts yet."
        case .blocked: "Alerts are blocked in System Settings."
        case .noBanner: "Alerts are allowed, but without a banner. Change the style in System Settings."
        case .failed(let e): "Your Mac refused the alert: \(e)"
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let e = monitor.error {
                Text("\(e). Trying again.")
            } else if let t = monitor.lastRead {
                Text("\(monitor.aircraft.count) aircraft in the area at \(t.formatted(date: .omitted, time: .standard))")
            } else {
                Text(window.location == nil ? "No location marked" : "Looking for flights")
            }
            Text("Data: [adsb.fi](https://adsb.fi) and [adsb.lol](https://adsb.lol)")
        }
        .font(.callout).foregroundStyle(.secondary)
    }

    private func slider(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(name); Spacer(); Text(text).foregroundStyle(.secondary).monospacedDigit() }
            Slider(value: Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0.rounded() }), in: range)
                .controlSize(.small)
        }
    }

    private func compass(_ d: Double) -> String {
        ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Int((d / 45).rounded()) % 8]
    }
}
