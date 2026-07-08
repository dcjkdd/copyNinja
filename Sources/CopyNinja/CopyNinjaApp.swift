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
                Button(appState.t(.showCopyNinja)) {
                    appState.showMainWindow()
                }
                .keyboardShortcut("v", modifiers: [.command, .option])
            }

            CommandMenu(appState.t(.clipboard)) {
                Button(appState.t(.copySelectedClip)) {
                    appState.copySelectedClip()
                }
                .keyboardShortcut("c", modifiers: .command)
                .disabled(appState.selectedClip == nil)

                Divider()

                Button(appState.isMonitoring ? appState.t(.pauseMonitoring) : appState.t(.resumeMonitoring)) {
                    appState.toggleMonitoring()
                }

                Button(appState.t(.clearHistory)) {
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
