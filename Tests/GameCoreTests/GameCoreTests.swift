import XCTest
@testable import GameCore

final class GameCoreTests: XCTestCase {

    func testContentIsConsistent() {
        XCTAssertEqual(Content.sites.count, 24)
        XCTAssertEqual(Content.sites.map(\.index), Array(0..<24))
        XCTAssertEqual(Set(Content.sites.map(\.id)).count, 24)
        XCTAssertEqual(Set(Content.artifacts.map(\.id)).count, Content.artifacts.count)
        for s in Content.sites {
            let head = Content.artifact(s.headlineArtifactID)
            XCTAssertNotNil(head, "missing headline for \(s.id)")
            XCTAssertEqual(head?.siteID, s.id)
            XCTAssertEqual(Content.artifacts(atSite: s.id).filter(\.isHeadline).count, 1, s.id)
        }
        for a in Content.artifacts {
            XCTAssertNotNil(Content.site(a.siteID), a.id)
            for q in a.catalogueQuestions {
                XCTAssertEqual(q.choices.count, 4, q.id)
                XCTAssertTrue(q.choices.indices.contains(q.answer), q.id)
                XCTAssertEqual(Set(q.choices).count, 4, "duplicate choices in \(q.id)")
            }
            for s in a.inscription?.signs ?? [] { assertHieroglyph(s.char, "\(a.id) \(s.gardiner)") }
        }
        var ids = Set<String>()
        for q in Content.quiz + Content.artifacts.flatMap(\.catalogueQuestions) {
            XCTAssertTrue(ids.insert(q.id).inserted, "duplicate question id \(q.id)")
            XCTAssertEqual(q.choices.count, 4, q.id)
            XCTAssertTrue(q.choices.indices.contains(q.answer), q.id)
        }
        XCTAssertEqual(Set(Content.glyphs.map(\.id)).count, Content.glyphs.count)
        for g in Content.glyphs {
            assertHieroglyph(g.char, g.id)
            XCTAssertTrue(Content.lessons.contains { $0.id == g.lesson }, "glyph \(g.id) in unknown lesson")
        }
        for w in Content.words { for s in w.signs { assertHieroglyph(s.char, "\(w.id) \(s.gardiner)") } }
    }

    private func assertHieroglyph(_ s: String, _ what: String) {
        let scalars = Array(s.unicodeScalars)
        XCTAssertEqual(scalars.count, 1, "\(what): expected one scalar")
        if let v = scalars.first?.value { XCTAssertTrue((0x13000...0x1342F).contains(v), "\(what): not a hieroglyph") }
    }

    func testCurvesAreMonotonic() {
        for i in 1..<24 {
            XCTAssertGreaterThan(Balance.unlockCost(siteIndex: i), Balance.unlockCost(siteIndex: i - 1))
            XCTAssertGreaterThanOrEqual(Balance.knowledgeRequired(siteIndex: i), Balance.knowledgeRequired(siteIndex: i - 1))
        }
        for t in Tools.all {
            for l in 0..<50 { XCTAssertGreaterThan(Balance.toolUpgradeCost(t, level: l + 1), Balance.toolUpgradeCost(t, level: l) - 0.5) }
        }
        let tiers = Tools.all.sorted { $0.tier < $1.tier }
        for (a, b) in zip(tiers, tiers.dropFirst()) where a.id != "crowbar" && b.id != "crowbar" {
            XCTAssertLessThan(a.baseCost, b.baseCost)
        }
    }

    func testNothingIsOverpoweredAtTheStart() {
        let g = Game()
        XCTAssertEqual(g.state.cash, 0)
        XCTAssertEqual(g.ownedTools.map(\.id), ["hands"])
        XCTAssertFalse(g.buyTool("brush"))
        XCTAssertEqual(g.museumIncomePerSecond, 0)
        // Bare hands need several strikes for even the softest first layer.
        let r = g.dig(x: 0, y: 0)
        XCTAssertTrue(r.hit)
        XCTAssertFalse(r.layerCleared)
    }

    func testEveryGridCanBeDugAndKnowledgeIsReachable() {
        for s in Content.sites {
            let grid = SiteGenerator.makeGrid(site: s, trench: 0)
            XCTAssertEqual(grid.artifacts.count, Content.artifacts(atSite: s.id).count, "artifact did not fit at \(s.id)")
            for c in grid.cells {
                XCTAssertFalse(c.layers.isEmpty)
                for l in c.layers { XCTAssertGreaterThan(Tools.all[0].power[l.material] ?? 0, 0) }
            }
        }
        // Knowledge from headline pieces alone must cover every permit.
        var k = 0
        for s in Content.sites.dropFirst() {
            if let prev = Content.site(index: s.index - 1), let head = Content.artifact(prev.headlineArtifactID) {
                k += Balance.knowledgePerDecipher + head.catalogueQuestions.count
            }
            XCTAssertGreaterThanOrEqual(k, Balance.knowledgeRequired(siteIndex: s.index), "site \(s.index)")
        }
    }

    func testFullFirstSiteLoopAndSaveRoundTrip() throws {
        let g = Game()
        var guardCount = 0
        while !g.grid.isFullyCleared, guardCount < 100_000 {
            for y in 0..<g.grid.height { for x in 0..<g.grid.width where !g.grid.cell(x, y).isCleared {
                g.dig(x: x, y: y); guardCount += 1
            } }
        }
        XCTAssertTrue(g.grid.isFullyCleared)
        XCTAssertGreaterThan(g.state.cash, 0)
        XCTAssertTrue(g.canLift(artifactIndex: 0))
        let inst = try XCTUnwrap(g.lift(artifactIndex: 0, handling: 1))
        XCTAssertTrue(g.isCompleted(g.currentSite.id))
        let before = g.value(of: inst)
        for a in WorkbenchAction.allCases { g.completeWork(a, on: inst.id, quality: 1) }
        XCTAssertGreaterThan(g.value(of: g.instance(inst.id)!), before * 3)
        XCTAssertEqual(g.completeWork(.clean, on: inst.id, quality: 1), 0, "no double grant")
        XCTAssertTrue(g.placeInMuseum(inst.id))
        XCTAssertGreaterThan(g.museumIncomePerSecond, 0)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ee-test-\(UUID().uuidString).json")
        let store = SaveStore(url: url)
        defer { store.delete() }
        try store.save(g.state, now: Date(timeIntervalSince1970: 1_000_000))
        var loaded = try XCTUnwrap(store.load())
        loaded.lastSavedAt = g.state.lastSavedAt
        XCTAssertEqual(loaded, g.state)
    }

    func testOfflineEarningsAreCapped() throws {
        let g = Game()
        let spec = try XCTUnwrap(Content.headline(ofSite: g.currentSite.id))
        g.state.artifacts = [ArtifactInstance(specID: spec.id, condition: 1)]
        g.state.artifacts[0].inMuseum = true
        let t0 = Date(timeIntervalSince1970: 0)
        g.state.lastSavedAt = t0
        let week = try XCTUnwrap(g.collectOfflineEarnings(now: t0.addingTimeInterval(7 * 86_400)))
        XCTAssertEqual(week.secondsCounted, g.offlineCapSeconds)
        XCTAssertEqual(week.cash, g.museumIncomePerSecond * g.offlineCapSeconds * Balance.offlineEfficiency, accuracy: 0.001)
    }

    func testCoarseToolsDamageArtifactsAndFineOnesDoNot() {
        XCTAssertEqual(Balance.artifactDamagePerHit(fineness: 1.0), 0)
        XCTAssertEqual(Balance.artifactDamagePerHit(fineness: 0.75), 0)
        XCTAssertGreaterThan(Balance.artifactDamagePerHit(fineness: 0.05), 0.04)
    }

    func testPermitNeedsPreviousSiteCashAndKnowledge() {
        let g = Game()
        let next = Content.sites[1]
        g.state.cash = 1e9; g.state.knowledge = 999
        XCTAssertEqual(g.unlockBlocker(next), .previousSiteUnfinished(siteName: Content.sites[0].name))
        g.state.sites[Content.sites[0].id]?.headlineRecovered = true
        g.state.knowledge = 0
        XCTAssertEqual(g.unlockBlocker(next), .needKnowledge(have: 0, need: Balance.knowledgeRequired(siteIndex: 1)))
        g.state.knowledge = 999
        XCTAssertTrue(g.unlock(next))
        XCTAssertTrue(g.travel(to: next.id))
    }
}
