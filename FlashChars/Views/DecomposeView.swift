import SwiftUI

struct DecomposeView: View {
    @Environment(AppRouter.self) private var router
    @State private var db: CharacterDatabase?
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var router = router
        let text = router.breakDownText
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("Type or paste a character", text: $router.breakDownText)
                            .font(.title2)
                            .focused($focused)
                            .submitLabel(.done)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("decompose-input")
                        if !text.isEmpty {
                            Button { router.breakDownText = "" } label: { Image(systemName: "xmark.circle.fill") }
                                .buttonStyle(.plain).foregroundStyle(.secondary)
                                .accessibilityLabel("Clear")
                        }
                        PasteButton(payloadType: String.self) { strings in
                            if let s = strings.first { router.breakDownText = s }
                        }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.capsule)
                    }
                }
                if let db {
                    let chars = Decomposer.characters(in: text)
                    if chars.isEmpty, !text.isEmpty {
                        Text("No Chinese characters in that text.").foregroundStyle(.secondary)
                    }
                    ForEach(chars.prefix(20), id: \.self) { ch in
                        CharacterSection(root: Decomposer.breakdown(ch, in: db))
                    }
                } else {
                    ProgressView("Loading character data…")
                }
            }
            .navigationTitle("Break Down")
            .scrollDismissesKeyboard(.interactively)
            .task {
                guard db == nil else { return }
                db = await Task.detached(priority: .userInitiated) { CharacterDatabase.load() }.value
            }
        }
    }
}

private struct CharacterSection: View {
    let root: ComponentNode

    var body: some View {
        Section {
            header
            if let kids = root.children {
                ForEach(kids) { NodeRow(node: $0, depth: 0) }
            } else {
                Text("No further breakdown: this is a single component.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(root.glyph ?? "")
                .font(.system(size: 64))
                .accessibilityIdentifier("decompose-root")
            VStack(alignment: .leading, spacing: 2) {
                if let z = root.info?.zhuyin, !z.isEmpty {
                    Text(z.map(Zhuyin.display).joined(separator: "  ")).font(.title3)
                }
                if let g = root.info?.gloss, !g.isEmpty {
                    Text(g).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
                if let r = root.radical {
                    Text("Radical \(r.number) \(r.char)").font(.footnote.bold())
                } else if let n = root.info?.radical, let r = RadicalStore.radical(number: n) {
                    Text("Radical \(n) \(r.char) · \(Zhuyin.display(r.primaryReading))").font(.footnote.bold())
                }
                if let layout = root.layout {
                    Text("Parts \(layout)").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct NodeRow: View {
    let node: ComponentNode
    let depth: Int
    @State private var expanded: Bool

    init(node: ComponentNode, depth: Int) {
        self.node = node
        self.depth = depth
        // Unencoded shapes have nothing to show on their own, so open them.
        _expanded = State(initialValue: node.glyph == nil || depth < 1)
    }

    var body: some View {
        if let kids = node.children {
            DisclosureGroup(isExpanded: $expanded) {
                ForEach(kids) { NodeRow(node: $0, depth: depth + 1) }
            } label: {
                label
            }
        } else {
            label
        }
    }

    private var label: some View {
        HStack(spacing: 12) {
            Group {
                if let g = node.glyph {
                    Text(g).font(.system(size: 34))
                } else {
                    Image(systemName: "square.dashed").font(.title)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minWidth: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let z = node.info?.zhuyin.first {
                        Text(Zhuyin.display(z)).font(.headline)
                    }
                    if let r = node.radical {
                        Text("Radical \(r.number)")
                            .font(.caption.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(node.isIndexRadical ? Color.accentColor : Color.secondary.opacity(0.2),
                                        in: .capsule)
                            .foregroundStyle(node.isIndexRadical ? .white : .primary)
                    }
                }
                if node.glyph == nil {
                    Text(node.shape?.name ?? "A shape with no Unicode character of its own")
                        .font(.subheadline)
                    if let d = node.shape?.description, !d.isEmpty {
                        Text(d).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                } else if node.info == nil, let s = node.shape {
                    Text(s.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if let r = node.radical, r.char != node.glyph {
                    Text("Form of \(r.char) · \(r.meaning)").font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if let g = node.info?.gloss, !g.isEmpty {
                    Text(g).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if node.isIndexRadical {
                    Text("The character's dictionary radical").font(.caption2).foregroundStyle(.tint)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("component-\(node.glyph ?? "unencoded")")
    }
}
