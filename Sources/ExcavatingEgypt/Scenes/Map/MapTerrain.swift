import SceneKit
import AppKit
import simd

/// The tabletop relief of Egypt: terrain mesh, sea, Nile, lakes, painted labels, landmarks,
/// compass rose and the wooden frame. Built once per launch and cloned.
enum MapTerrain {
    private typealias K = DioramaKit
    typealias LL = MapGeo.LL

    static let step = 0.1
    static let riverY: Float = 0.024
    static let valleyY: Float = 0.012

    struct Grid {
        let nx: Int, nz: Int            // vertex counts
        var heights: [Float]
        var colors: [SIMD3<Float>]
        func index(_ i: Int, _ j: Int) -> Int { j * nx + i }
    }

    static let grid: Grid = buildGrid()

    // MARK: Height sampling (for pins and props)

    /// Terrain height at a point, never below the water surface.
    static func height(lon: Double, lat: Double) -> Float {
        let g = grid
        let fx = (lon - MapGeo.lonMin) / step, fz = (MapGeo.latMax - lat) / step
        let i = max(0, min(g.nx - 2, Int(fx))), j = max(0, min(g.nz - 2, Int(fz)))
        let tx = Float(max(0, min(1, fx - Double(i)))), tz = Float(max(0, min(1, fz - Double(j))))
        let h00 = g.heights[g.index(i, j)], h10 = g.heights[g.index(i + 1, j)]
        let h01 = g.heights[g.index(i, j + 1)], h11 = g.heights[g.index(i + 1, j + 1)]
        let h = (h00 * (1 - tx) + h10 * tx) * (1 - tz) + (h01 * (1 - tx) + h11 * tx) * tz
        return max(h, 0.0)
    }

    // MARK: Noise

    private static func hash(_ x: Int, _ y: Int) -> Float {
        var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263)
        h = (h ^ (h >> 13)) &* 1274126177
        h ^= h >> 16
        return Float(h & 0xFFFF) / 65535
    }
    private static func valueNoise(_ x: Double, _ y: Double) -> Float {
        let xi = Int(floor(x)), yi = Int(floor(y))
        let tx = Float(x - floor(x)), ty = Float(y - floor(y))
        let sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
        let a = hash(xi, yi), b = hash(xi + 1, yi), c = hash(xi, yi + 1), d = hash(xi + 1, yi + 1)
        return (a * (1 - sx) + b * sx) * (1 - sy) + (c * (1 - sx) + d * sx) * sy
    }
    static func fbm(_ x: Double, _ y: Double) -> Float {
        valueNoise(x, y) * 0.6 + valueNoise(x * 2.1 + 17, y * 2.1 + 5) * 0.3 + valueNoise(x * 4.3 + 3, y * 4.3 + 11) * 0.1
    }
    private static func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Float {
        let t = max(0, min(1, (x - a) / (b - a)))
        return Float(t * t * (3 - 2 * t))
    }
    private static func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * max(0, min(1, t)) }

    // MARK: Grid

    private static func buildGrid() -> Grid {
        let nx = Int(((MapGeo.lonMax - MapGeo.lonMin) / step).rounded()) + 1
        let nz = Int(((MapGeo.latMax - MapGeo.latMin) / step).rounded()) + 1
        var heights = [Float](repeating: 0, count: nx * nz)
        var colors = [SIMD3<Float>](repeating: .zero, count: nx * nz)

        let sand = SIMD3<Float>(0.92, 0.79, 0.54)
        let rock = SIMD3<Float>(0.72, 0.52, 0.34)
        let peak = SIMD3<Float>(0.58, 0.41, 0.28)
        let green = SIMD3<Float>(0.40, 0.62, 0.29)
        let beach = SIMD3<Float>(0.97, 0.89, 0.68)
        let seabed = SIMD3<Float>(0.18, 0.42, 0.56)
        let deep = SIMD3<Float>(0.10, 0.26, 0.45)

        for j in 0..<nz {
            for i in 0..<nx {
                let lon = MapGeo.lonMin + Double(i) * step
                let lat = MapGeo.latMax - Double(j) * step
                let p = LL(lon, lat)
                let k = j * nx + i
                let n = fbm(lon * 2.3, lat * 2.3)

                let inMed = MapGeo.inside(p, MapGeo.mediterranean)
                let inRed = lon > 32.2 && MapGeo.inside(p, MapGeo.redSea)
                let dMed = lat > 30.3 ? MapGeo.distance(p, toLine: Array(MapGeo.mediterranean.dropLast(1))) : 9
                let dRed = lon > 31.3 ? MapGeo.distance(p, toPolygonEdge: MapGeo.redSea) : 9
                let dCoast = min(dMed, dRed)

                if inMed || inRed {
                    heights[k] = -0.07 - 0.07 * smoothstep(0, 0.7, dCoast)
                    colors[k] = mix(seabed, deep, smoothstep(0, 0.8, dCoast))
                    continue
                }

                let dNile = MapGeo.distance(p, toLine: MapGeo.nile)
                let dBranch = min(MapGeo.distance(p, toLine: MapGeo.rosettaBranch), MapGeo.distance(p, toLine: MapGeo.damiettaBranch))
                let dNasser = MapGeo.distance(p, toLine: MapGeo.lakeNasser)
                let dCanal = MapGeo.distance(p, toLine: MapGeo.suezCanal)
                let dQarun = MapGeo.distance(p, toLine: MapGeo.lakeQarun)

                // Desert floor with dune ripples.
                var h = 0.03 + 0.03 * n + 0.008 * Float(sin(lon * 9 + lat * 4 + Double(n) * 3))
                var mountain: Float = 0

                // Red Sea Hills between the Nile and the coast.
                if dRed < 2.2 && lat < 30.0 && !(lon > 32.6 && lat > 27.7) {
                    let m = smoothstep(2.2, 0.35, dRed) * smoothstep(0.25, 1.1, dNile)
                    mountain = max(mountain, m * (0.16 + 0.2 * fbm(lon * 3.1 + 40, lat * 3.1)))
                }
                // Southern Sinai massif (Mount Sinai, Gebel Katherina).
                if lon > 32.6 && lat > 27.7 && lat < 30.2 && lon < 34.95 {
                    let m = smoothstep(29.9, 28.6, lat)
                    mountain = max(mountain, m * (0.2 + 0.18 * fbm(lon * 3.4 + 7, lat * 3.4 + 2)))
                }
                // Mountains of Arabia beyond the Gulf of Aqaba.
                if lon > 34.85 && lat > 27.6 {
                    mountain = max(mountain, 0.18 + 0.12 * fbm(lon * 3 + 9, lat * 3))
                }
                // Limestone plateau west of the valley.
                if dNile < 0.9 && lat < 30.0 && lat > 24.2 {
                    h += 0.05 * smoothstep(0.12, 0.45, dNile) * (1 - smoothstep(0.45, 0.9, dNile)) + 0.02
                }
                h += mountain

                // Valleys and lakes are carved flat.
                let wet = min(dNile - 0.03, dBranch - 0.02, dNasser - 0.13, dCanal - 0.01, dQarun - 0.05)
                let f = smoothstep(0.06, 0.28, wet)
                h = valleyY + (h - valleyY) * f

                let inDelta = MapGeo.inside(p, MapGeo.delta)
                var oasis: Float = 0
                for o in MapGeo.oases {
                    let d = simd_length((p - o.c) / o.r)
                    oasis = max(oasis, smoothstep(1.0, 0.55, d))
                }
                if inDelta { h = valleyY + 0.006 * n }
                if oasis > 0 { h = h * (1 - oasis) + 0.016 * oasis }
                // Low, flat coastal strip.
                if lat > 30.7 { h = min(h, 0.018 + 0.02 * n) }
                h = max(h, 0.008)
                heights[k] = h

                // Colour.
                var c = sand * (0.93 + 0.12 * n)
                c = mix(c, rock, mountain / 0.18)
                c = mix(c, peak, (mountain - 0.22) / 0.12)
                let fertile = (dNile < 0.11 && lat > 24.05) || dBranch < 0.1 || inDelta
                if fertile { c = green * (0.9 + 0.2 * n) }
                if oasis > 0 { c = mix(c, green * (0.95 + 0.1 * n), oasis) }
                if dCoast < 0.07 && !fertile { c = beach }
                colors[k] = c
            }
        }
        return Grid(nx: nx, nz: nz, heights: heights, colors: colors)
    }

    // MARK: Board

    private static var cachedBoard: SCNNode?

    /// A fresh clone of the whole static board (shares geometry with the cached original).
    static func board() -> SCNNode {
        if let b = cachedBoard { return b.clone() }
        let b = buildBoard()
        cachedBoard = b
        return b.clone()
    }

    private static func xz(_ lon: Double, _ lat: Double) -> SIMD2<Float> { MapGeo.project(lat: lat, lon: lon) }

    private static func buildBoard() -> SCNNode {
        let root = SCNNode()
        root.addChildNode(terrainNode())
        root.addChildNode(waterNode())
        root.addChildNode(riversNode())
        root.addChildNode(frameNode())
        root.addChildNode(labelsNode())
        root.addChildNode(landmarksNode())
        root.addChildNode(compassNode())
        return root
    }

    private static func terrainNode() -> SCNNode {
        let g = grid
        var pos: [Float] = []
        var col: [Float] = []
        pos.reserveCapacity((g.nx - 1) * (g.nz - 1) * 18)
        col.reserveCapacity((g.nx - 1) * (g.nz - 1) * 18)
        func vtx(_ i: Int, _ j: Int) {
            let lon = MapGeo.lonMin + Double(i) * step
            let lat = MapGeo.latMax - Double(j) * step
            let p = xz(lon, lat)
            let k = g.index(i, j)
            pos += [p.x, g.heights[k], p.y]
            let c = g.colors[k]
            col += [c.x, c.y, c.z]
        }
        for j in 0..<(g.nz - 1) {
            for i in 0..<(g.nx - 1) {
                // Counter-clockwise seen from above (normal up).
                vtx(i, j); vtx(i, j + 1); vtx(i + 1, j)
                vtx(i + 1, j); vtx(i, j + 1); vtx(i + 1, j + 1)
            }
        }
        let geo = K.flatMesh(positions: pos, colors: col)
        let m = SCNMaterial()
        m.diffuse.contents = NSColor.white
        m.lightingModel = .lambert
        geo.materials = [m]
        let n = SCNNode(geometry: geo)
        n.name = "terrain"
        return n
    }

    private static func waterNode() -> SCNNode {
        let w = CGFloat(MapGeo.boardHalfWidth * 2), d = CGFloat(MapGeo.boardHalfDepth * 2)
        let plane = SCNBox(width: w, height: 0.01, length: d, chamferRadius: 0)
        let m = SCNMaterial()
        m.diffuse.contents = K.rgb(0.22, 0.56, 0.80)
        m.transparency = 0.82
        m.lightingModel = .blinn
        m.specular.contents = K.rgb(0.6, 0.7, 0.8)
        m.shininess = 0.4
        m.writesToDepthBuffer = true
        plane.materials = [m]
        let n = SCNNode(geometry: plane)
        n.position = SCNVector3(0, -0.005, 0)
        n.renderingOrder = 2
        return n
    }

    private static func line(_ ll: [LL]) -> [SIMD2<Float>] { ll.map { MapGeo.project($0) } }

    private static func riversNode() -> SCNNode {
        var pos: [Float] = []
        let riverW: Float = 0.05
        // Lake Nasser: interpolate widths along the smoothed line.
        let nasser = K.smooth(line(MapGeo.lakeNasser), steps: 4)
        let nasserW: [Float] = (0..<nasser.count).map { i in
            let t = Float(i) / Float(max(1, nasser.count - 1)) * Float(MapGeo.lakeNasserWidths.count - 1)
            let a = Int(t), b = min(a + 1, MapGeo.lakeNasserWidths.count - 1)
            return MapGeo.lakeNasserWidths[a] + (MapGeo.lakeNasserWidths[b] - MapGeo.lakeNasserWidths[a]) * (t - Float(a))
        }
        pos += K.ribbon(nasser, widths: nasserW, y: riverY - 0.002)
        let nile = K.smooth(line(MapGeo.nile), steps: 4)
        pos += K.ribbon(nile, widths: [riverW], y: riverY)
        for b in [MapGeo.rosettaBranch, MapGeo.damiettaBranch] {
            let s = K.smooth(line(b), steps: 4)
            let ws = (0..<s.count).map { i in riverW * (1 - 0.35 * Float(i) / Float(max(1, s.count - 1))) }
            pos += K.ribbon(s, widths: ws, y: riverY)
        }
        pos += K.ribbon(K.smooth(line(MapGeo.suezCanal), steps: 3), widths: [0.03], y: riverY)
        pos += K.ribbon(K.smooth(line(MapGeo.lakeQarun), steps: 3), widths: [0.075], y: riverY)
        let geo = K.flatMesh(positions: pos)
        let m = SCNMaterial()
        m.diffuse.contents = K.rgb(0.20, 0.55, 0.85)
        m.emission.contents = K.rgb(0.05, 0.12, 0.2)
        m.lightingModel = .lambert
        m.isDoubleSided = true
        geo.materials = [m]
        let n = SCNNode(geometry: geo)
        n.name = "rivers"
        return n
    }

    private static func frameNode() -> SCNNode {
        let root = SCNNode()
        let hw = CGFloat(MapGeo.boardHalfWidth), hd = CGFloat(MapGeo.boardHalfDepth)
        let t: CGFloat = 0.28
        let wood: UInt32 = 0x6B4423, woodLight: UInt32 = 0x8A5A2E, brass: UInt32 = 0xC9A24A
        K.box(root, w: hw * 2 + 0.2, h: 0.3, l: hd * 2 + 0.2, hex: 0x4A2E17, y: -0.42)
        // Rails.
        K.box(root, w: hw * 2 + t * 2, h: 0.5, l: t, hex: wood, y: -0.36, z: -hd - t / 2)
        K.box(root, w: hw * 2 + t * 2, h: 0.5, l: t, hex: wood, y: -0.36, z: hd + t / 2)
        K.box(root, w: t, h: 0.5, l: hd * 2, hex: wood, x: -hw - t / 2, y: -0.36)
        K.box(root, w: t, h: 0.5, l: hd * 2, hex: wood, x: hw + t / 2, y: -0.36)
        // Lighter top trim and brass corners.
        K.box(root, w: hw * 2 + t * 2 + 0.04, h: 0.04, l: 0.1, hex: woodLight, y: 0.14, z: -hd - t + 0.05)
        K.box(root, w: hw * 2 + t * 2 + 0.04, h: 0.04, l: 0.1, hex: woodLight, y: 0.14, z: hd + t - 0.05)
        K.box(root, w: 0.1, h: 0.04, l: hd * 2 + t * 2, hex: woodLight, x: -hw - t + 0.05, y: 0.14)
        K.box(root, w: 0.1, h: 0.04, l: hd * 2 + t * 2, hex: woodLight, x: hw + t - 0.05, y: 0.14)
        for sx: CGFloat in [-1, 1] { for sz: CGFloat in [-1, 1] {
            K.box(root, w: t + 0.06, h: 0.06, l: t + 0.06, hex: brass, x: sx * (hw + t / 2), y: 0.14, z: sz * (hd + t / 2))
        } }
        // The table it stands on.
        let table = SCNBox(width: 60, height: 0.2, length: 60, chamferRadius: 0)
        root.addChildNode(K.node(table, K.material(0x2E1E12), 0, -0.68, 0))
        // Title cartouche on the front rail.
        let title = K.textPlane("EGYPT", height: 0.2, color: K.color(0xF3E6C4), fontSize: 44)
        title.position = SCNVector3(0, -0.15, hd + t + 0.005)
        root.addChildNode(title)
        return K.flattened(root, name: "frame")
    }

    private static func flatLabel(_ text: String, at ll: LL, height: CGFloat, angle: Float = 0, y: Float = 0.05,
                                  color: NSColor = K.rgb(0.17, 0.11, 0.05, 0.6), italic: Bool = false) -> SCNNode {
        let t = K.textPlane(text, height: height, color: color, fontSize: 44, weight: italic ? .semibold : .heavy)
        t.eulerAngles.x = -.pi / 2
        t.renderingOrder = 30
        let holder = SCNNode()
        holder.addChildNode(t)
        let p = MapGeo.project(ll)
        holder.position = SCNVector3(CGFloat(p.x), CGFloat(y), CGFloat(p.y))
        holder.eulerAngles.y = CGFloat(angle)
        return holder
    }

    private static func labelsNode() -> SCNNode {
        let root = SCNNode()
        let sea = K.rgb(0.9, 0.96, 1.0, 0.85)
        root.addChildNode(flatLabel("Mediterranean Sea", at: LL(31.3, 31.9), height: 0.24, y: 0.02, color: sea))
        root.addChildNode(flatLabel("Red Sea", at: LL(35.0, 24.9), height: 0.22, angle: 1.05, y: 0.02, color: sea))
        root.addChildNode(flatLabel("Gulf of Suez", at: LL(32.95, 28.75), height: 0.09, angle: 0.95, y: 0.02, color: sea))
        root.addChildNode(flatLabel("Western Desert", at: LL(29.7, 26.8), height: 0.22, y: 0.12))
        root.addChildNode(flatLabel("Eastern Desert", at: LL(33.35, 26.7), height: 0.17, angle: 0.95, y: 0.48))
        root.addChildNode(flatLabel("Sinai", at: LL(33.75, 30.1), height: 0.2, y: 0.14))
        root.addChildNode(flatLabel("Nile Delta", at: LL(31.05, 30.85), height: 0.11, y: 0.05))
        root.addChildNode(flatLabel("Faiyum", at: LL(30.55, 29.12), height: 0.08, y: 0.06))
        root.addChildNode(flatLabel("Lake Nasser", at: LL(32.0, 23.05), height: 0.1, angle: -0.5, y: 0.06))
        root.addChildNode(flatLabel("River Nile", at: LL(30.6, 27.6), height: 0.11, angle: 1.25, y: 0.1, color: K.rgb(0.12, 0.3, 0.55, 0.8)))
        root.addChildNode(flatLabel("Kharga Oasis", at: LL(30.05, 25.1), height: 0.08, angle: 1.4, y: 0.06))
        root.addChildNode(flatLabel("Dakhla Oasis", at: LL(29.0, 25.82), height: 0.08, y: 0.06))
        // Cities: a dot and a name.
        for c in MapGeo.cities {
            let p = MapGeo.project(c.ll)
            let h = height(lon: c.ll.x, lat: c.ll.y)
            K.cylinder(root, r: 0.03, h: 0.02, hex: 0x2B1D0E, segments: 8, x: CGFloat(p.x), y: CGFloat(h + 0.012), z: CGFloat(p.y))
            let l = flatLabel(c.name, at: LL(c.ll.x + 0.33, c.ll.y - 0.05), height: 0.085, y: h + 0.06)
            root.addChildNode(l)
        }
        return root
    }

    private static func landmarksNode() -> SCNNode {
        let root = SCNNode()
        func at(_ ll: LL) -> (CGFloat, CGFloat, CGFloat) {
            let p = MapGeo.project(ll)
            return (CGFloat(p.x), CGFloat(height(lon: ll.x, lat: ll.y)), CGFloat(p.y))
        }
        // Pyramids of Giza.
        let (gx, gy, gz) = at(LL(MapGeo.giza.x - 0.09, MapGeo.giza.y - 0.02))
        K.pyramid(root, base: 0.16, h: 0.14, hex: 0xE9C47A, x: gx, y: gy, z: gz)
        K.pyramid(root, base: 0.14, h: 0.125, hex: 0xE2BB6E, x: gx - 0.1, y: gy, z: gz + 0.09)
        K.pyramid(root, base: 0.08, h: 0.07, hex: 0xD8B066, x: gx - 0.17, y: gy, z: gz + 0.17)
        // Obelisk and pylon at Luxor (Karnak).
        let (lx, ly, lz) = at(LL(32.72, 25.74))
        K.box(root, w: 0.025, h: 0.16, l: 0.025, hex: 0xD99A6C, x: lx, y: ly, z: lz)
        K.pyramid(root, base: 0.026, h: 0.025, hex: 0xD9A441, x: lx, y: ly + 0.16, z: lz)
        K.box(root, w: 0.07, h: 0.07, l: 0.03, hex: 0xE2C893, x: lx + 0.07, y: ly, z: lz)
        K.box(root, w: 0.07, h: 0.07, l: 0.03, hex: 0xE2C893, x: lx + 0.16, y: ly, z: lz)
        // Lighthouse of Alexandria (the Pharos), out on its island.
        let (ax, _, az) = at(LL(29.86, 31.24))
        K.box(root, w: 0.07, h: 0.1, l: 0.07, hex: 0xEDE3CF, x: ax, y: 0.0, z: az)
        K.box(root, w: 0.05, h: 0.08, l: 0.05, hex: 0xEDE3CF, x: ax, y: 0.1, z: az)
        K.cylinder(root, r: 0.02, h: 0.05, hex: 0xEDE3CF, segments: 8, x: ax, y: 0.18, z: az)
        K.sphere(root, r: 0.018, hex: 0xFFC94A, segments: 6, x: ax, y: 0.245, z: az, emission: 1)
        // Abu Simbel's rock-cut facade.
        let (bx, by, bz) = at(LL(31.55, 22.36))
        K.box(root, w: 0.13, h: 0.07, l: 0.05, hex: 0xD8A86A, x: bx, y: by, z: bz)
        for i in 0..<4 {
            K.box(root, w: 0.02, h: 0.045, l: 0.02, hex: 0xB8864E, x: bx - 0.045 + CGFloat(i) * 0.03, y: by, z: bz + 0.035)
        }
        // A felucca sailing near Kom Ombo.
        let (fx, _, fz) = at(LL(32.92, 24.6))
        K.box(root, w: 0.025, h: 0.015, l: 0.08, hex: 0x6B4423, x: fx, y: CGFloat(riverY), z: fz)
        K.cylinder(root, r: 0.003, h: 0.09, hex: 0x4F3219, segments: 4, x: fx, y: CGFloat(riverY) + 0.015, z: fz)
        let sail = K.pyramid(root, base: 0.06, h: 0.09, hex: 0xF7F0DE, x: fx, y: CGFloat(riverY) + 0.02, z: fz + 0.005)
        sail.scale = SCNVector3(0.15, 1, 1)
        // Palms in the oases and along the valley.
        for ll in [LL(30.62, 29.25), LL(30.55, 25.4), LL(30.5, 25.2), LL(29.0, 25.55), LL(28.85, 25.5), LL(28.9, 28.35),
                   LL(31.0, 27.5), LL(32.6, 25.5), LL(30.9, 30.6)] {
            let (x, y, z) = at(ll)
            K.cylinder(root, r: 0.006, h: 0.05, hex: 0x7A5330, segments: 4, x: x, y: y, z: z)
            K.cone(root, bottom: 0.03, top: 0.0, h: 0.035, hex: 0x3F8F4F, segments: 6, x: x, y: y + 0.045, z: z)
        }
        return K.flattened(root, name: "landmarks")
    }

    private static func compassNode() -> SCNNode {
        let root = SCNNode()
        K.cylinder(root, r: 0.42, h: 0.02, hex: 0xF3E6C4, segments: 24)
        K.cylinder(root, r: 0.44, h: 0.015, hex: 0x6B4423, segments: 24)
        let path = NSBezierPath()
        let pts = 16
        for i in 0..<pts {
            let a = CGFloat(i) / CGFloat(pts) * .pi * 2 + .pi / 2
            let r: CGFloat = i % 4 == 0 ? 0.36 : (i % 2 == 0 ? 0.2 : 0.07)
            let p = NSPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { path.move(to: p) } else { path.line(to: p) }
        }
        path.close()
        let star = SCNShape(path: path, extrusionDepth: 0.02)
        star.chamferRadius = 0
        star.materials = [K.material(0xD9A441)]
        let sn = SCNNode(geometry: star)
        sn.eulerAngles.x = -.pi / 2
        sn.position.y = 0.035
        root.addChildNode(sn)
        // North point in red.
        let north = NSBezierPath()
        north.move(to: NSPoint(x: -0.06, y: 0.06)); north.line(to: NSPoint(x: 0, y: 0.36)); north.line(to: NSPoint(x: 0.06, y: 0.06)); north.close()
        let ns = SCNShape(path: north, extrusionDepth: 0.025)
        ns.materials = [K.material(0xB5452C)]
        let nn = SCNNode(geometry: ns)
        nn.eulerAngles.x = -.pi / 2
        nn.position.y = 0.04
        root.addChildNode(nn)
        let n = K.textPlane("N", height: 0.14, color: K.color(0x2B1D0E), fontSize: 44)
        n.eulerAngles.x = -.pi / 2
        n.position = SCNVector3(0, 0.06, -0.5)
        root.addChildNode(n)
        let p = MapGeo.project(lat: 22.35, lon: 29.25)
        root.position = SCNVector3(CGFloat(p.x), CGFloat(height(lon: 29.25, lat: 22.35)), CGFloat(p.y))
        return K.flattened(root, name: "compass")
    }
}
