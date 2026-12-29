import SwiftUI

/// Everything happening near you: events, night, and the treasures closest to you.
/// Opens from the one chip under the % on the map.
struct AroundYouSheet: View {
    @ObservedObject private var hunter = TreasureHunter.shared
    @ObservedObject private var tracker = Tracker.shared
    @ObservedObject private var weather = WeatherWatch.shared
    @ObservedObject private var sky = DayNight.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(caps: "Right now", title: "Around you")
                let events = MapChip.events
                if !events.isEmpty {
                    SectionLabel(text: "Events")
                    VStack(spacing: 0) {
                        ForEach(Array(events.enumerated()), id: \.offset) { i, e in
                            HStack(spacing: 14) {
                                Image(systemName: e.symbol).font(.system(size: 18, weight: .light))
                                    .foregroundStyle(e.tint).frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(e.title).font(Theme.title(16)).foregroundStyle(Theme.text)
                                    Text(e.detail).font(.system(size: 12)).foregroundStyle(Theme.dim)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .accessibilityElement(children: .combine)
                            if i < events.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 74) }
                        }
                    }
                    .panel()
                }
                SectionLabel(text: "Treasure nearby")
                if nearby.isEmpty {
                    EmptyState(symbol: "sparkle.magnifyingglass",
                               title: tracker.hasAny ? "Nothing close by" : "Location is off",
                               detail: tracker.hasAny ? "Chests and gems hide in the fog. Head somewhere new to find them."
                                                      : "Allow location to see treasure near you.")
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(nearby.enumerated()), id: \.element.id) { i, t in
                            treasureRow(t)
                            if i < nearby.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 74) }
                        }
                    }
                    .panel()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }

    private var nearby: [Treasure] {
        guard let c = tracker.location?.coordinate else { return [] }
        return hunter.nearby
            .filter { $0.coordinate.distance(to: c) < 3300 }
            .sorted { $0.coordinate.distance(to: c) < $1.coordinate.distance(to: c) }
            .prefix(8).map { $0 }
    }

    private func treasureRow(_ t: Treasure) -> some View {
        HStack(spacing: 14) {
            Image(uiImage: TreasureIcon.image(for: t.kind)).resizable().frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(t.kind == .landmark ? t.title : t.kind.name).font(Theme.title(16)).foregroundStyle(Theme.text).lineLimit(1)
                Text("\(hunter.distanceText(t, from: tracker.location?.coordinate)) · \(hint(t))")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            Spacer()
            Text("+\(t.xp) XP").font(.system(size: 13)).monospacedDigit().foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func hint(_ t: Treasure) -> String {
        switch t.kind {
        case .landmark: return "visit to collect"
        case .bounty: return "today only"
        case .moonstone: return "only out at night"
        default: return "hidden in the fog"
        }
    }
}

/// The single chip under the %: the most important thing going on, plus how many more.
struct MapChip {
    struct Event {
        let symbol: String
        let title: String
        let detail: String
        let tint: Color
    }

    static var events: [Event] {
        var list: [Event] = []
        let w = WeatherWatch.shared
        if let c = w.condition, w.bonusActive {
            list.append(Event(symbol: c.symbol, title: "\(c.name) event", detail: "2× Shards while it lasts", tint: c.tint))
        }
        if let e = SeasonEvent.current {
            list.append(Event(symbol: e.symbol, title: "\(e.name) event", detail: "Until \(e.endText) · \(e.blurb)", tint: Theme.teal))
        }
        if DayNight.shared.isNight {
            list.append(Event(symbol: "moon.stars", title: "Night", detail: "Moonstones are out until sunrise", tint: Theme.ink))
        }
        return list
    }
}
