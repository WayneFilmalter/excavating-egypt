import Foundation
import Observation

/// Things the UI, audio and haptics react to.
public enum GameEvent: Sendable {
    case dig(material: Material, toolID: String, ineffective: Bool)
    case layerCleared(material: Material, x: Int, y: Int)
    case slump(fromX: Int, fromY: Int, toX: Int, toY: Int)
    case blockToppled(x: Int, y: Int)
    case minorFind(id: String, value: Double)
    case artifactDamaged(artifactIndex: Int, loss: Double)
    case artifactExposed(artifactIndex: Int)
    case artifactLifted(instanceID: UUID)
    case toolBroke(toolID: String)
    case cash(amount: Double)
    case purchase
    case cannotAfford
    case workDone(action: WorkbenchAction, quality: Double)
    case answer(correct: Bool)
    case knowledge(amount: Int)
    case siteUnlocked(siteID: String)
    case travelled(siteID: String)
    case trenchOpened
    case exhibitPlaced
}

public struct Slump: Sendable, Equatable {
    public let fromX: Int, fromY: Int, toX: Int, toY: Int
}

/// What a single strike did. Everything the dig scene needs to animate it.
public struct DigResult: Sendable {
    /// false when there was nothing to hit (cell already cleared and no artifact struck).
    public var hit = false
    public var toolID = Tools.handsID
    public var material: Material?
    /// The tool barely scratches this material.
    public var ineffective = false
    public var layerCleared = false
    public var cellCleared = false
    public var cash: Double = 0
    public var minorFindID: String?
    public var minorFindValue: Double = 0
    /// Condition the artifact lost from this strike (0 if none).
    public var artifactDamage: Double = 0
    public var damagedArtifactIndex: Int?
    /// Set when this strike finished uncovering an artifact.
    public var exposedArtifactIndex: Int?
    public var slumps: [Slump] = []
    public var blockToppled = false
    public var toolBroke = false
}

public struct OfflineReport: Sendable, Equatable {
    public let secondsAway: Double
    public let secondsCounted: Double
    public let cash: Double
}

public enum UnlockBlocker: Sendable, Equatable {
    case alreadyUnlocked
    case previousSiteUnfinished(siteName: String)
    case needKnowledge(have: Int, need: Int)
    case needCash(have: Double, need: Double)
}

/// The whole game simulation. UI code calls these methods and observes `state`.
/// Use from the main thread only.
@Observable
public final class Game {
    public var state: GameState

    @ObservationIgnored private var listeners: [(id: Int, fn: (GameEvent) -> Void)] = []
    @ObservationIgnored private var nextListenerID = 0
    @ObservationIgnored private var rng = SystemRandomNumberGenerator()

    public init(state: GameState = .newGame()) {
        self.state = state
        ensureCurrentSiteProgress()
        if state.tools[Tools.handsID] == nil { self.state.tools[Tools.handsID] = OwnedTool(durability: 0) }
    }

    /// Subscribe to game events. Keep the returned token and pass it to `removeListener` when done.
    @discardableResult
    public func addListener(_ l: @escaping (GameEvent) -> Void) -> Int {
        nextListenerID += 1
        listeners.append((nextListenerID, l))
        return nextListenerID
    }
    public func removeListener(_ token: Int) { listeners.removeAll { $0.id == token } }
    private func emit(_ e: GameEvent) { for l in listeners { l.fn(e) } }

    // MARK: - Money & knowledge

    private func earn(_ amount: Double, announce: Bool = true) {
        guard amount > 0 else { return }
        state.cash += amount
        state.lifetimeCash += amount
        if announce { emit(.cash(amount: amount)) }
    }

    @discardableResult
    private func spend(_ amount: Double) -> Bool {
        guard state.cash >= amount else { emit(.cannotAfford); return false }
        state.cash -= amount
        emit(.purchase)
        return true
    }

    private func gainKnowledge(_ n: Int) {
        guard n > 0 else { return }
        state.knowledge += n
        emit(.knowledge(amount: n))
    }

    // MARK: - Current site

    public var currentSite: SiteSpec {
        Content.site(state.currentSiteID) ?? Content.sites[0]
    }
    public var currentProgress: SiteProgress {
        state.sites[state.currentSiteID] ?? SiteProgress(grid: DigGrid(width: 1, height: 1))
    }
    public var grid: DigGrid { currentProgress.grid }

    private func ensureCurrentSiteProgress() {
        guard state.sites[state.currentSiteID] == nil, let site = Content.site(state.currentSiteID) else { return }
        state.sites[site.id] = SiteProgress(grid: SiteGenerator.makeGrid(site: site, trench: 0))
    }

    // MARK: - Tools

    public var selectedToolSpec: ToolSpec { Tools.spec(state.selectedToolID) ?? Tools.all[0] }
    /// Owned tools in tier order.
    public var ownedTools: [ToolSpec] { Tools.all.filter { state.tools[$0.id] != nil } }
    /// Tools visible in the shop at the furthest site reached.
    public var shopTools: [ToolSpec] { Tools.all.filter { $0.unlockSiteIndex <= furthestSiteIndex && $0.id != Tools.handsID } }

    public func maxDurability(_ spec: ToolSpec) -> Double {
        spec.maxDurability * (1 + 0.2 * Double(state.upgradeLevel(Upgrades.whetstone)))
    }
    public func durabilityFraction(_ toolID: String) -> Double {
        guard let spec = Tools.spec(toolID), let owned = state.tools[toolID] else { return 0 }
        if spec.maxDurability <= 0 { return 1 }
        return min(1, max(0, owned.durability / maxDurability(spec)))
    }
    public func isBroken(_ toolID: String) -> Bool {
        guard let spec = Tools.spec(toolID), let owned = state.tools[toolID] else { return true }
        return spec.maxDurability > 0 && owned.durability <= 0
    }
    public func power(of toolID: String, on material: Material) -> Double {
        guard let spec = Tools.spec(toolID), let owned = state.tools[toolID] else { return 0 }
        return Balance.toolPower(spec, level: owned.level, material: material)
    }

    public func selectTool(_ id: String) {
        guard state.tools[id] != nil else { return }
        state.selectedToolID = id
    }
    /// Cycle through owned tools. `step` is +1 or -1.
    public func cycleTool(_ step: Int) {
        let owned = ownedTools
        guard let i = owned.firstIndex(where: { $0.id == state.selectedToolID }), !owned.isEmpty else { return }
        state.selectedToolID = owned[(i + step + owned.count) % owned.count].id
    }

    @discardableResult
    public func buyTool(_ id: String) -> Bool {
        guard let spec = Tools.spec(id), state.tools[id] == nil, spend(spec.baseCost) else { return false }
        state.tools[id] = OwnedTool(durability: maxDurability(spec))
        return true
    }
    public func toolUpgradeCost(_ id: String) -> Double {
        guard let spec = Tools.spec(id), let owned = state.tools[id] else { return .infinity }
        return Balance.toolUpgradeCost(spec, level: owned.level)
    }
    @discardableResult
    public func upgradeTool(_ id: String) -> Bool {
        guard state.tools[id] != nil, spend(toolUpgradeCost(id)) else { return false }
        state.tools[id]!.level += 1
        return true
    }
    public func repairCost(_ id: String) -> Double {
        guard let spec = Tools.spec(id), let owned = state.tools[id], spec.maxDurability > 0 else { return 0 }
        return Balance.repairCost(spec, level: owned.level, missingFraction: 1 - durabilityFraction(id))
    }
    @discardableResult
    public func repairTool(_ id: String) -> Bool {
        guard let spec = Tools.spec(id), state.tools[id] != nil else { return false }
        let cost = repairCost(id)
        guard cost > 0, spend(cost) else { return false }
        state.tools[id]!.durability = maxDurability(spec)
        return true
    }

    // MARK: - Upgrades

    public var shopUpgrades: [UpgradeSpec] { Upgrades.all.filter { $0.unlockSiteIndex <= furthestSiteIndex } }
    public func upgradeCost(_ id: String) -> Double {
        guard let spec = Upgrades.spec(id) else { return .infinity }
        return Balance.upgradeCost(spec, level: state.upgradeLevel(id))
    }
    public func isMaxed(_ id: String) -> Bool {
        guard let spec = Upgrades.spec(id) else { return true }
        return state.upgradeLevel(id) >= spec.maxLevel
    }
    @discardableResult
    public func buyUpgrade(_ id: String) -> Bool {
        guard Upgrades.spec(id) != nil, !isMaxed(id), spend(upgradeCost(id)) else { return false }
        state.upgrades[id, default: 0] += 1
        return true
    }

    // MARK: - Digging

    public var hintRadius: Int { 1 + state.upgradeLevel(Upgrades.survey) }
    public var hintDepthWindow: Int { 2 + state.upgradeLevel(Upgrades.survey) }
    public func hintLevel(x: Int, y: Int) -> Int {
        grid.hintLevel(x, y, radius: hintRadius, depthWindow: hintDepthWindow)
    }

    private var slumpThreshold: Int { currentSite.hazard == .sandSlump ? 2 : 3 }

    /// Strike cell (x, y) with the selected tool (or bare hands if it is broken).
    @discardableResult
    public func dig(x: Int, y: Int) -> DigResult {
        var toolID = state.selectedToolID
        if isBroken(toolID) { toolID = Tools.handsID }
        return strike(x: x, y: y, toolID: toolID, byCrew: false)
    }

    private func strike(x: Int, y: Int, toolID: String, byCrew: Bool) -> DigResult {
        var r = DigResult()
        r.toolID = toolID
        let siteID = state.currentSiteID
        guard var progress = state.sites[siteID], progress.grid.inBounds(x, y),
              let spec = Tools.spec(toolID) else { return r }
        let site = currentSite
        let idx = progress.grid.index(x, y)
        var cell = progress.grid.cells[idx]

        // Striking a bare, unlifted artifact with a coarse tool harms it.
        if cell.isCleared {
            if let ai = cell.artifactIndex, !progress.grid.artifacts[ai].lifted, !byCrew {
                let loss = Balance.artifactDamagePerHit(fineness: spec.fineness)
                if loss > 0 {
                    r.hit = true
                    applyDamage(&progress.grid.artifacts[ai], loss: loss, index: ai, into: &r)
                    state.sites[siteID] = progress
                    emit(.artifactDamaged(artifactIndex: ai, loss: r.artifactDamage))
                }
            }
            return r
        }

        var layer = cell.layers[0]
        r.hit = true
        r.material = layer.material
        var power = byCrew ? crewPower(on: layer.material) : power(of: toolID, on: layer.material)
        if site.hazard == .waterTable, cell.layers.count == 1, state.upgradeLevel(Upgrades.pump) == 0 { power *= 0.5 }
        r.ineffective = power < layer.maxHP / 60
        if !byCrew {
            state.stats.hits += 1
            emit(.dig(material: layer.material, toolID: toolID, ineffective: r.ineffective))
        }

        // The last layer above an artifact is where carelessness shows.
        if !byCrew, cell.layers.count == 1, let ai = cell.artifactIndex {
            let loss = Balance.artifactDamagePerHit(fineness: spec.fineness)
            if loss > 0 {
                applyDamage(&progress.grid.artifacts[ai], loss: loss, index: ai, into: &r)
                emit(.artifactDamaged(artifactIndex: ai, loss: r.artifactDamage))
            }
        }

        // Wear.
        if !byCrew, spec.maxDurability > 0, var owned = state.tools[toolID] {
            owned.durability -= 1
            if owned.durability <= 0 {
                owned.durability = 0
                r.toolBroke = true
                state.stats.toolsBroken += 1
            }
            state.tools[toolID] = owned
        }

        layer.hp -= power
        if layer.hp <= 0.0001 {
            cell.layers.removeFirst()
            r.layerCleared = true
            r.cellCleared = cell.layers.isEmpty
            state.stats.layersCleared += 1

            let basket = (1 + 0.10 * Double(state.upgradeLevel(Upgrades.baskets))) * (1 + 0.25 * Double(state.upgradeLevel(Upgrades.railway)))
            r.cash = Balance.valueScale(siteIndex: site.index) * Balance.cashFactor(layer.material) * basket

            // A block broken up (rather than levered) next to a bare artifact topples onto it.
            if layer.material == .block, toolID != "crowbar", !byCrew {
                for n in progress.grid.neighbours(x, y) {
                    let nc = progress.grid.cell(n.x, n.y)
                    if nc.isCleared, let ai = nc.artifactIndex, !progress.grid.artifacts[ai].lifted {
                        applyDamage(&progress.grid.artifacts[ai], loss: 0.08, index: ai, into: &r)
                        r.blockToppled = true
                    }
                }
            }

            if r.cellCleared, let fid = cell.minorFindID, let find = Content.minorFind(fid) {
                let sieve = 1 + 0.15 * Double(state.upgradeLevel(Upgrades.sieve))
                r.minorFindID = fid
                r.minorFindValue = Balance.minorFindValue(find, siteIndex: site.index) * sieve
                cell.minorFindID = nil
                state.minorFindCounts[fid, default: 0] += 1
            }
        } else {
            cell.layers[0] = layer
        }
        progress.grid.cells[idx] = cell

        if r.layerCleared {
            if state.upgradeLevel(Upgrades.shoring) == 0 {
                r.slumps = settle(&progress.grid, aroundX: x, y: y, hardness: Balance.hardness(siteIndex: site.index))
            }
            if r.cellCleared, let ai = cell.artifactIndex, progress.grid.isExposed(artifact: ai) {
                r.exposedArtifactIndex = ai
            }
        }
        state.sites[siteID] = progress

        if r.layerCleared, let m = r.material { emit(.layerCleared(material: m, x: x, y: y)) }
        for s in r.slumps { emit(.slump(fromX: s.fromX, fromY: s.fromY, toX: s.toX, toY: s.toY)) }
        if r.blockToppled { emit(.blockToppled(x: x, y: y)) }
        if r.cash > 0 { earn(r.cash, announce: !byCrew) }
        if let fid = r.minorFindID {
            earn(r.minorFindValue, announce: false)
            emit(.minorFind(id: fid, value: r.minorFindValue))
        }
        if let ai = r.exposedArtifactIndex { emit(.artifactExposed(artifactIndex: ai)) }
        if r.toolBroke { emit(.toolBroke(toolID: toolID)) }
        return r
    }

    private func applyDamage(_ a: inout BuriedArtifact, loss: Double, index: Int, into r: inout DigResult) {
        let before = a.condition
        a.condition = max(Balance.minCondition, a.condition - loss)
        r.artifactDamage += before - a.condition
        r.damagedArtifactIndex = index
    }

    /// Loose sand or silt standing well above a fresh cut runs into it.
    private func settle(_ grid: inout DigGrid, aroundX x: Int, y: Int, hardness: Double) -> [Slump] {
        var out: [Slump] = []
        let here = grid.index(x, y)
        for n in grid.neighbours(x, y) {
            let ni = grid.index(n.x, n.y)
            guard let top = grid.cells[ni].top, top.material.isLoose,
                  grid.cells[ni].layers.count - grid.cells[here].layers.count >= slumpThreshold,
                  grid.cells[here].layers.count < Balance.maxDepth else { continue }
            grid.cells[ni].layers.removeFirst()
            // Slumped material is loose and quick to clear, but it does bury what you had exposed.
            let hp = Balance.baseHP(top.material) * hardness * 0.4
            grid.cells[here].layers.insert(Layer(material: top.material, hp: hp), at: 0)
            out.append(Slump(fromX: n.x, fromY: n.y, toX: x, toY: y))
            if out.count >= 1 { break }
        }
        return out
    }

    // MARK: - Crew

    public var crewSize: Int { state.upgradeLevel(Upgrades.crew) }
    /// The crew works with tools about as good as your best digging tool, at reduced pace.
    private func crewPower(on m: Material) -> Double {
        var best = 0.0
        for id in state.tools.keys { best = max(best, power(of: id, on: m)) }
        return best * 0.5
    }
    /// Hits per second the whole crew lands.
    public var crewHitsPerSecond: Double { Double(crewSize) * 0.6 }

    /// The crew picks the highest-standing cell that is not the last layer above a find.
    /// The cell the crew is working on right now, for the scene to show.
    public func crewTargetCell() -> (x: Int, y: Int)? { crewSize > 0 ? crewTarget(in: grid) : nil }

    private func crewTarget(in grid: DigGrid) -> (x: Int, y: Int)? {
        var best: (x: Int, y: Int)?
        var bestDepth = 0
        for y in 0..<grid.height { for x in 0..<grid.width {
            let c = grid.cell(x, y)
            if c.isCleared { continue }
            if c.artifactIndex != nil, c.layers.count <= 1 { continue }
            if c.layers.count > bestDepth { bestDepth = c.layers.count; best = (x, y) }
        } }
        return best
    }

    // MARK: - Lifting

    public func canLift(artifactIndex i: Int) -> Bool {
        let g = grid
        return g.artifacts.indices.contains(i) && !g.artifacts[i].lifted && g.isExposed(artifact: i)
    }

    /// Lift an exposed artifact. `handling` 0...1 is how smoothly the lift went (1 = perfect).
    @discardableResult
    public func lift(artifactIndex i: Int, handling: Double = 1) -> ArtifactInstance? {
        guard canLift(artifactIndex: i), var progress = state.sites[state.currentSiteID],
              let spec = Content.artifact(progress.grid.artifacts[i].specID) else { return nil }
        progress.grid.artifacts[i].lifted = true
        let h = min(1, max(0, handling))
        let condition = max(Balance.minCondition, progress.grid.artifacts[i].condition * (0.85 + 0.15 * h))
        if spec.isHeadline { progress.headlineRecovered = true }
        state.sites[state.currentSiteID] = progress

        let inst = ArtifactInstance(specID: spec.id, condition: condition)
        state.artifacts.append(inst)
        state.stats.artifactsLifted += 1
        earn(Balance.baseValue(of: spec) * Balance.recoveryFeeShare * condition)
        emit(.artifactLifted(instanceID: inst.id))
        return inst
    }

    /// Once everything in the trench is lifted you may lay out a fresh trench at the same site.
    public var canOpenNewTrench: Bool {
        let p = currentProgress
        return p.grid.allArtifactsLifted && p.grid.progress >= 0.6
    }
    @discardableResult
    public func openNewTrench() -> Bool {
        guard canOpenNewTrench, var p = state.sites[state.currentSiteID] else { return false }
        p.trench += 1
        p.trenchesCompleted += 1
        p.grid = SiteGenerator.makeGrid(site: currentSite, trench: p.trench)
        state.sites[state.currentSiteID] = p
        emit(.trenchOpened)
        return true
    }

    // MARK: - Workbench

    public func instance(_ id: UUID) -> ArtifactInstance? { state.artifacts.first { $0.id == id } }

    public func value(of inst: ArtifactInstance) -> Double {
        guard let spec = Content.artifact(inst.specID) else { return 0 }
        var v = Balance.baseValue(of: spec) * inst.condition
        for a in WorkbenchAction.allCases {
            if let q = inst.quality(a) { v *= 1 + Balance.workBonus(a) * q }
        }
        return v
    }

    /// Workbench quality gets a small lift from the magnifier upgrade.
    public func adjustedQuality(_ q: Double) -> Double {
        min(1, max(0, q) + 0.04 * Double(state.upgradeLevel(Upgrades.magnifier)))
    }

    /// Record a finished workbench action. Redoing an action only counts if you did better.
    /// Returns the grant paid.
    @discardableResult
    public func completeWork(_ action: WorkbenchAction, on instanceID: UUID, quality rawQuality: Double) -> Double {
        guard let i = state.artifacts.firstIndex(where: { $0.id == instanceID }),
              let spec = Content.artifact(state.artifacts[i].specID) else { return 0 }
        let q = adjustedQuality(rawQuality)
        let old = state.artifacts[i].work[action.rawValue] ?? 0
        let isFirst = state.artifacts[i].work[action.rawValue] == nil
        guard q > old || isFirst else { return 0 }
        state.artifacts[i].work[action.rawValue] = max(q, old)
        let grant = Balance.baseValue(of: spec) * Balance.workGrant(action) * max(0, q - old)
        earn(grant)
        if action == .decipher, q >= 0.5, !state.decipheredSpecIDs.contains(spec.id) {
            state.decipheredSpecIDs.insert(spec.id)
            gainKnowledge(Balance.knowledgePerDecipher + state.upgradeLevel(Upgrades.library))
        }
        emit(.workDone(action: action, quality: q))
        return grant
    }

    // MARK: - Learning

    /// Record a quiz answer. Knowledge is paid the first time a question is answered correctly.
    public func answer(questionID: String, correct: Bool) {
        emit(.answer(correct: correct))
        guard correct, !state.correctQuestionIDs.contains(questionID),
              let q = Content.question(questionID) else { return }
        state.correctQuestionIDs.insert(questionID)
        gainKnowledge(q.topic == .artifact ? Balance.knowledgePerCatalogueAnswer : Balance.knowledgePerQuizAnswer)
    }

    /// Record a practice answer about a sign. Knowledge is paid the first time each sign is got right.
    public func practiceGlyph(_ glyphID: String, correct: Bool) {
        emit(.answer(correct: correct))
        guard correct, !state.learnedGlyphIDs.contains(glyphID) else { return }
        state.learnedGlyphIDs.insert(glyphID)
        gainKnowledge(Balance.knowledgePerGlyph)
    }

    public func completeLesson(_ n: Int) { state.completedLessons.insert(n) }
    public func markJournalRead(_ id: String) { state.readJournalIDs.insert(id) }
    public func setFlag(_ flag: String) { state.seenFlags.insert(flag) }
    public func hasFlag(_ flag: String) -> Bool { state.seenFlags.contains(flag) }

    public var availableLessons: [LessonSpec] { Content.lessons.filter { $0.unlockSiteIndex <= furthestSiteIndex } }
    public var availableJournal: [JournalEntry] { Content.journal.filter { $0.unlockSiteIndex <= furthestSiteIndex } }

    // MARK: - Museum

    public var museumCapacity: Int {
        Balance.baseMuseumSlots + Balance.slotsPerGallery * state.upgradeLevel(Upgrades.gallery)
    }
    public var exhibits: [ArtifactInstance] { state.artifacts.filter(\.inMuseum) }
    public var storeroom: [ArtifactInstance] { state.artifacts.filter { !$0.inMuseum } }
    public var museumHasSpace: Bool { exhibits.count < museumCapacity }

    @discardableResult
    public func placeInMuseum(_ id: UUID) -> Bool {
        guard museumHasSpace, let i = state.artifacts.firstIndex(where: { $0.id == id }),
              !state.artifacts[i].inMuseum else { return false }
        state.artifacts[i].inMuseum = true
        emit(.exhibitPlaced)
        return true
    }
    public func removeFromMuseum(_ id: UUID) {
        guard let i = state.artifacts.firstIndex(where: { $0.id == id }) else { return }
        state.artifacts[i].inMuseum = false
    }

    public var museumMultiplier: Double {
        let light = 1 + 0.15 * Double(state.upgradeLevel(Upgrades.lighting))
        let guide = 1 + 0.25 * Double(state.upgradeLevel(Upgrades.guides))
        let shop = 1 + 0.40 * Double(state.upgradeLevel(Upgrades.giftShop))
        // The study collection of small finds adds a little interest: +0.5% per kind collected.
        let study = 1 + 0.005 * Double(state.minorFindCounts.count)
        return light * guide * shop * study
    }
    public var museumIncomePerSecond: Double {
        exhibits.reduce(0) { $0 + value(of: $1) } * Balance.museumRate * museumMultiplier
    }
    /// Purely for show: how busy the museum looks.
    public var visitorsPerMinute: Double {
        let n = Double(exhibits.count)
        guard n > 0 else { return 0 }
        return (4 + 3 * n) * (1 + 0.1 * Double(state.upgradeLevel(Upgrades.guides)))
    }

    public var offlineCapSeconds: Double {
        (Balance.baseOfflineHours + Double(state.upgradeLevel(Upgrades.watchman))) * 3600
    }

    /// Call once after loading a save. Pays capped museum income for the time away.
    @discardableResult
    public func collectOfflineEarnings(now: Date = Date()) -> OfflineReport? {
        let away = now.timeIntervalSince(state.lastSavedAt)
        state.lastSavedAt = now
        guard away > 60 else { return nil }
        let counted = min(away, offlineCapSeconds)
        let cash = museumIncomePerSecond * counted * Balance.offlineEfficiency
        guard cash > 0 else { return nil }
        earn(cash, announce: false)
        return OfflineReport(secondsAway: away, secondsCounted: counted, cash: cash)
    }

    // MARK: - Sites

    public var furthestSiteIndex: Int {
        state.unlockedSiteIDs.compactMap { Content.site($0)?.index }.max() ?? 0
    }
    public func isUnlocked(_ siteID: String) -> Bool { state.unlockedSiteIDs.contains(siteID) }
    public func isCompleted(_ siteID: String) -> Bool { state.sites[siteID]?.headlineRecovered ?? false }
    public func unlockCost(_ site: SiteSpec) -> Double { Balance.unlockCost(siteIndex: site.index) }
    public func knowledgeRequired(_ site: SiteSpec) -> Int { Balance.knowledgeRequired(siteIndex: site.index) }

    /// nil means the permit can be bought right now.
    public func unlockBlocker(_ site: SiteSpec) -> UnlockBlocker? {
        if isUnlocked(site.id) { return .alreadyUnlocked }
        if let prev = Content.site(index: site.index - 1), !isCompleted(prev.id) {
            return .previousSiteUnfinished(siteName: prev.name)
        }
        let need = knowledgeRequired(site)
        if state.knowledge < need { return .needKnowledge(have: state.knowledge, need: need) }
        let cost = unlockCost(site)
        if state.cash < cost { return .needCash(have: state.cash, need: cost) }
        return nil
    }

    @discardableResult
    public func unlock(_ site: SiteSpec) -> Bool {
        guard unlockBlocker(site) == nil, spend(unlockCost(site)) else { return false }
        state.unlockedSiteIDs.insert(site.id)
        emit(.siteUnlocked(siteID: site.id))
        return true
    }

    @discardableResult
    public func travel(to siteID: String) -> Bool {
        guard isUnlocked(siteID), Content.site(siteID) != nil else { return false }
        state.currentSiteID = siteID
        ensureCurrentSiteProgress()
        emit(.travelled(siteID: siteID))
        return true
    }

    /// All 24 headline pieces recovered.
    public var campaignComplete: Bool { Content.sites.allSatisfy { isCompleted($0.id) } }

    // MARK: - Time

    /// Advance the simulation. Call about 10 times a second while the game is active.
    public func tick(dt: Double) {
        guard dt > 0 else { return }
        state.stats.secondsPlayed += dt
        let income = museumIncomePerSecond * dt
        if income > 0 { earn(income, announce: false) }

        guard crewSize > 0 else { return }
        state.crewCarry += crewHitsPerSecond * dt
        var budget = 8
        while state.crewCarry >= 1, budget > 0 {
            state.crewCarry -= 1
            budget -= 1
            guard let t = crewTarget(in: grid) else { state.crewCarry = 0; break }
            _ = strike(x: t.x, y: t.y, toolID: Tools.handsID, byCrew: true)
        }
    }
}
