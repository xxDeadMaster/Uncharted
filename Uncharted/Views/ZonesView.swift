import SwiftUI

/// Your zones: the one you're in, the medal ladder, and every zone you've touched.
struct ZonesView: View {
    @ObservedObject private var book = ZoneBook.shared
    var showsClose = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Caps(text: "\(book.count(atLeast: .gold)) conquered · \(book.records.count) visited")
                        Text("Zones").font(.system(size: 34, weight: .light)).tracking(-0.8).foregroundStyle(Theme.text)
                    }
                    Spacer()
                    if showsClose {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text)
                                .frame(width: 36, height: 36).panel(18)
                        }
                        .accessibilityLabel("Close")
                    }
                }
                .padding(.top, 12)

                if let z = book.current { currentCard(z) }

                Text("Every half-mile square of the map is a zone, named after its neighborhood. Uncover 10% for Bronze, 25% for Silver and 50% to conquer it. Walking every street gets you there.")
                    .font(.system(size: 13)).foregroundStyle(Theme.dim)

                if !book.zones.isEmpty {
                    SectionLabel(text: "Your zones")
                    VStack(spacing: 0) {
                        let list = book.zones
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, z in
                            row(z)
                            if i < list.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 60) }
                        }
                    }
                    .panel()
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackground())
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear { book.refreshAll() }
    }

    private func currentCard(_ z: Zone) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                ZStack {
                    GoalRing(value: z.fraction / ZoneTier.gold.threshold, size: 70, color: z.tier == .none ? Theme.accent : z.tier.color) {
                        VStack(spacing: 0) {
                            Text("\(Int((z.fraction * 100).rounded()))").font(Theme.number(24)).foregroundStyle(Theme.text)
                            Text("%").font(.system(size: 10)).foregroundStyle(Theme.dim)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Caps(text: "You're in")
                    Text(z.name).font(.system(size: 22, weight: .light)).foregroundStyle(Theme.text).lineLimit(2)
                    if let next = z.tier.next {
                        Text("\(next.name) at \(Int(next.threshold * 100))% · +\(next.reward) Shards")
                            .font(.system(size: 12)).foregroundStyle(Theme.dim)
                    } else {
                        Text("Conquered").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.gold)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                ForEach(ZoneTier.ladder, id: \.rawValue) { t in
                    let got = z.tier.rawValue >= t.rawValue
                    VStack(spacing: 4) {
                        Image(systemName: got ? "medal.fill" : "medal")
                            .font(.system(size: 18, weight: .light))
                            .foregroundStyle(got ? t.color : Theme.dim.opacity(0.6))
                        Text("\(Int(t.threshold * 100))%").font(.system(size: 12)).foregroundStyle(got ? Theme.text : Theme.dim)
                        HStack(spacing: 2) { ShardMark(size: 7); Text("\(t.reward)").font(.system(size: 11)) }
                            .foregroundStyle(got ? Theme.gold : Theme.dim)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.ground.opacity(0.5)))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(t.name) at \(Int(t.threshold * 100)) percent, \(t.reward) Shards, \(got ? "earned" : "not yet")")
                }
            }
        }
        .padding(18)
        .panel(24)
    }

    private func row(_ z: Zone) -> some View {
        HStack(spacing: 14) {
            Image(systemName: z.tier == .none ? "square.dashed" : "medal.fill")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(z.tier.color)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(z.name).font(.system(size: 15)).foregroundStyle(Theme.text).lineLimit(1)
                    Spacer()
                    Text("\(Int((z.fraction * 100).rounded()))%").font(.system(size: 14, weight: .light)).monospacedDigit().foregroundStyle(Theme.text)
                }
                Bar(value: z.fraction / ZoneTier.gold.threshold, color: z.tier == .none ? Theme.accent : z.tier.color)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
