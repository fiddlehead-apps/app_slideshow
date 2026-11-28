import LocalAuthentication
import SwiftUI

/// Face ID, Touch ID or the device passcode (on the Mac: Touch ID or the login password).
/// Opening the hidden slideshows and hiding one both ask every time.
nonisolated enum Unlock {
    enum Outcome: Equatable {
        case unlocked
        /// Cancelled or failed. The app shows nothing.
        case cancelled
        /// The device has no passcode, so nothing can be hidden or shown.
        case unavailable
    }

    static func run(reason: String) async -> Outcome {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return .unavailable }
        do {
            return try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .unlocked : .cancelled
        } catch {
            return outcome(for: error)
        }
    }

    /// What a failed authentication means for the app. Only a missing passcode is worth a
    /// message; cancelling or failing stays silent.
    static func outcome(for error: Error) -> Outcome {
        if let la = error as? LAError, la.code == .passcodeNotSet { return .unavailable }
        return .cancelled
    }
}

/// The start screen's way to the hidden slideshows. Always there and always the same, so it
/// doesn't tell whether anything is hidden.
struct HiddenRow: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "eye.slash")
                    .font(.system(size: 16))
                    .frame(width: 24)
                Text("Hidden", comment: "Row on the start screen that opens the hidden slideshows")
                    .font(.system(size: 16))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(Color.muted)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Hidden slideshows"))
        .accessibilityHint(Text("Asks for Face ID, Touch ID or your passcode."))
    }
}

/// Slideshows moved out of the start screen. Pushed from the start screen after Face ID,
/// and closed again when the app goes to the background.
struct HiddenView: View {
    let library: Library
    var message: StartView.Message?
    var waiting: StartView.Waiting?
    var onStopWaiting: () -> Void
    var onOpen: (Show) -> Void

    var body: some View {
        let shows = library.list(hidden: true)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let waiting { WaitCard(waiting: waiting, onStop: onStopWaiting).padding(.bottom, 12) }
                if let m = message ?? (library.hiddenNotice ?? library.notice).map({ StartView.Message(text: $0, isError: true) }) {
                    Text(m.text)
                        .font(.system(size: 16))
                        .lineSpacing(3)
                        .foregroundStyle(m.isError ? Color.danger : Color.ink)
                        .padding(.bottom, 12)
                }
                if shows.isEmpty {
                    Text("No hidden slideshows. To hide one, choose Hide in its … menu.")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.muted)
                        .padding(.top, 12)
                } else {
                    ForEach(Array(shows.enumerated()), id: \.element.id) { i, s in
                        if i > 0 { Rectangle().fill(Color.line).frame(height: 1) }
                        ShowRow(show: s, library: library, inHidden: true, onOpen: onOpen)
                    }
                    let total = library.usage(hidden: true)
                    if total > 0 {
                        Text("Saved as copies on this device, using \(Format.bytes(total)).")
                            .font(.system(size: 14))
                            .foregroundStyle(Color.muted)
                            .padding(.top, 10)
                    }
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .background(Color.bg)
        .navigationTitle("Hidden slideshows")
        .toolbar(.visible, for: .navigationBar)
    }
}
