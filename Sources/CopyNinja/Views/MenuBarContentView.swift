import SwiftUI

struct MenuBarContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Button("Show copyNinja") {
            appState.showMainWindow()
        }
        .keyboardShortcut("v", modifiers: [.command, .option])

        Button(appState.isMonitoring ? "Pause Monitoring" : "Resume Monitoring") {
            appState.toggleMonitoring()
        }

        Divider()

        if appState.clips.isEmpty {
            Text("No clips yet")
        } else {
            ForEach(appState.clips.prefix(6)) { item in
                Button {
                    appState.paste(item)
                } label: {
                    Label(item.title, systemImage: item.kind.systemImage)
                }
            }

            Divider()

            Button("Clear Non-Favorites") {
                appState.clearHistory()
            }
        }

        Divider()

        Button("Accessibility Permission...") {
            appState.requestAccessibilityPermission()
        }

        Button("Quit copyNinja") {
            NSApp.terminate(nil)
        }
    }
}
