import Foundation

/// Reads and writes the save file. Plain JSON so a player can back it up or inspect it.
public struct SaveStore: Sendable {
    public let url: URL

    public init(url: URL = SaveStore.defaultURL) { self.url = url }

    public static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("ExcavatingEgypt", isDirectory: true).appendingPathComponent("save.json")
    }

    public func save(_ state: GameState, now: Date = Date()) throws {
        var s = state
        s.lastSavedAt = now
        s.saveVersion = GameState.currentVersion
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let data = try enc.encode(s)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    /// Returns nil when there is no save. A save that cannot be read is moved aside, never deleted.
    public func load() -> GameState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        do {
            var s = try dec.decode(GameState.self, from: data)
            // Content can change between versions: drop references that no longer exist.
            if Content.site(s.currentSiteID) == nil { s.currentSiteID = Content.sites.first?.id ?? "" }
            s.unlockedSiteIDs = s.unlockedSiteIDs.filter { Content.site($0) != nil }
            s.unlockedSiteIDs.insert(s.currentSiteID)
            s.artifacts.removeAll { Content.artifact($0.specID) == nil }
            s.tools = s.tools.filter { Tools.spec($0.key) != nil }
            if s.tools[s.selectedToolID] == nil { s.selectedToolID = Tools.handsID }
            return s
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            let aside = url.deletingLastPathComponent().appendingPathComponent("save-unreadable-\(stamp).json")
            try? FileManager.default.moveItem(at: url, to: aside)
            return nil
        }
    }

    public func delete() { try? FileManager.default.removeItem(at: url) }
}
