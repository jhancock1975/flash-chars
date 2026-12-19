import SwiftUI

enum PictureAnswerMode: String, CaseIterable, Identifiable {
    case zhuyin, pinyin, write
    var id: String { rawValue }
    var label: String {
        switch self {
        case .zhuyin: "Zhuyin"
        case .pinyin: "Pinyin"
        case .write: "Write"
        }
    }
}

/// Picture drill: a picture of what a radical stands for; name the radical.
struct PicturesView: View {
    /// The clock only runs while this is the selected tab and the app is active.
    var isOnScreen = true
    @AppStorage(Settings.picturesTimerEnabledKey) private var timerEnabled = false
    @AppStorage(Settings.picturesTimerSecondsKey) private var timerSeconds = Settings.defaultTimerSeconds
    @State private var drill: PictureDrill?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Group {
                if let drill {
                    PictureCard(drill: drill)
                } else {
                    ContentUnavailableView("No radicals loaded", systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle("Pictures")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .barTrailing) {
                    Toggle(isOn: $timerEnabled) { Label("Timed", systemImage: "timer") }
                        .toggleStyle(.button)
                        .accessibilityIdentifier("pictures-timer-toggle")
                }
                if let drill {
                    ToolbarItem(placement: .barLeading) {
                        Text("\(drill.correctCount)/\(drill.answeredCount)")
                            .monospacedDigit()
                            .accessibilityIdentifier("pictures-score")
                    }
                }
            }
        }
        .onAppear {
            GlyphMatcher.prewarm()
            if drill == nil, !RadicalStore.all.isEmpty {
                drill = PictureDrill(pinned: Self.pinnedForUITests(), timeLimit: limit)
                if !clockRuns { drill?.pause() }
            }
        }
        .onChange(of: clockRuns) { _, runs in
            if runs { drill?.resume() } else { drill?.pause() }
        }
        .onChange(of: timerEnabled) { applyLimit() }
        .onChange(of: timerSeconds) { applyLimit() }
    }

    private var clockRuns: Bool { isOnScreen && scenePhase == .active }

    /// A change made in Settings starts a fresh clock, held until the drill is back on screen.
    private func applyLimit() {
        drill?.setTimeLimit(limit)
        if !clockRuns { drill?.pause() }
    }

    private var limit: TimeInterval? { timerEnabled ? TimeInterval(timerSeconds) : nil }

    /// `-uiTestPictures 85,86,75` puts those cards first; `-uiTestRadical 75` just the one.
    private static func pinnedForUITests() -> [Radical] {
        let defaults = UserDefaults.standard
        let list = defaults.string(forKey: "uiTestPictures")?.split(separator: ",").compactMap { Int($0) }
            ?? [defaults.integer(forKey: "uiTestRadical")]
        return list.compactMap(RadicalStore.radical(number:))
    }
}

private struct PictureCard: View {
    @Bindable var drill: PictureDrill
    @AppStorage(Settings.picturesModeKey) private var mode = PictureAnswerMode.zhuyin
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var drawing = InkDrawing()
    @State private var checking = false
    @FocusState private var typing: Bool

    #if os(macOS)
    private var wide: Bool { true }
    #else
    private var wide: Bool { sizeClass == .regular }
    #endif

    var body: some View {
        VStack(spacing: 8) {
            if drill.timeLimit != nil {
                Countdown(drill: drill)
            }
            picture
            Picker("Answer with", selection: $mode) {
                ForEach(PictureAnswerMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("pictures-mode")
            .disabled(drill.isAnswered)
            if let outcome = drill.outcome {
                Feedback(radical: drill.current, outcome: outcome)
            } else {
                answerArea
            }
        }
        .padding(.horizontal)
        .padding(.top, 4)
        .frame(maxWidth: wide ? 700 : .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            actionBar
                .frame(maxWidth: wide ? 700 : .infinity)
                .frame(maxWidth: .infinity)
                .background(.bar)
        }
        .animation(.easeInOut(duration: 0.2), value: drill.index)
        .onChange(of: mode) { clearAnswer() }
        .onChange(of: drill.index) { clearAnswer() }
        .task(id: drill.deadline) {
            // Drive the clock while a deadline is pending.
            while drill.deadline != nil, drill.outcome == nil, !Task.isCancelled {
                if drill.tick(.now) { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    // MARK: Layout

    /// The picture takes every point the answer area leaves, with the arrows over its edges.
    private var picture: some View {
        RadicalPicture(radical: drill.current)
            .id(drill.index)
            .transition(.opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 100)
            .overlay(alignment: .leading) {
                arrow("chevron.left", id: "pictures-prev", label: "Previous picture") { go(-1) }
            }
            .overlay(alignment: .trailing) {
                arrow("chevron.right", id: "pictures-next", label: "Next picture") { go(1) }
            }
            .gesture(swipe)
    }

    private func arrow(_ symbol: String, id: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
        }
        .padding(8)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private var answerArea: some View {
        switch mode {
        case .zhuyin:
            Text(drill.input.isEmpty ? "ㄅㄆㄇ…" : Zhuyin.display(drill.input))
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(drill.input.isEmpty ? .tertiary : .primary)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                .accessibilityIdentifier("pictures-input")
            ZhuyinKeypad(onSymbol: { drill.input += $0 },
                         onDelete: { if !drill.input.isEmpty { drill.input.removeLast() } },
                         keyHeight: 26)
        case .pinyin:
            TextField("pinyin, e.g. mu4 or mù", text: $drill.input)
                .noAutocapitalization()
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($typing)
                .font(.title2)
                .padding(10)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                .onSubmit(check)
                .accessibilityIdentifier("pictures-pinyin")
        case .write:
            InkCanvas(drawing: $drawing)
                .frame(maxWidth: .infinity)
                .frame(height: wide ? 300 : 200)
                .clipShape(.rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary, lineWidth: 1))
                .overlay { if checking { ProgressView() } }
                .accessibilityIdentifier("pictures-canvas")
        }
    }

    /// Pinned above the tab bar so Check is never scrolled or covered away.
    @ViewBuilder private var actionBar: some View {
        if drill.isAnswered {
            Button { go(1) } label: {
                Text("Next").frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .returnKeyDefault()
            .accessibilityIdentifier("pictures-next-card")
            .padding(.horizontal).padding(.vertical, 8)
        } else {
            HStack {
                Button("Skip") { typing = false; drill.skip() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("pictures-skip")
                if mode == .write {
                    Button("Clear") { drawing = InkDrawing() }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("pictures-clear")
                }
                Button(action: check) {
                    Text("Check").frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canCheck)
                .returnKeyDefault()
                .accessibilityIdentifier("pictures-check")
            }
            .padding(.horizontal).padding(.vertical, 8)
        }
    }

    // MARK: Actions

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 30).onEnded { value in
            let dx = value.translation.width, dy = value.translation.height
            guard abs(dx) > abs(dy) * 1.5, abs(dx) > 50 else { return }
            go(dx < 0 ? 1 : -1)
        }
    }

    private func go(_ step: Int) {
        typing = false
        drill.move(by: step)
    }

    private func clearAnswer() {
        drill.input = ""
        drawing = InkDrawing()
        checking = false
    }

    private var canCheck: Bool {
        switch mode {
        case .zhuyin: !Zhuyin.normalize(drill.input).isEmpty
        case .pinyin: !drill.input.trimmingCharacters(in: .whitespaces).isEmpty
        case .write: !drawing.strokes.isEmpty && !checking
        }
    }

    private func check() {
        guard canCheck, drill.outcome == nil else { return }
        typing = false
        let radical = drill.current
        switch mode {
        case .zhuyin:
            drill.submit(correct: Zhuyin.matches(drill.input, any: radical.zhuyin), given: Zhuyin.display(drill.input))
        case .pinyin:
            let text = drill.input.trimmingCharacters(in: .whitespaces)
            drill.submit(correct: Pinyin.matches(text, any: radical.pinyin), given: text)
        case .write:
            guard let image = InkImage.render(drawing) else { return }
            let index = drill.index
            checking = true
            Task {
                let verdict = await HandwritingRecognizer.judge(image, for: radical)
                guard drill.index == index, drill.outcome == nil else { return }
                checking = false
                drill.submit(correct: verdict.correct, given: verdict.guess ?? "")
            }
        }
    }
}

// MARK: - Pieces

/// The picture for a radical, or a placeholder card when it is not bundled.
private struct RadicalPicture: View {
    let radical: Radical

    var body: some View {
        Group {
            if let image = Self.load(radical.number) {
                Image(platformImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Abstract radicals (一 "one" as one apple) need the word to make sense.
                    .overlay(alignment: .bottom) {
                        Text(radical.shortMeaning)
                            .font(.headline)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.thinMaterial, in: .capsule)
                            .padding(10)
                    }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.artframe").font(.system(size: 56)).foregroundStyle(.secondary)
                    Text(radical.shortMeaning)
                        .font(.title3.weight(.medium))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(.quaternary.opacity(0.5))
        .clipShape(.rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.quaternary, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Picture for radical \(radical.number)")
        .accessibilityIdentifier("pictures-card")
    }

    private static let cache = NSCache<NSNumber, PlatformImage>()

    static func load(_ number: Int) -> PlatformImage? {
        if let hit = cache.object(forKey: number as NSNumber) { return hit }
        let name = String(format: "radical-%03d", number)
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg"),
              let image = PlatformImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: number as NSNumber)
        return image
    }
}

private struct Countdown: View {
    let drill: PictureDrill

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let left = drill.remaining(at: context.date)
            let total = drill.timeLimit ?? 1
            HStack {
                ProgressView(value: left ?? 0, total: total)
                    .tint((left ?? 0) < 3 ? .red : .accentColor)
                Text(left.map { String(format: "%.0f s", $0.rounded(.up)) } ?? "–")
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
                    .accessibilityIdentifier("pictures-countdown")
            }
        }
    }
}

private struct Feedback: View {
    let radical: Radical
    let outcome: PictureDrill.Outcome

    var body: some View {
        VStack(spacing: 4) {
            Label(title, systemImage: icon)
                .font(.title3.bold())
                .foregroundStyle(color)
                .accessibilityIdentifier("pictures-outcome")
            if let note {
                Text(note).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("pictures-given")
            }
            Text(radical.char)
                .font(.system(size: 64))
                .accessibilityIdentifier("pictures-answer-char")
            Text(Zhuyin.display(radical.primaryReading) + "  ·  " + radical.primaryPinyin)
                .font(.title2)
                .accessibilityIdentifier("pictures-answer")
            Text("Radical \(radical.number) · \(radical.shortMeaning)")
                .font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(color.opacity(0.1), in: .rect(cornerRadius: 16))
    }

    /// What the learner entered, or what Vision read from their writing.
    private var note: String? {
        guard case .wrong(let given) = outcome else { return nil }
        if given.isEmpty { return "Couldn't read that" }
        // A single ideograph is what the shape matcher thought the drawing was.
        if given.count == 1, given.unicodeScalars.first?.properties.isIdeographic == true {
            return "That looks like \(given)"
        }
        return "You entered: \(given)"
    }

    private var title: String {
        switch outcome {
        case .correct: "Correct!"
        case .wrong: "Not quite"
        case .timedOut: "Time's up"
        case .skipped: "Skipped"
        }
    }
    private var icon: String {
        switch outcome {
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        case .timedOut: "timer"
        case .skipped: "forward.fill"
        }
    }
    private var color: Color {
        switch outcome {
        case .correct: .green
        case .wrong, .timedOut: .red
        case .skipped: .secondary
        }
    }
}
