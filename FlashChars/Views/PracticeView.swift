import SwiftUI

struct PracticeView: View {
    @AppStorage(Settings.timerEnabledKey) private var timerEnabled = false
    @AppStorage(Settings.timerSecondsKey) private var timerSeconds = Settings.defaultTimerSeconds
    @State private var session: PracticeSession?

    var body: some View {
        NavigationStack {
            Group {
                if let session {
                    PracticeCard(session: session)
                } else {
                    ContentUnavailableView("No radicals loaded", systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle("Radicals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Toggle(isOn: $timerEnabled) { Label("Timed", systemImage: "timer") }
                        .toggleStyle(.button)
                        .accessibilityIdentifier("practice-timer-toggle")
                }
                if let session {
                    ToolbarItem(placement: .topBarLeading) {
                        Text("\(session.correctCount)/\(session.answeredCount)")
                            .monospacedDigit()
                            .accessibilityIdentifier("practice-score")
                    }
                }
            }
        }
        .onAppear {
            if session == nil, !RadicalStore.all.isEmpty {
                session = PracticeSession(timeLimit: limit, pick: Self.picker())
            }
        }
        .onChange(of: timerEnabled) { session?.setTimeLimit(limit) }
        .onChange(of: timerSeconds) { session?.setTimeLimit(limit) }
    }

    private var limit: TimeInterval? { timerEnabled ? TimeInterval(timerSeconds) : nil }

    /// `-uiTestRadical 75` pins the drill to one radical so UI tests know the answer.
    private static func picker() -> ([Radical], Radical?) -> Radical {
        let pinned = UserDefaults.standard.integer(forKey: "uiTestRadical")
        guard let r = RadicalStore.radical(number: pinned) else { return PracticeSession.randomPick }
        return { _, _ in r }
    }
}

private struct PracticeCard: View {
    @Bindable var session: PracticeSession

    var body: some View {
        VStack(spacing: 12) {
            if session.deadline != nil || session.timeLimit != nil {
                Countdown(session: session)
            }
            Text(session.current.char)
                .font(.system(size: 140))
                .minimumScaleFactor(0.5)
                .frame(maxHeight: 180)
                .accessibilityIdentifier("practice-radical")
            answerLine
            Spacer(minLength: 0)
            if let outcome = session.outcome {
                Feedback(radical: session.current, outcome: outcome)
                Button {
                    session.next()
                } label: {
                    Text("Next").frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("practice-next")
            } else {
                ZhuyinKeypad(onSymbol: session.type, onDelete: session.deleteBackward)
                HStack {
                    Button("Skip") { session.skip() }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("practice-skip")
                    Button {
                        session.submit()
                    } label: {
                        Text("Check").frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(Zhuyin.normalize(session.input).isEmpty)
                    .accessibilityIdentifier("practice-check")
                }
            }
        }
        .padding()
        .task(id: session.deadline) {
            // Drive the clock while a deadline is pending.
            while session.deadline != nil, session.outcome == nil, !Task.isCancelled {
                if session.tick(.now) { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private var answerLine: some View {
        Text(session.input.isEmpty ? "ㄅㄆㄇ…" : Zhuyin.display(session.input))
            .font(.system(size: 36, weight: .medium))
            .foregroundStyle(session.input.isEmpty ? .tertiary : .primary)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
            .accessibilityIdentifier("practice-input")
    }
}

private struct Countdown: View {
    let session: PracticeSession

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let left = session.remaining(at: context.date)
            let total = session.timeLimit ?? 1
            HStack {
                ProgressView(value: left ?? 0, total: total)
                    .tint((left ?? 0) < 3 ? .red : .accentColor)
                Text(left.map { String(format: "%.0f s", $0.rounded(.up)) } ?? "–")
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
                    .accessibilityIdentifier("practice-countdown")
            }
        }
    }
}

private struct Feedback: View {
    let radical: Radical
    let outcome: PracticeSession.Outcome

    var body: some View {
        VStack(spacing: 6) {
            Label(title, systemImage: icon)
                .font(.title2.bold())
                .foregroundStyle(color)
                .accessibilityIdentifier("practice-outcome")
            Text(Zhuyin.display(radical.primaryReading))
                .font(.title)
                .accessibilityIdentifier("practice-answer")
            if radical.zhuyin.count > 1 {
                Text("Also accepted: " + radical.zhuyin.dropFirst().map(Zhuyin.display).joined(separator: "  "))
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Text("Radical \(radical.number) · \(radical.meaning)")
                .font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(color.opacity(0.1), in: .rect(cornerRadius: 16))
    }

    private var title: String {
        switch outcome {
        case .correct: "Correct"
        case .wrong(let given): "Not quite: \(Zhuyin.display(given))"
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
