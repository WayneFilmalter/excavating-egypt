import Foundation
import GameCore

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

/// Plays synthesised effects and generative music. All sound is made in code; there are no audio files.
final class AudioDirector {
    static let shared = AudioDirector()
    private init() {}

    /// 0...1
    var musicVolume: Float = 0.5
    /// 0...1
    var sfxVolume: Float = 0.8
    var muted = false

    /// Start the audio engine. Called once at launch.
    func start() {
        // Implemented by the audio layer.
    }

    /// Play an effect. `volume` scales it (0...1); `pitch` is a multiplier around 1 for variety.
    func play(_ sfx: Sfx, volume: Float = 1, pitch: Float = 1) {
        // Implemented by the audio layer.
    }

    /// Cross-fade to a music track.
    func setMusic(_ track: MusicTrack) {
        // Implemented by the audio layer.
    }

    /// Silence everything while the window is inactive.
    func setPaused(_ paused: Bool) {
        // Implemented by the audio layer.
    }
}
