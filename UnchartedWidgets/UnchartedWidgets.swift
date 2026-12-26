import WidgetKit
import SwiftUI
import ActivityKit

private enum W {
    // Field Journal paper for the Home Screen and Lock Screen.
    static let ground = Color(red: 0.949, green: 0.914, blue: 0.839)
    static let surface = Color(red: 0.984, green: 0.965, blue: 0.918)
    static let text = Color(red: 0.180, green: 0.129, blue: 0.086)
    static let dim = Color(red: 0.420, green: 0.322, blue: 0.220)
    static let accent = Color(red: 0.710, green: 0.314, blue: 0.180)
    static let teal = Color(red: 0.243, green: 0.420, blue: 0.282)
    static let gold = Color(red: 0.243, green: 0.420, blue: 0.282)
    static let track = Color(red: 0.227, green: 0.165, blue: 0.110).opacity(0.15)
}

/// The Dynamic Island is always black, so it gets light versions of the same colors.
private enum D {
    static let text = Color(red: 0.949, green: 0.941, blue: 0.925)
    static let dim = Color(red: 0.70, green: 0.66, blue: 0.60)
    static let accent = Color(red: 0.88, green: 0.54, blue: 0.39)
    static let teal = Color(red: 0.56, green: 0.83, blue: 0.64)
    static let gold = Color(red: 0.56, green: 0.83, blue: 0.64)
    static let track = Color.white.opacity(0.15)
}

@main
struct UnchartedWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        MapWidget()
        TripLiveActivity()
    }
}

// MARK: - Live Activity

struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { context in
            LockScreenTrip(context: context)
                .activityBackgroundTint(W.ground)
                .activitySystemActionForegroundColor(W.accent)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(context.state.mode, systemImage: context.state.symbol)
                            .font(.system(size: 12)).foregroundStyle(D.teal)
                        Text(context.state.distance).font(.system(size: 22, weight: .light)).monospacedDigit()
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("NEW GROUND").font(.system(size: 10, weight: .medium)).foregroundStyle(D.dim)
                        Text(context.state.newArea).font(.system(size: 22, weight: .light)).monospacedDigit()
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        GoalBar(value: context.state.goal, dark: true)
                        HStack {
                            Text("\(Int(context.state.goal * 100))% of today's goal")
                            Spacer()
                            Text("◆ +\(context.state.shards) today").foregroundStyle(D.gold)
                        }
                        .font(.system(size: 11)).foregroundStyle(D.dim)
                    }
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: context.state.symbol).foregroundStyle(D.teal)
                    Text(context.state.distance).foregroundStyle(D.teal)
                }
                .font(.system(size: 12))
            } compactTrailing: {
                Text("+" + context.state.newArea).font(.system(size: 12)).monospacedDigit()
            } minimal: {
                ZStack {
                    Circle().stroke(D.track, lineWidth: 2)
                    Circle().trim(from: 0, to: max(0.02, min(1, context.state.goal)))
                        .stroke(D.teal, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: context.state.symbol).font(.system(size: 9)).foregroundStyle(D.teal)
                }
            }
            .keylineTint(D.accent)
        }
    }
}

struct LockScreenTrip: View {
    let context: ActivityViewContext<TripActivityAttributes>
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("UNCHARTED").font(.system(size: 11, weight: .semibold)).tracking(2)
                Text("· \(context.state.mode)").font(.system(size: 11)).foregroundStyle(W.dim)
                Spacer()
                Text(timerInterval: context.attributes.startedAt...Date.distantFuture, countsDown: false)
                    .font(.system(size: 12)).foregroundStyle(W.dim).monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 70)
            }
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("DISTANCE").font(.system(size: 10, weight: .medium)).foregroundStyle(W.dim)
                    Text(context.state.distance).font(.system(size: 28, weight: .light)).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("NEW GROUND").font(.system(size: 10, weight: .medium)).foregroundStyle(W.dim)
                    Text(context.state.newArea).font(.system(size: 28, weight: .light)).monospacedDigit()
                }
            }
            GoalBar(value: context.state.goal)
            Text("\(Int(context.state.goal * 100))% of today's goal · +\(context.state.shards) Shards today")
                .font(.system(size: 11)).foregroundStyle(W.dim)
        }
        .foregroundStyle(W.text)
        .padding(16)
    }
}

struct GoalBar: View {
    var value: Double
    var dark = false
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(dark ? D.track : W.track)
                Capsule().fill(dark ? D.teal : W.teal).frame(width: max(3, g.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: 3)
    }
}

// MARK: - Home Screen widget

struct TodayEntry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        var s = WidgetSnapshot()
        s.today = "0.08"; s.goal = 0.64; s.streak = 5; s.shards = 1240; s.place = "Dallas"; s.updated = Date()
        return TodayEntry(date: Date(), snap: s)
    }
    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(WidgetSnapshot.load().map { TodayEntry(date: Date(), snap: $0) } ?? placeholder(in: context))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        var snap = WidgetSnapshot.load()
        // A new day starts the ring over.
        if let s = snap, !Calendar.current.isDateInToday(s.updated) {
            snap?.today = "0"; snap?.goal = 0
        }
        let next = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400 + 60)
        completion(Timeline(entries: [TodayEntry(date: Date(), snap: snap)], policy: .after(min(next, Date().addingTimeInterval(3600)))))
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UnchartedToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    ZStack {
                        W.ground
                        RadialGradient(colors: [W.accent.opacity(0.06), .clear], center: .topTrailing, startRadius: 0, endRadius: 160)
                    }
                }
        }
        .configurationDisplayName("Today")
        .description("Today's new ground, your goal ring, streak and Shards.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let s = entry.snap {
            switch family {
            case .accessoryCircular:
                Gauge(value: min(1, s.goal)) {
                    Image(systemName: "figure.walk")
                } currentValueLabel: {
                    Text(s.today).font(.system(size: 12))
                }
                .gaugeStyle(.accessoryCircular)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text("Uncharted").font(.system(size: 12, weight: .semibold))
                    Text("+\(s.today) \(s.todayUnit) today")
                    Text("\(s.streak)-day streak · ◆ \(s.shards)").foregroundStyle(.secondary)
                }
                .font(.system(size: 12))
            case .systemMedium:
                HStack(spacing: 18) {
                    ring(s, size: 96)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(s.place.isEmpty ? "UNCHARTED" : s.place.uppercased())
                            .font(.system(size: 10, weight: .medium)).tracking(1.4).foregroundStyle(W.dim).lineLimit(1)
                        row("flame", "\(s.streak)-day streak")
                        row("diamond.fill", "\(s.shards.formatted()) Shards")
                        row("star", "Level \(s.level)")
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(W.text)
            default:
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        ring(s, size: 58)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Label("\(s.streak)", systemImage: "flame").font(.system(size: 13))
                            Label("\(s.shards)", systemImage: "diamond.fill").font(.system(size: 11)).foregroundStyle(W.gold)
                        }
                        .labelStyle(TrailingIconLabel())
                    }
                    Spacer(minLength: 0)
                    Text("TODAY").font(.system(size: 10, weight: .medium)).tracking(1.4).foregroundStyle(W.dim)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("+" + s.today).font(.system(size: 24, weight: .light)).monospacedDigit()
                        Text(s.todayUnit).font(.system(size: 12)).foregroundStyle(W.dim)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                }
                .foregroundStyle(W.text)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "globe.americas").font(.system(size: 22, weight: .light)).foregroundStyle(W.accent)
                Spacer(minLength: 0)
                Text("Open Uncharted").font(.system(size: 14)).foregroundStyle(W.text)
                Text("to start your goal ring").font(.system(size: 11)).foregroundStyle(W.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func ring(_ s: WidgetSnapshot, size: CGFloat) -> some View {
        ZStack {
            Circle().stroke(W.track, lineWidth: size * 0.06)
            Circle().trim(from: 0, to: max(0.01, min(1, s.goal)))
                .stroke(W.accent, style: StrokeStyle(lineWidth: size * 0.06, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int(min(1, s.goal) * 100))").font(.system(size: size * 0.3, weight: .light)).monospacedDigit()
                Text("%").font(.system(size: size * 0.12)).foregroundStyle(W.dim)
            }
        }
        .frame(width: size, height: size)
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(symbol == "diamond.fill" ? W.gold : (symbol == "flame" ? Color(red: 1, green: 0.49, blue: 0.7) : W.accent)).frame(width: 16)
            Text(text).font(.system(size: 14))
        }
    }
}

struct TrailingIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title.monospacedDigit()
            configuration.icon.foregroundStyle(W.gold)
        }
    }
}

// MARK: - Home Screen map widget

struct MapEntry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot?
    let map: UIImage?
}

struct MapProvider: TimelineProvider {
    func placeholder(in context: Context) -> MapEntry { MapEntry(date: Date(), snap: nil, map: nil) }
    func getSnapshot(in context: Context, completion: @escaping (MapEntry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MapEntry>) -> Void) {
        completion(Timeline(entries: [load()], policy: .after(Date().addingTimeInterval(1800))))
    }
    private func load() -> MapEntry {
        let img = WidgetSnapshot.mapURL.flatMap { try? Data(contentsOf: $0) }.flatMap { UIImage(data: $0) }
        return MapEntry(date: Date(), snap: WidgetSnapshot.load(), map: img)
    }
}

struct MapWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UnchartedMap", provider: MapProvider()) { entry in
            MapWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    ZStack {
                        W.ground
                        if let m = entry.map { Image(uiImage: m).resizable().scaledToFill() }
                    }
                }
        }
        .configurationDisplayName("Fog map")
        .description("A live picture of your fog around where you are.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct MapWidgetView: View {
    let entry: MapEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if entry.map == nil {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "map").font(.system(size: 22, weight: .light)).foregroundStyle(W.accent)
                Spacer(minLength: 0)
                Text("Open Uncharted").font(.system(size: 14)).foregroundStyle(W.text)
                Text("to draw your fog map").font(.system(size: 11)).foregroundStyle(W.dim)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(16)
        } else {
            let s = entry.snap
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: family == .systemMedium ? [W.ground.opacity(0.9), .clear] : [.clear, W.ground.opacity(0.85)],
                               startPoint: family == .systemMedium ? .leading : .top,
                               endPoint: family == .systemMedium ? .trailing : .bottom)
                VStack(alignment: .leading, spacing: 2) {
                    if family == .systemMedium { Spacer(minLength: 0) }
                    Text((s?.place.isEmpty == false ? s!.place : "Uncharted").uppercased())
                        .font(.system(size: 10, weight: .medium)).tracking(1.2).foregroundStyle(Color(red: 0.85, green: 0.84, blue: 0.81)).lineLimit(1)
                    Text(s?.percent.isEmpty == false ? s!.percent : "+\(s?.today ?? "0") \(s?.todayUnit ?? "")")
                        .font(.system(size: family == .systemMedium ? 30 : 22, weight: .light)).foregroundStyle(W.text)
                    if family == .systemMedium, let s {
                        Spacer(minLength: 6)
                        Text("+\(s.today) \(s.todayUnit) today").font(.system(size: 12)).foregroundStyle(W.teal)
                        Text("\(s.streak)-day streak").font(.system(size: 12)).foregroundStyle(Color(red: 1, green: 0.49, blue: 0.7))
                        Text("◆ \(s.shards.formatted())").font(.system(size: 12)).foregroundStyle(W.gold)
                    }
                }
                .padding(14)
            }
        }
    }
}
