import PencilKit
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Toggle(isOn: $timerEnabled) { Label("Timed", systemImage: "timer") }
                        .toggleStyle(.button)
                        .accessibilityIdentifier("pictures-timer-toggle")
                }
                if let drill {
                    ToolbarItem(placement: .topBarLeading) {
                        Text("\(drill.correctCount)/\(drill.answeredCount)")
                            .monospacedDigit()
                            .accessibilityIdentifier("pictures-score")
                    }
                }
            }
        }
        .onAppear {
            if drill == nil, !RadicalStore.all.isEmpty {
                drill = PictureDrill(pinned: RadicalStore.radical(number: UserDefaults.standard.integer(forKey: "uiTestRadical")),
                                     timeLimit: limit)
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
}

private struct PictureCard: View {
    @Bindable var drill: PictureDrill
    @AppStorage(Settings.picturesModeKey) private var mode = PictureAnswerMode.zhuyin
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var drawing = PKDrawing()
    @State private var checking = false
    @State private var given: String?
    @FocusState private var typing: Bool

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        GeometryReader { geo in
          ScrollView {
            let side = pictureSide(geo.size)
            VStack(spacing: 6) {
                if drill.timeLimit != nil {
                    Countdown(drill: drill)
                }
                HStack(spacing: 8) {
                    arrow("chevron.left.circle.fill", id: "pictures-prev", label: "Previous picture") { go(-1) }
                    RadicalPicture(radical: drill.current)
                        .frame(width: side, height: side)
                        .id(drill.index)
                        .transition(.opacity)
                        .gesture(swipe)
                    arrow("chevron.right.circle.fill", id: "pictures-next", label: "Next picture") { go(1) }
                }
                Picker("Answer with", selection: $mode) {
                    ForEach(PictureAnswerMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("pictures-mode")
                .disabled(drill.isAnswered)
                if let outcome = drill.outcome {
                    Feedback(radical: drill.current, outcome: outcome, given: given, handwritten: mode == .write)
                    Spacer(minLength: 0)
                } else {
                    answerArea
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .frame(maxWidth: wide ? 700 : .infinity)
            .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
          }
          .scrollBounceBehavior(.basedOnSize)
          .safeAreaInset(edge: .bottom) { actionBar.frame(maxWidth: wide ? 700 : .infinity).background(.bar) }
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

    /// The picture takes what the answer area leaves, within a cap.
    private func pictureSide(_ size: CGSize) -> CGFloat {
        let arrows: CGFloat = 2 * (36 + 8)
        let byWidth = min(size.width, wide ? 700 : .infinity) - 32 - arrows
        let below: CGFloat
        if drill.isAnswered {
            below = 260
        } else {
            switch mode {
            case .zhuyin: below = wide ? 400 : 600
            case .pinyin: below = 190
            case .write: below = wide ? 480 : 440
            }
        }
        let timer: CGFloat = drill.timeLimit == nil ? 0 : 30
        let byHeight = size.height - below - timer - 50
        return max(130, min(byWidth, byHeight, wide ? 520 : 400))
    }

    private func arrow(_ symbol: String, id: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 36)).foregroundStyle(.tint)
        }
        .frame(width: 36)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private var answerArea: some View {
        switch mode {
        case .zhuyin:
            Text(drill.input.isEmpty ? "ㄅㄆㄇ…" : Zhuyin.display(drill.input))
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(drill.input.isEmpty ? .tertiary : .primary)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                .accessibilityIdentifier("pictures-input")
            ZhuyinKeypad(onSymbol: { drill.input += $0 },
                         onDelete: { if !drill.input.isEmpty { drill.input.removeLast() } })
                .controlSize(.small)
            Spacer(minLength: 0)
        case .pinyin:
            TextField("pinyin, e.g. mu4 or mù", text: $drill.input)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($typing)
                .font(.title2)
                .padding(10)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                .onSubmit(check)
                .accessibilityIdentifier("pictures-pinyin")
            Spacer(minLength: 0)
        case .write:
            InkCanvas(drawing: $drawing)
                .frame(maxWidth: .infinity, minHeight: 150, maxHeight: wide ? 360 : 300)
                .clipShape(.rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary, lineWidth: 1))
                .accessibilityIdentifier("pictures-canvas")
            if checking { ProgressView() }
        }
    }

    /// Pinned above the tab bar so Check is never scrolled away.
    @ViewBuilder private var actionBar: some View {
        if drill.isAnswered {
            Button { go(1) } label: {
                Text("Next").frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("pictures-next-card")
            .padding(.horizontal).padding(.vertical, 8)
        } else {
        HStack {
            Button("Skip") { typing = false; drill.skip(); given = nil }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("pictures-skip")
            if mode == .write {
                Button("Clear") { drawing = PKDrawing() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("pictures-clear")
            }
            Button(action: check) {
                Text("Check").frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canCheck)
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
        drawing = PKDrawing()
        given = nil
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
            given = Zhuyin.display(drill.input)
            drill.submit(correct: Zhuyin.matches(drill.input, any: radical.zhuyin), given: given ?? "")
        case .pinyin:
            given = drill.input.trimmingCharacters(in: .whitespaces)
            drill.submit(correct: Pinyin.matches(drill.input, any: radical.pinyin), given: given ?? "")
        case .write:
            guard let image = InkImage.render(drawing) else { return }
            let index = drill.index
            checking = true
            Task {
                let candidates = await HandwritingRecognizer.candidatesAsync(in: image)
                guard drill.index == index, drill.outcome == nil else { return }
                checking = false
                given = candidates.first
                drill.submit(correct: HandwritingRecognizer.isCorrect(candidates, for: radical),
                             given: candidates.first ?? "")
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
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.artframe").font(.system(size: 56)).foregroundStyle(.secondary)
                    Text(radical.shortMeaning)
                        .font(.title3.weight(.medium))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.quaternary.opacity(0.5))
            }
        }
        .clipShape(.rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.quaternary, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Picture for radical \(radical.number)")
        .accessibilityIdentifier("pictures-card")
    }

    private static let cache = NSCache<NSNumber, UIImage>()

    static func load(_ number: Int) -> UIImage? {
        if let hit = cache.object(forKey: number as NSNumber) { return hit }
        let name = String(format: "radical-%03d", number)
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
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
    let given: String?
    let handwritten: Bool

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
        guard case .wrong = outcome else { return nil }
        guard let given, !given.isEmpty else { return "Couldn't read that" }
        return handwritten ? "Read as: \(given)" : "You entered: \(given)"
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
