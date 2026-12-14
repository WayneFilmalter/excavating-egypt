import AppKit
import Foundation
import Observation
import GameCore

/// State and input handling for the pause / settings menu. Kept in a class so the input
/// handler registered once with the router always sees current state.
@Observable
final class PauseModel {
    enum Page { case main, controls, controller, confirmReset, remap }

    enum Item: Int, CaseIterable {
        case resume, music, sound, mute, rumble, controls, controller, save, reset, quit

        var title: String {
            switch self {
            case .resume: return "Resume"
            case .music: return "Music volume"
            case .sound: return "Sound volume"
            case .mute: return "Mute all sound"
            case .rumble: return "Controller rumble"
            case .controls: return "Controls"
            case .controller: return "Controller"
            case .save: return "Save now"
            case .reset: return "Reset progress"
            case .quit: return "Save and quit"
            }
        }
    }

    enum ControllerItem: Int, CaseIterable { case test, remap, back }

    enum RemapPhase { case intro, capturing, done }

    var page: Page = .main
    var item: Item = .resume
    var controllerItem: ControllerItem = .test
    /// 0 = Cancel (default), 1 = Reset.
    var resetChoice = 0
    var controlsRow = 0
    var notice: String?
    var savedFlash = false

    // Remap flow.
    var remapPhase: RemapPhase = .intro
    var remapTargetID: String?
    var remapStep = 0
    var remapWorking = ControllerMapping.genericDefault
    var remapAssigned: [InputAction: String] = [:]
    var remapMessage: String?
    /// 0 = Start, 1 = Reset to default, 2 = Back on the intro screen.
    var remapIntroChoice = 0

    static let remapOrder: [InputAction] = [
        .up, .down, .left, .right,
        .confirm, .back, .secondary, .tertiary,
        .toolPrev, .toolNext, .pagePrev, .pageNext,
        .pause, .zoomIn, .zoomOut,
    ]

    @ObservationIgnored private var lastBackOnTest = Date.distantPast
    @ObservationIgnored private var settingsChanged = false

    private var app: AppModel { AppModel.shared }
    private var input: InputRouter { InputRouter.shared }
    private var audio: AudioDirector { AudioDirector.shared }

    var settings: GameCore.Settings { app.game.state.settings }

    // MARK: Actions

    func close() {
        cancelCapture()
        if settingsChanged { app.save(); settingsChanged = false }
        app.isPaused = false
        audio.play(.uiBack)
    }

    func setMusic(_ v: Double, blip: Bool = false) {
        app.game.state.settings.musicVolume = max(0, min(1, (v * 20).rounded() / 20))
        settingsDidChange(blip: blip)
    }

    func setSound(_ v: Double, blip: Bool = false) {
        app.game.state.settings.sfxVolume = max(0, min(1, (v * 20).rounded() / 20))
        settingsDidChange(blip: blip)
    }

    func toggleMute() {
        app.game.state.settings.muted.toggle()
        settingsDidChange(blip: true)
    }

    func toggleRumble() {
        app.game.state.settings.rumble.toggle()
        settingsDidChange(blip: true)
        if app.game.state.settings.rumble { input.rumble(intensity: 0.6, duration: 0.18) }
    }

    func settingsDidChange(blip: Bool) {
        settingsChanged = true
        app.applyAudioSettings()
        if blip { audio.play(.uiSelect) }
    }

    func saveNow() {
        app.save()
        settingsChanged = false
        audio.play(.uiSelect)
        savedFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in self?.savedFlash = false }
    }

    func quit() {
        cancelCapture()
        app.save()
        NSApp.terminate(nil)
    }

    func open(_ p: Page) {
        page = p
        audio.play(.uiSelect)
        switch p {
        case .confirmReset: resetChoice = 0
        case .controller: controllerItem = .test
        case .controls: controlsRow = 0
        case .remap: prepareRemap()
        case .main: break
        }
    }

    func backToMain(from p: Page) {
        cancelCapture()
        page = .main
        switch p {
        case .controls: item = .controls
        case .controller, .remap: item = .controller
        case .confirmReset: item = .reset
        case .main: break
        }
        audio.play(.uiBack)
    }

    func activate(_ i: Item) {
        item = i
        switch i {
        case .resume: close()
        case .music: setMusic(settings.musicVolume >= 1 ? 0 : settings.musicVolume + 0.1, blip: true)
        case .sound: setSound(settings.sfxVolume >= 1 ? 0 : settings.sfxVolume + 0.1, blip: true)
        case .mute: toggleMute()
        case .rumble: toggleRumble()
        case .controls: open(.controls)
        case .controller: open(.controller)
        case .save: saveNow()
        case .reset: open(.confirmReset)
        case .quit: quit()
        }
    }

    func confirmReset() {
        cancelCapture()
        audio.play(.uiSelect)
        app.resetGame()   // also closes the menu
    }

    // MARK: Input

    /// Consumes every action while the menu is open, except `.pause` which falls through to the
    /// global handler (that closes the menu).
    func handle(_ action: InputAction) -> Bool {
        if action == .pause {
            cancelCapture()
            if settingsChanged { app.save(); settingsChanged = false }
            return false
        }
        switch page {
        case .main: handleMain(action)
        case .controls: handleControls(action)
        case .controller: handleController(action)
        case .confirmReset: handleReset(action)
        case .remap: handleRemap(action)
        }
        return true
    }

    private func moveItem(_ d: Int) {
        let all = Item.allCases
        item = all[(item.rawValue + d + all.count) % all.count]
        audio.play(.uiMove)
    }

    private func handleMain(_ a: InputAction) {
        switch a {
        case .up: moveItem(-1)
        case .down: moveItem(1)
        case .left, .right:
            let step = a == .right ? 0.1 : -0.1
            switch item {
            case .music: setMusic(settings.musicVolume + step, blip: true)
            case .sound: setSound(settings.sfxVolume + step, blip: true)
            case .mute: toggleMute()
            case .rumble: toggleRumble()
            default: break
            }
        case .confirm: activate(item)
        case .back: close()
        default: break
        }
    }

    static let controlsRowCount = InputAction.allCases.count + 4

    private func handleControls(_ a: InputAction) {
        switch a {
        case .up: if controlsRow > 0 { controlsRow -= 1; audio.play(.uiMove) }
        case .down: if controlsRow < Self.controlsRowCount - 1 { controlsRow += 1; audio.play(.uiMove) }
        case .back, .confirm: backToMain(from: .controls)
        default: break
        }
    }

    var controllerItems: [ControllerItem] {
        input.genericControllers.isEmpty ? [.test, .back] : [.test, .remap, .back]
    }

    private func handleController(_ a: InputAction) {
        let items = controllerItems
        let idx = items.firstIndex(of: controllerItem) ?? 0
        switch a {
        case .up:
            controllerItem = items[max(0, idx - 1)]
            notice = nil
        case .down:
            controllerItem = items[min(items.count - 1, idx + 1)]
            notice = nil
        case .confirm:
            activateController(controllerItem)
        case .back:
            if controllerItem == .test {
                // Let players test the Back button: leaving needs a second press.
                if Date().timeIntervalSince(lastBackOnTest) < 1.5 {
                    notice = nil
                    backToMain(from: .controller)
                } else {
                    lastBackOnTest = Date()
                    notice = "Press Back again to leave the input test."
                }
            } else {
                backToMain(from: .controller)
            }
        default: break
        }
    }

    func activateController(_ c: ControllerItem) {
        controllerItem = c
        switch c {
        case .test: break
        case .remap: open(.remap)
        case .back: backToMain(from: .controller)
        }
    }

    private func handleReset(_ a: InputAction) {
        switch a {
        case .left, .right, .up, .down:
            resetChoice = resetChoice == 0 ? 1 : 0
            audio.play(.uiMove)
        case .confirm:
            if resetChoice == 1 { confirmReset() } else { backToMain(from: .confirmReset) }
        case .back:
            backToMain(from: .confirmReset)
        default: break
        }
    }

    // MARK: Remap

    var remapTarget: ConnectedController? {
        input.genericControllers.first { $0.id == remapTargetID } ?? input.genericControllers.last
    }

    private func prepareRemap() {
        cancelCapture()
        remapPhase = .intro
        remapIntroChoice = 0
        remapTargetID = input.genericControllers.last?.id
        remapMessage = nil
        if let id = remapTargetID, let m = input.mapping(for: id) { remapWorking = m }
    }

    func startCapture() {
        guard let target = remapTarget else { return }
        remapTargetID = target.id
        remapWorking = input.mapping(for: target.id) ?? .genericDefault
        remapAssigned = [:]
        remapStep = 0
        remapMessage = nil
        remapPhase = .capturing
        audio.play(.uiSelect)
        input.beginCapture { [weak self] control, name in
            self?.captured(control: control, name: name)
        }
    }

    func cancelCapture() {
        if remapPhase == .capturing {
            input.endCapture()
            remapPhase = .intro
        }
    }

    var currentRemapAction: InputAction? {
        remapStep < Self.remapOrder.count ? Self.remapOrder[remapStep] : nil
    }

    private func captured(control: String, name: String) {
        guard remapPhase == .capturing, let action = currentRemapAction else { return }
        if let used = remapAssigned.first(where: { $0.value == control })?.key {
            remapMessage = "\(name) is already set to \(used.displayName). Press a different control, or Skip."
            audio.play(.error)
            return
        }
        remapAssigned[action] = control
        remapWorking.assign(control, to: action)
        remapMessage = "\(action.displayName): \(name)"
        audio.play(.uiMove)
        advanceRemap()
    }

    func skipRemapStep() {
        guard remapPhase == .capturing else { return }
        remapMessage = currentRemapAction.map { "\($0.displayName): kept as before" }
        audio.play(.uiMove)
        advanceRemap()
    }

    private func advanceRemap() {
        remapStep += 1
        if remapStep >= Self.remapOrder.count { finishRemap() }
    }

    private func finishRemap() {
        input.endCapture()
        if let id = remapTargetID { input.setMapping(remapWorking, for: id) }
        remapPhase = .done
        remapMessage = "Saved. This layout is remembered for this controller model."
        audio.play(.correct)
    }

    func resetRemapToDefault() {
        guard let id = remapTarget?.id else { return }
        input.resetMapping(for: id)
        remapWorking = .genericDefault
        remapMessage = "Restored the default layout."
        audio.play(.uiSelect)
    }

    private func handleRemap(_ a: InputAction) {
        switch remapPhase {
        case .intro:
            switch a {
            case .left, .up: remapIntroChoice = max(0, remapIntroChoice - 1); audio.play(.uiMove)
            case .right, .down: remapIntroChoice = min(2, remapIntroChoice + 1); audio.play(.uiMove)
            case .confirm:
                switch remapIntroChoice {
                case 0: startCapture()
                case 1: resetRemapToDefault()
                default: backToController()
                }
            case .back: backToController()
            default: break
            }
        case .capturing:
            // Only reachable from the keyboard or a standard controller: the generic pad is
            // delivering raw controls to the capture handler.
            switch a {
            case .confirm: skipRemapStep()
            case .back:
                cancelRemap()
            default: break
            }
        case .done:
            if a == .confirm || a == .back { backToController() }
        }
    }

    /// Abandon a remap in progress without changing the saved layout.
    func cancelRemap() {
        cancelCapture()
        remapMessage = "Remap cancelled. Nothing was changed."
        remapWorking = remapTarget.flatMap { input.mapping(for: $0.id) } ?? .genericDefault
        audio.play(.uiBack)
    }

    func backToController() {
        cancelCapture()
        page = .controller
        controllerItem = .remap
        audio.play(.uiBack)
    }
}
