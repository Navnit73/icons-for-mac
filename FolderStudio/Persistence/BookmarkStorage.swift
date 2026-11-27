import Foundation

/// Persists and resolves macOS security-scoped bookmarks for user-selected folders.
public final class BookmarkStorage: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "com.folderstudio.securityBookmarks.v1"
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Creates bookmark data for a folder URL, preferring security-scoped bookmarks
    /// and falling back gracefully to standard bookmarks when running unsandboxed.
    public func createBookmark(for url: URL) -> Data? {
        if let scoped = try? url.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            save(scoped, forPath: url.path)
            return scoped
        }
        if let standard = try? url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            save(standard, forPath: url.path)
            return standard
        }
        return nil
    }

    public func save(_ data: Data, forPath path: String) {
        lock.lock()
        defer { lock.unlock() }
        var map = loadMapUnlocked()
        map[path] = data
        defaults.set(map, forKey: key)
    }

    public func bookmarkData(forPath path: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return loadMapUnlocked()[path]
    }

    public func removeBookmark(forPath path: String) {
        lock.lock()
        defer { lock.unlock() }
        var map = loadMapUnlocked()
        map.removeValue(forKey: path)
        defaults.set(map, forKey: key)
    }

    /// Resolves bookmark data back into a URL, refreshing stale bookmarks automatically
    /// and rejecting folders that were moved into macOS Trash.
    public func resolveBookmark(_ data: Data) -> (url: URL, isSecurityScoped: Bool)? {
        var isStale = false
        if let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope, .withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) {
            if isInTrash(url) { return nil }
            if isStale { _ = createBookmark(for: url) }
            return (url, true)
        }
        if let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) {
            if isInTrash(url) { return nil }
            if isStale { _ = createBookmark(for: url) }
            return (url, false)
        }
        return nil
    }

    private func isInTrash(_ url: URL) -> Bool {
        let p = url.standardizedFileURL.path
        return p.contains("/.Trash/") || p.contains("/.Trashes/")
    }

    /// Executes a closure while holding security-scoped access to the target folder when applicable.
    public func withAccess<T>(to url: URL, bookmarkData: Data? = nil, perform body: (URL) throws -> T) rethrows -> T {
        let data = bookmarkData ?? self.bookmarkData(forPath: url.path)
        if let data, let resolved = resolveBookmark(data) {
            let started = resolved.isSecurityScoped ? resolved.url.startAccessingSecurityScopedResource() : false
            defer {
                if started {
                    resolved.url.stopAccessingSecurityScopedResource()
                }
            }
            return try body(resolved.url)
        }
        let started = url.startAccessingSecurityScopedResource()
        defer {
            if started {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try body(url)
    }

    private func loadMapUnlocked() -> [String: Data] {
        defaults.dictionary(forKey: key) as? [String: Data] ?? [:]
    }
}
