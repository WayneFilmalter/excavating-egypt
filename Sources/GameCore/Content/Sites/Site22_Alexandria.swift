import Foundation

// PLACEHOLDER: replaced by researched content.
extension SiteContent {
    static let site22 = SiteBundle(
        site: SiteSpec(
            id: "alexandria", index: 22, name: "Alexandria", ancientName: nil, modernLocation: "Egypt",
            latitude: 26.0, longitude: 32.0, terrain: .desertSand, hazard: .none, era: "",
            intro: "Placeholder.", journal: "Placeholder.", facts: [],
            headlineArtifactID: "alexandria_placeholder"),
        artifacts: [
            ArtifactSpec(
                id: "alexandria_placeholder", name: "Placeholder Find", siteID: "alexandria", isHeadline: true,
                shape: .stele, size: .small, material: "", period: "", dynasty: "", dateText: "",
                discovery: "", currentLocation: "", summary: "Placeholder.", facts: [], inscription: nil,
                catalogueQuestions: [], colorHex: 0xC8B28A, accentHex: 0x7A5A2E),
        ])
}
