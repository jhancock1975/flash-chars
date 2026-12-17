import SwiftUI

/// An on-screen bopomofo keypad. The system Zhuyin keyboard is an input method
/// that commits Han characters, so it cannot hand us a bare ㄇㄨˋ.
struct ZhuyinKeypad: View {
    var onSymbol: (String) -> Void
    var onDelete: () -> Void

    private let symbols = Zhuyin.initials + Zhuyin.medials + Zhuyin.finals
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 8)

    var body: some View {
        VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(symbols, id: \.self) { s in
                    key(s, tint: Zhuyin.medials.contains(s) ? .teal : .primary)
                }
                Button(action: onDelete) {
                    Image(systemName: "delete.left")
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Delete")
                .accessibilityIdentifier("key-delete")
                .gridCellColumns(3)
            }
            HStack(spacing: 6) {
                ForEach(Zhuyin.tones, id: \.self) { t in
                    key(t, tint: .orange, font: .title.bold())
                }
            }
        }
    }

    private func key(_ s: String, tint: Color, font: Font = .title3) -> some View {
        Button { onSymbol(s) } label: {
            Text(s)
                .font(font)
                .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.bordered)
        .tint(tint)
        .accessibilityIdentifier("key-\(s)")
    }
}
