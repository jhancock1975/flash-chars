import SwiftUI

/// An on-screen bopomofo keypad. The system Zhuyin keyboard is an input method
/// that commits Han characters, so it cannot hand us a bare ㄇㄨˋ.
struct ZhuyinKeypad: View {
    var onSymbol: (String) -> Void
    var onDelete: () -> Void
    /// Practice keeps the roomy keys; the picture drill passes less to leave the picture its space.
    var keyHeight: CGFloat = 40
    private var compact: Bool { keyHeight < 40 }

    private let rows = Zhuyin.standardRows
    private var spacing: CGFloat { compact ? 3 : 4 }

    /// The standard (大千) layout of the system Zhuyin keyboard: 11 columns, tones in
    /// the top row, the first tone as a bar along the bottom, delete at the end of the last row.
    var body: some View {
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach(rows.indices, id: \.self) { r in
                GridRow {
                    ForEach(rows[r], id: \.self) { s in
                        key(s, tint: tint(for: s))
                    }
                    if r == rows.count - 1 {
                        deleteKey
                    } else if rows[r].count < 11 {
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    }
                }
            }
            GridRow {
                key("ˉ", tint: .orange)
                    .gridCellColumns(11)
            }
        }
        #if os(macOS)
        .focusable()
        .focusEffectDisabled()
        .focused($typing)
        .onAppear { typing = true }
        .onKeyPress(phases: .down) { press in
            // Backspace arrives as U+007F from a Mac keyboard; KeyEquivalent.delete is U+0008.
            if press.key == .delete || press.key == .deleteForward
                || press.characters == "\u{7F}" || press.characters == "\u{8}" { onDelete(); return .handled }
            guard press.modifiers.isEmpty || press.modifiers == .shift,
                  let c = press.characters.lowercased().first,
                  let symbol = Zhuyin.standardKeyboard[c] else { return .ignored }
            onSymbol(symbol)
            return .handled
        }
        #endif
    }

    #if os(macOS)
    /// The Mac keyboard types zhuyin in the standard layout while the keypad is on screen.
    @FocusState private var typing: Bool
    #endif

    private func tint(for s: String) -> Color {
        if Zhuyin.medials.contains(s) { return .teal }
        if Zhuyin.tones.contains(s) { return .orange }
        return .primary
    }

    private var deleteKey: some View {
        Button(action: onDelete) {
            Image(systemName: "delete.left")
                .font(compact ? .callout.bold() : .body.bold())
                .frame(maxWidth: .infinity, minHeight: keyHeight, maxHeight: keyHeight)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.red.opacity(0.15)))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.red)
        .accessibilityLabel("Delete")
        .accessibilityIdentifier("key-delete")
    }

    /// Tone marks are tiny glyphs that sit high in the font, so they get a larger,
    /// heavier face and are nudged down to the middle of the key.
    private func toneSize(_ s: String) -> CGFloat? {
        Zhuyin.tones.contains(s) ? (compact ? 26 : 32) : nil
    }

    private func key(_ s: String, tint: Color) -> some View {
        Button { onSymbol(s) } label: {
            Group {
                if let size = toneSize(s) {
                    Text(s).font(.system(size: size, weight: .black)).offset(y: size * 0.28)
                } else {
                    Text(s).font(compact ? .callout.bold() : .title3).minimumScaleFactor(0.6)
                }
            }
                .frame(maxWidth: .infinity, minHeight: keyHeight, maxHeight: keyHeight)
                .background(RoundedRectangle(cornerRadius: 6).fill(tint.opacity(0.15)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(tint)
        .accessibilityIdentifier("key-\(s)")
    }
}
