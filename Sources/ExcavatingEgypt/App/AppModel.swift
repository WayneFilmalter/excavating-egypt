import AppKit
import Foundation
import Observation
import GameCore

enum Screen: Int, CaseIterable, Sendable {
    case dig, tent, museum, map

    var title: String {
        switch self {
        case .dig: return "Dig"
        case .tent: return "Tent"
        case .museum: return "Museum"
        case .map: return "Map"
        }
    }
    var music: MusicTrack {
        switch self {
        case .dig: return .dig
        case .tent: return .tent
        case .museum: return .museum
        case .map: return .map
        }
    }
}

/// App-level state shared by every screen: the game, which screen is showing, save and timing.
@Observable
final class AppModel {
    static let shared = AppModel()

    let game: Game
    private(set) var screen: Screen = .dig
    var isPaused = false
    /// Short message shown briefly at the top of the screen.
    private(set) var toast: String?
    /// Set once at launch when the museum earned money while the game was closed.
    var offlineReport: OfflineReport?

    /// Development aids: EXCAVATING_EGYPT_SAVE=<path> uses another save file; `--screen tent` opens on that screen.
    @ObservationIgnored private let store: SaveStore = {
        if let path = ProcessInfo.processInfo.environment["EXCAVATING_EGYPT_SAVE"], !path.isEmpty {
            return SaveStore(url: URL(fileURLWithPath: path))
        }
        return SaveStore()
    }()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var sinceSave = 0.0
    @ObservationIgnored private var toastToken = 0
    @ObservationIgnored private var isActive = true
    @ObservationIgnored private var lastCoinSound = Date.distantPast

    private init() {
        let loaded = store.load()
        game = Game(state: loaded ?? .newGame())
        if loaded != nil { offlineReport = game.collectOfflineEarnings() }
        game.addListener { [weak self] in self?.handle($0) }
        DevTools.applyDemo(to: game)
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "--screen"), i + 1 < args.count,
           let s = Screen.allCases.first(where: { $0.title.lowercased() == args[i + 1].lowercased() }) {
            screen = s
        }
    }

    /// Called once when the window appears.
    func start() {
        let audio = AudioDirector.shared
        applyAudioSettings()
        audio.start()
        audio.setMusic(screen.music)
        InputRouter.shared.start()
        InputRouter.shared.push("app.global") { [weak self] action in self?.handleGlobal(action) ?? false }

        // Number keys 1-9 pick a tool directly on the dig screen.
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.screen == .dig, !self.isPaused,
                  event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
                  !(NSApp.keyWindow?.firstResponder is NSTextView),
                  let ch = event.charactersIgnoringModifiers, let n = Int(ch), n >= 1 else { return event }
            let owned = self.game.ownedTools
            guard n <= owned.count else { return event }
            self.game.selectTool(owned[n - 1].id)
            AudioDirector.shared.play(.uiMove)
            return nil
        }

        DevTools.scheduleSnapshot()
        lastTick = Date()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func applyAudioSettings() {
        let s = game.state.settings
        let audio = AudioDirector.shared
        audio.musicVolume = Float(s.musicVolume)
        audio.sfxVolume = Float(s.sfxVolume)
        audio.muted = s.muted || ProcessInfo.processInfo.environment["EXCAVATING_EGYPT_MUTE"] != nil
    }

    // MARK: Navigation

    func go(_ s: Screen) {
        guard s != screen else { return }
        screen = s
        AudioDirector.shared.play(.uiSelect)
        AudioDirector.shared.setMusic(s.music)
    }

    private func handleGlobal(_ action: InputAction) -> Bool {
        switch action {
        case .pause:
            isPaused.toggle()
            if isPaused { save() }
            AudioDirector.shared.play(isPaused ? .uiSelect : .uiBack)
            return true
        case .pageNext, .pagePrev:
            guard !isPaused else { return false }
            let all = Screen.allCases
            let step = action == .pageNext ? 1 : -1
            go(all[(screen.rawValue + step + all.count) % all.count])
            return true
        default:
            return false
        }
    }

    func showToast(_ text: String, seconds: Double = 2.5) {
        toast = text
        toastToken += 1
        let token = toastToken
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            if self?.toastToken == token { self?.toast = nil }
        }
    }

    // MARK: Time and saving

    private func tick() {
        let now = Date()
        let dt = min(now.timeIntervalSince(lastTick), 0.5)
        lastTick = now
        guard isActive, !isPaused else { return }
        game.tick(dt: dt)
        sinceSave += dt
        if sinceSave >= 30 { save() }
    }

    func save() {
        sinceSave = 0
        if DevTools.arguments.contains("--snapshot") { return }
        do { try store.save(game.state) } catch { showToast("Could not save: \(error.localizedDescription)") }
    }

    /// The window lost or regained focus: stop the clock and the sound while away.
    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        isActive = active
        lastTick = Date()
        AudioDirector.shared.setPaused(!active)
        if !active { save() }
    }

    /// Wipe progress and start again.
    func resetGame() {
        game.state = .newGame()
        _ = game.travel(to: game.state.currentSiteID)
        save()
        screen = .dig
        isPaused = false
    }

    // MARK: Events to sound and feedback

    private func handle(_ event: GameEvent) {
        let audio = AudioDirector.shared
        let input = InputRouter.shared
        let rumble = game.state.settings.rumble
        switch event {
        case .dig(let material, let toolID, let ineffective):
            audio.play(Sfx.dig(material: material, toolID: toolID), volume: ineffective ? 0.5 : 0.9, pitch: Float.random(in: 0.92...1.08))
            if rumble { input.rumble(intensity: ineffective ? 0.15 : 0.35, duration: 0.06) }
        case .layerCleared:
            audio.play(.layerClear, pitch: Float.random(in: 0.95...1.05))
        case .slump:
            audio.play(.slump)
        case .blockToppled:
            audio.play(.blockFall)
            if rumble { input.rumble(intensity: 1, duration: 0.35) }
        case .minorFind(let id, let value):
            audio.play(.smallFind)
            if let f = Content.minorFind(id) { showToast("Found: \(f.name)  +\(Format.cash(value))", seconds: 1.8) }
        case .artifactDamaged:
            audio.play(.artifactDamage)
            if rumble { input.rumble(intensity: 0.8, duration: 0.2) }
        case .artifactExposed:
            audio.play(.reveal)
        case .artifactLifted:
            audio.play(.lift)
            save()
        case .toolBroke(let toolID):
            audio.play(.toolBreak)
            if rumble { input.rumble(intensity: 0.9, duration: 0.25) }
            showToast("\(Tools.spec(toolID)?.name ?? "Tool") is worn out. Repair it in the tent.")
        case .cash:
            if Date().timeIntervalSince(lastCoinSound) > 0.12 { audio.play(.coin, volume: 0.6); lastCoinSound = Date() }
        case .purchase:
            audio.play(.purchase)
        case .cannotAfford:
            audio.play(.error)
        case .workDone:
            audio.play(.fanfare)
            save()
        case .answer(let correct):
            audio.play(correct ? .correct : .wrong)
        case .knowledge:
            audio.play(.knowledge, volume: 0.7)
        case .siteUnlocked:
            audio.play(.unlock)
            save()
        case .travelled:
            audio.play(.travel)
            save()
        case .trenchOpened:
            audio.play(.travel)
        case .exhibitPlaced:
            audio.play(.fanfare, volume: 0.8)
            save()
        }
    }
}
