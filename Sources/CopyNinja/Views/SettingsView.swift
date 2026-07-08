import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section("History") {
                Stepper(value: $appState.maxItems, in: 50...5000, step: 50) {
                    Text("Keep up to \(appState.maxItems) non-favorite clips")
                }
            }

            Section("Paste") {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Accessibility permission")
                        Text("Required for automatic paste into the previous app.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Open Prompt") {
                        appState.requestAccessibilityPermission()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460)
    }
}
