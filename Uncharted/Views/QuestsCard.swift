import SwiftUI

/// This week's three quests, with progress and rewards.
struct QuestsCard: View {
    @ObservedObject private var book = QuestBook.shared
    @ObservedObject private var game = GameStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Caps(text: "This week's quests")
                Spacer()
                Text("New in \(book.resetsAt, style: .relative)").font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            ForEach(book.state.quests) { q in row(q) }
            HStack(spacing: 6) {
                Image(systemName: book.state.bonusPaid ? "crown.fill" : "crown").font(.system(size: 12))
                    .foregroundStyle(book.state.bonusPaid ? Theme.gold : Theme.dim)
                Text(book.state.bonusPaid ? "Weekly bonus earned" : "Finish all three for a bonus")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
                Spacer()
                HStack(spacing: 3) { ShardMark(size: 8); Text("+\(QuestBook.bonus)").font(.system(size: 12)) }
                    .foregroundStyle(book.state.bonusPaid ? Theme.dim : Theme.gold)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .onAppear { book.check(force: true) }
        .onChange(of: game.state.xp) { _, _ in book.check() }
    }

    private func row(_ q: QuestBook.Quest) -> some View {
        HStack(spacing: 12) {
            Emblem(symbol: q.done ? "checkmark" : book.symbol(q), lit: true, size: 36, tint: q.done ? Theme.teal : Theme.accent)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(book.title(q)).font(.system(size: 14)).foregroundStyle(q.done ? Theme.dim : Theme.text)
                        .strikethrough(q.done, color: Theme.dim).lineLimit(2)
                    Spacer(minLength: 6)
                    HStack(spacing: 3) { ShardMark(size: 8); Text("\(q.reward)").font(.system(size: 12)) }
                        .foregroundStyle(q.done ? Theme.dim : Theme.gold)
                }
                Bar(value: book.fraction(q), color: q.done ? Theme.teal : Theme.accent)
                Text(q.done ? "Done" : book.progressText(q)).font(.system(size: 11)).foregroundStyle(Theme.dim).monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
