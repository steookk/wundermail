import SwiftUI

struct SignInView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            VStack(spacing: 16) {
                Image(systemName: "envelope.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.blue)

                Text("WunderMail")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("A beautiful Gmail client")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 16) {
                Text("Sign in with your Google account to get started")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    Task {
                        try? await appState.signIn()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "envelope.badge.person.crop")
                            .font(.title3)

                        Text("Sign in with Google")
                            .font(.headline)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .disabled(appState.isLoading)

                if appState.isLoading {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            Spacer()

            Text("WunderMail respects your privacy. Your data stays on your device.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 32)
        }
        .padding(48)
        .frame(minWidth: 400, minHeight: 400)
    }
}

#Preview {
    SignInView()
        .environmentObject(AppState())
}
