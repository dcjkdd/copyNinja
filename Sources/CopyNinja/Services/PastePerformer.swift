import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Sauce

@MainActor
enum PastePerformer {
    enum Result {
        case pasted
        case accessibilityRequired
        case cancelled
    }

    static func pasteFromPasteboard(
        into targetApplication: NSRunningApplication?,
        expectedPasteboardChangeCount: Int,
        completion: @escaping (Result) -> Void
    ) {
        guard let targetApplication,
              !targetApplication.isTerminated,
              targetApplication.processIdentifier != NSRunningApplication.current.processIdentifier else {
            completion(.cancelled)
            return
        }

        guard NSPasteboard.general.changeCount == expectedPasteboardChangeCount else {
            completion(.cancelled)
            return
        }

        guard AXIsProcessTrusted() else {
            completion(.accessibilityRequired)
            return
        }

        targetApplication.activate(options: [.activateIgnoringOtherApps])
        postCommandV(
            whenFrontmost: targetApplication,
            expectedPasteboardChangeCount: expectedPasteboardChangeCount,
            attemptsLeft: 8,
            completion: completion
        )
    }

    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    private static func postCommandV(
        whenFrontmost targetApplication: NSRunningApplication,
        expectedPasteboardChangeCount: Int,
        attemptsLeft: Int,
        completion: @escaping (Result) -> Void
    ) {
        guard !targetApplication.isTerminated else {
            completion(.cancelled)
            return
        }

        guard NSPasteboard.general.changeCount == expectedPasteboardChangeCount else {
            completion(.cancelled)
            return
        }

        if NSWorkspace.shared.frontmostApplication?.processIdentifier == targetApplication.processIdentifier {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                // Focus can move during the short input-field settle delay. A
                // second check prevents pasting into whichever app took over.
                guard !targetApplication.isTerminated,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier
                        == targetApplication.processIdentifier else {
                    completion(.cancelled)
                    return
                }

                guard NSPasteboard.general.changeCount == expectedPasteboardChangeCount else {
                    completion(.cancelled)
                    return
                }

                completion(postCommandV() ? .pasted : .cancelled)
            }
            return
        }

        guard attemptsLeft > 0 else {
            // Activation never completed. Do not mutate either the current
            // foreground app or the original target while it is in background.
            completion(.cancelled)
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
            postCommandV(
                whenFrontmost: targetApplication,
                expectedPasteboardChangeCount: expectedPasteboardChangeCount,
                attemptsLeft: attemptsLeft - 1,
                completion: completion
            )
        }
    }

    private static func postCommandV() -> Bool {
        guard let (keyDown, keyUp) = makeCommandVEvents() else {
            return false
        }

        keyDown.post(tap: .cgSessionEventTap)
        keyUp.post(tap: .cgSessionEventTap)
        return true
    }

    private static func makeCommandVEvents() -> (CGEvent, CGEvent)? {
        let pasteKeyCode = CGKeyCode(Sauce.shared.keyCode(for: .v))

        guard let source = CGEventSource(stateID: .combinedSessionState),
              let keyDown = CGEvent(
                keyboardEventSource: source,
                virtualKey: pasteKeyCode,
                keyDown: true
              ),
              let keyUp = CGEvent(
                keyboardEventSource: source,
                virtualKey: pasteKeyCode,
                keyDown: false
              ) else {
            return nil
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        return (keyDown, keyUp)
    }
}
