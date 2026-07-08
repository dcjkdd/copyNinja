import SwiftUI

@main
struct CopyNinjaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState.shared

    var body: some Scene {
        WindowGroup("copyNinja") {
            ContentView()
                .environmentObject(appState)
                .frame(minWidth: 760, minHeight: 520)
                .onAppear {
                    appState.start()
                }
        }
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Show copyNinja") {
                    appState.showMainWindow()
                }
                .keyboardShortcut("v", modifiers: [.command, .option])
            }

            CommandMenu("Clipboard") {
                Button(appState.isMonitoring ? "Pause Monitoring" : "Resume Monitoring") {
                    appState.toggleMonitoring()
                }

                Button("Clear History") {
                    appState.clearHistory()
                }
                .disabled(appState.clips.isEmpty)
            }
        }

        MenuBarExtra("copyNinja", systemImage: "doc.on.clipboard") {
            MenuBarContentView()
                .environmentObject(appState)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .environmentObject(appState)
        }
    }
}
