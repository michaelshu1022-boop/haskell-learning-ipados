import SceneKit
import UIKit

enum DeviceNode {
    static let prefix = "device:"

    static func name(for id: String) -> String { prefix + id }

    static func id(from node: SCNNode?) -> String? {
        var current = node
        while let item = current {
            if let name = item.name, name.hasPrefix(prefix) {
                return String(name.dropFirst(prefix.count))
            }
            current = item.parent
        }
        return nil
    }
}

enum Mesh {
    static func material(
        _ color: UIColor,
        roughness: CGFloat = 0.62,
        metalness: CGFloat = 0.02,
        emission: UIColor? = nil,
        transparent: CGFloat = 1
    ) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.roughness.contents = roughness
        material.metalness.contents = metalness
        material.transparency = transparent
        if let emission {
            material.emission.contents = emission
        }
        material.isDoubleSided = transparent < 0.999
        return material
    }

    static func box(
        _ w: CGFloat, _ h: CGFloat, _ l: CGFloat,
        color: UIColor,
        chamfer: CGFloat = 0.02,
        roughness: CGFloat = 0.62,
        metalness: CGFloat = 0.02
    ) -> SCNNode {
        let geometry = SCNBox(width: w, height: h, length: l, chamferRadius: chamfer)
        geometry.materials = [material(color, roughness: roughness, metalness: metalness)]
        let node = SCNNode(geometry: geometry)
        node.castsShadow = true
        return node
    }

    static func cylinder(
        radius: CGFloat, height: CGFloat,
        color: UIColor,
        roughness: CGFloat = 0.5,
        metalness: CGFloat = 0.04
    ) -> SCNNode {
        let geometry = SCNCylinder(radius: radius, height: height)
        geometry.materials = [material(color, roughness: roughness, metalness: metalness)]
        let node = SCNNode(geometry: geometry)
        node.castsShadow = true
        return node
    }

    static func sphere(radius: CGFloat, color: UIColor) -> SCNNode {
        let geometry = SCNSphere(radius: radius)
        geometry.materials = [material(color, roughness: 0.28, metalness: 0.05)]
        let node = SCNNode(geometry: geometry)
        node.castsShadow = true
        return node
    }

    static func place(_ node: SCNNode, x: Float, y: Float, z: Float) -> SCNNode {
        node.position = SCNVector3(x, y, z)
        return node
    }
}

final class DeviceNodeIndex {
    var roots: [String: SCNNode] = [:]
    var roomLights: [String: SCNLight] = [:]
    var curtainLeft: [String: SCNNode] = [:]
    var curtainRight: [String: SCNNode] = [:]
    var fans: [String: SCNNode] = [:]
    var screens: [String: SCNNode] = [:]
    var glows: [String: SCNNode] = [:]
    var vacuum: SCNNode?
    var selectionRing: SCNNode?
}
