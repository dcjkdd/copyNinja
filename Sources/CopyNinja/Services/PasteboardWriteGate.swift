import Foundation

// Records copyNinja's most recent pasteboard write so the monitor does not
// ingest the app's own copy/paste operation as new history.
final class PasteboardWriteGate {
    private var lastSelfWriteChangeCount: Int?

    func noteSelfWrite(changeCount: Int) {
        lastSelfWriteChangeCount = changeCount
    }

    func isSelfWrite(changeCount: Int) -> Bool {
        changeCount == lastSelfWriteChangeCount
    }
}
