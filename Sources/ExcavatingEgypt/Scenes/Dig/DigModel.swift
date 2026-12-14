import SwiftUI
import Observation
import GameCore

/// One owned tool as the belt shows it.
struct DigToolChip: Equatable, Identifiable {
    let id: String
    let name: String
    let durability: Double
    let wearsOut: Bool
    let broken: Bool
    let selected: Bool
    /// Plain-words effectiveness against the material under the cursor.
    let verdict: String
    /// 0 useless, 1 slow, 2 good, 3 great.
    let verdictLevel: Int
    let gentle: Bool
    let hotkey: Int
}

struct DigArtifactReadout: Equatable {
    let index: Int
    let name: String
    let exposure: Double
    let condition: Double
    let canLift: Bool
    let big: Bool
}

struct DigTargetInfo: Equatable {
    var x = 0, y = 0
    var material: GameCore.Material?
    var hpFraction: Double = 0
    var layersLeft = 0
    var originalDepth = 0
    var hint = 0
    var artifact: DigArtifactReadout?
    var lastLayerOverFind = false
}

struct DigHUD: Equatable {
    var tools: [DigToolChip] = []
    var target = DigTargetInfo()
    var progress: Double = 0
    var canOpenTrench = false
    var headlineRecovered = false
    var trench = 0
    var crew = 0
    var selectedGentle = true
    var selectedName = ""
    var artifactsLeft = 0
}

struct DigPopup: Identifiable, Equatable {
    let id: Int
    let text: String
    let color: Color
    let point: CGPoint
    let big: Bool
}

struct DigLiftCard: Equatable {
    let name: String
    let dateText: String
    let fact: String
    let condition: Double
    let isHeadline: Bool
}

struct DigWinchState: Equatable {
    var height: Double = 0
    var sway: Double = 0
    var handling: Double = 1
    var knocks = 0
    var name = ""
}

enum DigTip: String, CaseIterable {
    case dig = "tip.dig"
    case hint = "tip.hint"
    case tools = "tip.tools"
    case lift = "tip.lift"

    var title: String {
        switch self {
        case .dig: return "Start digging"
        case .hint: return "Dark soil: go gently"
        case .tools: return "Tools wear out"
        case .lift: return "Something is showing"
        }
    }
    func text(controller: Bool) -> String {
        switch self {
        case .dig:
            return controller
                ? "Move the marker with the D-pad or left stick and hold A to dig. Clear a cell layer by layer down to the floor."
                : "Point at a square and click (or press Space) to dig. Hold to keep digging. Clear each square layer by layer."
        case .hint:
            return "Darker, disturbed soil means something is buried close by. Switch to a gentle tool (hands, brush or trowel) so you don't damage it."
        case .tools:
            return "Every strike wears a tool down. Repair worn tools and buy better ones in the tent."
        case .lift:
            return "Clear every square above a find. When the gold frame appears, lift it out."
        }
    }
}

/// UI state for the dig screen. The scene director writes it; the overlay reads it.
@Observable
final class DigModel {
    var hud = DigHUD()
    var popups: [DigPopup] = []
    /// Bumped to trigger the red damage flash.
    var damageFlash = 0
    var damageText: String?
    var introSite: SiteSpec?
    var liftCard: DigLiftCard?
    var winch: DigWinchState?
    var tip: DigTip?
    var hoverTent = false
    var busyLifting = false

    @ObservationIgnored private var nextPopupID = 0

    func popup(_ text: String, color: Color, at p: CGPoint, big: Bool = false) {
        nextPopupID += 1
        let id = nextPopupID
        popups.append(DigPopup(id: id, text: text, color: color, point: p, big: big))
        if popups.count > 12 { popups.removeFirst() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.popups.removeAll { $0.id == id }
        }
    }

    func setHUD(_ h: DigHUD) { if h != hud { hud = h } }
}
