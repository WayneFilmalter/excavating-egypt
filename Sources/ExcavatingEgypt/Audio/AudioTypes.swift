import Foundation
#if canImport(GameCore)
import GameCore
#endif

/// Every sound effect in the game.
enum Sfx: CaseIterable, Sendable {
    case digSand, digSilt, digGravel, digBrick, digStone
    case brush, scrape
    case layerClear, slump, blockFall
    case toolBreak
    case artifactDamage, reveal, lift
    case smallFind, coin, purchase, error
    case correct, wrong, knowledge
    case uiMove, uiSelect, uiBack
    case unlock, travel, fanfare

    /// Strike sound for a material and tool.
    static func dig(material: Material, toolID: String) -> Sfx {
        if toolID == "brush" { return .brush }
        if toolID == "trowel" || toolID == "finekit" { return material == .looseSand ? .digSand : .scrape }
        switch material {
        case .looseSand, .packedSand: return .digSand
        case .silt: return .digSilt
        case .gravel: return .digGravel
        case .mudbrick: return .digBrick
        case .rubble, .crust, .block: return .digStone
        }
    }
}

enum MusicTrack: Sendable { case none, dig, tent, museum, map }
