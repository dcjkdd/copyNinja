import AppKit
import Carbon.HIToolbox
import Sauce
import SwiftUI

@MainActor
final class QuickPanelController {
    private unowned let appState: AppState
    private let panel: QuickPanel
    private var localKeyMonitor: Any?
    private var globalMouseMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    var isVisible: Bool {
        panel.isVisible
    }

    init(appState: AppState) {
        self.appState = appState

        let panel = QuickPanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 520),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        panel.title = "copyNinja"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.collectionBehavior = [.transient, .moveToActiveSpace]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.contentView = NSHostingView(
            rootView: QuickPanelView()
                .environmentObject(appState)
        )
        self.panel = panel
    }

    func show() {
        appState.prepareQuickPanelForPresentation()
        positionPanelAtMouse()
        installEventMonitors()

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func hide(restorePreviousApplication: Bool) {
        guard panel.isVisible else {
            return
        }

        panel.orderOut(nil)
        removeEventMonitors()

        if restorePreviousApplication {
            appState.restoreReturnApplication()
        }
    }

    private func positionPanelAtMouse() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let visibleFrame = screen?.visibleFrame else {
            return
        }

        let size = panel.frame.size
        let preferredBelow = mouse.y - size.height - 12
        let preferredAbove = mouse.y + 12
        let originY = preferredBelow >= visibleFrame.minY
            ? preferredBelow
            : min(preferredAbove, visibleFrame.maxY - size.height)
        let originX = min(
            max(mouse.x - size.width / 2, visibleFrame.minX),
            visibleFrame.maxX - size.width
        )

        panel.setFrameOrigin(
            NSPoint(
                x: originX,
                y: max(visibleFrame.minY, originY)
            )
        )
    }

    private func installEventMonitors() {
        removeEventMonitors()

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isKeyWindow else {
                return event
            }

            return self.handleKeyDown(event) ? nil : event
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                self?.hide(restorePreviousApplication: false)
            }
        }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.hide(restorePreviousApplication: false)
            }
        }
    }

    private func removeEventMonitors() {
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }

        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }

        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        if (panel.firstResponder as? NSTextView)?.hasMarkedText() == true {
            return false
        }

        let modifiers = event.modifierFlags
            .intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])

        if event.keyCode == UInt16(kVK_Escape), modifiers.isEmpty {
            hide(restorePreviousApplication: true)
            return true
        }

        if event.keyCode == UInt16(kVK_UpArrow), modifiers.isEmpty {
            appState.selectAdjacentClip(offset: -1, limit: 10)
            return true
        }

        if event.keyCode == UInt16(kVK_DownArrow), modifiers.isEmpty {
            appState.selectAdjacentClip(offset: 1, limit: 10)
            return true
        }

        if (event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter)),
           let mode = pasteMode(for: modifiers) {
            pasteSelected(mode: mode)
            return true
        }

        if event.keyCode == Sauce.shared.keyCode(for: .c), modifiers == .command {
            guard !hasActiveTextSelection else {
                return false
            }

            if let selectedClip = appState.selectedClip,
               appState.copyToPasteboard(selectedClip) {
                hide(restorePreviousApplication: true)
            }
            return true
        }

        if modifiers.isEmpty,
           event.charactersIgnoringModifiers == "/",
           appState.searchText.isEmpty {
            appState.activateQuickPanelSearch()
            return true
        }

        if !appState.isQuickPanelSearchActive,
           appState.searchText.isEmpty,
           let index = quickPasteIndex(for: event.keyCode),
           let mode = pasteMode(for: modifiers) {
            pasteClip(at: index, mode: mode)
            return true
        }

        return false
    }

    private var hasActiveTextSelection: Bool {
        guard let firstResponder = panel.firstResponder as? NSTextView else {
            return false
        }

        return firstResponder.selectedRange().length > 0
    }

    private func pasteSelected(mode: PasteMode) {
        guard let item = appState.selectedClip else {
            return
        }

        appState.paste(item, mode: mode)
    }

    private func pasteClip(at index: Int, mode: PasteMode) {
        let visibleClips = Array(appState.filteredClips.prefix(10))
        guard visibleClips.indices.contains(index) else {
            return
        }

        let item = visibleClips[index]
        appState.selectedClipID = item.id
        appState.paste(item, mode: mode)
    }

    private func pasteMode(for modifiers: NSEvent.ModifierFlags) -> PasteMode? {
        switch modifiers {
        case []:
            .standard
        case .option:
            .plainText
        case .control:
            .transformed
        default:
            nil
        }
    }

    private func quickPasteIndex(for keyCode: UInt16) -> Int? {
        switch Int(keyCode) {
        case kVK_ANSI_1: 0
        case kVK_ANSI_2: 1
        case kVK_ANSI_3: 2
        case kVK_ANSI_4: 3
        case kVK_ANSI_5: 4
        case kVK_ANSI_6: 5
        case kVK_ANSI_7: 6
        case kVK_ANSI_8: 7
        case kVK_ANSI_9: 8
        case kVK_ANSI_0: 9
        default: nil
        }
    }
}

private final class QuickPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
