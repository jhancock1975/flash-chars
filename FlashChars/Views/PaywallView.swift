import SwiftUI

struct PaywallView: View {
    @Environment(Store.self) private var store

    private var expired: Bool { store.entitlement == .expired }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("字")
                    .font(.system(size: 56))
                    .frame(width: 96, height: 96)
                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 22))
                    .padding(.top, 24)
                Text("Flash Chars")
                    .font(.largeTitle.bold())
                if expired {
                    Text("Your free trial has ended")
                        .font(.title3.weight(.semibold))
                        .accessibilityIdentifier("paywall-title")
                }
                features
                content
                if let message = store.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("paywall-message")
                }
                #if DEBUG
                Color.clear.frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityLabel(store.debugLog.joined(separator: " | "))
                    .accessibilityIdentifier("paywall-debug")
                #endif
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 10) {
            feature("rectangle.on.rectangle.angled", "Practice", "Name the zhuyin for each Kangxi radical.")
            feature("photo.on.rectangle.angled", "Pictures", "Name the radical a picture stands for.")
            feature("camera.viewfinder", "Camera", "Label what the camera sees in Chinese.")
            feature("square.split.2x2", "Break Down", "See what any character is built from.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func feature(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).frame(width: 28).foregroundStyle(Color.accentColor)
            Text("**\(title)**: \(detail)").font(.subheadline)
        }
    }

    @ViewBuilder private var content: some View {
        switch store.productsState {
        case .loading:
            ProgressView().padding()
        case .failed(let reason):
            VStack(spacing: 12) {
                Text(reason)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("paywall-error")
                Button("Retry") { Task { await store.loadProducts() } }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("paywall-retry")
                restoreButton
                privacyLink
            }
        case .ready:
            if let price = store.displayPrice { purchaseControls(price: price) }
        }
    }

    private func purchaseControls(price: String) -> some View {
        VStack(spacing: 12) {
            Text(expired
                 ? "Unlock Flash Chars for a one-time \(price) to use Practice, Pictures, Camera and Break Down again. It is not a subscription."
                 : "Try every feature free for 3 days. When the 3 days end, Practice, Pictures, Camera and Break Down lock until you unlock Flash Chars for a one-time \(price). It is not a subscription, and nothing is charged automatically.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                .accessibilityIdentifier("paywall-disclosure")
            if !expired {
                Button { Task { await store.startTrial() } } label: {
                    Text("Start 3-day free trial").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("paywall-start-trial")
            }
            Button { Task { await store.buyUnlock() } } label: {
                Text("Unlock now for \(price)").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.accentColor)
            .controlSize(.large)
            .accessibilityIdentifier("paywall-unlock")
            restoreButton
            privacyLink
        }
        .disabled(store.isWorking)
    }

    private var restoreButton: some View {
        Button("Restore Purchases") { Task { await store.restore() } }
            .disabled(store.isWorking)
            .accessibilityIdentifier("paywall-restore")
    }

    private var privacyLink: some View {
        Link("Privacy Policy", destination: Settings.privacyPolicyURL)
            .font(.footnote)
            .accessibilityIdentifier("paywall-privacy")
    }
}
