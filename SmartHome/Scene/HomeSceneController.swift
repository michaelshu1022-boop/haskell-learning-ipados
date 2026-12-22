import SceneKit
import UIKit

final class LayoutSCNView: SCNView {
    var onLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }
}

final class HomeSceneController: NSObject, SCNSceneRendererDelegate, UIGestureRecognizerDelegate {
    let view = LayoutSCNView()
    var onSelect: ((String?) -> Void)?
    var onUserOrbit: (() -> Void)?

    private let scene: SCNScene
    private let index: DeviceNodeIndex
    private let cameraNode = SCNNode()
    private var yaw: Float = 0.72
    private var pitch: Float = 0.92
    private var distance: Float = 16.2
    private var target = SCNVector3(0, 0.2, 0)
    private var lastDevices: [SmartDevice] = []
    private var lastSelected: String?
    private var vacuumAngle: Float = 0
    private var displayLinkOn = false
    private var lastLayoutSize = CGSize.zero
    private var userZoomed = false
    private var overviewFraming = true

    override init() {
        let built = ApartmentBuilder.build()
        scene = built.0
        index = built.1
        super.init()
        configureView()
        view.onLayout = { [weak self] in
            guard let self else { return }
            let size = self.view.bounds.size
            guard size.width > 1, size != self.lastLayoutSize else { return }
            self.lastLayoutSize = size
            self.applyCamera(animated: false)
        }
        applyCamera(animated: false)
    }

    func attach(to container: SCNView) {
        view.frame = container.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(view)
    }

    func apply(devices: [SmartDevice], selectedID: String?) {
        lastDevices = devices
        lastSelected = selectedID
        for device in devices {
            applyVisual(device)
        }
        updateSelection(selectedID)
        updateVacuumMotion()
    }

    func relayout() {
        applyCamera(animated: false)
    }

    func applyCameraPreset(_ preset: CameraPreset, animated: Bool) {
        switch preset {
        case .overhead:
            yaw = 0.02
            pitch = 1.22
            distance = 16.8
            target = SCNVector3(0, 0, 0)
            overviewFraming = true
            userZoomed = false
        case .isometric:
            yaw = 0.72
            pitch = 0.88
            distance = 16.2
            target = SCNVector3(0, 0.15, 0)
            overviewFraming = true
            userZoomed = false
        case .living:
            yaw = 0.42
            pitch = 0.72
            distance = 8.0
            target = SCNVector3(-3.0, 0.35, -2.4)
            overviewFraming = false
            userZoomed = false
        case .bedroom:
            yaw = 0.95
            pitch = 0.78
            distance = 8.2
            target = SCNVector3(-3.1, 0.3, 2.8)
            overviewFraming = false
            userZoomed = false
        case .custom:
            break
        }
        applyCamera(animated: animated)
    }

    private func configureView() {
        view.scene = scene
        view.backgroundColor = UIColor(red: 0.05, green: 0.07, blue: 0.09, alpha: 1)
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        view.antialiasingMode = phone ? .multisampling2X : .multisampling4X
        view.preferredFramesPerSecond = phone ? 60 : 120
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isPlaying = true
        view.delegate = self
        view.rendersContinuously = true

        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 48
        cameraNode.camera?.zNear = 0.05
        cameraNode.camera?.zFar = 80
        cameraNode.camera?.wantsHDR = true
        cameraNode.camera?.wantsExposureAdaptation = true
        cameraNode.camera?.exposureOffset = -0.6
        cameraNode.camera?.minimumExposure = -1.2
        cameraNode.camera?.maximumExposure = 0.4
        scene.rootNode.addChildNode(cameraNode)
        view.pointOfView = cameraNode

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        tap.require(toFail: doubleTap)

        let orbit = UIPanGestureRecognizer(target: self, action: #selector(handleOrbit(_:)))
        orbit.maximumNumberOfTouches = 1

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.minimumNumberOfTouches = 2
        pan.maximumNumberOfTouches = 2

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))

        [tap, doubleTap, orbit, pan, pinch].forEach {
            $0.delegate = self
            view.addGestureRecognizer($0)
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: view)
        let hits = view.hitTest(point, options: [
            .searchMode: SCNHitTestSearchMode.all.rawValue,
            .ignoreHiddenNodes: true
        ])
        let id = hits.compactMap { DeviceNode.id(from: $0.node) }.first
        onSelect?(id)
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        applyCameraPreset(.isometric, animated: true)
        onUserOrbit?()
    }

    @objc private func handleOrbit(_ gesture: UIPanGestureRecognizer) {
        let delta = gesture.translation(in: view)
        gesture.setTranslation(.zero, in: view)
        yaw -= Float(delta.x) * 0.008
        pitch = min(1.35, max(0.28, pitch + Float(delta.y) * 0.006))
        applyCamera(animated: false)
        if gesture.state == .began { onUserOrbit?() }
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let delta = gesture.translation(in: view)
        gesture.setTranslation(.zero, in: view)
        let right = cameraNode.worldRight
        let forward = SCNVector3(-sin(yaw), 0, -cos(yaw))
        let scale = displayedDistance() * 0.0018
        target.x -= right.x * Float(delta.x) * scale
        target.z -= right.z * Float(delta.x) * scale
        target.x += forward.x * Float(delta.y) * scale
        target.z += forward.z * Float(delta.y) * scale
        target.x = min(6, max(-6, target.x))
        target.z = min(5, max(-5, target.z))
        applyCamera(animated: false)
        if gesture.state == .began { onUserOrbit?() }
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        let current = displayedDistance()
        userZoomed = true
        overviewFraming = false
        distance = min(40, max(5.5, current / Float(gesture.scale)))
        gesture.scale = 1
        applyCamera(animated: false)
        if gesture.state == .began { onUserOrbit?() }
    }

    private func displayedDistance() -> Float {
        guard overviewFraming, !userZoomed else { return distance }
        return fittedOverviewDistance()
    }

    private func fittedOverviewDistance() -> Float {
        let width = Float(max(view.bounds.width, 1))
        let height = Float(max(view.bounds.height, 1))
        let aspect = max(width / height, 0.35)
        let fov = Float(cameraNode.camera?.fieldOfView ?? 48) * .pi / 180
        let tanHalf = max(tan(fov / 2), 0.2)
        // Isometric apartment is wider than it is tall; fit the tighter screen axis.
        let spanWidth: Float = 14.6
        let spanHeight: Float = 15.4
        let byWidth = spanWidth / max(2 * tanHalf * aspect, 0.2)
        let byHeight = spanHeight / max(2 * tanHalf, 0.2)
        return min(38, max(11.5, max(byWidth, byHeight) * 1.02))
    }

    private func applyCamera(animated: Bool) {
        let clampedPitch = min(1.38, max(0.22, pitch))
        let fitted = displayedDistance()
        let x = target.x + fitted * cos(clampedPitch) * sin(yaw)
        let y = target.y + fitted * sin(clampedPitch)
        let z = target.z + fitted * cos(clampedPitch) * cos(yaw)
        // Short landscape viewports crop the near corner; lift the framed apartment.
        var framedTarget = self.target
        if overviewFraming, !userZoomed, view.bounds.height > 1, view.bounds.height < 560 {
            framedTarget.y -= 1.35
        }
        let update = {
            self.cameraNode.position = SCNVector3(x, y, z)
            self.cameraNode.look(at: framedTarget)
        }
        if animated {
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.55
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            update()
            SCNTransaction.commit()
        } else {
            update()
        }
    }

    private func applyVisual(_ device: SmartDevice) {
        if let light = index.roomLights[device.id] {
            let on = device.isOn && (device.kind == .light || device.kind == .floorLamp)
            light.intensity = on ? CGFloat(90 + device.brightness * 340) : 0
        }

        if let glow = index.glows[device.id], let material = glow.geometry?.firstMaterial {
            switch device.kind {
            case .light, .floorLamp:
                let warm = UIColor(red: 1, green: 0.86, blue: 0.55, alpha: 1)
                material.emission.contents = device.isOn ? warm.withAlphaComponent(CGFloat(0.35 + device.brightness * 0.65)) : UIColor.black
                material.diffuse.contents = device.isOn ? warm : UIColor(white: 0.75, alpha: 1)
            case .airConditioner:
                material.emission.contents = device.isOn ? UIColor(red: 0.35, green: 0.7, blue: 0.95, alpha: 1) : UIColor.black
            case .waterHeater, .purifier, .vacuum:
                material.emission.contents = device.isOn ? UIColor(red: 0.25, green: 0.75, blue: 0.62, alpha: 1) : UIColor.black
            case .camera:
                material.emission.contents = device.isOn ? UIColor(red: 0.2, green: 0.7, blue: 1, alpha: 1) : UIColor.black
            case .doorLock:
                material.diffuse.contents = device.locked
                    ? UIColor(red: 0.75, green: 0.62, blue: 0.28, alpha: 1)
                    : UIColor(red: 0.36, green: 0.78, blue: 0.66, alpha: 1)
                material.emission.contents = device.locked ? UIColor.black : UIColor(red: 0.2, green: 0.5, blue: 0.4, alpha: 1)
            default:
                break
            }
        }

        if let screen = index.screens[device.id], let material = screen.geometry?.firstMaterial {
            if device.isOn {
                material.emission.contents = UIColor(red: 0.35, green: 0.55, blue: 0.95, alpha: 1)
                material.diffuse.contents = UIColor(red: 0.2, green: 0.35, blue: 0.7, alpha: 1)
            } else {
                material.emission.contents = UIColor.black
                material.diffuse.contents = UIColor(white: 0.05, alpha: 1)
            }
        }

        if let left = index.curtainLeft[device.id], let right = index.curtainRight[device.id] {
            let open = Float(device.curtainOpen)
            let width: Float = device.id == "bedroom-curtain" ? 2.0 : 2.5
            left.position.x = -width / 4 - open * width * 0.22
            right.position.x = width / 4 + open * width * 0.22
            left.scale.x = 1 - open * 0.55
            right.scale.x = 1 - open * 0.55
        }

        if let fan = index.fans[device.id] {
            fan.removeAction(forKey: "spin")
            if device.isOn {
                let spin = SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: device.kind == .rangeHood ? 0.45 : 1.1))
                fan.runAction(spin, forKey: "spin")
            }
        }

        if let root = index.roots[device.id] {
            root.enumerateChildNodes { child, _ in
                if child.geometry is SCNSphere, child.parent?.name == DeviceNode.name(for: device.id), child.light == nil {
                    // pins stay gold
                }
            }
            _ = root
        }
    }

    private func updateSelection(_ id: String?) {
        guard let ring = index.selectionRing else { return }
        guard let id, let root = index.roots[id] else {
            ring.isHidden = true
            return
        }
        ring.isHidden = false
        let world = root.worldPosition
        ring.position = SCNVector3(world.x, 0.07, world.z)
        let pulse = SCNAction.sequence([
            SCNAction.scale(to: 1.12, duration: 0.7),
            SCNAction.scale(to: 1.0, duration: 0.7)
        ])
        if ring.action(forKey: "pulse") == nil {
            ring.runAction(.repeatForever(pulse), forKey: "pulse")
        }
    }

    private func updateVacuumMotion() {
        guard let vacuum = index.vacuum else { return }
        vacuum.removeAction(forKey: "clean")
        let running = lastDevices.first(where: { $0.id == "living-vacuum" })?.isOn == true
        displayLinkOn = running
        if running {
            let path = SCNAction.repeatForever(SCNAction.sequence([
                SCNAction.move(to: SCNVector3(-4.4, 0.08, -3.4), duration: 2.4),
                SCNAction.move(to: SCNVector3(-4.4, 0.08, -1.5), duration: 1.8),
                SCNAction.move(to: SCNVector3(-1.6, 0.08, -1.5), duration: 2.2),
                SCNAction.move(to: SCNVector3(-1.6, 0.08, -3.5), duration: 1.8),
                SCNAction.move(to: SCNVector3(-3.2, 0.08, -3.3), duration: 1.6)
            ]))
            vacuum.runAction(path, forKey: "clean")
        } else {
            vacuum.position = SCNVector3(-1.4, 0.08, -3.3)
        }
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        if displayLinkOn, let vacuum = index.vacuum, let ring = index.selectionRing, lastSelected == "living-vacuum" {
            ring.position = SCNVector3(vacuum.worldPosition.x, 0.07, vacuum.worldPosition.z)
        }
        _ = vacuumAngle
        _ = time
    }
}

private extension SCNNode {
    var worldRight: SCNVector3 {
        let t = worldTransform
        return SCNVector3(t.m11, t.m12, t.m13)
    }
}
