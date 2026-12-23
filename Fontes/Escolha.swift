import SwiftUI

/// Escolha dos modelos e das companhias que geram aviso.
struct Escolha: View {
    enum Aba: String, CaseIterable { case modelos = "Modelos", companhias = "Companhias" }

    @Binding var ajustes: Ajustes
    @State var aba = Aba.modelos
    @State var foco = "747"
    @Environment(\.dismiss) private var fechar

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Picker("", selection: $aba) { ForEach(Aba.allCases, id: \.self) { Text($0.rawValue) } }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                Text("O aviso vem quando o avião é de um modelo marcado ou de uma companhia marcada.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(16)
            Divider()
            if aba == .modelos { modelos } else { companhias }
            Divider()
            HStack {
                Text("Voos a até 30 km do centro de São Paulo, média de 19 a 21/12/2026.").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Pronto") { fechar() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 780, height: 640)
        .onAppear { foco = Catalogo.modelos.first { ajustes.modelos.contains($0.id) }?.id ?? foco }
    }

    private func marcado(_ id: String, em conjunto: WritableKeyPath<Ajustes, Set<String>>) -> Binding<Bool> {
        Binding(get: { ajustes[keyPath: conjunto].contains(id) }, set: { liga in
            if liga { ajustes[keyPath: conjunto].insert(id) } else { ajustes[keyPath: conjunto].remove(id) }
        })
    }

    // MARK: Modelos

    private var modelos: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Modelo.Porte.allCases, id: \.self) { porte in
                        Text(porte.rawValue).font(.headline).padding(.horizontal, 8).padding(.top, porte == .grande ? 0 : 14).padding(.bottom, 4)
                        ForEach(Catalogo.modelos.filter { $0.porte == porte }, content: linha)
                    }
                }
                .padding(12)
            }
            .frame(width: 330)
            Divider()
            if let m = Catalogo.modelos.first(where: { $0.id == foco }) { ficha(m) }
        }
    }

    private func linha(_ m: Modelo) -> some View {
        let marca = marcado(m.id, em: \.modelos)
        return HStack(spacing: 8) {
            Toggle(m.nome, isOn: Binding(get: { marca.wrappedValue }, set: { marca.wrappedValue = $0; foco = m.id })).labelsHidden()
            Button { foco = m.id } label: {
                HStack {
                    Text(m.nome)
                    Spacer()
                    Text(Texto.frequencia(m.voos)).font(.callout).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityHint("Mostra o desenho")
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(foco == m.id ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 6))
    }

    private func ficha(_ m: Modelo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Planta(modelo: m)
            HStack(alignment: .firstTextBaseline) {
                Text(m.nome).font(.title3.weight(.semibold))
                Spacer()
                Text("\(Texto.raridade(m.voos)), \(Texto.frequencia(m.voos))").foregroundStyle(.secondary)
            }
            Text(m.resumo).fixedSize(horizontal: false, vertical: true)
            Text("Medidas do \(m.versao). Cada quadrado tem \(Planta.metros(Planta.quadro(m))).").font(.callout).foregroundStyle(.secondary)
        }
        .padding(16)
    }

    // MARK: Companhias

    private var companhias: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 24, alignment: .top), GridItem(.flexible(), alignment: .top)], alignment: .leading, spacing: 12) {
                ForEach(Catalogo.companhias) { c in
                    Toggle(isOn: marcado(c.nome, em: \.companhias)) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(c.nome)
                                Spacer()
                                Text(Texto.frequencia(c.voos)).font(.callout).foregroundStyle(.secondary)
                            }
                            if !c.modelos.isEmpty {
                                Text(c.modelos.joined(separator: ", ")).font(.callout).foregroundStyle(.secondary).lineLimit(1)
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
