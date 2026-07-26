import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section(appState.t(.language)) {
                Picker(appState.t(.language), selection: $appState.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName)
                            .tag(language)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Section(appState.t(.history)) {
                Stepper(value: $appState.maxItems, in: 50...5000, step: 50) {
                    Text(appState.t(.keepUpToClips, appState.maxItems))
                }
            }

            Section(appState.t(.retention)) {
                Stepper(value: $appState.maxAgeDays, in: 1...365, step: 1) {
                    Text(appState.t(.deleteClipsOlderThanDays, appState.maxAgeDays))
                }

                Stepper(value: $appState.maxTotalSizeMB, in: 50...5120, step: 50) {
                    Text(appState.t(.storageLimit, appState.formattedStorageLimit()))
                }

                Text(appState.t(.favoritesAreKept))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(appState.t(.paste)) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(appState.t(.accessibilityPrompt))
                        Text(appState.t(.requiredForAutomaticPaste))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button(appState.t(.openPrompt)) {
                        appState.requestAccessibilityPermission()
                    }
                }
            }

            Section(appState.t(.transformPaste)) {
                Toggle(
                    appState.t(.convertFullWidthToHalfWidth),
                    isOn: $appState.transformHalfWidth
                )
                Toggle(
                    appState.t(.removeTrackingParameters),
                    isOn: $appState.transformCleanURL
                )
                Toggle(
                    appState.t(.tidyWhitespace),
                    isOn: $appState.transformTidyWhitespace
                )

                Text(appState.t(.transformPasteHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460)
    }
}
