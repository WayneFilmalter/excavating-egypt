import Foundation

// PLACEHOLDER: replaced by researched content.
extension SiteContent {
    static let site02 = SiteBundle(
        site: SiteSpec(
            id: "meidum", index: 2, name: "Meidum", ancientName: nil, modernLocation: "Egypt",
            latitude: 26.0, longitude: 32.0, terrain: .desertSand, hazard: .none, era: "",
            intro: "Placeholder.", journal: "Placeholder.", facts: [],
            headlineArtifactID: "meidum_placeholder"),
        artifacts: [
            ArtifactSpec(
                id: "meidum_placeholder", name: "Placeholder Find", siteID: "meidum", isHeadline: true,
                shape: .stele, size: .small, material: "", period: "", dynasty: "", dateText: "",
                discovery: "", currentLocation: "", summary: "Placeholder.", facts: [], inscription: nil,
                catalogueQuestions: [], colorHex: 0xC8B28A, accentHex: 0x7A5A2E),
        ])
}
