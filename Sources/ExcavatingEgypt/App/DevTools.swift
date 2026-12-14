import AppKit
import SceneKit
import GameCore

/// Development aids, switched on from the command line. None of this runs in normal play.
///
///   --screen <dig|tent|museum|map>   open on that screen
///   --demo                           start from a made-up mid-game state (never saved over your real save unless you keep playing)
///   --snapshot <dir>                 after a few seconds write PNGs of the window and each 3D view to <dir>, then quit
enum DevTools {
    static var arguments: [String] { ProcessInfo.processInfo.arguments }

    static func value(after flag: String) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }

    /// A plausible state a few sites in: tools bought, finds in the storeroom and on display.
    static func applyDemo(to game: Game) {
        guard arguments.contains("--demo") else { return }
        var s = GameState.newGame()
        s.cash = 2_500_000
        s.lifetimeCash = 5_000_000
        s.knowledge = 60
        for site in Content.sites.prefix(8) {
            s.unlockedSiteIDs.insert(site.id)
            if site.index < 7 {
                var p = SiteProgress(grid: SiteGenerator.makeGrid(site: site, trench: 1))
                p.trench = 1; p.headlineRecovered = true; p.trenchesCompleted = 1
                s.sites[site.id] = p
                for (n, spec) in Content.artifacts(atSite: site.id).enumerated() {
                    var inst = ArtifactInstance(specID: spec.id, condition: n == 0 ? 0.95 : 0.7)
                    if site.index < 5 {
                        inst.work = ["clean": 0.9, "restore": 0.8, "decipher": 1.0, "catalogue": 0.67]
                        inst.inMuseum = spec.isHeadline
                    }
                    s.artifacts.append(inst)
                }
            }
        }
        for t in Tools.all.prefix(7) { s.tools[t.id] = OwnedTool(level: 3, durability: t.maxDurability * 0.6) }
        s.upgrades = [Upgrades.gallery: 1, Upgrades.lighting: 3, Upgrades.guides: 1, Upgrades.crew: 2, Upgrades.baskets: 5]
        for f in Content.minorFinds.prefix(9) { s.minorFindCounts[f.id] = 3 }
        s.learnedGlyphIDs = Set(Content.glyphs(inLesson: 1).map(\.id))
        s.currentSiteID = Content.sites[7].id
        for site in Content.sites.prefix(8) { s.seenFlags.insert("intro.\(site.id)") }
        game.state = s
        _ = game.travel(to: s.currentSiteID)
    }

    static func scheduleSnapshot() {
        guard let dir = value(after: "--snapshot") else { return }
        let delay = Double(value(after: "--snapshot-delay") ?? "") ?? 6
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            let name = value(after: "--screen") ?? "dig"
            if let view = NSApp.windows.first(where: { $0.isVisible })?.contentView {
                if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: url.appendingPathComponent("\(name)-ui.png"))
                }
                var n = 0
                func walk(_ v: NSView) {
                    if let scn = v as? SCNView {
                        let img = scn.snapshot()
                        if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                            try? rep.representation(using: .png, properties: [:])?.write(to: url.appendingPathComponent("\(name)-3d-\(n).png"))
                        }
                        n += 1
                    }
                    v.subviews.forEach(walk)
                }
                walk(view)
            }
            exit(0)
        }
    }
}
