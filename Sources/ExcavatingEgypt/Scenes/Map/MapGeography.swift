import Foundation
import simd

/// Real geography of Egypt for the tabletop map, in degrees (longitude, latitude),
/// and the simple equirectangular projection onto the board.
///
/// Board axes: x east, z south (so north is away from the viewer), y up. One unit = one degree of
/// latitude; longitude is scaled by cos(27°) so the country keeps its true proportions.
enum MapGeo {
    static let lonMin = 28.5, lonMax = 35.5, latMin = 21.5, latMax = 32.0
    static let lonCenter = 32.0, latCenter = 26.75
    static let xScale = Float(cos(27.0 * Double.pi / 180))

    typealias LL = SIMD2<Double>   // (lon, lat)

    static func project(lat: Double, lon: Double) -> SIMD2<Float> {
        SIMD2(Float(lon - lonCenter) * xScale, -Float(lat - latCenter))
    }
    static func project(_ p: LL) -> SIMD2<Float> { project(lat: p.y, lon: p.x) }

    static var boardHalfWidth: Float { Float(lonMax - lonCenter) * xScale }
    static var boardHalfDepth: Float { Float(latMax - latCenter) }

    // MARK: Rivers and lakes (lon, lat), south to north

    /// Lake Nasser (with Lake Nubia beyond the border) from the south end to the High Dam.
    static let lakeNasser: [LL] = [
        LL(30.98, 21.5), LL(31.33, 21.8), LL(31.45, 22.08), LL(31.63, 22.34), LL(31.93, 22.55),
        LL(32.25, 22.72), LL(32.55, 22.80), LL(32.74, 23.10), LL(32.88, 23.40), LL(32.85, 23.70), LL(32.88, 23.97),
    ]
    /// Width (degrees) of Lake Nasser at each point above.
    static let lakeNasserWidths: [Float] = [0.07, 0.10, 0.14, 0.18, 0.2, 0.22, 0.24, 0.24, 0.2, 0.16, 0.08]

    /// The Nile from the High Dam to the head of the Delta.
    static let nile: [LL] = [
        LL(32.88, 23.97), LL(32.89, 24.09),            // Aswan
        LL(32.93, 24.47),                              // Kom Ombo
        LL(32.88, 24.98),                              // Edfu
        LL(32.75, 25.13), LL(32.55, 25.29),            // Esna
        LL(32.54, 25.55), LL(32.64, 25.69),            // Luxor
        LL(32.76, 25.91),                              // Qus
        LL(32.72, 26.16),                              // Qena (top of the bend)
        LL(32.45, 26.12), LL(32.24, 26.05),            // Nag Hammadi
        LL(32.05, 26.20), LL(31.89, 26.34),            // Girga, near Abydos
        LL(31.69, 26.56),                              // Sohag
        LL(31.50, 26.77),                              // Tahta
        LL(31.18, 27.18),                              // Asyut
        LL(30.97, 27.31), LL(30.88, 27.65),            // Amarna
        LL(30.84, 27.90), LL(30.75, 28.10),            // Minya
        LL(30.84, 28.65),                              // Maghagha
        LL(31.10, 29.07),                              // Beni Suef
        LL(31.22, 29.45), LL(31.30, 29.85),            // Helwan
        LL(31.24, 30.04),                              // Cairo
        LL(31.13, 30.19),                              // Delta apex at El-Qanatir
    ]

    static let rosettaBranch: [LL] = [
        LL(31.13, 30.19), LL(30.95, 30.40), LL(30.82, 30.83), LL(30.66, 31.00), LL(30.64, 31.13), LL(30.42, 31.40), LL(30.37, 31.47),
    ]
    static let damiettaBranch: [LL] = [
        LL(31.13, 30.19), LL(31.18, 30.47), LL(31.24, 30.71), LL(31.38, 31.04), LL(31.60, 31.25), LL(31.81, 31.42), LL(31.84, 31.52),
    ]
    static let suezCanal: [LL] = [
        LL(32.55, 29.95), LL(32.50, 30.15), LL(32.40, 30.35), LL(32.33, 30.45), LL(32.27, 30.60), LL(32.31, 30.90), LL(32.30, 31.27),
    ]
    /// Birket Qarun, the lake of the Faiyum.
    static let lakeQarun: [LL] = [LL(30.42, 29.47), LL(30.6, 29.50), LL(30.8, 29.46), LL(30.86, 29.44)]

    // MARK: Seas (closed polygons, lon/lat)

    static let mediterranean: [LL] = [
        LL(28.0, 31.0), LL(28.5, 30.98), LL(28.95, 30.84), LL(29.3, 30.92), LL(29.6, 31.05), LL(29.9, 31.2),
        LL(30.07, 31.32), LL(30.37, 31.47), LL(30.7, 31.48), LL(31.09, 31.6), LL(31.4, 31.57), LL(31.84, 31.52),
        LL(32.05, 31.38), LL(32.3, 31.27), LL(32.7, 31.05), LL(33.2, 31.1), LL(33.8, 31.13), LL(34.24, 31.29),
        LL(34.45, 31.5), LL(34.55, 31.67), LL(34.7, 32.0), LL(34.82, 32.4), LL(28.0, 32.4),
    ]

    static let redSea: [LL] = [
        // Gulf of Suez, west shore going south.
        LL(32.55, 29.97), LL(32.35, 29.6), LL(32.65, 29.12), LL(33.08, 28.36), LL(33.55, 27.8),
        // Red Sea, Egyptian shore.
        LL(33.82, 27.25), LL(33.94, 26.73), LL(34.28, 26.1), LL(34.6, 25.55), LL(34.89, 25.07),
        LL(35.2, 24.5), LL(35.48, 23.95), LL(35.65, 23.6), LL(36.5, 22.5), LL(37.0, 21.0), LL(38.0, 21.0),
        // Arabian shore (mostly off the board) up to the Gulf of Aqaba.
        LL(38.0, 25.0), LL(36.2, 26.5), LL(35.4, 27.45), LL(34.75, 28.05),
        // Gulf of Aqaba, east shore north, west shore south.
        LL(34.83, 28.6), LL(34.94, 29.29), LL(35.0, 29.53), LL(34.9, 29.49), LL(34.65, 28.97), LL(34.51, 28.5),
        LL(34.43, 28.1), LL(34.33, 27.91),
        // Ras Muhammad, then the Sinai shore of the Gulf of Suez going north.
        LL(34.25, 27.73), LL(33.9, 27.95), LL(33.62, 28.24), LL(33.1, 29.03), LL(32.71, 29.59), LL(32.57, 29.95),
    ]

    // MARK: Green land

    static let delta: [LL] = [
        LL(31.15, 30.08), LL(30.6, 30.45), LL(30.2, 30.95), LL(30.05, 31.3), LL(30.4, 31.5), LL(31.0, 31.6),
        LL(31.6, 31.55), LL(32.0, 31.4), LL(32.15, 31.05), LL(31.85, 30.6), LL(31.4, 30.25),
    ]
    /// Oases and the Faiyum: centre (lon, lat) and radii (lon, lat).
    static let oases: [(c: LL, r: LL)] = [
        (LL(30.78, 29.30), LL(0.32, 0.22)),   // Faiyum
        (LL(30.55, 25.30), LL(0.14, 0.45)),   // Kharga
        (LL(29.00, 25.55), LL(0.32, 0.14)),   // Dakhla
        (LL(28.90, 28.35), LL(0.14, 0.12)),   // Bahariya
    ]

    // MARK: Labels and landmarks

    struct Place { let name: String; let ll: LL }
    static let cities: [Place] = [
        Place(name: "Cairo", ll: LL(31.24, 30.04)),
        Place(name: "Alexandria", ll: LL(29.92, 31.20)),
        Place(name: "Luxor", ll: LL(32.64, 25.69)),
        Place(name: "Aswan", ll: LL(32.90, 24.09)),
        Place(name: "Asyut", ll: LL(31.18, 27.18)),
    ]
    static let giza = LL(31.13, 29.98)

    // MARK: Geometry helpers

    static func inside(_ p: LL, _ poly: [LL]) -> Bool {
        var c = false
        var j = poly.count - 1
        for i in 0..<poly.count {
            let a = poly[i], b = poly[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { c.toggle() }
            j = i
        }
        return c
    }

    /// Distance (degrees, longitude corrected) from p to a polyline, and the width-weighted margin.
    static func distance(_ p: LL, toLine line: [LL]) -> Double {
        var best = Double.greatestFiniteMagnitude
        let k = Double(xScale)
        for i in 0..<(line.count - 1) {
            let a = SIMD2(line[i].x * k, line[i].y), b = SIMD2(line[i + 1].x * k, line[i + 1].y)
            let q = SIMD2(p.x * k, p.y)
            let ab = b - a
            let t = max(0, min(1, simd_dot(q - a, ab) / max(simd_length_squared(ab), 1e-9)))
            best = min(best, simd_distance(q, a + ab * t))
        }
        return best
    }

    static func distance(_ p: LL, toPolygonEdge poly: [LL]) -> Double {
        distance(p, toLine: poly + [poly[0]])
    }
}
