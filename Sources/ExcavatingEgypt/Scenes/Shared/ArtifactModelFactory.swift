import SceneKit
import GameCore

/// Builds the cartoon 3D model for an artifact from its shape and colours. Used by the dig, the tent and the museum.
enum ArtifactModelFactory {

    /// A model that fits inside a 1 x 1 x 1 box, standing on y = 0 and centred on x/z, facing +z.
    /// `lyingFlat` lays it on its back as found in the ground. `condition` (0.25...1) adds visible wear.
    static func node(for spec: ArtifactSpec, condition: Double = 1, lyingFlat: Bool = false) -> SCNNode {
        // PLACEHOLDER: replaced by real models.
        let box = SCNBox(width: 0.6, height: 0.8, length: 0.3, chamferRadius: 0.05)
        box.firstMaterial?.diffuse.contents = NSColor(red: CGFloat((spec.colorHex >> 16) & 0xFF) / 255,
                                                      green: CGFloat((spec.colorHex >> 8) & 0xFF) / 255,
                                                      blue: CGFloat(spec.colorHex & 0xFF) / 255, alpha: 1)
        let n = SCNNode(geometry: box)
        n.position.y = 0.4
        let root = SCNNode()
        root.addChildNode(n)
        return root
    }

    /// A small find (sherd, bead, scarab...), fitting inside a 0.3 box, resting on y = 0.
    static func minorFindNode(for spec: MinorFindSpec) -> SCNNode {
        // PLACEHOLDER: replaced by real models.
        let s = SCNSphere(radius: 0.1)
        s.firstMaterial?.diffuse.contents = NSColor.brown
        let n = SCNNode(geometry: s)
        n.position.y = 0.1
        let root = SCNNode()
        root.addChildNode(n)
        return root
    }
}
