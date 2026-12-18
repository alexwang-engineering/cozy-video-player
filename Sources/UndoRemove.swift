import AppKit

extension ResumeStore {
    /// Removes a video from Tonight, and lets Edit › Undo (⌘Z) put it back with its place,
    /// in case the wrong row was removed.
    func remove(_ path: String, undoManager: UndoManager?, refresh: @escaping () -> Void) {
        let url = URL(fileURLWithPath: path)
        let entry = entries().first { $0.path == Self.key(url) || $0.path == path }
        forget(url)
        Thumbnails.forget(path: path)
        refresh()
        guard let entry, let undoManager else { return }
        undoManager.registerUndo(withTarget: Undo.shared) { _ in
            self.save(position: entry.position, duration: entry.duration, for: url, now: Date(timeIntervalSince1970: entry.savedAt))
            refresh()
        }
        undoManager.setActionName("Remove from Tonight")
    }

    /// The undo target: a long-lived object, since ResumeStore is a value.
    final class Undo { static let shared = Undo() }

    /// Self-test: removing an entry and undoing puts back the same place and order.
    static func undoRemoveSample() -> Bool {
        let suite = "tonight-selftest-undo"   // one fixed name, so runs reuse a single file
        guard let defaults = UserDefaults(suiteName: suite) else { return false }
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ResumeStore(defaults: defaults)
        let film = URL(fileURLWithPath: "/tmp/tonight-undo-film.mp4")
        store.save(position: 600, duration: 3600, for: film, now: Date(timeIntervalSince1970: 1_000))
        let undo = UndoManager()
        undo.groupsByEvent = false
        undo.beginUndoGrouping()
        var refreshed = 0
        store.remove(film.path, undoManager: undo) { refreshed += 1 }
        undo.endUndoGrouping()
        let gone = store.position(for: film) == nil
        undo.undo()
        let back = store.entries().first
        return gone && refreshed == 2 && back?.position == 600 && back?.savedAt == 1_000
    }
}
