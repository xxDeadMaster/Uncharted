import SwiftUI

/// Profile › Skills: three branches of four medallions, joined by ink lines.
struct SkillsScreen: View {
    @ObservedObject private var book = SkillBook.shared
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var explorer = Explorer.shared
    @State private var picked: Skill?
    @State private var confirmReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Caps(text: "Profile › Skills")
                        Text("Explorer skills").font(Theme.title(32)).tracking(-0.6).foregroundStyle(Theme.text)
                    }
                    Spacer()
                    Text("\(book.points) point\(book.points == 1 ? "" : "s")")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accentDeep)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .glassCard(16)
                }
                Text("You earn 1 point every level. Reset anytime for \(SkillBook.resetCost) Shards.")
                    .font(Theme.note(14)).foregroundStyle(Theme.dim)

                HStack(alignment: .top, spacing: 0) {
                    ForEach(Skill.Branch.allCases) { branch in
                        column(branch).frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 6)

                if let s = picked { learnCard(s) }

                if !book.state.learned.isEmpty {
                    Button { confirmReset = true } label: {
                        Text("Reset skills · \(SkillBook.resetCost) Shards")
                            .font(.system(size: 13)).foregroundStyle(Theme.dim).underline()
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackground())
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear { if picked == nil { picked = firstAvailable } }
        .alert("Reset your skills?", isPresented: $confirmReset) {
            Button("Reset for \(SkillBook.resetCost) Shards", role: .destructive) {
                if book.reset() { picked = firstAvailable }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(explorer.state.shards >= SkillBook.resetCost
                 ? "All your points come back to spend again."
                 : "You need \(SkillBook.resetCost) Shards to reset.")
        }
    }

    private var firstAvailable: Skill? { Skill.allCases.first { book.status($0) == .available } }

    private func column(_ branch: Skill.Branch) -> some View {
        VStack(spacing: 0) {
            Caps(text: branch.name, color: Theme.text)
            Text(branch.blurb).font(Theme.note(11.5)).foregroundStyle(Theme.dim).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.bottom, 10)
            ForEach(Array(branch.skills.enumerated()), id: \.element) { i, s in
                if i > 0 {
                    let on = book.has(s)
                    Rectangle()
                        .fill(.clear)
                        .frame(width: 1.6, height: 14)
                        .overlay(
                            Path { p in p.move(to: CGPoint(x: 0.8, y: 0)); p.addLine(to: CGPoint(x: 0.8, y: 14)) }
                                .stroke(on ? Theme.teal : Theme.dim.opacity(0.7),
                                        style: StrokeStyle(lineWidth: 1.6, dash: on ? [] : [3, 3]))
                        )
                }
                medallion(s)
            }
        }
    }

    private func medallion(_ s: Skill) -> some View {
        let status = book.status(s)
        let ring: Color = {
            switch status {
            case .learned: return Theme.teal
            case .available: return Theme.accent
            case .needsPoint, .locked: return Theme.dim.opacity(0.75)
            }
        }()
        let selected = picked == s
        return Button {
            withAnimation(.snappy) { picked = s }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(status == .learned ? Theme.teal.opacity(0.14) : (status == .available ? Theme.accent.opacity(0.12) : Theme.surface.opacity(0.7)))
                    Circle().strokeBorder(ring, lineWidth: 2)
                    Circle().strokeBorder(ring.opacity(0.8), lineWidth: 1).padding(5)
                    switch status {
                    case .learned:
                        Image(systemName: "checkmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.teal)
                    case .available:
                        Text("1 pt").font(Theme.number(14)).foregroundStyle(Theme.accentDeep)
                    case .needsPoint:
                        Text("1 pt").font(Theme.number(14)).foregroundStyle(Theme.dim)
                    case .locked:
                        Image(systemName: "lock").font(.system(size: 15, weight: .light)).foregroundStyle(Theme.dim)
                    }
                }
                .frame(width: 58, height: 58)
                .overlay(Circle().strokeBorder(Theme.accent, lineWidth: selected ? 2 : 0).padding(-5))
                Text(s.name).font(Theme.title(13)).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.8)
                Text(s.short).font(.system(size: 10.5)).foregroundStyle(Theme.dim).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(width: 104)
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(s.name). \(s.detail). \(label(status))")
    }

    private func label(_ st: SkillBook.Status) -> String {
        switch st {
        case .learned: return "Learned"
        case .available: return "Available"
        case .needsPoint: return "Needs a point"
        case .locked: return "Locked"
        }
    }

    private func learnCard(_ s: Skill) -> some View {
        let status = book.status(s)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(s.name).font(Theme.title(17)).foregroundStyle(Theme.text)
                Text(s.detail).font(.system(size: 12.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                if status == .locked, let r = s.requires {
                    Text("Learn \(r.name) first").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.accentDeep)
                } else if status == .needsPoint {
                    Text("Your next level gives a point").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.accentDeep)
                }
            }
            Spacer(minLength: 0)
            switch status {
            case .available:
                Button {
                    if book.learn(s) {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        game.celebrate(GameStore.Celebration(title: "\(s.name) learned", detail: s.detail, symbol: "sparkles"))
                    }
                } label: {
                    Text("Learn · 1 pt").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .goldGlass()
                }
                .buttonStyle(.plain)
            case .learned:
                Text("Learned").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.teal)
            default:
                EmptyView()
            }
        }
        .padding(14)
        .panel(12)
    }
}
