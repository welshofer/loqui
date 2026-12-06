import SwiftUI

/// Latin text in a serif face, honouring the "show macrons" setting.
struct LatinText: View {
    let text: String
    var font: Font = .body
    @AppStorage(SettingsKey.showMacrons) private var showMacrons = true

    init(_ text: String, font: Font = .body) {
        self.text = text
        self.font = font
    }

    var body: some View {
        Text(showMacrons ? text : LatinPhonetics.stripMacrons(text))
            .font(font)
            .fontDesign(.serif)
    }
}

/// A button that reads Latin aloud.
struct SpeakButton: View {
    let text: String
    var slow = false
    var size: CGFloat = 20
    var prominent = false
    @Environment(Speaker.self) private var speaker

    var body: some View {
        let active = speaker.isSpeaking(text)
        Button {
            speaker.toggle(text, slow: slow)
        } label: {
            Image(systemName: slow ? "tortoise.fill" : (active ? "speaker.wave.3.fill" : "speaker.wave.2.fill"))
                .font(.system(size: size, weight: .semibold))
                .symbolEffect(.variableColor.iterative, isActive: active && !slow)
                .frame(width: size * 2, height: size * 2)
                .background(prominent ? AnyShapeStyle(Color.accentColor.opacity(0.15)) : AnyShapeStyle(.clear), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(slow ? "Play slowly" : "Play pronunciation")
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardBackground(padding: padding)) }
}

/// Renders paragraphs with inline Markdown (**bold**, *italic*).
struct RichText: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(text.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, para in
                if para.hasPrefix("• ") || para.contains("\n• ") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(para.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                if line.hasPrefix("• ") {
                                    Text("•").foregroundStyle(Color.accentColor)
                                    Text(markdown(String(line.dropFirst(2))))
                                } else {
                                    Text(markdown(line))
                                }
                            }
                        }
                    }
                } else {
                    Text(markdown(para))
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func markdown(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}

/// Wraps its children onto new lines like words in a paragraph.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                y += lineHeight + lineSpacing
                x = 0
                lineHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += lineHeight + lineSpacing
                x = bounds.minX
                lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

/// A paradigm table. Tap any Latin cell to hear it.
struct FormTableView: View {
    let table: DisplayTable
    @Environment(Speaker.self) private var speaker

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                LatinText(table.title, font: .headline)
                if let sub = table.subtitle {
                    Text(sub).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 0) {
                    GridRow {
                        Text("")
                        ForEach(table.columns, id: \.self) { col in
                            Text(col).font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                        }
                    }
                    .padding(.bottom, 6)
                    ForEach(Array(table.rows.enumerated()), id: \.offset) { index, row in
                        Divider().gridCellUnsizedAxes(.horizontal)
                        GridRow {
                            Text(row.label).font(.subheadline).foregroundStyle(.secondary)
                            ForEach(Array(row.cells.enumerated()), id: \.offset) { i, cell in
                                if i < table.columns.count, SpeechCorpus.nonLatinColumns.contains(table.columns[i]) {
                                    Text(cell).font(.subheadline).foregroundStyle(.secondary)
                                } else {
                                    Button {
                                        if cell != "—" { speaker.speak(cell) }
                                    } label: {
                                        LatinText(cell, font: .body)
                                            .foregroundStyle(speaker.isSpeaking(cell) ? Color.accentColor : .primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 7)
                    }
                }
            }
        }
        .card()
    }
}

/// A row for a vocabulary word.
struct WordRow: View {
    let word: Word
    var showSpeaker = true

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                LatinText(word.dictionaryForm, font: .body.weight(.semibold))
                Text(word.en).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if showSpeaker { SpeakButton(text: word.bareHeadword, size: 16) }
        }
        .padding(.vertical, 2)
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(message)
        }
    }
}

/// Large circular icon used in headers.
struct BadgeIcon: View {
    let symbol: String
    var color: Color = .accentColor
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}
