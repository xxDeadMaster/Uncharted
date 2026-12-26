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
    @AppStorage(SettingKey.dailyGoal) private var goal = DailyGoal.regular.km2
    @AppStorage(SettingKey.weeklyRecap) private var weeklyRecap = true
    @AppStorage(SettingKey.liveActivity) private var liveActivity = true
    @AppStorage(SettingKey.weatherEvents) private var weatherEvents = true
    @ObservedObject private var explorer = Explorer.shared
    @State private var importing = false
    @State private var importProgress: Double?
    @State private var message: String?
    @State private var confirmReset = false

    var body: some View {
        List {
            sideloadSection

            Section {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(explorer.ownedMaps) { s in styleButton(s).frame(width: 104) }
                    }
                }
                .scrollIndicators(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } header: {
                Text("Map design")
            } footer: {
                if let e = SeasonEvent.current {
                    Text("The \(e.name) event covers everyone's map until \(e.endText). Your pick comes back after that.")
                } else if let n = SeasonEvent.next {
                    Text("More map designs are in the Shop. Next event: \(n.name), from \(Calendar.current.monthSymbols[n.start.month - 1]) \(n.start.day).")
                } else {
                    Text("More map designs are in the Shop.")
                }
            }

            Section {
                Picker(selection: $goal) {
                    ForEach(DailyGoal.allCases) { g in
                        Text("\(g.label) · \(Units.area(g.km2))").tag(g.km2)
                    }
                } label: {
                    label("Daily goal", "New ground to fill your ring each day (+25 Shards)")
                }
                Toggle(isOn: $weeklyRecap) { label("Weekly recap", "A summary of your week, Sunday at 6 PM") }
                    .onChange(of: weeklyRecap) { _, _ in Recap.schedule() }
                Toggle(isOn: $liveActivity) { label("Live trip on Lock Screen", "Distance and new ground in the Dynamic Island while you explore") }
                    .onChange(of: liveActivity) { _, on in if on { LiveTrip.shared.sync(force: true) } else { LiveTrip.shared.end() } }
                Toggle(isOn: $weatherEvents) { label("Weather events", "2× Shards when it rains, snows or gets foggy where you are") }
            } header: {
                Text("Goals & updates")
            } footer: {
                Text("Weather comes from Open-Meteo. Only a rough location (about 1 km) is sent to check it.")
            }
            .listRowBackground(Theme.surface.opacity(0.7))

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
                    .foregroundStyle(Theme.accent)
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
            .listRowBackground(Theme.surface.opacity(0.7))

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
            .listRowBackground(Theme.surface.opacity(0.7))

            Section("Units") {
                Picker("Distances", selection: $units) {
                    Text("Miles").tag("imperial")
                    Text("Kilometers").tag("metric")
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Theme.surface.opacity(0.7))

            Section {
                Button("Start over", role: .destructive) { confirmReset = true }
            } footer: {
                Text("Uncharted 2.1")
            }
            .listRowBackground(Theme.surface.opacity(0.7))
        }
        .scrollContentBackground(.hidden)
        .background(AmbientBackground())
        .tint(Theme.accent)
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
        .confirmationDialog("Erase your whole map, trips, XP, badges, Shards and Shop items? Your starter picks stay. This can't be undone.",
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) {
                FogStore.shared.reset()
                GameStore.shared.reset()
                TripStore.shared.reset()
                PlaceBook.shared.reset()
                Explorer.shared.reset()
                QuestBook.shared.reset()
                CollectionBook.shared.reset()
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
                            Caps(text: AppExpiry.expired ? "Ended" : "Reinstall in", color: AppExpiry.endingSoon ? Theme.accent : Theme.dim)
                            Figure(value: "\(days)", unit: days == 1 ? "day" : "days", size: 42)
                        }
                        Spacer()
                        ZStack {
                            Ring(value: AppExpiry.fractionLeft, lineWidth: 2)
                            Image(systemName: "hourglass").font(Theme.title(18)).foregroundStyle(Theme.accent)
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
        .listRowBackground(Theme.surface.opacity(0.7))
    }

    private func label(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 15))
            Text(detail).font(.system(size: 12)).foregroundStyle(Theme.dim)
        }
    }

    private func styleButton(_ s: FogStyle) -> some View {
        let selected = styleRaw == s.rawValue
        return Button {
            if let item = Catalog.item("map." + s.rawValue) { explorer.equip(item) }
            styleRaw = s.rawValue
        } label: {
            VStack(spacing: 6) {
                swatch(s).frame(height: 56).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(s.label).font(.system(size: 12)).foregroundStyle(selected ? Theme.accent : Theme.text)
            }
            .padding(8)
            .panel(16)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(selected ? Theme.accent : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func swatch(_ s: FogStyle) -> some View { MapSwatch(style: s) }
}
