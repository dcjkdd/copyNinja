import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published private(set) var clips: [ClipItem] = []
    @Published var searchText = ""
    @Published var selectedClipID: ClipItem.ID?
    @Published var isMonitoring = true
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Defaults.language)
            statusMessage = t(.ready)
        }
    }
    @Published var statusMessage: String
    @Published var maxItems: Int {
        didSet {
            UserDefaults.standard.set(maxItems, forKey: Defaults.maxItems)
            applyRetentionAndSave()
        }
    }
    @Published var maxAgeDays: Int {
        didSet {
            UserDefaults.standard.set(maxAgeDays, forKey: Defaults.maxAgeDays)
            applyRetentionAndSave()
        }
    }
    @Published var maxTotalSizeMB: Int {
        didSet {
            UserDefaults.standard.set(maxTotalSizeMB, forKey: Defaults.maxTotalSizeMB)
            applyRetentionAndSave()
        }
    }

    private let store: ClipStore
    private let monitor: ClipboardMonitor
    private let hotKeyCenter = HotKeyCenter()
    private let windowCloseDelegate = MainWindowCloseDelegate()
    private var keyboardMonitor: Any?
    private var retentionTimer: Timer?
    private var workspaceActivationObserver: NSObjectProtocol?
    private weak var mainWindow: NSWindow?
    private var returnApplication: NSRunningApplication?

    var filteredClips: [ClipItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !query.isEmpty else {
            return clips
        }

        return clips.filter {
            $0.searchableText.localizedCaseInsensitiveContains(query)
        }
    }

    var selectedClip: ClipItem? {
        guard let selectedClipID,
              let clip = clips.first(where: { $0.id == selectedClipID }) else {
            return filteredClips.first
        }

        return filteredClips.contains(where: { $0.id == clip.id }) ? clip : filteredClips.first
    }

    private init(store: ClipStore = SQLiteClipStore()) {
        self.store = store

        let storedMaxItems = UserDefaults.standard.integer(forKey: Defaults.maxItems)
        maxItems = storedMaxItems == 0 ? 500 : storedMaxItems
        let storedMaxAgeDays = UserDefaults.standard.integer(forKey: Defaults.maxAgeDays)
        maxAgeDays = storedMaxAgeDays == 0 ? 5 : storedMaxAgeDays
        let storedMaxTotalSizeMB = UserDefaults.standard.integer(forKey: Defaults.maxTotalSizeMB)
        maxTotalSizeMB = storedMaxTotalSizeMB == 0 ? 500 : storedMaxTotalSizeMB
        let storedLanguage = UserDefaults.standard.string(forKey: Defaults.language)
        let initialLanguage = storedLanguage.flatMap(AppLanguage.init(rawValue:)) ?? .system
        language = initialLanguage
        statusMessage = L10n.text(.ready, language: initialLanguage)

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

        startRetentionTimer()
        startKeyboardMonitor()
        startWorkspaceActivationObserver()
    }

    func toggleMonitoring() {
        isMonitoring.toggle()

        if isMonitoring {
            monitor.start()
            statusMessage = t(.clipboardMonitoringResumed)
        } else {
            monitor.stop()
            statusMessage = t(.clipboardMonitoringPaused)
        }
    }

    func capture(_ snapshot: ClipboardSnapshot) {
        guard isMonitoring, let clip = snapshot.makeClipItem() else {
            return
        }

        if moveDuplicateToTop(clip) {
            applyRetentionPolicy()
            save()
            return
        }

        clips.insert(clip, at: 0)
        applyRetentionPolicy()
        save()
        statusMessage = clip.kind == .image ? t(.capturedImageClip) : t(.capturedTextClip)
    }

    func copyToPasteboard(_ item: ClipItem) {
        writeToPasteboard(item)
        markUsed(item)
        statusMessage = t(.copiedToPasteboard)
    }

    func copySelectedClip() {
        guard let selectedClip else {
            statusMessage = t(.noClipSelected)
            return
        }

        copyToPasteboard(selectedClip)
    }

    func copySelectedClipAndHide() {
        guard let selectedClip else {
            statusMessage = t(.noClipSelected)
            return
        }

        copyToPasteboard(selectedClip)
        hideMainWindow()
    }

    func paste(_ item: ClipItem) {
        rememberReturnApplication(NSWorkspace.shared.frontmostApplication)
        let targetApplication = returnApplication
        writeToPasteboard(item)
        markUsed(item)
        hideMainWindow(returningTo: targetApplication)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            PastePerformer.pasteFromPasteboard()
        }

        statusMessage = AXIsProcessTrusted()
            ? t(.pastedClip)
            : t(.copiedClipAccessibilityRequired)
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
        selectFallbackClipIfNeeded()
        save()
        statusMessage = t(.deletedClip)
    }

    func clearHistory() {
        clips.removeAll { !$0.isFavorite }
        selectFallbackClipIfNeeded()
        save()
        statusMessage = t(.clearNonFavoriteClips)
    }

    func selectFallbackClipIfNeeded() {
        if selectedClipID == nil || !filteredClips.contains(where: { $0.id == selectedClipID }) {
            selectedClipID = filteredClips.first?.id
        }
    }

    func selectAdjacentClip(offset: Int) {
        let visibleClips = filteredClips

        guard !visibleClips.isEmpty else {
            selectedClipID = nil
            return
        }

        let currentIndex = selectedClipID.flatMap { selectedID in
            visibleClips.firstIndex { $0.id == selectedID }
        }

        let nextIndex: Int
        if let currentIndex {
            nextIndex = max(0, min(visibleClips.count - 1, currentIndex + offset))
        } else {
            nextIndex = offset >= 0 ? 0 : visibleClips.count - 1
        }

        selectedClipID = visibleClips[nextIndex].id
    }

    func requestAccessibilityPermission() {
        PastePerformer.requestAccessibilityPermission()
    }

    func t(_ key: L10nKey, _ args: CVarArg...) -> String {
        L10n.text(key, language: language, arguments: args)
    }

    func label(for kind: ClipKind) -> String {
        switch kind {
        case .text:
            t(.text)
        case .image:
            t(.image)
        }
    }

    func displayTitle(for item: ClipItem) -> String {
        item.kind == .image && item.title == "Image clip" ? t(.imageClip) : item.title
    }

    func menuTitle(for item: ClipItem) -> String {
        let compactTitle = displayTitle(for: item)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let title = compactTitle.isEmpty ? label(for: item.kind) : compactTitle

        guard title.count > 44 else {
            return title
        }

        return String(title.prefix(41)) + "..."
    }

    func formattedStorageLimit() -> String {
        ByteCountFormatter.string(fromByteCount: Int64(maxTotalSizeMB) * 1024 * 1024, countStyle: .file)
    }

    func showMainWindow() {
        rememberReturnApplication(NSWorkspace.shared.frontmostApplication)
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

    private func hideMainWindow(returningTo targetApplication: NSRunningApplication? = nil) {
        (mainWindow ?? NSApp.keyWindow)?.orderOut(nil)
        activateReturnApplication(targetApplication ?? returnApplication)
    }

    private func activateReturnApplication(_ application: NSRunningApplication?) {
        guard let application,
              !application.isTerminated,
              application.processIdentifier != NSRunningApplication.current.processIdentifier else {
            return
        }

        application.activate(options: [.activateIgnoringOtherApps])
    }

    private func startKeyboardMonitor() {
        guard keyboardMonitor == nil else {
            return
        }

        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else {
                return event
            }

            return self.handleKeyDown(event) ? nil : event
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        guard isMainWindowActive else {
            return false
        }

        let modifiers = event.modifierFlags
            .intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])

        if event.keyCode == UInt16(kVK_ANSI_C), modifiers == .command {
            guard !hasActiveTextSelection else {
                return false
            }

            copySelectedClipAndHide()
            return true
        }

        guard modifiers.isEmpty else {
            return false
        }

        switch Int(event.keyCode) {
        case kVK_Escape:
            hideMainWindow()
            return true
        case kVK_UpArrow:
            selectAdjacentClip(offset: -1)
            return true
        case kVK_DownArrow:
            selectAdjacentClip(offset: 1)
            return true
        default:
            return false
        }
    }

    private var isMainWindowActive: Bool {
        guard let window = mainWindow else {
            return false
        }

        return window.isVisible && window.isKeyWindow
    }

    private var hasActiveTextSelection: Bool {
        guard let firstResponder = mainWindow?.firstResponder as? NSTextView else {
            return false
        }

        return firstResponder.selectedRange().length > 0
    }

    private func startWorkspaceActivationObserver() {
        guard workspaceActivationObserver == nil else {
            return
        }

        workspaceActivationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }

            Task { @MainActor in
                self?.rememberReturnApplication(application)
            }
        }
    }

    private func rememberReturnApplication(_ application: NSRunningApplication?) {
        guard let application,
              application.processIdentifier != NSRunningApplication.current.processIdentifier else {
            return
        }

        returnApplication = application
    }

    private func startRetentionTimer() {
        guard retentionTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: Defaults.retentionCleanupInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.cleanupExpiredClipsIfNeeded()
            }
        }

        RunLoop.main.add(timer, forMode: .common)
        retentionTimer = timer
    }

    private func cleanupExpiredClipsIfNeeded() {
        if applyRetentionPolicy() {
            save()
        }
    }

    private func load() {
        do {
            clips = try store.load()
            if applyRetentionPolicy() {
                save()
            }
        } catch {
            clips = []
            statusMessage = t(.loadHistoryFailed, error.localizedDescription)
        }
    }

    private func save() {
        do {
            try store.save(clips)
        } catch {
            statusMessage = t(.saveHistoryFailed, error.localizedDescription)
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
        statusMessage = t(.movedExistingClipToTop)
        return true
    }

    private func applyRetentionAndSave() {
        applyRetentionPolicy()
        save()
    }

    @discardableResult
    private func applyRetentionPolicy() -> Bool {
        let originalIDs = clips.map(\.id)
        let cutoff = Calendar.current.date(byAdding: .day, value: -maxAgeDays, to: Date()) ?? .distantPast

        var retained = clips.filter { item in
            item.isFavorite || item.createdAt >= cutoff
        }

        var regularCount = 0

        retained = retained.filter { item in
            guard !item.isFavorite else {
                return true
            }

            regularCount += 1
            return regularCount <= maxItems
        }

        let maxTotalBytes = maxTotalSizeMB * 1024 * 1024
        var currentBytes = retained.reduce(0) { $0 + $1.storageBytes }

        if currentBytes > maxTotalBytes {
            var removalIDs = Set<ClipItem.ID>()
            let cleanupCandidates = retained
                .filter { !$0.isFavorite }
                .sorted { $0.createdAt < $1.createdAt }

            for item in cleanupCandidates where currentBytes > maxTotalBytes {
                removalIDs.insert(item.id)
                currentBytes -= item.storageBytes
            }

            retained.removeAll { removalIDs.contains($0.id) }
        }

        let changed = originalIDs != retained.map(\.id)

        if changed {
            clips = retained
            selectFallbackClipIfNeeded()
        }

        return changed
    }
}

private enum Defaults {
    static let maxItems = "copyNinja.maxItems"
    static let maxAgeDays = "copyNinja.maxAgeDays"
    static let maxTotalSizeMB = "copyNinja.maxTotalSizeMB"
    static let language = "copyNinja.language"
    static let retentionCleanupInterval: TimeInterval = 60 * 60
}

private final class MainWindowCloseDelegate: NSObject, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }
}
