import Foundation

// Pure synthesis helpers. Nothing in this file touches AVFoundation, so every renderer can be
// exercised (and measured) without an audio engine or an output device.

/// Shared render rate for every buffer the game synthesises. The engine's mixer converts to the
/// hardware rate, so this never has to change with the output device.
enum AudioFormatSpec {
    static let sampleRate: Double = 44_100
}

/// Small deterministic PRNG (SplitMix64). Seeded so recipes render identically every launch.
struct Rng {
    private var state: UInt64
    init(seed: UInt64) { state = seed ^ 0x2545_F491_4F6C_DD1D }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// 0..<1
    mutating func unit() -> Float { Float(next() >> 40) / Float(1 << 24) }
    /// -1..<1
    mutating func bipolar() -> Float { unit() * 2 - 1 }
    mutating func range(_ a: Float, _ b: Float) -> Float { a + (b - a) * unit() }
    mutating func int(_ n: Int) -> Int { n <= 1 ? 0 : Int(next() % UInt64(n)) }
    mutating func int(in r: ClosedRange<Int>) -> Int { r.lowerBound + int(r.count) }
    mutating func chance(_ p: Float) -> Bool { unit() < p }
    mutating func pick<T>(_ a: [T]) -> T { a[int(a.count)] }
}

/// A stereo, non-interleaved float buffer.
struct StereoBuffer {
    var left: [Float]
    var right: [Float]
    var count: Int { left.count }

    init(frames: Int) {
        left = [Float](repeating: 0, count: max(0, frames))
        right = left
    }
    init(seconds: Double, sampleRate: Double = AudioFormatSpec.sampleRate) {
        self.init(frames: Int(seconds * sampleRate))
    }

    /// Mix a mono signal in with an equal-power pan (-1 left ... 1 right; centre is unity on both sides).
    mutating func mix(_ mono: [Float], at offset: Int = 0, gain: Float = 1, pan: Float = 0) {
        let p = max(-1, min(1, pan))
        let angle = Double(p + 1) * .pi / 4
        let gl = gain * Float(cos(angle) * 2.0.squareRoot())
        let gr = gain * Float(sin(angle) * 2.0.squareRoot())
        let start = max(0, offset)
        let end = min(count, offset + mono.count)
        guard end > start else { return }
        left.withUnsafeMutableBufferPointer { l in
            right.withUnsafeMutableBufferPointer { r in
                mono.withUnsafeBufferPointer { m in
                    for i in start..<end {
                        let s = m[i - offset]
                        l[i] += s * gl
                        r[i] += s * gr
                    }
                }
            }
        }
    }

    /// Mix in at a time in seconds.
    mutating func mix(_ mono: [Float], atTime t: Double, gain: Float = 1, pan: Float = 0,
                      sampleRate: Double = AudioFormatSpec.sampleRate) {
        mix(mono, at: Int(t * sampleRate), gain: gain, pan: pan)
    }

    mutating func scale(_ g: Float) {
        for i in 0..<count { left[i] *= g; right[i] *= g }
    }

    var peak: Float {
        var p: Float = 0
        for i in 0..<count { p = max(p, abs(left[i]), abs(right[i])) }
        return p
    }

    var rms: Float {
        guard count > 0 else { return 0 }
        var s: Double = 0
        for i in 0..<count { s += Double(left[i] * left[i] + right[i] * right[i]) }
        return Float((s / Double(2 * count)).squareRoot())
    }

    /// Raised-cosine fades at both ends so the buffer starts and ends exactly at zero.
    mutating func fadeEdges(inFrames: Int, outFrames: Int) {
        let n = count
        guard n > 2 else { return }
        let fi = min(inFrames, n / 2), fo = min(outFrames, n / 2)
        for i in 0..<fi {
            let g = Float(0.5 - 0.5 * cos(Double.pi * Double(i) / Double(fi)))
            left[i] *= g; right[i] *= g
        }
        for i in 0..<fo {
            let g = Float(0.5 - 0.5 * cos(Double.pi * Double(i) / Double(fo)))
            left[n - 1 - i] *= g; right[n - 1 - i] *= g
        }
    }

    /// Drop the inaudible tail (below `threshold`), keeping a short margin.
    mutating func trimTail(threshold: Float, margin: Int = 256) {
        var last = count - 1
        while last > 0 && abs(left[last]) < threshold && abs(right[last]) < threshold { last -= 1 }
        let n = min(count, last + margin)
        if n < count {
            left.removeSubrange(n...)
            right.removeSubrange(n...)
        }
    }

    /// Scale so the absolute peak equals `target`.
    mutating func normalize(peak target: Float) {
        let p = peak
        if p > 0 { scale(target / p) }
    }
}

/// Topology-preserving state-variable filter (Cytomic / Simper). Stable under fast modulation.
struct SVF {
    private var ic1: Float = 0, ic2: Float = 0
    private var a1: Float = 1, a2: Float = 0, a3: Float = 0
    private(set) var k: Float = 1

    init() {}
    init(cutoff: Double, q: Double, sampleRate: Double = AudioFormatSpec.sampleRate) {
        set(cutoff: cutoff, q: q, sampleRate: sampleRate)
    }

    mutating func set(cutoff: Double, q: Double, sampleRate: Double = AudioFormatSpec.sampleRate) {
        let fc = max(10, min(cutoff, sampleRate * 0.45))
        let g = Float(tan(Double.pi * fc / sampleRate))
        k = Float(1 / max(0.05, q))
        a1 = 1 / (1 + g * (g + k))
        a2 = g * a1
        a3 = g * a2
    }

    /// Returns (lowpass, normalised bandpass with unity peak, highpass).
    @inline(__always)
    mutating func tick(_ v0: Float) -> (lp: Float, bp: Float, hp: Float) {
        let v3 = v0 - ic2
        let v1 = a1 * ic1 + a2 * v3
        let v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        return (v2, k * v1, v0 - k * v1 - v2)
    }
}

/// One-pole lowpass.
struct OnePole {
    private var y: Float = 0
    private var a: Float
    init(cutoff: Double, sampleRate: Double = AudioFormatSpec.sampleRate) {
        a = Float(1 - exp(-2 * Double.pi * cutoff / sampleRate))
    }
    @inline(__always) mutating func lp(_ x: Float) -> Float { y += a * (x - y); return y }
    @inline(__always) mutating func hp(_ x: Float) -> Float { y += a * (x - y); return x - y }
}

/// A partial of a struck/plucked tone: frequency ratio, amplitude and 1/e decay time in seconds.
struct Partial {
    var ratio: Double
    var amp: Float
    var decay: Double
    init(_ ratio: Double, _ amp: Float, _ decay: Double) {
        self.ratio = ratio; self.amp = amp; self.decay = decay
    }
}

enum FilterMode { case low, band, high }

enum Synth {
    static let sr = AudioFormatSpec.sampleRate

    static func frames(_ seconds: Double) -> Int { max(1, Int(seconds * sr)) }

    /// Linear-attack, exponential-decay envelope.
    @inline(__always)
    static func ad(_ t: Double, attack: Double, decay: Double) -> Float {
        if t < 0 { return 0 }
        if t < attack { return Float(t / attack) }
        return Float(exp(-(t - attack) / decay))
    }

    /// Smooth rise from 0 to 1 over `length` seconds.
    @inline(__always)
    static func rise(_ t: Double, _ length: Double) -> Float {
        if t <= 0 { return 0 }
        if t >= length { return 1 }
        let x = t / length
        return Float(x * x * (3 - 2 * x))
    }

    /// A smooth 0 -> 1 -> 0 bump over `length` seconds (sin^2).
    @inline(__always)
    static func bump(_ t: Double, _ length: Double) -> Float {
        if t <= 0 || t >= length { return 0 }
        let s = sin(Double.pi * t / length)
        return Float(s * s)
    }

    static func hz(midi: Double) -> Double { 440 * pow(2, (midi - 69) / 12) }

    // MARK: Noise

    /// Filtered white noise with a time-varying cutoff and amplitude envelope.
    static func noise(seconds: Double, rng: inout Rng, mode: FilterMode, q: Double = 0.707,
                      cutoff: (Double) -> Double, env: (Double) -> Float) -> [Float] {
        let n = frames(seconds)
        var out = [Float](repeating: 0, count: n)
        var f = SVF()
        for i in 0..<n {
            let t = Double(i) / sr
            if i & 15 == 0 { f.set(cutoff: cutoff(t), q: q) }
            let o = f.tick(rng.bipolar())
            let s: Float
            switch mode {
            case .low: s = o.lp
            case .band: s = o.bp
            case .high: s = o.hp
            }
            out[i] = s * env(t)
        }
        return out
    }

    // MARK: Tones

    /// Additive struck/sung tone. `pitch(t)` is a frequency multiplier for slides and vibrato.
    static func tone(seconds: Double, freq: Double, partials: [Partial], attack: Double = 0.003,
                     pitch: ((Double) -> Double)? = nil, env: ((Double) -> Float)? = nil) -> [Float] {
        let n = frames(seconds)
        var out = [Float](repeating: 0, count: n)
        var phases = [Double](repeating: 0, count: partials.count)
        let nyq = sr * 0.45
        let twoPi = 2 * Double.pi
        for i in 0..<n {
            let t = Double(i) / sr
            let m = pitch?(t) ?? 1
            let a: Double = t < attack ? t / attack : 1
            var s: Double = 0
            for (k, p) in partials.enumerated() {
                let f = freq * p.ratio * m
                if f < nyq {
                    s += Double(p.amp) * sin(phases[k]) * exp(-t / p.decay)
                }
                phases[k] += twoPi * f / sr
                if phases[k] > twoPi { phases[k] -= twoPi }
            }
            out[i] = Float(s * a) * (env?(t) ?? 1)
        }
        return out
    }

    /// Bell / metal partials (free-free bar and small bell ratios).
    static func bell(freq: Double, seconds: Double, decay: Double, brightness: Float = 0.35) -> [Float] {
        tone(seconds: seconds, freq: freq, partials: [
            Partial(1, 1, decay),
            Partial(2.0, 0.35 * brightness, decay * 0.55),
            Partial(2.76, 0.5 * brightness, decay * 0.35),
            Partial(4.07, 0.25 * brightness, decay * 0.2),
        ], attack: 0.002)
    }

    /// Soft mallet tone (marimba-like): fundamental plus a quickly fading 4th partial.
    static func mallet(freq: Double, seconds: Double, decay: Double) -> [Float] {
        tone(seconds: seconds, freq: freq, partials: [
            Partial(1, 1, decay),
            Partial(3.99, 0.18, decay * 0.18),
            Partial(2, 0.08, decay * 0.4),
        ], attack: 0.003)
    }

    /// A warm sustained voice (soft brass/pad): harmonics rolled off by `brightness`.
    static func pad(freq: Double, seconds: Double, attack: Double, release: Double,
                    harmonics: Int = 6, brightness: Double = 0.5, vibrato: Double = 0.003) -> [Float] {
        let n = frames(seconds)
        var out = [Float](repeating: 0, count: n)
        var phase: Double = 0
        let twoPi = 2 * Double.pi
        var amps = [Double]()
        for h in 1...harmonics { amps.append(pow(brightness, Double(h - 1)) / Double(h)) }
        let norm = 1 / amps.reduce(0, +)
        let maxH = Int(sr * 0.45 / freq)
        for i in 0..<n {
            let t = Double(i) / sr
            let vib = 1 + vibrato * sin(twoPi * 4.8 * t) * Double(rise(t - 0.15, 0.4))
            phase += twoPi * freq * vib / sr
            if phase > twoPi { phase -= twoPi }
            var s: Double = 0
            for h in 0..<min(harmonics, maxH) { s += amps[h] * sin(phase * Double(h + 1)) }
            let tail = seconds - t
            let e = rise(t, attack) * (tail < release ? Float(tail / release) : 1)
            out[i] = Float(s * norm) * e
        }
        return out
    }

    // MARK: Instruments for music

    /// Karplus-Strong plucked string with fractional-delay tuning and a soft excitation.
    static func pluck(freq: Double, seconds: Double, t60: Double, brightness: Float, rng: inout Rng) -> [Float] {
        let n = frames(seconds)
        var out = [Float](repeating: 0, count: n)
        let period = sr / freq
        let lf = period - 0.5
        let len = max(2, Int(floor(lf - 0.1)))
        let d = lf - Double(len)
        let c = Float((1 - d) / (1 + d))
        let rho = Float(pow(0.001, 1 / (t60 * freq)))

        // Excitation: lowpassed noise (brightness sets the cutoff), DC removed, normalised.
        var line = [Float](repeating: 0, count: len)
        var lp = OnePole(cutoff: 600 + Double(brightness) * 4000)
        var mean: Float = 0
        for i in 0..<len { line[i] = lp.lp(rng.bipolar()); mean += line[i] }
        mean /= Float(len)
        var mx: Float = 1e-6
        for i in 0..<len { line[i] -= mean; mx = max(mx, abs(line[i])) }
        for i in 0..<len { line[i] /= mx }

        var idx = 0, prev: Float = 0, apx: Float = 0, apy: Float = 0
        var post = OnePole(cutoff: 2200 + Double(brightness) * 2500)
        line.withUnsafeMutableBufferPointer { buf in
            out.withUnsafeMutableBufferPointer { o in
                for i in 0..<n {
                    let x = buf[idx]
                    let avg = 0.5 * (x + prev)
                    prev = x
                    let ap = c * avg + apx - c * apy
                    apx = avg; apy = ap
                    buf[idx] = ap * rho
                    idx += 1
                    if idx == len { idx = 0 }
                    o[i] = post.lp(x)
                }
            }
        }
        // Short release so the note always ends at zero.
        let rel = min(n / 4, frames(0.25))
        for i in 0..<rel { out[n - 1 - i] *= Float(i) / Float(rel) }
        let att = min(n, 24)
        for i in 0..<att { out[i] *= Float(i) / Float(att) }
        return out
    }

    /// Breathy end-blown flute: near-sine body, gentle vibrato, breath noise and a soft chiff.
    static func flute(freq: Double, seconds: Double, breath: Float, rng: inout Rng) -> [Float] {
        let n = frames(seconds)
        var out = [Float](repeating: 0, count: n)
        var phase: Double = 0
        let twoPi = 2 * Double.pi
        var bp = SVF(cutoff: freq * 1.5, q: 1.4)
        var hiss = OnePole(cutoff: 3500)
        let attack = min(0.14, seconds * 0.3), release = min(0.35, seconds * 0.4)
        let vibRate = 4.6 + Double(rng.unit()) * 0.8
        var bodyLP = OnePole(cutoff: 2400)
        for i in 0..<n {
            let t = Double(i) / sr
            let vibDepth = 0.0045 * Double(rise(t - 0.25, 0.5))
            let f = freq * (1 + vibDepth * sin(twoPi * vibRate * t))
            phase += twoPi * f / sr
            if phase > twoPi { phase -= twoPi }
            let body = sin(phase) + 0.10 * sin(2 * phase) + 0.035 * sin(3 * phase)
            let tail = seconds - t
            var e = rise(t, attack)
            if tail < release { e *= Float(max(0, tail / release)) }
            let swell = 0.9 + 0.1 * Float(sin(Double.pi * min(1, t / max(0.01, seconds))))
            let noise = hiss.lp(bp.tick(rng.bipolar()).bp)
            let chiff = 3.0 * Float(exp(-t / 0.045))
            out[i] = bodyLP.lp(Float(body) * e * swell + noise * breath * (e + chiff))
        }
        return out
    }

    /// Frame drum. `low` is the deep centre "dum", otherwise the rim "tak".
    static func frameDrum(low: Bool, rng: inout Rng) -> [Float] {
        if low {
            let body = tone(seconds: 0.6, freq: 72, partials: [
                Partial(1, 1, 0.22), Partial(1.59, 0.35, 0.09), Partial(2.14, 0.15, 0.05),
            ], attack: 0.004, pitch: { t in 1 + 0.45 * exp(-t / 0.025) })
            var skin = noise(seconds: 0.6, rng: &rng, mode: .low, cutoff: { _ in 500 },
                             env: { t in ad(t, attack: 0.001, decay: 0.02) })
            for i in 0..<skin.count { skin[i] = body[i] + 0.35 * skin[i] }
            return skin
        } else {
            let body = tone(seconds: 0.25, freq: 310, partials: [
                Partial(1, 0.6, 0.05), Partial(1.62, 0.3, 0.03),
            ], attack: 0.001)
            var slap = noise(seconds: 0.25, rng: &rng, mode: .band, q: 0.9, cutoff: { _ in 1600 },
                             env: { t in ad(t, attack: 0.0008, decay: 0.025) })
            for i in 0..<slap.count { slap[i] = 0.7 * slap[i] + body[i] }
            return slap
        }
    }

    /// Sistrum-like shaker: a few soft metallic jingles inside a short noise burst.
    static func sistrum(rng: inout Rng) -> [Float] {
        let n = frames(0.2)
        var out = noise(seconds: 0.2, rng: &rng, mode: .band, q: 1.2, cutoff: { _ in 4200 },
                        env: { t in ad(t, attack: 0.006, decay: 0.03) })
        let jingles = tone(seconds: 0.2, freq: 2900, partials: [
            Partial(1, 0.25, 0.05), Partial(1.33, 0.2, 0.04), Partial(1.71, 0.12, 0.03),
        ], attack: 0.004)
        for i in 0..<n { out[i] = 0.6 * out[i] + jingles[i] }
        return out
    }
}
