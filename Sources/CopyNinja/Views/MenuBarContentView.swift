import SwiftUI

struct MenuBarContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Button(appState.t(.showCopyNinja)) {
            appState.showMainWindow()
        }
        .keyboardShortcut("v", modifiers: [.command, .option])

        Button(appState.isMonitoring ? appState.t(.pauseMonitoring) : appState.t(.resumeMonitoring)) {
            appState.toggleMonitoring()
        }

        Divider()

        Menu(appState.t(.language)) {
            Picker(appState.t(.language), selection: $appState.language) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName)
                        .tag(language)
                }
            }
        }

        Menu(appState.t(.recentClips)) {
            if appState.clips.isEmpty {
                Text(appState.t(.noClipsYet))
            } else {
                ForEach(appState.clips.prefix(6)) { item in
                    Button {
                        appState.paste(item)
                    } label: {
                        Label(appState.t(.pasteClip, appState.menuTitle(for: item)), systemImage: item.kind.systemImage)
                    }
                }
            }
        }

        Divider()

        if !appState.clips.isEmpty {
            Button(appState.t(.clearNonFavorites)) {
                appState.clearHistory()
            }
        }

        Divider()

        Button(appState.t(.accessibilityPermission)) {
            appState.requestAccessibilityPermission()
        }

        Button(appState.t(.quitCopyNinja)) {
            NSApp.terminate(nil)
        }
    }
}
