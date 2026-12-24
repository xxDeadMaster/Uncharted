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
    @AppStorage(SettingKey.expiryReminder) private var expiryReminder = true
    @State private var importing = false
    @State private var importProgress: Double?
    @State private var message: String?
    @State private var confirmReset = false

    var body: some View {
        List {
            sideloadSection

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
            .listRowBackground(Theme.surface)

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
            .listRowBackground(Theme.surface)

            Section("Units") {
                Picker("Distances", selection: $units) {
                    Text("Miles").tag("imperial")
                    Text("Kilometers").tag("metric")
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Theme.surface)

            Section {
                Button("Start over", role: .destructive) { confirmReset = true }
            } footer: {
                Text("Uncharted 1.2")
            }
            .listRowBackground(Theme.surface)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .tint(Theme.gold)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.ground, for: .navigationBar)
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

    /// How long until the free sideload stops working, with reminders.
    @ViewBuilder private var sideloadSection: some View {
        Section {
            if let days = AppExpiry.daysLeft {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Caps(text: AppExpiry.expired ? "Ended" : "Reinstall in", color: AppExpiry.endingSoon ? Theme.gold : Theme.dim)
                            Figure(value: "\(days)", unit: days == 1 ? "day" : "days", size: 42)
                        }
                        Spacer()
                        ZStack {
                            Ring(value: AppExpiry.fractionLeft, lineWidth: 2)
                            Image(systemName: "hourglass").font(.system(size: 18, weight: .light)).foregroundStyle(Theme.gold)
                        }
                        .frame(width: 58, height: 58)
                    }
                    Text("Works until \(AppExpiry.untilText ?? "")")
                        .font(.system(size: 13)).foregroundStyle(Theme.text)
                    Text("Free sideloads last 7 days. Plug in and reinstall with Sideloadly before then — your map, trips and badges are kept.")
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
                Toggle(isOn: $expiryReminder) {
                    label("Remind me", "A notification a day before, and again 2 hours before")
                }
                .onChange(of: expiryReminder) { _, _ in AppExpiry.scheduleReminders() }
            } else {
                label("Install date unknown", "The countdown appears when Uncharted is installed with Sideloadly.")
            }
        } header: {
            Text("Sideload")
        }
        .listRowBackground(Theme.surface)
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
                Text(s.label).font(.system(size: 12)).foregroundStyle(selected ? Theme.gold : Theme.text)
            }
            .padding(8)
            .panel(16)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(selected ? Theme.gold : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private func swatch(_ s: FogStyle) -> some View {
        switch s {
        case .clouds:
            RadialGradient(colors: [Color(white: 0.34), Color(white: 0.2), Color(white: 0.08)],
                           center: UnitPoint(x: 0.35, y: 0.4), startRadius: 0, endRadius: 70)
        case .treasure:
            RadialGradient(colors: [Color(red: 0.93, green: 0.88, blue: 0.78), Color(red: 0.78, green: 0.68, blue: 0.52), Color(red: 0.30, green: 0.20, blue: 0.10)],
                           center: UnitPoint(x: 0.55, y: 0.5), startRadius: 0, endRadius: 70)
        case .scanner:
            ZStack {
                Color(red: 0.03, green: 0.035, blue: 0.045)
                Canvas { ctx, size in
                    var p = Path()
                    stride(from: 0.0, through: size.width, by: 9).forEach { x in p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)) }
                    stride(from: 0.0, through: size.height, by: 9).forEach { y in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) }
                    ctx.stroke(p, with: .color(Theme.gold.opacity(0.25)), lineWidth: 0.5)
                }
            }
        }
    }
}
