import SwiftUI

/// Picks the models and airlines that trigger alerts.
struct AlertPicker: View {
    enum Tab: String, CaseIterable { case models = "Models", airlines = "Airlines" }

    @Binding var settings: Settings
    /// Without a region there are no frequencies to show.
    let region: Region?
    @State var tab = Tab.models
    @State var focus = "747"
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Picker("", selection: $tab) { ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) } }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                Text("You get an alert when the aircraft is one of the checked models or belongs to one of the checked airlines.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(16)
            Divider()
            if tab == .models { models } else { airlines }
            Divider()
            HStack {
                if let r = region {
                    Text("Flights within \(r.radiusKm) km of central \(r.name), \(r.period).").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 780, height: 640)
        .onAppear { focus = Catalog.models.first { settings.models.contains($0.id) }?.id ?? focus }
    }

    private func checked(_ id: String, in set: WritableKeyPath<Settings, Set<String>>) -> Binding<Bool> {
        Binding(get: { settings[keyPath: set].contains(id) }, set: { on in
            if on { settings[keyPath: set].insert(id) } else { settings[keyPath: set].remove(id) }
        })
    }

    // MARK: Models

    private var models: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(AircraftModel.Size.allCases, id: \.self) { size in
                        Text(size.rawValue).font(.headline).padding(.horizontal, 8).padding(.top, size == .large ? 0 : 14).padding(.bottom, 4)
                        ForEach(Catalog.models.filter { $0.size == size }, content: row)
                    }
                }
                .padding(12)
            }
            .frame(width: 330)
            Divider()
            if let m = Catalog.models.first(where: { $0.id == focus }) { sheet(m) }
        }
    }

    private func row(_ m: AircraftModel) -> some View {
        let mark = checked(m.id, in: \.models)
        return HStack(spacing: 8) {
            Toggle(m.name, isOn: Binding(get: { mark.wrappedValue }, set: { mark.wrappedValue = $0; focus = m.id })).labelsHidden()
            Button { focus = m.id } label: {
                HStack {
                    Text(m.name)
                    Spacer()
                    if let r = region { Text(Phrases.frequency(r.flights(m), days: r.days)).font(.callout).foregroundStyle(.secondary) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityHint("Shows the drawing")
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(focus == m.id ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 6))
    }

    private func sheet(_ m: AircraftModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Blueprint(model: m)
            HStack(alignment: .firstTextBaseline) {
                Text(m.name).font(.title3.weight(.semibold))
                Spacer()
                if let r = region { Text("\(Phrases.rarity(r.flights(m), days: r.days)), \(Phrases.frequency(r.flights(m), days: r.days))").foregroundStyle(.secondary) }
            }
            Text(m.summary).fixedSize(horizontal: false, vertical: true)
            Text("Measurements of the \(m.version). Each square is \(Blueprint.meters(Blueprint.gridStep(m))) wide.").font(.callout).foregroundStyle(.secondary)
        }
        .padding(16)
    }

    // MARK: Airlines

    private struct AirlineRow: Identifiable { var id: String; var traffic: Region.Traffic }

    /// The ones seen in the region first, then all the others in alphabetical order.
    private var airlineRows: [AirlineRow] {
        let traffic = region?.traffic() ?? [:]
        return Set(Airlines.names.values).filter { search.isEmpty || $0.localizedStandardContains(search) }
            .map { AirlineRow(id: $0, traffic: traffic[$0] ?? .init()) }
            .sorted { $0.traffic.flights != $1.traffic.flights ? $0.traffic.flights > $1.traffic.flights : $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    private var airlines: some View {
        VStack(spacing: 0) {
            TextField("Search airlines", text: $search).textFieldStyle(.roundedBorder).padding(.horizontal, 20).padding(.top, 14)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 24, alignment: .top), GridItem(.flexible(), alignment: .top)], alignment: .leading, spacing: 12) {
                    ForEach(airlineRows) { a in
                        Toggle(isOn: checked(a.id, in: \.airlines)) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(a.id)
                                    Spacer()
                                    if let r = region, a.traffic.flights > 0 {
                                        Text(Phrases.frequency(a.traffic.flights, days: r.days)).font(.callout).foregroundStyle(.secondary)
                                    }
                                }
                                if !a.traffic.models.isEmpty {
                                    Text(a.traffic.models.joined(separator: ", ")).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            .padding(.leading, 4)
                        }
                    }
                }
                .padding(20)
            }
        }
    }
}
