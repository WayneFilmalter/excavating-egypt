import AVFoundation
import Foundation

/// Plays synthesised effects and generative music. All sound is made in code; there are no audio files.
///
/// The public API is called on the main thread and only ever hops onto a private serial queue, which
/// owns the engine and all audio state, so calls are cheap and never block.
final class AudioDirector {
    static let shared = AudioDirector()
    private init() {}

    /// 0...1
    var musicVolume: Float = 0.5 { didSet { pushVolumes() } }
    /// 0...1
    var sfxVolume: Float = 0.8 { didSet { pushVolumes() } }
    var muted = false { didSet { pushVolumes() } }

    private let queue = DispatchQueue(label: "ExcavatingEgypt.audio", qos: .userInitiated)
    private var started = false // main thread only
    private var core: AudioCore? // queue only

    /// Start the audio engine. Called once at launch.
    func start() {
        guard !started else { return }
        started = true
        let volumes = currentVolumes
        queue.async { [self] in
            let c = AudioCore(queue: queue)
            c.setVolumes(volumes)
            c.setUp()
            core = c
        }
        // Pre-render every effect off the main thread; `play` is a no-op until this lands.
        DispatchQueue.global(qos: .utility).async { [self] in
            var rendered: [Sfx: AVAudioPCMBuffer] = [:]
            for sfx in Sfx.allCases {
                if let buf = AudioCore.pcmBuffer(SfxRecipes.render(sfx)) { rendered[sfx] = buf }
            }
            queue.async { [self] in core?.sfxBuffers = rendered }
        }
    }

    /// Play an effect. `volume` scales it (0...1); `pitch` is a multiplier around 1 for variety.
    func play(_ sfx: Sfx, volume: Float = 1, pitch: Float = 1) {
        guard started else { return }
        queue.async { [self] in core?.play(sfx, volume: volume, pitch: pitch) }
    }

    /// Cross-fade to a music track.
    func setMusic(_ track: MusicTrack) {
        guard started else { return }
        queue.async { [self] in core?.setMusic(track) }
    }

    /// Silence everything while the window is inactive.
    func setPaused(_ paused: Bool) {
        guard started else { return }
        queue.async { [self] in core?.setPaused(paused) }
    }

    private var currentVolumes: AudioCore.Volumes {
        AudioCore.Volumes(music: max(0, min(1, musicVolume)), sfx: max(0, min(1, sfxVolume)), muted: muted)
    }

    private func pushVolumes() {
        guard started else { return }
        let v = currentVolumes
        queue.async { [self] in core?.setVolumes(v) }
    }
}

/// Owns the AVAudioEngine graph. Every method must be called on `queue`.
///
/// Graph:
///   10 sfx players ─> sfxMixer ──┬─────────────> master ─> limiter ─> mainMixer ─> output
///   2 music players ─> musicMixer ┼─> reverbSend ─> reverb ─┘
final class AudioCore {
    struct Volumes { var music: Float; var sfx: Float; var muted: Bool }

    static let format = AVAudioFormat(standardFormatWithSampleRate: AudioFormatSpec.sampleRate, channels: 2)!
    static let voiceCount = 10
    static let musicQueueDepth = 4 // chunks of 0.5 s => ~2 s scheduled ahead
    static let crossfadeSeconds = 1.5
    /// Overall music trim under the user's music volume.
    static let musicTrim: Float = 0.9

    private final class Voice {
        let player = AVAudioPlayerNode()
        var startedAt: TimeInterval = 0
        var busyUntil: TimeInterval = 0
    }

    private final class MusicSlot {
        let player = AVAudioPlayerNode()
        var generator: MusicGenerator?
        var generation = 0
        var queued = 0
        var fade: Double = 0   // 0...1 position along the crossfade
        var target: Double = 0
    }

    private let queue: DispatchQueue
    private let engine: AVAudioEngine
    private let sfxMixer = AVAudioMixerNode()
    private let musicMixer = AVAudioMixerNode()
    private let reverbSend = AVAudioMixerNode()
    private let master = AVAudioMixerNode()
    private let reverb = AVAudioUnitReverb()
    private var limiter: AVAudioUnitEffect?
    private var voices: [Voice] = []
    private var slots: [MusicSlot] = []
    private var wired = false
    private var paused = false
    private var volumes = Volumes(music: 0.5, sfx: 0.8, muted: false)
    private var track: MusicTrack = .none
    private var fadeTimer: DispatchSourceTimer?
    private var configObserver: NSObjectProtocol?

    var sfxBuffers: [Sfx: AVAudioPCMBuffer] = [:]

    /// `engine` is injectable so the whole graph can be exercised offline in manual-rendering mode.
    init(queue: DispatchQueue, engine: AVAudioEngine = AVAudioEngine()) {
        self.queue = queue
        self.engine = engine
    }

    deinit {
        if let o = configObserver { NotificationCenter.default.removeObserver(o) }
    }

    // MARK: Setup

    /// The current output device can take audio.
    private var outputAvailable: Bool {
        let f = engine.outputNode.outputFormat(forBus: 0)
        return f.sampleRate > 0 && f.channelCount > 0
    }

    func setUp() {
        guard !wired else { return }
        guard outputAvailable else { return } // no output device: stay silent
        let fmt = Self.format

        voices = (0..<Self.voiceCount).map { _ in Voice() }
        slots = [MusicSlot(), MusicSlot()]
        [sfxMixer, musicMixer, reverbSend, master, reverb].forEach { engine.attach($0) }
        for v in voices {
            engine.attach(v.player)
            engine.connect(v.player, to: sfxMixer, format: fmt)
        }
        for s in slots {
            engine.attach(s.player)
            engine.connect(s.player, to: musicMixer, format: fmt)
            s.player.volume = 0
        }
        engine.connect(sfxMixer, to: [AVAudioConnectionPoint(node: master, bus: 0),
                                      AVAudioConnectionPoint(node: reverbSend, bus: 0)], fromBus: 0, format: fmt)
        engine.connect(musicMixer, to: [AVAudioConnectionPoint(node: master, bus: 1),
                                        AVAudioConnectionPoint(node: reverbSend, bus: 1)], fromBus: 0, format: fmt)
        engine.connect(reverbSend, to: reverb, format: fmt)
        engine.connect(reverb, to: master, fromBus: 0, toBus: 2, format: fmt)

        // Gentle safety limiter so stacked effects can never clip the output.
        let desc = AudioComponentDescription(componentType: kAudioUnitType_Effect,
                                             componentSubType: kAudioUnitSubType_PeakLimiter,
                                             componentManufacturer: kAudioUnitManufacturer_Apple,
                                             componentFlags: 0, componentFlagsMask: 0)
        let lim = AVAudioUnitEffect(audioComponentDescription: desc)
        engine.attach(lim)
        engine.connect(master, to: lim, format: fmt)
        engine.connect(lim, to: engine.mainMixerNode, format: fmt)
        limiter = lim

        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = 100 // it is a send: fully wet
        sfxMixer.destination(forMixer: reverbSend, bus: 0)?.volume = 0.12
        sfxMixer.destination(forMixer: master, bus: 0)?.volume = 1
        musicMixer.destination(forMixer: reverbSend, bus: 1)?.volume = 0.45
        musicMixer.destination(forMixer: master, bus: 1)?.volume = 1
        reverbSend.outputVolume = 0.8
        wired = true
        applyVolumes()

        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.queue.async { self.handleConfigurationChange() }
        }

        engine.prepare()
        updateRunState()
    }

    static func pcmBuffer(_ s: StereoBuffer) -> AVAudioPCMBuffer? {
        let n = s.count
        guard n > 0, let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)),
              let ch = buf.floatChannelData else { return nil }
        buf.frameLength = AVAudioFrameCount(n)
        s.left.withUnsafeBufferPointer { ch[0].update(from: $0.baseAddress!, count: n) }
        s.right.withUnsafeBufferPointer { ch[1].update(from: $0.baseAddress!, count: n) }
        return buf
    }

    // MARK: Run state

    /// The engine runs only while the app is active and not muted, so idle CPU is zero otherwise.
    private var shouldRun: Bool { wired && !paused && !volumes.muted }

    private func updateRunState() {
        guard wired else { return }
        if shouldRun {
            if !engine.isRunning {
                do { try engine.start() } catch { return } // stay silent; a config change may retry
            }
            for v in voices where !v.player.isPlaying { v.player.play() }
            for s in slots where s.generator != nil {
                fill(s)
                if !s.player.isPlaying { s.player.play() }
            }
        } else if engine.isRunning {
            for v in voices { v.player.stop(); v.busyUntil = 0 }
            engine.pause()
        }
    }

    func setPaused(_ p: Bool) {
        guard p != paused else { return }
        paused = p
        updateRunState()
    }

    func setVolumes(_ v: Volumes) {
        let wasMuted = volumes.muted
        volumes = v
        applyVolumes()
        if v.muted != wasMuted { updateRunState() }
    }

    private func applyVolumes() {
        guard wired else { return }
        sfxMixer.outputVolume = volumes.sfx
        musicMixer.outputVolume = volumes.music * Self.musicTrim
        master.outputVolume = volumes.muted ? 0 : 1
    }

    private func handleConfigurationChange() {
        guard wired else { return }
        // The engine has stopped itself; players lose their schedules. Rebuild the music queue.
        for s in slots {
            s.generation += 1
            s.queued = 0
            s.player.stop()
        }
        for v in voices { v.player.stop(); v.busyUntil = 0 }
        if engine.isRunning { engine.stop() }
        guard outputAvailable else { return }
        engine.prepare()
        updateRunState()
    }

    // MARK: Effects

    func play(_ sfx: Sfx, volume: Float, pitch: Float) {
        guard shouldRun, engine.isRunning, let base = sfxBuffers[sfx] else { return }
        let p = max(0.5, min(2, pitch.isFinite ? pitch : 1))
        let buf = abs(p - 1) < 0.004 ? base : (Self.resample(base, rate: p) ?? base)
        let now = ProcessInfo.processInfo.systemUptime
        // Prefer an idle voice; otherwise steal the one that started longest ago.
        let voice = voices.first { $0.busyUntil <= now } ?? voices.min { $0.startedAt < $1.startedAt }!
        let interrupting = voice.busyUntil > now
        voice.player.volume = max(0, min(1, volume))
        voice.player.scheduleBuffer(buf, at: nil, options: interrupting ? .interrupts : [], completionHandler: nil)
        if !voice.player.isPlaying { voice.player.play() }
        voice.startedAt = now
        voice.busyUntil = now + Double(buf.frameLength) / AudioFormatSpec.sampleRate + 0.02
    }

    /// Pitch by playback-rate change: linear-interpolated resample of a short buffer (cheap; effects are small).
    static func resample(_ src: AVAudioPCMBuffer, rate: Float) -> AVAudioPCMBuffer? {
        let n = Int(src.frameLength)
        let m = max(1, Int(Float(n) / rate))
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(m)),
              let si = src.floatChannelData, let so = out.floatChannelData else { return nil }
        out.frameLength = AVAudioFrameCount(m)
        for c in 0..<2 {
            let s = si[c], d = so[c]
            for i in 0..<m {
                let x = Float(i) * rate
                let j = Int(x)
                if j + 1 < n {
                    let f = x - Float(j)
                    d[i] = s[j] + (s[j + 1] - s[j]) * f
                } else {
                    d[i] = j < n ? s[j] : 0
                }
            }
        }
        return out
    }

    // MARK: Music

    func setMusic(_ newTrack: MusicTrack) {
        guard wired, newTrack != track else { return }
        track = newTrack
        for s in slots where s.generator != nil { s.target = 0 }
        if let gen = MusicGenerator(track: newTrack, seed: UInt64.random(in: 0...UInt64.max)) {
            // Use a free slot, or the quieter of two that are both still sounding.
            let slot = slots.first { $0.generator == nil } ?? slots.min { $0.fade < $1.fade }!
            if slot.generator != nil { stopSlot(slot) }
            slot.generator = gen
            slot.fade = 0
            slot.target = 1
            slot.player.volume = 0
            if shouldRun && engine.isRunning {
                fill(slot)
                slot.player.play()
            }
        }
        startFadeTimer()
    }

    /// Keep about two seconds of music scheduled ahead on a slot.
    private func fill(_ s: MusicSlot) {
        guard let gen = s.generator, engine.isRunning else { return }
        while s.queued < Self.musicQueueDepth {
            guard let buf = Self.pcmBuffer(gen.render()) else { return }
            let generation = s.generation
            s.queued += 1
            s.player.scheduleBuffer(buf, completionCallbackType: .dataConsumed) { [weak self, weak s] _ in
                guard let self, let s else { return }
                self.queue.async {
                    guard s.generation == generation else { return }
                    s.queued = max(0, s.queued - 1)
                    if self.shouldRun { self.fill(s) }
                }
            }
        }
    }

    private func stopSlot(_ s: MusicSlot) {
        s.generation += 1
        s.generator = nil
        s.queued = 0
        s.fade = 0
        s.target = 0
        s.player.volume = 0
        s.player.stop()
    }

    private func startFadeTimer() {
        guard fadeTimer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: queue)
        let interval = 0.02
        t.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(5))
        t.setEventHandler { [weak self] in self?.fadeStep(interval) }
        fadeTimer = t
        t.resume()
    }

    private func fadeStep(_ dt: Double) {
        let step = dt / Self.crossfadeSeconds
        var active = false
        for s in slots where s.generator != nil {
            if s.fade < s.target { s.fade = min(s.target, s.fade + step) }
            else if s.fade > s.target { s.fade = max(s.target, s.fade - step) }
            // Equal-power curve so the overall level holds steady through the crossfade.
            s.player.volume = Float(sin(s.fade * .pi / 2))
            if s.fade == 0 && s.target == 0 { stopSlot(s) }
            else if s.fade != s.target { active = true }
        }
        if !active {
            fadeTimer?.cancel()
            fadeTimer = nil
        }
    }
}
