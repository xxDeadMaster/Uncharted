import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @ObservedObject private var tracker = Tracker.shared
    @AppStorage(SettingKey.fogStyle) private var styleRaw = FogStyle.clouds.rawValue
    @AppStorage(SettingKey.background) private var background = true
    @AppStorage(SettingKey.flying) private var flying = true
    @AppStorage(SettingKey.battery) private var battery = BatteryMode.smart.rawValue
    @AppStorage(SettingKey.hideHome) private var hideHome = false
    @AppStorage(SettingKey.units) private var units = "imperial"
    @State private var importing = false
    @State private var importProgress: Double?
    @State private var message: String?
    @State private var confirmReset = false

    var body: some View {
        List {
            Section("Fog style") {
                HStack(spacing: 10) {
                    ForEach(FogStyle.allCases) { s in styleButton(s) }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                Toggle(isOn: $background) {
                    label("Uncover in the background", "Keeps clearing fog with the app closed")
                }
                .onChange(of: background) { _, on in
                    if on && !tracker.hasAlways { tracker.requestPermission() }
                    tracker.applySettings()
                }
                if background && !tracker.hasAlways {
                    Button("Allow \u{201C}Always\u{201D} location in Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .foregroundStyle(Theme.gold)
                }
                Toggle(isOn: $flying) { label("Uncover while flying", "Wide band; works in airplane mode") }
                Picker(selection: $battery) {
                    ForEach(BatteryMode.allCases) { Text($0.label).tag($0.rawValue) }
                } label: {
                    label("Battery use", (BatteryMode(rawValue: battery) ?? .smart).detail)
                }
                .onChange(of: battery) { _, _ in tracker.applySettings() }
            } header: {
                Text("Tracking")
            }

            Section {
                Toggle(isOn: $hideHome) { label("Hide my home area", "Stays fogged in replays") }
                    .onChange(of: hideHome) { _, on in
                        if on && UserDefaults.standard.object(forKey: SettingKey.homeLat) == nil {
                            message = tracker.setHomeHere() ? "Home set to where you are now." : "Turn on location first."
                        }
                    }
                if hideHome {
                    Button("Set home to where I am now") {
                        message = tracker.setHomeHere() ? "Home updated." : "Location isn't available yet."
                    }
                }
                Button {
                    importing = true
                } label: {
                    HStack {
                        label("Import Google location history", "Clears the fog where you've been before")
                        Spacer()
                        if let p = importProgress { ProgressView(value: p).frame(width: 60) } else {
                            Image(systemName: "chevron.right").foregroundStyle(Theme.dim)
                        }
                    }
                }
                .foregroundStyle(Theme.text)
                .disabled(importProgress != nil)
            } header: {
                Text("Privacy & data")
            } footer: {
                Text("Your map and trips stay on this iPhone. Nothing is uploaded unless you share it. To get your Google history: in Google Maps on your phone open Settings › Personal content › Export Timeline data, then pick the file here.")
            }

            Section("Units") {
                Picker("Distances", selection: $units) {
                    Text("Miles").tag("imperial")
                    Text("Kilometers").tag("metric")
                }
                .pickerStyle(.segmented)
            }

            Section {
                Button("Start over", role: .destructive) { confirmReset = true }
            } footer: {
                Text("Uncharted 1.0")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationTitle("Settings")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            importProgress = 0
            HistoryImporter.importFile(url, progress: { importProgress = $0 }) { outcome in
                importProgress = nil
                switch outcome {
                case .success(let o):
                    message = "Imported \(o.points.formatted()) points and uncovered \(Units.area(o.newKm2))."
                case .failure(let e):
                    message = e.localizedDescription
                }
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .confirmationDialog("Erase your whole map, trips, XP and badges? This can't be undone.",
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) {
                FogStore.shared.reset()
                GameStore.shared.reset()
                TripStore.shared.reset()
                PlaceBook.shared.reset()
            }
        }
    }

    private func label(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 15))
            Text(detail).font(.system(size: 12)).foregroundStyle(Theme.dim)
        }
    }

    private func styleButton(_ s: FogStyle) -> some View {
        let selected = styleRaw == s.rawValue
        return Button { styleRaw = s.rawValue } label: {
            VStack(spacing: 6) {
                swatch(s).frame(height: 56).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(s.label).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.text)
            }
            .padding(8)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selected ? Theme.teal : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private func swatch(_ s: FogStyle) -> some View {
        switch s {
        case .clouds:
            RadialGradient(colors: [Color(white: 0.86), Color(red: 0.66, green: 0.71, blue: 0.77), Color(red: 0.52, green: 0.57, blue: 0.65)],
                           center: UnitPoint(x: 0.3, y: 0.4), startRadius: 0, endRadius: 60)
        case .treasure:
            RadialGradient(colors: [Color(red: 0.95, green: 0.90, blue: 0.78), Color(red: 0.85, green: 0.75, blue: 0.57), Color(red: 0.55, green: 0.35, blue: 0.17)],
                           center: UnitPoint(x: 0.6, y: 0.5), startRadius: 0, endRadius: 60)
        case .scanner:
            ZStack {
                Color(red: 0.02, green: 0.045, blue: 0.08)
                RoundedRectangle(cornerRadius: 10).stroke(Color(red: 0.16, green: 0.88, blue: 1), lineWidth: 2).blur(radius: 3)
            }
        }
    }
}
