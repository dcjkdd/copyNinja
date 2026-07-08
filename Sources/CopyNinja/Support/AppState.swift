import AppKit
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published private(set) var clips: [ClipItem] = []
    @Published var searchText = ""
    @Published var isMonitoring = true
    @Published var statusMessage = "Ready"
    @Published var maxItems: Int {
        didSet {
            UserDefaults.standard.set(maxItems, forKey: Defaults.maxItems)
            trimHistory()
            save()
        }
    }

    private let store: ClipStore
    private let monitor: ClipboardMonitor
    private let hotKeyCenter = HotKeyCenter()
    private let windowCloseDelegate = MainWindowCloseDelegate()
    private weak var mainWindow: NSWindow?

    var filteredClips: [ClipItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !query.isEmpty else {
            return clips
        }

        return clips.filter {
            $0.searchableText.localizedCaseInsensitiveContains(query)
        }
    }

    private init(store: ClipStore = FileClipStore()) {
        self.store = store

        let storedMaxItems = UserDefaults.standard.integer(forKey: Defaults.maxItems)
        maxItems = storedMaxItems == 0 ? 500 : storedMaxItems

        monitor = ClipboardMonitor { snapshot in
            Task { @MainActor in
                AppState.shared.capture(snapshot)
            }
        }

        load()
    }

    func start() {
        if isMonitoring {
            monitor.start()
        }

        hotKeyCenter.register { [weak self] in
            Task { @MainActor in
                self?.showMainWindow()
            }
        }
    }

    func toggleMonitoring() {
        isMonitoring.toggle()

        if isMonitoring {
            monitor.start()
            statusMessage = "Clipboard monitoring resumed"
        } else {
            monitor.stop()
            statusMessage = "Clipboard monitoring paused"
        }
    }

    func capture(_ snapshot: ClipboardSnapshot) {
        guard isMonitoring, let clip = snapshot.makeClipItem() else {
            return
        }

        if moveDuplicateToTop(clip) {
            save()
            return
        }

        clips.insert(clip, at: 0)
        trimHistory()
        save()
        statusMessage = "Captured \(clip.kind.label.lowercased()) clip"
    }

    func copyToPasteboard(_ item: ClipItem) {
        writeToPasteboard(item)
        markUsed(item)
        statusMessage = "Copied to pasteboard"
    }

    func paste(_ item: ClipItem) {
        writeToPasteboard(item)
        markUsed(item)
        hideMainWindow()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            PastePerformer.pasteFromPasteboard()
        }

        statusMessage = AXIsProcessTrusted()
            ? "Pasted clip"
            : "Copied clip. Enable Accessibility permission for automatic paste."
    }

    func toggleFavorite(_ item: ClipItem) {
        guard let index = clips.firstIndex(where: { $0.id == item.id }) else {
            return
        }

        clips[index].isFavorite.toggle()
        save()
    }

    func delete(_ item: ClipItem) {
        clips.removeAll { $0.id == item.id }
        save()
        statusMessage = "Deleted clip"
    }

    func clearHistory() {
        clips.removeAll { !$0.isFavorite }
        save()
        statusMessage = "Cleared non-favorite clips"
    }

    func requestAccessibilityPermission() {
        PastePerformer.requestAccessibilityPermission()
    }

    func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)

        if let window = mainWindow ?? NSApp.windows.first(where: { $0.title == "copyNinja" }) {
            window.makeKeyAndOrderFront(nil)
        }
    }

    func registerMainWindow(_ window: NSWindow) {
        mainWindow = window
        window.title = "copyNinja"
        window.isReleasedWhenClosed = false
        window.delegate = windowCloseDelegate
    }

    private func hideMainWindow() {
        NSApp.keyWindow?.orderOut(nil)
    }

    private func load() {
        do {
            clips = try store.load()
        } catch {
            clips = []
            statusMessage = "Could not load history: \(error.localizedDescription)"
        }
    }

    private func save() {
        do {
            try store.save(clips)
        } catch {
            statusMessage = "Could not save history: \(error.localizedDescription)"
        }
    }

    private func writeToPasteboard(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.kind {
        case .text:
            if let text = item.text {
                pasteboard.setString(text, forType: .string)
            }

        case .image:
            if let data = item.imageData, let image = NSImage(data: data) {
                pasteboard.writeObjects([image])
            }
        }
    }

    private func markUsed(_ item: ClipItem) {
        guard let index = clips.firstIndex(where: { $0.id == item.id }) else {
            return
        }

        clips[index].lastUsedAt = Date()
        clips[index].useCount += 1
        let usedItem = clips.remove(at: index)
        clips.insert(usedItem, at: 0)
        save()
    }

    private func moveDuplicateToTop(_ item: ClipItem) -> Bool {
        let duplicateIndex: Int?

        switch item.kind {
        case .text:
            duplicateIndex = item.text.flatMap { text in
                clips.firstIndex { $0.matchesClipboardText(text) }
            }

        case .image:
            duplicateIndex = item.imageData.flatMap { data in
                clips.firstIndex { $0.matchesImageData(data) }
            }
        }

        guard let duplicateIndex else {
            return false
        }

        clips[duplicateIndex].createdAt = Date()
        let duplicate = clips.remove(at: duplicateIndex)
        clips.insert(duplicate, at: 0)
        statusMessage = "Moved existing clip to top"
        return true
    }

    private func trimHistory() {
        var regularCount = 0

        clips = clips.filter { item in
            guard !item.isFavorite else {
                return true
            }

            regularCount += 1
            return regularCount <= maxItems
        }
    }
}

private enum Defaults {
    static let maxItems = "copyNinja.maxItems"
}

private final class MainWindowCloseDelegate: NSObject, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }
}
