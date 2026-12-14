import Foundation

// Generative background music.
//
// A note on authenticity: nobody knows how ancient Egyptian music actually sounded. We have
// instruments (harps, lutes, end-blown flutes, frame drums, sistra), pictures of musicians and a
// few words, but no surviving notation or tuning. The modes used here (Hijaz / Phrygian dominant,
// Phrygian, a minor pentatonic) are what modern ears read as "desert" or "ancient" from much later
// Near-Eastern and film traditions. This is atmosphere, not reconstruction.
//
// How it works: a `MusicGenerator` composes a phrase at a time with rules plus seeded randomness
// (a plucked call, an optional flute answer, rests, an occasional drum pattern) into a list of note
// events, and renders each note in full into a ring buffer when its start time comes due. Audio is
// pulled from the ring in short chunks (`render(frames:)`) and the AudioDirector keeps a couple of
// seconds of chunks queued on a player node. Chunks are contiguous slices of one continuous signal,
// so there are no seams, and the music never repeats as a loop would.

/// Per-track musical character.
struct MusicMood {
    struct Hit { var beat: Double; var low: Bool; var vel: Float }

    var beat: Double            // seconds per beat
    var beatsPerBar: Int
    var pluckRoot: Double       // MIDI note of scale degree 0 for the plucked string
    var fluteRoot: Double       // ... for the flute
    var droneRoot: Double       // ... for the soft drone (root + fifth)
    var scale: [Int]            // semitone offsets within one octave
    var phraseNotes: ClosedRange<Int>
    var durations: [Double]     // note lengths in beats
    var restBeats: ClosedRange<Int>
    var fluteChance: Float
    var fluteStretch: Double
    var drumChance: Float
    var pattern: [Hit]
    var shaker: [(beat: Double, vel: Float)]
    var shakerChance: Float
    var droneLevel: Float
    var pluckT60: Double
    var pluckBrightness: Float
    var level: Float

    static let hijaz = [0, 1, 4, 5, 7, 8, 10]
    static let phrygian = [0, 1, 3, 5, 7, 8, 10]
    static let minorPentatonic = [0, 3, 5, 7, 10]

    static func forTrack(_ track: MusicTrack) -> MusicMood? {
        switch track {
        case .none:
            return nil
        case .dig: // sparse, sunlit, patient
            return MusicMood(beat: 0.78, beatsPerBar: 4, pluckRoot: 50, fluteRoot: 62, droneRoot: 38,
                             scale: hijaz, phraseNotes: 3...6, durations: [0.5, 1, 1, 1, 1.5, 2],
                             restBeats: 4...9, fluteChance: 0.55, fluteStretch: 1.5, drumChance: 0.45,
                             pattern: [Hit(beat: 0, low: true, vel: 0.8), Hit(beat: 2.5, low: false, vel: 0.35),
                                       Hit(beat: 3, low: false, vel: 0.25)],
                             shaker: [(1, 0.5), (3, 0.5)], shakerChance: 0.5, droneLevel: 0.5,
                             pluckT60: 2.4, pluckBrightness: 0.45, level: 1)
        case .tent: // warm, intimate, slower
            return MusicMood(beat: 0.95, beatsPerBar: 4, pluckRoot: 48, fluteRoot: 60, droneRoot: 36,
                             scale: minorPentatonic, phraseNotes: 3...5, durations: [1, 1, 1.5, 2],
                             restBeats: 5...10, fluteChance: 0.35, fluteStretch: 1.6, drumChance: 0.2,
                             pattern: [Hit(beat: 0, low: true, vel: 0.6)],
                             shaker: [], shakerChance: 0, droneLevel: 0.6,
                             pluckT60: 3.0, pluckBrightness: 0.3, level: 1.3)
        case .museum: // calm, spacious
            return MusicMood(beat: 1.1, beatsPerBar: 4, pluckRoot: 52, fluteRoot: 64, droneRoot: 40,
                             scale: phrygian, phraseNotes: 2...5, durations: [1, 1.5, 2, 2],
                             restBeats: 6...12, fluteChance: 0.65, fluteStretch: 2.0, drumChance: 0,
                             pattern: [], shaker: [], shakerChance: 0, droneLevel: 0.4,
                             pluckT60: 3.6, pluckBrightness: 0.3, level: 1.1)
        case .map: // a little more forward motion
            return MusicMood(beat: 0.6, beatsPerBar: 4, pluckRoot: 57, fluteRoot: 69, droneRoot: 45,
                             scale: hijaz, phraseNotes: 4...7, durations: [0.5, 0.5, 1, 1, 1.5],
                             restBeats: 2...4, fluteChance: 0.5, fluteStretch: 1.25, drumChance: 0.8,
                             pattern: [Hit(beat: 0, low: true, vel: 0.8), Hit(beat: 0.5, low: false, vel: 0.4),
                                       Hit(beat: 1.5, low: false, vel: 0.4), Hit(beat: 2, low: true, vel: 0.7),
                                       Hit(beat: 3, low: false, vel: 0.45)],
                             shaker: [(0.5, 0.3), (1.5, 0.3), (2.5, 0.3), (3.5, 0.3)], shakerChance: 0.6,
                             droneLevel: 0.35, pluckT60: 2.0, pluckBrightness: 0.5, level: 0.85)
        }
    }

    /// MIDI note for a scale degree (degrees beyond the scale wrap into higher/lower octaves).
    func midi(root: Double, degree: Int) -> Double {
        let n = scale.count
        let oct = Int((Double(degree) / Double(n)).rounded(.down))
        let idx = degree - oct * n
        return root + Double(12 * oct + scale[idx])
    }
}

/// Stateful, engine-free music renderer for one track. Not thread-safe: use from one queue.
final class MusicGenerator {
    /// Frames per rendered chunk (0.5 s).
    static let chunkFrames = 22_050

    private enum Kind { case pluck, flute, dum, tak, shaker }
    private struct Event {
        var frame: Int
        var kind: Kind
        var freq: Double
        var seconds: Double
        var vel: Float
        var pan: Float
    }

    let mood: MusicMood
    private var rng: Rng
    private let sr = AudioFormatSpec.sampleRate
    private let ringSize: Int
    private var ringL: [Float]
    private var ringR: [Float]
    private var outPos = 0
    private var planBeat: Double = 1
    private var events: [Event] = []
    private var drumsOn = false
    private var center = 0
    private var phraseCount = 0
    private var dronePhase1: Double = 0
    private var dronePhase2: Double = 0
    private let droneLFOOffset: Double
    private static let maxNoteSeconds = 7.0

    init?(track: MusicTrack, seed: UInt64) {
        guard let m = MusicMood.forTrack(track) else { return nil }
        mood = m
        rng = Rng(seed: seed)
        ringSize = Int(10 * AudioFormatSpec.sampleRate)
        ringL = [Float](repeating: 0, count: ringSize)
        ringR = ringL
        droneLFOOffset = Double(rng.unit()) * 2 * .pi
    }

    /// Render the next `frames` frames of continuous music.
    func render(frames: Int = MusicGenerator.chunkFrames) -> StereoBuffer {
        let a = outPos, b = outPos + frames
        precondition(frames + Int(Self.maxNoteSeconds * sr) < ringSize)
        while frame(atBeat: planBeat) < b + Int(sr) { planPhrase() }

        var pending: [Event] = []
        pending.reserveCapacity(events.count)
        for e in events {
            if e.frame < b { renderEvent(e, notBefore: a) } else { pending.append(e) }
        }
        events = pending

        var out = StereoBuffer(frames: frames)
        let level = mood.level
        out.left.withUnsafeMutableBufferPointer { l in
            out.right.withUnsafeMutableBufferPointer { r in
                ringL.withUnsafeMutableBufferPointer { rl in
                    ringR.withUnsafeMutableBufferPointer { rr in
                        var j = a % ringSize
                        for i in 0..<frames {
                            l[i] = rl[j] * level
                            r[i] = rr[j] * level
                            rl[j] = 0
                            rr[j] = 0
                            j += 1
                            if j == ringSize { j = 0 }
                        }
                    }
                }
            }
        }
        addDrone(into: &out, from: a)
        outPos = b
        return out
    }

    // MARK: Composition

    private func frame(atBeat beat: Double) -> Int { Int(beat * mood.beat * sr) }

    private func planPhrase() {
        phraseCount += 1
        let bpb = Double(mood.beatsPerBar)
        let barStart = (planBeat / bpb).rounded(.up) * bpb

        // Every few phrases the melody leans on a different stable degree (tonic, fourth or fifth).
        if phraseCount % 3 == 0 { center = rng.pick([0, 0, 3, 4]) }
        if mood.drumChance > 0, phraseCount == 1 || rng.chance(0.4) { drumsOn = rng.chance(mood.drumChance) }
        let top = mood.scale.count + 3

        // Call: the plucked string.
        let n = rng.int(in: mood.phraseNotes)
        var deg = center + rng.pick([0, 2, 4, 1])
        var degrees: [Int] = []
        var durs: [Double] = []
        for i in 0..<n {
            degrees.append(deg)
            durs.append(i == n - 1 ? rng.pick([2.0, 3.0]) : rng.pick(mood.durations))
            deg += rng.pick([-2, -1, -1, -1, 1, 1, 1, 2, 0, 3, -3])
            deg = max(-3, min(top, deg))
        }
        degrees[n - 1] = center + rng.pick([0, 0, 4])

        var t = barStart + rng.pick([0.0, 0.0, 0.5, 1.0])
        for (i, (dg, d)) in zip(degrees, durs).enumerated() {
            let accent: Float = i == 0 ? 1 : rng.range(0.65, 0.9)
            addNote(.pluck, beat: t, midi: mood.midi(root: mood.pluckRoot, degree: dg), seconds: mood.pluckT60 * 1.1,
                    vel: accent, pan: -0.25)
            t += d
        }
        if rng.chance(0.35) {
            addNote(.pluck, beat: barStart, midi: mood.midi(root: mood.pluckRoot, degree: center - mood.scale.count),
                    seconds: mood.pluckT60 * 1.2, vel: 0.5, pan: -0.1)
        }
        var end = t

        // Response: the flute answers with a variation, or the string echoes itself softly.
        if rng.chance(mood.fluteChance) {
            var rt = end + rng.pick([0.5, 1.0, 1.5])
            var fd: [Int]
            switch rng.int(3) {
            case 0: fd = degrees.map { $0 + 2 }
            case 1: fd = degrees.reversed()
            default:
                let pivot = degrees[0]
                fd = degrees.map { pivot - ($0 - pivot) }
            }
            fd = Array(fd.prefix(4))
            fd[fd.count - 1] = center + rng.pick([0, 4])
            for (i, dg) in fd.enumerated() {
                let last = i == fd.count - 1
                let beats = last ? rng.pick([3.0, 4.0]) : rng.pick(mood.durations) * mood.fluteStretch
                let d = max(0, min(mood.scale.count + 2, dg))
                addNote(.flute, beat: rt, midi: mood.midi(root: mood.fluteRoot, degree: d),
                        seconds: min(5, beats * mood.beat * 0.95), vel: last ? 0.9 : rng.range(0.7, 0.9), pan: 0.25)
                rt += beats
            }
            end = rt
        } else if rng.chance(0.5) {
            var et = end + 1
            for dg in degrees.suffix(2) {
                addNote(.pluck, beat: et, midi: mood.midi(root: mood.pluckRoot, degree: dg + mood.scale.count),
                        seconds: mood.pluckT60, vel: 0.4, pan: 0.2)
                et += 1
            }
            end = et + 1
        }

        // Light pulse under the phrase.
        if drumsOn {
            var bar = barStart
            while bar < end {
                for h in mood.pattern where rng.chance(0.9) {
                    addNote(h.low ? .dum : .tak, beat: bar + h.beat, midi: 0, seconds: 0.6,
                            vel: h.vel * rng.range(0.8, 1), pan: 0)
                }
                if rng.chance(mood.shakerChance) {
                    for s in mood.shaker {
                        addNote(.shaker, beat: bar + s.beat, midi: 0, seconds: 0.2, vel: s.vel * rng.range(0.7, 1), pan: 0.4)
                    }
                }
                bar += bpb
            }
        }

        planBeat = end + Double(rng.int(in: mood.restBeats))
    }

    private func addNote(_ kind: Kind, beat: Double, midi: Double, seconds: Double, vel: Float, pan: Float) {
        let jitter = Int(Double(rng.bipolar()) * 0.008 * sr)
        events.append(Event(frame: max(outPos, frame(atBeat: beat) + jitter), kind: kind,
                            freq: Synth.hz(midi: midi), seconds: min(Self.maxNoteSeconds, seconds), vel: vel, pan: pan))
    }

    // MARK: Rendering

    private func renderEvent(_ e: Event, notBefore a: Int) {
        let mono: [Float]
        let gain: Float
        switch e.kind {
        case .pluck:
            mono = Synth.pluck(freq: e.freq, seconds: e.seconds, t60: mood.pluckT60,
                               brightness: mood.pluckBrightness, rng: &rng)
            gain = 0.32
        case .flute:
            mono = Synth.flute(freq: e.freq, seconds: e.seconds, breath: 0.35, rng: &rng)
            gain = 0.16
        case .dum:
            mono = Synth.frameDrum(low: true, rng: &rng)
            gain = 0.2
        case .tak:
            mono = Synth.frameDrum(low: false, rng: &rng)
            gain = 0.14
        case .shaker:
            mono = Synth.sistrum(rng: &rng)
            gain = 0.05
        }
        let g = gain * e.vel
        let angle = Double(max(-1, min(1, e.pan)) + 1) * .pi / 4
        let gl = g * Float(cos(angle) * 2.0.squareRoot())
        let gr = g * Float(sin(angle) * 2.0.squareRoot())
        let start = max(a, e.frame)
        let count = min(mono.count, ringSize - MusicGenerator.chunkFrames)
        ringL.withUnsafeMutableBufferPointer { rl in
            ringR.withUnsafeMutableBufferPointer { rr in
                var j = start % ringSize
                for i in 0..<count {
                    rl[j] += mono[i] * gl
                    rr[j] += mono[i] * gr
                    j += 1
                    if j == ringSize { j = 0 }
                }
            }
        }
    }

    /// A very soft root-and-fifth drone that breathes slowly; fades in over the first seconds.
    private func addDrone(into out: inout StereoBuffer, from a: Int) {
        let level = mood.droneLevel * 0.05 * mood.level
        guard level > 0 else { return }
        let twoPi = 2 * Double.pi
        let w1 = twoPi * Synth.hz(midi: mood.droneRoot) / sr
        let w2 = twoPi * Synth.hz(midi: mood.droneRoot + 7) / sr
        let n = out.count
        out.left.withUnsafeMutableBufferPointer { l in
            out.right.withUnsafeMutableBufferPointer { r in
                for i in 0..<n {
                    let t = Double(a + i) / sr
                    let fade = t < 5 ? Double(Synth.rise(t, 5)) : 1
                    let breathe = 0.7 + 0.3 * sin(twoPi * 0.045 * t + droneLFOOffset)
                    let s1 = sin(dronePhase1) + 0.35 * sin(2 * dronePhase1)
                    let s2 = sin(dronePhase2) + 0.25 * sin(2 * dronePhase2)
                    let amp = Float(fade * breathe) * level
                    l[i] += Float(0.6 * s1 + 0.3 * s2) * amp
                    r[i] += Float(0.45 * s1 + 0.45 * s2) * amp
                    dronePhase1 += w1
                    if dronePhase1 > twoPi { dronePhase1 -= twoPi }
                    dronePhase2 += w2
                    if dronePhase2 > twoPi { dronePhase2 -= twoPi }
                }
            }
        }
    }
}
