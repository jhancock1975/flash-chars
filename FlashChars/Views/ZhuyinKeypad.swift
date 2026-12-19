import SwiftUI

/// An on-screen bopomofo keypad. The system Zhuyin keyboard is an input method
/// that commits Han characters, so it cannot hand us a bare ㄇㄨˋ.
struct ZhuyinKeypad: View {
    var onSymbol: (String) -> Void
    var onDelete: () -> Void
    /// Practice keeps the roomy keys; the picture drill passes less to leave the picture its space.
    var keyHeight: CGFloat = 40
    private var compact: Bool { keyHeight < 40 }

    private let symbols = Zhuyin.initials + Zhuyin.medials + Zhuyin.finals
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 8)

    var body: some View {
        VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(symbols, id: \.self) { s in
                    key(s, tint: Zhuyin.medials.contains(s) ? .teal : .primary)
                }
                deleteKey
                    .gridCellColumns(3)
            }
            HStack(spacing: 6) {
                ForEach(Zhuyin.tones, id: \.self) { t in
                    key(t, tint: .orange, font: .title.bold())
                }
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

    @ViewBuilder private var deleteKey: some View {
        let button = Button(action: onDelete) {
            Image(systemName: "delete.left")
                .frame(maxWidth: .infinity, minHeight: keyHeight)
                .background { if compact { RoundedRectangle(cornerRadius: 8).fill(.secondary.opacity(0.15)) } }
        }
        if compact {
            button.buttonStyle(.plain).foregroundStyle(.red)
                .accessibilityLabel("Delete").accessibilityIdentifier("key-delete")
        } else {
            button.buttonStyle(.bordered)
                .accessibilityLabel("Delete").accessibilityIdentifier("key-delete")
        }
    }

    @ViewBuilder private func key(_ s: String, tint: Color, font: Font = .title3) -> some View {
        let button = Button { onSymbol(s) } label: {
            Text(s)
                .font(compact ? (font == .title3 ? .callout.bold() : .title3.bold()) : font)
                .frame(maxWidth: .infinity, minHeight: keyHeight)
                .background { if compact { RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.15)) } }
        }
        if compact {
            button.buttonStyle(.plain).foregroundStyle(tint).accessibilityIdentifier("key-\(s)")
        } else {
            button.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("key-\(s)")
        }
    }
}
