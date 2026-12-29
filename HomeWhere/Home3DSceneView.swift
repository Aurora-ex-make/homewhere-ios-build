import SwiftUI
import SceneKit
import UIKit

private func makeUnlitMaterial(_ color: UIColor) -> SCNMaterial {
    let m = SCNMaterial()
    m.diffuse.contents = color
    m.lightingModel = .constant
    m.isDoubleSided = true
    return m
}

private func addSceneBox(to root: SCNNode, x: Float, y: Float, z: Float, sx: CGFloat, sy: CGFloat, sz: CGFloat, color: UIColor) {
    let box = SCNBox(width: sx, height: sy, length: sz, chamferRadius: 0.01)
    box.materials = [makeUnlitMaterial(color)]
    let node = SCNNode(geometry: box)
    node.position = SCNVector3(x, y, z)
    root.addChildNode(node)
}

private func makeTextPlane(text: String, width: CGFloat, height: CGFloat, fontSize: CGFloat, bgHex: UInt32, textHex: UInt32, alpha: CGFloat) -> SCNNode {
    let size = CGSize(width: 360, height: 120)
    let renderer = UIGraphicsImageRenderer(size: size)
    let image = renderer.image { _ in
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 28)
        UIColor(hex: bgHex).withAlphaComponent(alpha).setFill()
        path.fill()
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key.font: UIFont.boldSystemFont(ofSize: fontSize),
            NSAttributedString.Key.foregroundColor: UIColor(hex: textHex)
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }
    let plane = SCNPlane(width: width, height: height)
    let mat = makeUnlitMaterial(UIColor.white)
    mat.diffuse.contents = image
    plane.materials = [mat]
    return SCNNode(geometry: plane)
}

struct Home3DSceneView: UIViewRepresentable {
    var items: [ItemRecord]
    var selectedId: Int64
    var onSelect: (Int64) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        let scene = SCNScene()
        scnView.scene = scene
        scnView.backgroundColor = UIColor(hex: 0xEDE7DC)
        scnView.autoenablesDefaultLighting = true
        scnView.allowsCameraControl = true
        scnView.defaultCameraController.interactionMode = .orbitTurntable
        scnView.defaultCameraController.inertiaEnabled = true

        addSceneBox(to: scene.rootNode, x: 0, y: -0.12, z: 0, sx: 12.6, sy: 0.2, sz: 9.6, color: UIColor(hex: 0xD9CFC0))

        for spec in ApartmentModel.rooms {
            let w = spec.maxX - spec.minX
            let d = spec.maxZ - spec.minZ
            let floorBox = SCNBox(width: CGFloat(w - 0.05), height: 0.06, length: CGFloat(d - 0.05), chamferRadius: 0.02)
            floorBox.materials = [makeUnlitMaterial(UIColor(hex: spec.floorColorHex))]
            let floorNode = SCNNode(geometry: floorBox)
            floorNode.position = SCNVector3(spec.centerX, 0, spec.centerZ)
            scene.rootNode.addChildNode(floorNode)

            let wallColor = UIColor(hex: 0xBBAE9E)
            addSceneBox(to: scene.rootNode, x: spec.centerX, y: 0.14, z: spec.minZ + 0.03, sx: CGFloat(w), sy: 0.26, sz: 0.06, color: wallColor)
            addSceneBox(to: scene.rootNode, x: spec.centerX, y: 0.14, z: spec.maxZ - 0.03, sx: CGFloat(w), sy: 0.26, sz: 0.06, color: wallColor)
            addSceneBox(to: scene.rootNode, x: spec.minX + 0.03, y: 0.14, z: spec.centerZ, sx: 0.06, sy: 0.26, sz: CGFloat(d), color: wallColor)
            addSceneBox(to: scene.rootNode, x: spec.maxX - 0.03, y: 0.14, z: spec.centerZ, sx: 0.06, sy: 0.26, sz: CGFloat(d), color: wallColor)

            for fa in spec.anchors {
                let ax = spec.minX + w * fa.relX
                let az = spec.minZ + d * fa.relZ
                addSceneBox(to: scene.rootNode, x: ax, y: 0.11, z: az, sx: 0.44, sy: 0.18, sz: 0.44, color: UIColor(hex: 0xD3C7B6))
            }

            let labelNode = makeTextPlane(text: spec.room.displayName, width: 1.5, height: 0.52, fontSize: 38, bgHex: 0xFFFFFF, textHex: 0x4E3E38, alpha: 0.88)
            labelNode.position = SCNVector3(spec.centerX, 0.045, spec.centerZ)
            labelNode.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
            scene.rootNode.addChildNode(labelNode)
        }

        let target = SCNNode()
        target.position = SCNVector3(0, 0, 0.4)
        scene.rootNode.addChildNode(target)

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 45
        cameraNode.position = SCNVector3(11, 15, 13)
        let look = SCNLookAtConstraint(target: target)
        look.isGimbalLockEnabled = true
        cameraNode.constraints = [look]
        scene.rootNode.addChildNode(cameraNode)
        scnView.pointOfView = cameraNode

        let markersRoot = SCNNode()
        markersRoot.name = "markersRoot"
        scene.rootNode.addChildNode(markersRoot)
        context.coordinator.markersRoot = markersRoot
        context.coordinator.scnView = scnView

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        scnView.addGestureRecognizer(tap)

        context.coordinator.rebuildMarkers(items: items, selectedId: selectedId)
        return scnView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.rebuildMarkers(items: items, selectedId: selectedId)
    }

    final class Coordinator {
        var parent: Home3DSceneView
        var markersRoot: SCNNode?
        weak var scnView: SCNView?
        var lastFingerprint: String = ""

        init(_ parent: Home3DSceneView) { self.parent = parent }

        func rebuildMarkers(items: [ItemRecord], selectedId: Int64) {
            let fingerprint = items.map { "\($0.id):\($0.anchorX),\($0.anchorY),\($0.anchorZ),\($0.lockedInModel)" }.joined(separator: "|") + "#\(selectedId)"
            guard lastFingerprint != fingerprint, let root = markersRoot else { return }
            lastFingerprint = fingerprint
            root.childNodes.forEach { $0.removeFromParentNode() }

            for it in items {
                let x = it.anchorX
                let y = max(Float(0.25), it.anchorY)
                let z = it.anchorZ

                let stem = SCNCylinder(radius: 0.035, height: CGFloat(y))
                stem.materials = [makeUnlitMaterial(UIColor(hex: 0x8D8378))]
                let stemNode = SCNNode(geometry: stem)
                stemNode.position = SCNVector3(x, y / 2, z)
                root.addChildNode(stemNode)

                let markerHex: UInt32 = it.id == selectedId ? 0xF2B705 : (it.lockedInModel ? 0xC9603B : 0x2E8B6E)
                let sz: CGFloat = it.id == selectedId ? 0.44 : 0.34
                let box = SCNBox(width: sz, height: sz, length: sz, chamferRadius: 0.05)
                box.materials = [makeUnlitMaterial(UIColor(hex: markerHex))]
                let markerNode = SCNNode(geometry: box)
                markerNode.name = "item_\(it.id)"
                markerNode.position = SCNVector3(x, y + 0.15, z)
                root.addChildNode(markerNode)

                let tag = makeTextPlane(text: it.name, width: 1.35, height: 0.5, fontSize: 34, bgHex: it.id == selectedId ? 0xFFF0C3 : 0xFFFFFF, textHex: 0x2B2623, alpha: 0.94)
                tag.name = "item_\(it.id)"
                tag.position = SCNVector3(x, y + 0.85, z)
                tag.constraints = [SCNBillboardConstraint()]
                root.addChildNode(tag)
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = scnView else { return }
            let point = gesture.location(in: view)
            let hits = view.hitTest(point, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all.rawValue])
            for hit in hits {
                var node: SCNNode? = hit.node
                while let n = node {
                    if let name = n.name, name.hasPrefix("item_"), let id = Int64(name.dropFirst(5)) {
                        parent.onSelect(id)
                        return
                    }
                    node = n.parent
                }
            }
        }
    }
}
