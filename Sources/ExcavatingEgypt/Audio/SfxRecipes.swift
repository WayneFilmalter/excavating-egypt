import Foundation

/// Recipes for every sound effect. Each recipe is a pure function of a fixed seed, so the
/// effects render identically every launch and can be measured offline.
enum SfxRecipes {
    private typealias S = Synth

    /// Final peak level for each effect. Frequent sounds sit low, rare "moment" sounds are fuller.
    static func targetPeak(_ sfx: Sfx) -> Float {
        switch sfx {
        case .uiMove: return 0.07
        case .uiSelect: return 0.16
        case .uiBack: return 0.14
        case .coin: return 0.15
        case .digSand: return 0.24
        case .digSilt: return 0.2
        case .digGravel: return 0.24
        case .digBrick: return 0.26
        case .digStone: return 0.2
        case .brush: return 0.18
        case .scrape: return 0.2
        case .smallFind: return 0.3
        case .error: return 0.16
        case .correct: return 0.3
        case .wrong: return 0.26
        case .knowledge: return 0.32
        case .layerClear: return 0.36
        case .slump: return 0.3
        case .purchase: return 0.36
        case .toolBreak: return 0.6
        case .artifactDamage: return 0.4
        case .blockFall: return 0.6
        case .reveal: return 0.55
        case .lift: return 0.55
        case .fanfare: return 0.55
        case .travel: return 0.42
        case .unlock: return 0.68
        }
    }

    /// Render one effect: raw recipe, trim silence, normalise, then de-click both ends.
    static func render(_ sfx: Sfx) -> StereoBuffer {
        let index = Sfx.allCases.firstIndex(of: sfx) ?? 0
        var rng = Rng(seed: 0xE6_1A_00 &+ UInt64(index) &* 7919)
        var b = raw(sfx, &rng)
        b.trimTail(threshold: max(1e-6, b.peak * 0.0015), margin: 512)
        b.normalize(peak: targetPeak(sfx))
        b.fadeEdges(inFrames: 24, outFrames: min(S.frames(0.025), b.count / 4))
        return b
    }

    // MARK: Recipes

    private static func raw(_ sfx: Sfx, _ rng: inout Rng) -> StereoBuffer {
        switch sfx {
        case .digSand: return digSand(&rng)
        case .digSilt: return digSilt(&rng)
        case .digGravel: return digGravel(&rng)
        case .digBrick: return digBrick(&rng)
        case .digStone: return digStone(&rng)
        case .brush: return brush(&rng)
        case .scrape: return scrape(&rng)
        case .layerClear: return layerClear(&rng)
        case .slump: return slump(&rng)
        case .blockFall: return blockFall(&rng)
        case .toolBreak: return toolBreak(&rng)
        case .artifactDamage: return artifactDamage(&rng)
        case .reveal: return reveal(&rng)
        case .lift: return lift(&rng)
        case .fanfare: return fanfare(&rng)
        case .smallFind: return smallFind()
        case .coin: return coin(&rng)
        case .purchase: return purchase(&rng)
        case .error: return error()
        case .correct: return correct()
        case .wrong: return wrong()
        case .knowledge: return knowledge(&rng)
        case .uiMove: return uiMove(&rng)
        case .uiSelect: return uiPop(&rng, freq: 720, gliss: 0.6)
        case .uiBack: return uiPop(&rng, freq: 430, gliss: 0.4)
        case .unlock: return unlock(&rng)
        case .travel: return travel(&rng)
        }
    }

    // Digging

    private static func digSand(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.2)
        let hiss = S.noise(seconds: 0.2, rng: &rng, mode: .band, q: 0.8,
                           cutoff: { t in 2600 - 5000 * t }, env: { t in S.ad(t, attack: 0.008, decay: 0.035) })
        let body = S.noise(seconds: 0.2, rng: &rng, mode: .low, cutoff: { _ in 700 },
                           env: { t in S.ad(t, attack: 0.004, decay: 0.025) })
        b.mix(hiss, pan: -0.05)
        b.mix(body, gain: 0.5, pan: 0.05)
        return b
    }

    private static func digSilt(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.25)
        let thud = S.tone(seconds: 0.25, freq: 90, partials: [Partial(1, 1, 0.06), Partial(2.1, 0.3, 0.03)],
                          attack: 0.003, pitch: { t in 1 + 0.5 * exp(-t / 0.02) })
        let mud = S.noise(seconds: 0.25, rng: &rng, mode: .low, cutoff: { t in 800 * exp(-t / 0.08) + 200 },
                          env: { t in S.ad(t, attack: 0.003, decay: 0.05) })
        let squelch = S.noise(seconds: 0.25, rng: &rng, mode: .band, q: 4, cutoff: { t in 350 + 2500 * t },
                              env: { t in S.bump(t - 0.03, 0.1) })
        b.mix(thud)
        b.mix(mud, gain: 0.6)
        b.mix(squelch, gain: 0.25, pan: 0.1)
        return b
    }

    private static func digGravel(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.22)
        let crunch = S.noise(seconds: 0.22, rng: &rng, mode: .band, q: 0.7, cutoff: { _ in 1900 },
                             env: { t in S.ad(t, attack: 0.003, decay: 0.045) })
        let low = S.noise(seconds: 0.22, rng: &rng, mode: .low, cutoff: { _ in 500 },
                          env: { t in S.ad(t, attack: 0.002, decay: 0.03) })
        b.mix(crunch)
        b.mix(low, gain: 0.5)
        for _ in 0..<5 {
            let pebble = S.tone(seconds: 0.05, freq: Double(rng.range(1400, 3200)),
                                partials: [Partial(1, 1, 0.007), Partial(2.3, 0.4, 0.004)], attack: 0.0005)
            b.mix(pebble, atTime: 0.004 + Double(rng.range(0, 0.12)), gain: rng.range(0.15, 0.35),
                  pan: rng.range(-0.3, 0.3))
        }
        return b
    }

    private static func digBrick(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.25)
        let knock = S.tone(seconds: 0.25, freq: 170,
                           partials: [Partial(1, 1, 0.045), Partial(2.32, 0.45, 0.025), Partial(3.9, 0.2, 0.015)],
                           attack: 0.002, pitch: { t in 1 + 0.15 * exp(-t / 0.01) })
        let crumble = S.noise(seconds: 0.25, rng: &rng, mode: .low, cutoff: { _ in 1400 },
                              env: { t in S.ad(t, attack: 0.002, decay: 0.06) })
        b.mix(knock)
        b.mix(crumble, gain: 0.6)
        for _ in 0..<3 {
            let crumb = S.noise(seconds: 0.05, rng: &rng, mode: .band, q: 1, cutoff: { _ in 1100 },
                                env: { t in S.ad(t, attack: 0.001, decay: 0.012) })
            b.mix(crumb, atTime: Double(rng.range(0.04, 0.15)), gain: 0.25, pan: rng.range(-0.3, 0.3))
        }
        return b
    }

    private static func digStone(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.5)
        let tink = S.tone(seconds: 0.5, freq: 1850, partials: [Partial(1, 1, 0.12), Partial(2.71, 0.22, 0.03)],
                          attack: 0.0008)
        let click = S.noise(seconds: 0.02, rng: &rng, mode: .high, cutoff: { _ in 2500 },
                            env: { t in S.ad(t, attack: 0.0004, decay: 0.004) })
        let thud = S.tone(seconds: 0.12, freq: 220, partials: [Partial(1, 1, 0.02)], attack: 0.001)
        b.mix(tink, pan: -0.05)
        b.mix(click, gain: 0.5)
        b.mix(thud, gain: 0.5)
        return b
    }

    private static func brush(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.18)
        let swish = S.noise(seconds: 0.18, rng: &rng, mode: .band, q: 1.0, cutoff: { t in 1800 + 9000 * t },
                            env: { t in S.bump(t, 0.16) })
        b.mix(swish, pan: rng.range(-0.15, 0.15))
        return b
    }

    private static func scrape(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.32)
        let env: (Double) -> Float = { t in
            S.rise(t, 0.02) * Float(exp(-t / 0.12)) * (0.8 + 0.2 * Float(sin(2 * .pi * 37 * t)))
        }
        let s1 = S.noise(seconds: 0.32, rng: &rng, mode: .band, q: 5,
                         cutoff: { t in 850 * (1 + 0.35 * t / 0.3) }, env: env)
        let s2 = S.noise(seconds: 0.32, rng: &rng, mode: .band, q: 3,
                         cutoff: { t in 2100 * (1 + 0.3 * t) }, env: env)
        let low = S.noise(seconds: 0.32, rng: &rng, mode: .low, cutoff: { _ in 400 }, env: env)
        b.mix(s1)
        b.mix(s2, gain: 0.4, pan: 0.1)
        b.mix(low, gain: 0.2)
        return b
    }

    // Excavation events

    private static func layerClear(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.8)
        let thud = S.tone(seconds: 0.4, freq: 80, partials: [Partial(1, 1, 0.09), Partial(1.7, 0.3, 0.05)],
                          attack: 0.003, pitch: { t in 1 + 0.4 * exp(-t / 0.02) })
        b.mix(thud, gain: 0.7)
        for i in 0..<12 {
            let x = Double(i) / 12
            let decay = Double(rng.range(0.01, 0.03))
            let c = Double(rng.range(600, 2200))
            let grain = S.noise(seconds: 0.09, rng: &rng, mode: .band, q: 0.8,
                                cutoff: { _ in c },
                                env: { t in S.ad(t, attack: 0.001, decay: decay) })
            b.mix(grain, atTime: 0.02 + 0.33 * pow(x, 1.3) + Double(rng.range(0, 0.02)),
                  gain: 0.9 * Float(1 - x * 0.85), pan: rng.range(-0.45, 0.45))
        }
        let blip = S.tone(seconds: 0.3, freq: 660, partials: [Partial(1, 1, 0.08), Partial(2, 0.2, 0.05)],
                          attack: 0.004, pitch: { t in 1 + 0.5 * min(1, t / 0.07) })
        b.mix(blip, atTime: 0.3, gain: 0.4)
        return b
    }

    private static func slump(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.8)
        let env: (Double) -> Float = { t in S.rise(t, 0.08) * (t > 0.45 ? Float(max(0, 1 - (t - 0.45) / 0.3)) : 1) }
        let cutoff: (Double) -> Double = { t in 3200 * exp(-t * 2.2) + 500 }
        let hl = S.noise(seconds: 0.8, rng: &rng, mode: .band, q: 0.7, cutoff: cutoff, env: env)
        let hr = S.noise(seconds: 0.8, rng: &rng, mode: .band, q: 0.7, cutoff: cutoff, env: env)
        let rumble = S.noise(seconds: 0.8, rng: &rng, mode: .low, cutoff: { _ in 250 }, env: env)
        b.mix(hl, gain: 0.8, pan: -0.5)
        b.mix(hr, gain: 0.8, pan: 0.5)
        b.mix(rumble, gain: 0.5)
        for _ in 0..<8 {
            let grain = S.noise(seconds: 0.05, rng: &rng, mode: .band, q: 1, cutoff: { _ in 1500 },
                                env: { t in S.ad(t, attack: 0.001, decay: 0.008) })
            b.mix(grain, atTime: Double(rng.range(0.05, 0.6)), gain: 0.3, pan: rng.range(-0.5, 0.5))
        }
        return b
    }

    private static func blockFall(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 1.3)
        let thud = S.tone(seconds: 1.2, freq: 52,
                          partials: [Partial(1, 1, 0.28), Partial(1.6, 0.4, 0.12), Partial(2.3, 0.2, 0.06)],
                          attack: 0.003, pitch: { t in 1 + 0.7 * exp(-t / 0.03) })
        let impact = S.noise(seconds: 0.4, rng: &rng, mode: .low, cutoff: { t in 1500 * exp(-t / 0.05) + 150 },
                             env: { t in S.ad(t, attack: 0.001, decay: 0.06) })
        let rl = S.noise(seconds: 1.3, rng: &rng, mode: .low, q: 0.9, cutoff: { _ in 180 },
                         env: { t in S.ad(t, attack: 0.02, decay: 0.35) })
        let rr = S.noise(seconds: 1.3, rng: &rng, mode: .low, q: 0.9, cutoff: { _ in 180 },
                         env: { t in S.ad(t, attack: 0.02, decay: 0.35) })
        b.mix(thud)
        b.mix(impact, gain: 0.7)
        b.mix(rl, gain: 0.8, pan: -0.6)
        b.mix(rr, gain: 0.8, pan: 0.6)
        for _ in 0..<6 {
            let c = Double(rng.range(700, 1500))
            let grain = S.noise(seconds: 0.06, rng: &rng, mode: .band, q: 1,
                                cutoff: { _ in c },
                                env: { t in S.ad(t, attack: 0.001, decay: 0.012) })
            b.mix(grain, atTime: Double(rng.range(0.08, 0.5)), gain: 0.25, pan: rng.range(-0.5, 0.5))
        }
        return b
    }

    private static func toolBreak(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.85)
        let snap = S.noise(seconds: 0.05, rng: &rng, mode: .high, cutoff: { _ in 1200 },
                           env: { t in S.ad(t, attack: 0.0003, decay: 0.008) })
        let crack = S.tone(seconds: 0.15, freq: 950,
                           partials: [Partial(1, 1, 0.025), Partial(1.73, 0.6, 0.018), Partial(2.9, 0.3, 0.01)],
                           attack: 0.0005)
        b.mix(snap)
        b.mix(crack, gain: 0.8)
        let times = [0.16, 0.29, 0.39, 0.46, 0.51, 0.55]
        let amps: [Float] = [0.6, 0.45, 0.35, 0.25, 0.18, 0.12]
        for (i, t) in times.enumerated() {
            let piece = S.tone(seconds: 0.08, freq: Double(rng.range(500, 1100)),
                               partials: [Partial(1, 1, 0.02), Partial(2.4, 0.5, 0.012)], attack: 0.0005)
            let tick = S.noise(seconds: 0.03, rng: &rng, mode: .band, q: 1, cutoff: { _ in 2000 },
                               env: { t in S.ad(t, attack: 0.0005, decay: 0.006) })
            let pan = Float(i) * 0.08 * (i % 2 == 0 ? 1 : -1)
            b.mix(piece, atTime: t, gain: amps[i], pan: pan)
            b.mix(tick, atTime: t, gain: amps[i] * 0.4, pan: pan)
        }
        return b
    }

    private static func artifactDamage(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 1.25)
        let crack = S.noise(seconds: 0.1, rng: &rng, mode: .band, q: 0.8, cutoff: { t in 2400 - 6000 * t },
                            env: { t in S.ad(t, attack: 0.0005, decay: 0.018) })
        b.mix(crack)
        for _ in 0..<4 {
            let c = S.noise(seconds: 0.02, rng: &rng, mode: .high, cutoff: { _ in 2000 },
                            env: { t in S.ad(t, attack: 0.0003, decay: 0.003) })
            b.mix(c, atTime: Double(rng.range(0.01, 0.06)), gain: 0.4, pan: rng.range(-0.3, 0.3))
        }
        // "uh" ... "oh": a short higher note, then a semitone cluster that sags downward.
        let uh = S.pad(freq: 233.08, seconds: 0.2, attack: 0.02, release: 0.07, harmonics: 4, brightness: 0.35)
        b.mix(uh, atTime: 0.03, gain: 0.5)
        let sag: (Double) -> Double = { t in 1 - 0.025 * min(1, t / 0.6) }
        let ohEnv: (Double) -> Float = { t in S.rise(t, 0.03) * Float(exp(-t / 0.4)) }
        let parts = [Partial(1, 1, 10), Partial(2, 0.25, 10), Partial(3, 0.08, 10)]
        let g = S.tone(seconds: 1.0, freq: 196.0, partials: parts, attack: 0.03, pitch: sag, env: ohEnv)
        let ab = S.tone(seconds: 1.0, freq: 207.65, partials: parts, attack: 0.03, pitch: sag, env: ohEnv)
        b.mix(g, atTime: 0.2, gain: 0.45, pan: -0.15)
        b.mix(ab, atTime: 0.2, gain: 0.4, pan: 0.15)
        return b
    }

    // Finds and big moments

    private static func reveal(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 2.3)
        let notes: [Double] = [62, 66, 69, 74, 78, 81, 86]
        for (i, m) in notes.enumerated() {
            let bell = S.bell(freq: S.hz(midi: m), seconds: 1.6, decay: 0.7, brightness: 0.3)
            let side: Float = i % 2 == 0 ? -1 : 1
            b.mix(bell, atTime: 0.02 + Double(i) * 0.075, gain: 0.45 + 0.04 * Float(i), pan: side * 0.1 * Float(i))
        }
        let shimmerA = S.tone(seconds: 2.0, freq: 880, partials: [Partial(1, 1, 10)], attack: 0.3,
                              env: { t in S.bump(t, 2.0) * (0.7 + 0.3 * Float(sin(2 * .pi * 6.5 * t))) })
        let shimmerB = S.tone(seconds: 2.0, freq: 1174.66, partials: [Partial(1, 1, 10)], attack: 0.3,
                              env: { t in S.bump(t, 2.0) * (0.7 + 0.3 * Float(cos(2 * .pi * 5.5 * t))) })
        b.mix(shimmerA, atTime: 0.2, gain: 0.1, pan: -0.6)
        b.mix(shimmerB, atTime: 0.25, gain: 0.08, pan: 0.6)
        let sparkle = S.noise(seconds: 1.6, rng: &rng, mode: .band, q: 2, cutoff: { t in 4000 + 1500 * t },
                              env: { t in S.bump(t, 1.6) })
        b.mix(sparkle, atTime: 0.15, gain: 0.05)
        let root = S.pad(freq: 146.83, seconds: 2.1, attack: 0.3, release: 1.3, harmonics: 4, brightness: 0.4)
        b.mix(root, gain: 0.25)
        return b
    }

    private static func lift(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 2.1)
        let riseEnv: (Double) -> Float = { t in
            S.rise(t, 0.85) * (t < 0.92 ? 1 : Float(exp(-(t - 0.92) / 0.08)))
        }
        let rl = S.noise(seconds: 1.3, rng: &rng, mode: .band, q: 1.5,
                         cutoff: { t in 300 * pow(7, min(1, t / 0.9)) }, env: riseEnv)
        let rr = S.noise(seconds: 1.3, rng: &rng, mode: .band, q: 1.5,
                         cutoff: { t in 300 * pow(7, min(1, t / 0.9)) }, env: riseEnv)
        b.mix(rl, gain: 0.3, pan: -0.4)
        b.mix(rr, gain: 0.3, pan: 0.4)
        // Rising voice: A3 sliding up a fourth to D4, then fading into the chord.
        let swell = S.tone(seconds: 1.6, freq: 293.66,
                           partials: [Partial(1, 1, 10), Partial(2, 0.4, 10), Partial(3, 0.2, 10), Partial(4, 0.08, 10)],
                           attack: 0.05, pitch: { t in pow(2, (-5 + 5 * min(1, t / 0.9)) / 12) },
                           env: { t in t < 0.9 ? S.rise(t, 0.9) : Float(exp(-(t - 0.9) / 0.3)) })
        b.mix(swell, gain: 0.35)
        let chord: [(Double, Float, Float)] = [(50, 0.4, 0), (57, 0.3, -0.4), (62, 0.3, 0.4), (66, 0.25, -0.2), (69, 0.22, 0.2)]
        for (m, g, p) in chord {
            let v = S.pad(freq: S.hz(midi: m), seconds: 1.15, attack: 0.03, release: 0.9, harmonics: 6, brightness: 0.45)
            b.mix(v, atTime: 0.9, gain: g, pan: p)
        }
        for (i, m) in [62.0, 66, 69, 74].enumerated() {
            let p = S.pluck(freq: S.hz(midi: m), seconds: 1.1, t60: 1.2, brightness: 0.5, rng: &rng)
            b.mix(p, atTime: 0.9 + Double(i) * 0.03, gain: 0.3, pan: -0.3 + 0.2 * Float(i))
        }
        return b
    }

    private static func fanfare(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 1.6)
        func brass(_ m: Double, _ len: Double, release: Double) -> [Float] {
            S.pad(freq: S.hz(midi: m), seconds: len, attack: 0.025, release: release,
                  harmonics: 8, brightness: 0.62, vibrato: 0.002)
        }
        b.mix(brass(62, 0.13, release: 0.05), atTime: 0.0, gain: 0.7)
        b.mix(brass(69, 0.13, release: 0.05), atTime: 0.14, gain: 0.7)
        b.mix(brass(74, 1.05, release: 0.65), atTime: 0.28, gain: 0.75)
        b.mix(brass(66, 1.05, release: 0.65), atTime: 0.28, gain: 0.4, pan: -0.35)
        b.mix(brass(69, 1.05, release: 0.65), atTime: 0.28, gain: 0.4, pan: 0.35)
        b.mix(brass(50, 1.05, release: 0.65), atTime: 0.28, gain: 0.35)
        b.mix(S.frameDrum(low: true, rng: &rng), atTime: 0.0, gain: 0.5)
        b.mix(S.frameDrum(low: true, rng: &rng), atTime: 0.28, gain: 0.7)
        return b
    }

    private static func smallFind() -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.7)
        b.mix(S.bell(freq: 880, seconds: 0.6, decay: 0.22, brightness: 0.3), pan: -0.1)
        b.mix(S.bell(freq: 1318.5, seconds: 0.6, decay: 0.3, brightness: 0.3), atTime: 0.085, gain: 0.9, pan: 0.1)
        return b
    }

    // Economy and UI

    private static func coin(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.25)
        let tick = S.tone(seconds: 0.25, freq: 1568, partials: [Partial(1, 1, 0.05), Partial(2.4, 0.18, 0.02)],
                          attack: 0.0015)
        let ting = S.tone(seconds: 0.2, freq: 2093, partials: [Partial(1, 1, 0.04)], attack: 0.0015)
        let click = S.noise(seconds: 0.01, rng: &rng, mode: .high, cutoff: { _ in 3000 },
                            env: { t in S.ad(t, attack: 0.0003, decay: 0.002) })
        b.mix(tick)
        b.mix(ting, atTime: 0.03, gain: 0.35)
        b.mix(click, gain: 0.15)
        return b
    }

    private static func purchase(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.85)
        let ka = S.noise(seconds: 0.05, rng: &rng, mode: .band, q: 1, cutoff: { _ in 1400 },
                         env: { t in S.ad(t, attack: 0.0005, decay: 0.01) })
        let thunk = S.tone(seconds: 0.08, freq: 180, partials: [Partial(1, 1, 0.02)], attack: 0.001)
        b.mix(ka, gain: 0.6)
        b.mix(thunk, gain: 0.5)
        func metal(_ f: Double) -> [Float] {
            S.tone(seconds: 0.75, freq: f,
                   partials: [Partial(1, 1, 0.28), Partial(2.32, 0.4, 0.12), Partial(3.1, 0.15, 0.06)], attack: 0.001)
        }
        b.mix(metal(1318.5), atTime: 0.07, gain: 0.8, pan: -0.2)
        b.mix(metal(1760), atTime: 0.13, gain: 0.8, pan: 0.2)
        return b
    }

    private static func error() -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.4)
        func buzz(_ f: Double) -> [Float] {
            var x = S.pad(freq: f, seconds: 0.11, attack: 0.012, release: 0.04, harmonics: 7, brightness: 0.75, vibrato: 0)
            var lp = OnePole(cutoff: 1100)
            for i in 0..<x.count { x[i] = lp.lp(x[i]) }
            return x
        }
        b.mix(buzz(150))
        b.mix(buzz(140), atTime: 0.15)
        return b
    }

    private static func correct() -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.6)
        b.mix(S.mallet(freq: 587.33, seconds: 0.4, decay: 0.16), pan: -0.1)
        b.mix(S.mallet(freq: 880, seconds: 0.5, decay: 0.22), atTime: 0.09, pan: 0.1)
        return b
    }

    private static func wrong() -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.65)
        let a = S.tone(seconds: 0.35, freq: 392, partials: [Partial(1, 1, 0.18), Partial(3, 0.08, 0.1)], attack: 0.01)
        let c = S.tone(seconds: 0.5, freq: 329.63, partials: [Partial(1, 1, 0.25), Partial(3, 0.08, 0.12)],
                       attack: 0.01, pitch: { t in 1 - 0.012 * t })
        b.mix(a)
        b.mix(c, atTime: 0.14)
        return b
    }

    private static func knowledge(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 1.2)
        let scale: [Double] = [84, 86, 88, 91, 93, 96]
        for i in 0..<7 {
            let m = scale[min(scale.count - 1, i * scale.count / 7 + (rng.chance(0.3) ? 1 : 0))]
            let glass = S.tone(seconds: 0.8, freq: S.hz(midi: m),
                               partials: [Partial(1, 1, 0.25), Partial(2.32, 0.2, 0.1)], attack: 0.0015)
            b.mix(glass, atTime: Double(i) * 0.055 + Double(rng.range(0, 0.012)),
                  gain: 0.5 + 0.05 * Float(i), pan: rng.range(-0.6, 0.6))
        }
        let sparkle = S.noise(seconds: 0.6, rng: &rng, mode: .band, q: 2, cutoff: { _ in 5000 },
                              env: { t in S.bump(t, 0.6) })
        b.mix(sparkle, gain: 0.05)
        return b
    }

    private static func uiMove(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.05)
        b.mix(S.tone(seconds: 0.05, freq: 1900, partials: [Partial(1, 1, 0.006)], attack: 0.0005))
        b.mix(S.noise(seconds: 0.01, rng: &rng, mode: .high, cutoff: { _ in 4000 },
                      env: { t in S.ad(t, attack: 0.0002, decay: 0.0015) }), gain: 0.3)
        return b
    }

    private static func uiPop(_ rng: inout Rng, freq: Double, gliss: Double) -> StereoBuffer {
        var b = StereoBuffer(seconds: 0.14)
        b.mix(S.tone(seconds: 0.14, freq: freq, partials: [Partial(1, 1, 0.035), Partial(2, 0.15, 0.02)],
                     attack: 0.002, pitch: { t in 1 + gliss * exp(-t / 0.013) }))
        b.mix(S.noise(seconds: 0.01, rng: &rng, mode: .band, cutoff: { _ in 2500 },
                      env: { t in S.ad(t, attack: 0.0003, decay: 0.002) }), gain: 0.3)
        return b
    }

    // Progress

    private static func unlock(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 4.2)
        let chord: [(Double, Float, Float)] = [(38, 0.5, 0), (45, 0.4, -0.5), (50, 0.35, 0.5),
                                                (54, 0.28, -0.3), (57, 0.26, 0.3), (62, 0.2, 0)]
        for (m, g, p) in chord {
            let v = S.pad(freq: S.hz(midi: m), seconds: 3.0, attack: 0.04, release: 2.3, harmonics: 7, brightness: 0.55)
            b.mix(v, gain: g, pan: p)
        }
        let gongParts = [Partial(1, 1, 1.8), Partial(1.52, 0.6, 1.4), Partial(2.03, 0.5, 1.2), Partial(2.61, 0.4, 1.0),
                         Partial(3.27, 0.3, 0.8), Partial(4.1, 0.2, 0.6), Partial(5.3, 0.12, 0.4)]
        let gongEnv: (Double) -> Float = { t in 0.6 + 0.4 * S.rise(t, 0.3) }
        let gl = S.tone(seconds: 4.2, freq: 98, partials: gongParts, attack: 0.01,
                        pitch: { t in 1 + 0.004 * min(1, t) }, env: gongEnv)
        let gr = S.tone(seconds: 4.2, freq: 98.5, partials: gongParts, attack: 0.01,
                        pitch: { t in 1 + 0.004 * min(1, t) }, env: gongEnv)
        b.mix(gl, gain: 0.35, pan: -0.7)
        b.mix(gr, gain: 0.35, pan: 0.7)
        b.mix(S.frameDrum(low: true, rng: &rng), gain: 0.8)
        return b
    }

    private static func travel(_ rng: inout Rng) -> StereoBuffer {
        var b = StereoBuffer(seconds: 1.5)
        let whoosh = S.noise(seconds: 0.85, rng: &rng, mode: .band, q: 1.2,
                             cutoff: { t in 400 + 2200 * Double(S.bump(t, 0.85)) }, env: { t in S.bump(t, 0.85) })
        b.mixMoving(whoosh, at: 0, gain: 0.8, pan: { t in Float(-0.7 + 1.4 * t / 0.85) })
        let turn: [(Double, Double, Double)] = [(74, 0, 0.5), (75, 0.07, 0.5), (74, 0.14, 0.5), (73, 0.21, 0.5), (74, 0.3, 1.1)]
        for (m, t, t60) in turn {
            let p = S.pluck(freq: S.hz(midi: m), seconds: t60 + 0.1, t60: t60, brightness: 0.5, rng: &rng)
            b.mix(p, atTime: 0.35 + t, gain: 0.55, pan: 0.15)
        }
        return b
    }
}

extension StereoBuffer {
    /// Mix a mono signal with a pan that moves over time (seconds from the signal's start).
    mutating func mixMoving(_ mono: [Float], at offset: Int, gain: Float, pan: (Double) -> Float,
                            sampleRate: Double = AudioFormatSpec.sampleRate) {
        for i in 0..<mono.count {
            let j = offset + i
            guard j >= 0 && j < count else { continue }
            let p = max(-1, min(1, pan(Double(i) / sampleRate)))
            let a = Double(p + 1) * .pi / 4
            left[j] += mono[i] * gain * Float(cos(a) * 2.0.squareRoot())
            right[j] += mono[i] * gain * Float(sin(a) * 2.0.squareRoot())
        }
    }
}
