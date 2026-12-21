import SceneKit
import UIKit

enum ApartmentBuilder {
    static let wallHeight: Float = 1.18
    static let wallThickness: Float = 0.12

    static func build() -> (SCNScene, DeviceNodeIndex) {
        let scene = SCNScene()
        scene.background.contents = UIColor(red: 0.05, green: 0.07, blue: 0.09, alpha: 1)
        let index = DeviceNodeIndex()
        let root = scene.rootNode

        addEnvironment(to: root)
        addFloors(to: root)
        addWalls(to: root)
        addWindows(to: root)
        addLiving(to: root, index: index)
        addKitchen(to: root, index: index)
        addBedroom(to: root, index: index)
        addBath(to: root, index: index)
        addStudy(to: root, index: index)
        addEntry(to: root, index: index)
        addRoomLabels(to: root)
        addSelectionRing(to: root, index: index)
        return (scene, index)
    }

    // MARK: - Environment

    private static func addEnvironment(to root: SCNNode) {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 110
        ambient.light?.color = UIColor(red: 0.72, green: 0.78, blue: 0.84, alpha: 1)
        root.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 360
        sun.light?.color = UIColor(red: 1, green: 0.95, blue: 0.88, alpha: 1)
        sun.light?.castsShadow = true
        sun.light?.shadowMode = .deferred
        sun.light?.shadowRadius = 8
        sun.light?.shadowSampleCount = 8
        sun.light?.shadowColor = UIColor.black.withAlphaComponent(0.45)
        sun.eulerAngles = SCNVector3(-0.95, 0.55, 0)
        root.addChildNode(sun)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 220
        fill.light?.color = UIColor(red: 0.55, green: 0.7, blue: 0.85, alpha: 1)
        fill.eulerAngles = SCNVector3(-0.4, -2.2, 0)
        root.addChildNode(fill)

        let ground = Mesh.box(28, 0.08, 24, color: UIColor(red: 0.08, green: 0.1, blue: 0.12, alpha: 1), chamfer: 0)
        ground.position = SCNVector3(0, -0.08, 0)
        ground.castsShadow = false
        root.addChildNode(ground)
    }

    private static func addFloors(to root: SCNNode) {
        func floor(x: Float, z: Float, w: CGFloat, l: CGFloat, color: UIColor) {
            let node = Mesh.box(w, 0.06, l, color: color, chamfer: 0, roughness: 0.78)
            node.position = SCNVector3(x, 0, z)
            node.castsShadow = false
            root.addChildNode(node)
        }

        floor(x: -3, z: -2.3, w: 6, l: 5.4, color: UIColor(red: 0.55, green: 0.40, blue: 0.27, alpha: 1))
        floor(x: 3, z: -2.3, w: 6, l: 5.4, color: UIColor(red: 0.78, green: 0.76, blue: 0.72, alpha: 1))
        floor(x: -3, z: 2.7, w: 6, l: 4.6, color: UIColor(red: 0.50, green: 0.36, blue: 0.26, alpha: 1))
        floor(x: 1.4, z: 2.7, w: 2.8, l: 4.6, color: UIColor(red: 0.72, green: 0.76, blue: 0.78, alpha: 1))
        floor(x: 4.4, z: 2.7, w: 3.2, l: 4.6, color: UIColor(red: 0.46, green: 0.34, blue: 0.24, alpha: 1))

        let rug = Mesh.box(3.4, 0.03, 2.2, color: UIColor(red: 0.28, green: 0.38, blue: 0.40, alpha: 1), chamfer: 0.04, roughness: 0.9)
        rug.position = SCNVector3(-3.05, 0.045, -2.15)
        rug.castsShadow = false
        root.addChildNode(rug)
    }

    private static func addWalls(to root: SCNNode) {
        let plaster = UIColor(red: 0.90, green: 0.88, blue: 0.84, alpha: 1)
        let accent = UIColor(red: 0.78, green: 0.82, blue: 0.80, alpha: 1)

        func wall(x: Float, z: Float, w: CGFloat, l: CGFloat, color: UIColor = plaster) {
            let node = Mesh.box(w, CGFloat(wallHeight), l, color: color, chamfer: 0.01, roughness: 0.85)
            node.position = SCNVector3(x, wallHeight / 2, z)
            root.addChildNode(node)
        }

        // Outer shell
        wall(x: 0, z: -5.0, w: 12.12, l: CGFloat(wallThickness))
        wall(x: 0, z: 5.0, w: 12.12, l: CGFloat(wallThickness))
        wall(x: -6.0, z: 0, w: CGFloat(wallThickness), l: 10.12)
        wall(x: 6.0, z: 0, w: CGFloat(wallThickness), l: 10.12)

        // Interior partitions with door gaps
        wall(x: 0, z: -3.55, w: CGFloat(wallThickness), l: 2.7, color: accent)
        wall(x: 0, z: -0.15, w: CGFloat(wallThickness), l: 0.9, color: accent)
        wall(x: -3.55, z: 0.4, w: 4.7, l: CGFloat(wallThickness), color: accent)
        wall(x: -0.55, z: 0.4, w: 0.9, l: CGFloat(wallThickness), color: accent)
        wall(x: 3.55, z: 0.4, w: 4.7, l: CGFloat(wallThickness), color: accent)
        wall(x: 2.8, z: 2.0, w: CGFloat(wallThickness), l: 2.4, color: accent)
        wall(x: 2.8, z: 4.55, w: CGFloat(wallThickness), l: 0.7, color: accent)

        // Baseboards
        let base = UIColor(red: 0.32, green: 0.24, blue: 0.18, alpha: 1)
        func board(x: Float, z: Float, w: CGFloat, l: CGFloat) {
            let node = Mesh.box(w, 0.08, l, color: base, chamfer: 0, roughness: 0.5)
            node.position = SCNVector3(x, 0.07, z)
            root.addChildNode(node)
        }
        board(x: 0, z: -4.92, w: 11.9, l: 0.04)
        board(x: 0, z: 4.92, w: 11.9, l: 0.04)
    }

    private static func addWindows(to root: SCNNode) {
        let glass = Mesh.material(UIColor(red: 0.62, green: 0.78, blue: 0.88, alpha: 1), roughness: 0.05, metalness: 0.1, transparent: 0.28)
        func window(x: Float, y: Float, z: Float, w: CGFloat, h: CGFloat, l: CGFloat) {
            let geometry = SCNBox(width: w, height: h, length: l, chamferRadius: 0)
            geometry.materials = [glass]
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(x, y, z)
            root.addChildNode(node)
        }
        window(x: -3.1, y: 0.72, z: -4.94, w: 2.4, h: 0.7, l: 0.04)
        window(x: 3.2, y: 0.72, z: -4.94, w: 1.8, h: 0.7, l: 0.04)
        window(x: -5.94, y: 0.72, z: 2.7, w: 0.04, h: 0.7, l: 2.0)
        window(x: 5.94, y: 0.72, z: 2.6, w: 0.04, h: 0.7, l: 1.8)
    }

    // MARK: - Living

    private static func addLiving(to root: SCNNode, index: DeviceNodeIndex) {
        // Sofa
        let sofa = Mesh.box(2.3, 0.38, 0.92, color: UIColor(red: 0.33, green: 0.40, blue: 0.42, alpha: 1), chamfer: 0.06)
        sofa.position = SCNVector3(-3.15, 0.24, -1.15)
        root.addChildNode(sofa)
        let back = Mesh.box(2.3, 0.42, 0.18, color: UIColor(red: 0.28, green: 0.34, blue: 0.36, alpha: 1), chamfer: 0.04)
        back.position = SCNVector3(-3.15, 0.55, -0.78)
        root.addChildNode(back)
        for x: Float in [-4.05, -2.25] {
            let arm = Mesh.box(0.18, 0.28, 0.92, color: UIColor(red: 0.28, green: 0.34, blue: 0.36, alpha: 1), chamfer: 0.04)
            arm.position = SCNVector3(x, 0.42, -1.15)
            root.addChildNode(arm)
        }
        for x: Float in [-3.7, -3.15, -2.6] {
            let cushion = Mesh.box(0.48, 0.1, 0.7, color: UIColor(red: 0.45, green: 0.52, blue: 0.50, alpha: 1), chamfer: 0.04)
            cushion.position = SCNVector3(x, 0.46, -1.18)
            root.addChildNode(cushion)
        }

        let table = Mesh.box(1.15, 0.08, 0.62, color: UIColor(red: 0.42, green: 0.30, blue: 0.20, alpha: 1), chamfer: 0.02, roughness: 0.4)
        table.position = SCNVector3(-3.1, 0.32, -2.25)
        root.addChildNode(table)
        for (dx, dz): (Float, Float) in [(-0.48, -0.22), (0.48, -0.22), (-0.48, 0.22), (0.48, 0.22)] {
            let leg = Mesh.cylinder(radius: 0.03, height: 0.28, color: UIColor(red: 0.25, green: 0.18, blue: 0.12, alpha: 1))
            leg.position = SCNVector3(-3.1 + dx, 0.16, -2.25 + dz)
            root.addChildNode(leg)
        }

        // TV wall
        let console = Mesh.box(1.8, 0.36, 0.42, color: UIColor(red: 0.22, green: 0.18, blue: 0.15, alpha: 1), chamfer: 0.02)
        console.position = SCNVector3(-3.1, 0.22, -4.55)
        root.addChildNode(console)

        let tvRoot = SCNNode()
        tvRoot.name = DeviceNode.name(for: "living-tv")
        tvRoot.position = SCNVector3(-3.1, 0.78, -4.72)
        let bezel = Mesh.box(1.55, 0.88, 0.06, color: UIColor(white: 0.08, alpha: 1), chamfer: 0.01, roughness: 0.3, metalness: 0.4)
        tvRoot.addChildNode(bezel)
        let screen = Mesh.box(1.42, 0.78, 0.02, color: UIColor(white: 0.05, alpha: 1), chamfer: 0, roughness: 0.15)
        screen.position = SCNVector3(0, 0, 0.035)
        tvRoot.addChildNode(screen)
        root.addChildNode(tvRoot)
        index.roots["living-tv"] = tvRoot
        index.screens["living-tv"] = screen
        attachPin(to: tvRoot, y: 0.62, index: index, id: "living-tv")

        // Speaker
        let speakerRoot = SCNNode()
        speakerRoot.name = DeviceNode.name(for: "living-speaker")
        speakerRoot.position = SCNVector3(-1.85, 0.28, -4.5)
        let body = Mesh.box(0.28, 0.48, 0.26, color: UIColor(white: 0.12, alpha: 1), chamfer: 0.03, roughness: 0.4)
        speakerRoot.addChildNode(body)
        let cone = Mesh.cylinder(radius: 0.08, height: 0.04, color: UIColor(white: 0.25, alpha: 1))
        cone.eulerAngles.x = .pi / 2
        cone.position = SCNVector3(0, 0.04, 0.14)
        speakerRoot.addChildNode(cone)
        root.addChildNode(speakerRoot)
        index.roots["living-speaker"] = speakerRoot
        attachPin(to: speakerRoot, y: 0.42, index: index, id: "living-speaker")

        // Floor lamp
        let lampRoot = SCNNode()
        lampRoot.name = DeviceNode.name(for: "living-floor-lamp")
        lampRoot.position = SCNVector3(-5.15, 0, -1.35)
        let pole = Mesh.cylinder(radius: 0.025, height: 1.35, color: UIColor(red: 0.55, green: 0.45, blue: 0.28, alpha: 1), metalness: 0.7)
        pole.position = SCNVector3(0, 0.68, 0)
        lampRoot.addChildNode(pole)
        let shade = Mesh.cylinder(radius: 0.22, height: 0.26, color: UIColor(red: 0.93, green: 0.86, blue: 0.7, alpha: 1), roughness: 0.8)
        shade.position = SCNVector3(0, 1.38, 0)
        lampRoot.addChildNode(shade)
        let base = Mesh.cylinder(radius: 0.16, height: 0.04, color: UIColor(red: 0.4, green: 0.32, blue: 0.2, alpha: 1), metalness: 0.6)
        base.position = SCNVector3(0, 0.03, 0)
        lampRoot.addChildNode(base)
        root.addChildNode(lampRoot)
        index.roots["living-floor-lamp"] = lampRoot
        index.glows["living-floor-lamp"] = shade
        attachPin(to: lampRoot, y: 1.7, index: index, id: "living-floor-lamp")
        addRoomLight(id: "living-floor-lamp", at: SCNVector3(-5.15, 1.35, -1.35), to: root, index: index)

        // Ceiling main light
        addCeilingLight(id: "living-main-light", at: SCNVector3(-3.05, 0, -2.35), to: root, index: index)

        // AC
        addAirConditioner(id: "living-ac", at: SCNVector3(-5.82, 0.92, -3.3), yaw: .pi / 2, to: root, index: index)

        // Curtains
        addCurtain(id: "living-curtain", center: SCNVector3(-3.1, 0.72, -4.82), width: 2.5, to: root, index: index)

        // Plant
        let pot = Mesh.cylinder(radius: 0.14, height: 0.2, color: UIColor(red: 0.45, green: 0.28, blue: 0.18, alpha: 1))
        pot.position = SCNVector3(-0.7, 0.13, -4.45)
        root.addChildNode(pot)
        let leaves = Mesh.sphere(radius: 0.28, color: UIColor(red: 0.22, green: 0.46, blue: 0.30, alpha: 1))
        leaves.position = SCNVector3(-0.7, 0.46, -4.45)
        root.addChildNode(leaves)

        // Vacuum
        let vacuum = SCNNode()
        vacuum.name = DeviceNode.name(for: "living-vacuum")
        vacuum.position = SCNVector3(-1.4, 0.08, -3.3)
        let disc = Mesh.cylinder(radius: 0.22, height: 0.08, color: UIColor(white: 0.18, alpha: 1), roughness: 0.35, metalness: 0.3)
        vacuum.addChildNode(disc)
        let lid = Mesh.cylinder(radius: 0.1, height: 0.03, color: UIColor(red: 0.3, green: 0.7, blue: 0.62, alpha: 1))
        lid.position = SCNVector3(0, 0.05, 0)
        vacuum.addChildNode(lid)
        root.addChildNode(vacuum)
        index.roots["living-vacuum"] = vacuum
        index.vacuum = vacuum
        index.glows["living-vacuum"] = lid
        attachPin(to: vacuum, y: 0.28, index: index, id: "living-vacuum")
    }

    // MARK: - Kitchen

    private static func addKitchen(to root: SCNNode, index: DeviceNodeIndex) {
        let cabinetColor = UIColor(red: 0.86, green: 0.84, blue: 0.80, alpha: 1)
        let counter = UIColor(red: 0.22, green: 0.23, blue: 0.24, alpha: 1)

        let run = Mesh.box(3.6, 0.86, 0.62, color: cabinetColor, chamfer: 0.01)
        run.position = SCNVector3(3.7, 0.46, -4.55)
        root.addChildNode(run)
        let top = Mesh.box(3.7, 0.06, 0.68, color: counter, chamfer: 0.01, roughness: 0.25, metalness: 0.15)
        top.position = SCNVector3(3.7, 0.92, -4.55)
        root.addChildNode(top)

        let island = Mesh.box(1.8, 0.86, 0.9, color: UIColor(red: 0.28, green: 0.36, blue: 0.34, alpha: 1), chamfer: 0.02)
        island.position = SCNVector3(3.15, 0.46, -2.35)
        root.addChildNode(island)
        let islandTop = Mesh.box(1.92, 0.06, 1.02, color: counter, chamfer: 0.01, roughness: 0.22, metalness: 0.2)
        islandTop.position = SCNVector3(3.15, 0.92, -2.35)
        root.addChildNode(islandTop)

        for x: Float in [2.55, 3.15, 3.75] {
            let stool = Mesh.cylinder(radius: 0.16, height: 0.08, color: UIColor(red: 0.45, green: 0.32, blue: 0.22, alpha: 1))
            stool.position = SCNVector3(x, 0.58, -1.55)
            root.addChildNode(stool)
            let stem = Mesh.cylinder(radius: 0.03, height: 0.5, color: UIColor(white: 0.2, alpha: 1), metalness: 0.6)
            stem.position = SCNVector3(x, 0.28, -1.55)
            root.addChildNode(stem)
        }

        addCeilingLight(id: "kitchen-light", at: SCNVector3(3.2, 0, -2.5), to: root, index: index)
        index.roomLights["kitchen-light"]?.attenuationEndDistance = 3.2

        // Hood
        let hood = SCNNode()
        hood.name = DeviceNode.name(for: "kitchen-hood")
        hood.position = SCNVector3(4.55, 1.05, -4.45)
        let hoodBody = Mesh.box(0.9, 0.18, 0.5, color: UIColor(white: 0.75, alpha: 1), chamfer: 0.02, roughness: 0.25, metalness: 0.7)
        hood.addChildNode(hoodBody)
        let chimney = Mesh.box(0.28, 0.35, 0.28, color: UIColor(white: 0.7, alpha: 1), chamfer: 0.01, metalness: 0.65)
        chimney.position = SCNVector3(0, 0.24, -0.05)
        hood.addChildNode(chimney)
        let fan = Mesh.cylinder(radius: 0.16, height: 0.03, color: UIColor(white: 0.35, alpha: 1), metalness: 0.5)
        fan.position = SCNVector3(0, -0.1, 0)
        hood.addChildNode(fan)
        root.addChildNode(hood)
        index.roots["kitchen-hood"] = hood
        index.fans["kitchen-hood"] = fan
        attachPin(to: hood, y: 0.5, index: index, id: "kitchen-hood")

        // Fridge
        let fridge = SCNNode()
        fridge.name = DeviceNode.name(for: "kitchen-fridge")
        fridge.position = SCNVector3(5.35, 0.9, -3.35)
        let body = Mesh.box(0.85, 1.72, 0.72, color: UIColor(red: 0.78, green: 0.80, blue: 0.82, alpha: 1), chamfer: 0.03, roughness: 0.28, metalness: 0.55)
        fridge.addChildNode(body)
        let split = Mesh.box(0.02, 1.6, 0.02, color: UIColor(white: 0.45, alpha: 1), chamfer: 0)
        split.position = SCNVector3(0, 0, 0.36)
        fridge.addChildNode(split)
        root.addChildNode(fridge)
        index.roots["kitchen-fridge"] = fridge
        attachPin(to: fridge, y: 1.05, index: index, id: "kitchen-fridge")

        let sink = Mesh.box(0.55, 0.08, 0.4, color: UIColor(white: 0.7, alpha: 1), chamfer: 0.02, roughness: 0.2, metalness: 0.6)
        sink.position = SCNVector3(2.4, 0.96, -4.55)
        root.addChildNode(sink)
    }

    // MARK: - Bedroom

    private static func addBedroom(to root: SCNNode, index: DeviceNodeIndex) {
        let bed = Mesh.box(2.1, 0.28, 1.7, color: UIColor(red: 0.86, green: 0.84, blue: 0.80, alpha: 1), chamfer: 0.04)
        bed.position = SCNVector3(-3.2, 0.2, 3.15)
        root.addChildNode(bed)
        let mattress = Mesh.box(2.0, 0.16, 1.6, color: UIColor(red: 0.93, green: 0.92, blue: 0.90, alpha: 1), chamfer: 0.05, roughness: 0.85)
        mattress.position = SCNVector3(-3.2, 0.4, 3.15)
        root.addChildNode(mattress)
        let head = Mesh.box(2.15, 0.7, 0.12, color: UIColor(red: 0.38, green: 0.28, blue: 0.20, alpha: 1), chamfer: 0.02)
        head.position = SCNVector3(-3.2, 0.5, 4.05)
        root.addChildNode(head)
        for x: Float in [-3.7, -2.7] {
            let pillow = Mesh.box(0.7, 0.12, 0.4, color: UIColor(white: 0.95, alpha: 1), chamfer: 0.05)
            pillow.position = SCNVector3(x, 0.52, 3.7)
            root.addChildNode(pillow)
        }
        let duvet = Mesh.box(2.0, 0.08, 1.05, color: UIColor(red: 0.40, green: 0.48, blue: 0.52, alpha: 1), chamfer: 0.03)
        duvet.position = SCNVector3(-3.2, 0.5, 2.85)
        root.addChildNode(duvet)

        for x: Float in [-4.55, -1.85] {
            let stand = Mesh.box(0.42, 0.42, 0.38, color: UIColor(red: 0.40, green: 0.30, blue: 0.22, alpha: 1), chamfer: 0.02)
            stand.position = SCNVector3(x, 0.24, 3.85)
            root.addChildNode(stand)
        }

        let wardrobe = Mesh.box(0.55, 1.15, 1.8, color: UIColor(red: 0.50, green: 0.40, blue: 0.30, alpha: 1), chamfer: 0.02)
        wardrobe.position = SCNVector3(-5.5, 0.6, 2.4)
        root.addChildNode(wardrobe)

        addCeilingLight(id: "bedroom-light", at: SCNVector3(-3.1, 0, 2.7), to: root, index: index)
        addAirConditioner(id: "bedroom-ac", at: SCNVector3(-0.22, 0.92, 2.5), yaw: -.pi / 2, to: root, index: index)
        addCurtain(id: "bedroom-curtain", center: SCNVector3(-5.82, 0.72, 2.7), width: 2.0, yaw: .pi / 2, to: root, index: index)
    }

    // MARK: - Bath / Study / Entry

    private static func addBath(to root: SCNNode, index: DeviceNodeIndex) {
        let tub = Mesh.box(1.5, 0.42, 0.72, color: UIColor(white: 0.92, alpha: 1), chamfer: 0.08, roughness: 0.2)
        tub.position = SCNVector3(1.35, 0.24, 4.35)
        root.addChildNode(tub)
        let water = Mesh.box(1.28, 0.04, 0.52, color: UIColor(red: 0.45, green: 0.7, blue: 0.78, alpha: 1), chamfer: 0.04, roughness: 0.05)
        water.position = SCNVector3(1.35, 0.4, 4.35)
        root.addChildNode(water)

        let vanity = Mesh.box(1.1, 0.7, 0.46, color: UIColor(red: 0.82, green: 0.80, blue: 0.76, alpha: 1), chamfer: 0.02)
        vanity.position = SCNVector3(1.35, 0.38, 1.0)
        root.addChildNode(vanity)
        let basin = Mesh.cylinder(radius: 0.18, height: 0.08, color: UIColor(white: 0.95, alpha: 1))
        basin.position = SCNVector3(1.35, 0.76, 1.0)
        root.addChildNode(basin)

        addCeilingLight(id: "bath-light", at: SCNVector3(1.4, 0, 2.7), to: root, index: index)

        let heater = SCNNode()
        heater.name = DeviceNode.name(for: "bath-heater")
        heater.position = SCNVector3(0.28, 0.85, 3.6)
        let tank = Mesh.cylinder(radius: 0.2, height: 0.7, color: UIColor(white: 0.88, alpha: 1), roughness: 0.3, metalness: 0.35)
        heater.addChildNode(tank)
        let cap = Mesh.cylinder(radius: 0.21, height: 0.06, color: UIColor(red: 0.3, green: 0.55, blue: 0.7, alpha: 1), metalness: 0.4)
        cap.position = SCNVector3(0, 0.36, 0)
        heater.addChildNode(cap)
        root.addChildNode(heater)
        index.roots["bath-heater"] = heater
        index.glows["bath-heater"] = cap
        attachPin(to: heater, y: 0.55, index: index, id: "bath-heater")
    }

    private static func addStudy(to root: SCNNode, index: DeviceNodeIndex) {
        let desk = Mesh.box(1.5, 0.08, 0.7, color: UIColor(red: 0.45, green: 0.34, blue: 0.24, alpha: 1), chamfer: 0.02)
        desk.position = SCNVector3(4.35, 0.74, 4.35)
        root.addChildNode(desk)
        for (dx, dz): (Float, Float) in [(-0.65, -0.28), (0.65, -0.28), (-0.65, 0.28), (0.65, 0.28)] {
            let leg = Mesh.box(0.06, 0.7, 0.06, color: UIColor(red: 0.3, green: 0.22, blue: 0.16, alpha: 1), chamfer: 0)
            leg.position = SCNVector3(4.35 + dx, 0.38, 4.35 + dz)
            root.addChildNode(leg)
        }
        let chair = Mesh.box(0.48, 0.1, 0.48, color: UIColor(red: 0.22, green: 0.24, blue: 0.26, alpha: 1), chamfer: 0.04)
        chair.position = SCNVector3(4.35, 0.48, 3.55)
        root.addChildNode(chair)
        let chairBack = Mesh.box(0.48, 0.46, 0.08, color: UIColor(red: 0.22, green: 0.24, blue: 0.26, alpha: 1), chamfer: 0.03)
        chairBack.position = SCNVector3(4.35, 0.74, 3.34)
        root.addChildNode(chairBack)

        let monitor = Mesh.box(0.7, 0.42, 0.04, color: UIColor(white: 0.1, alpha: 1), chamfer: 0.01)
        monitor.position = SCNVector3(4.35, 1.05, 4.6)
        root.addChildNode(monitor)

        // Desk lamp as study light
        let lamp = SCNNode()
        lamp.name = DeviceNode.name(for: "study-light")
        lamp.position = SCNVector3(3.7, 0.78, 4.4)
        let stem = Mesh.cylinder(radius: 0.02, height: 0.36, color: UIColor(white: 0.2, alpha: 1), metalness: 0.6)
        stem.position = SCNVector3(0, 0.18, 0)
        lamp.addChildNode(stem)
        let shade = Mesh.cylinder(radius: 0.12, height: 0.1, color: UIColor(red: 0.95, green: 0.88, blue: 0.7, alpha: 1))
        shade.position = SCNVector3(0.08, 0.38, 0)
        lamp.addChildNode(shade)
        root.addChildNode(lamp)
        index.roots["study-light"] = lamp
        index.glows["study-light"] = shade
        attachPin(to: lamp, y: 0.58, index: index, id: "study-light")
        addRoomLight(id: "study-light", at: SCNVector3(3.8, 1.15, 4.35), to: root, index: index)

        let purifier = SCNNode()
        purifier.name = DeviceNode.name(for: "study-purifier")
        purifier.position = SCNVector3(5.4, 0.38, 1.3)
        let body = Mesh.cylinder(radius: 0.18, height: 0.7, color: UIColor(white: 0.9, alpha: 1), roughness: 0.35)
        purifier.addChildNode(body)
        let ring = Mesh.cylinder(radius: 0.19, height: 0.04, color: UIColor(red: 0.3, green: 0.75, blue: 0.62, alpha: 1))
        ring.position = SCNVector3(0, 0.28, 0)
        purifier.addChildNode(ring)
        root.addChildNode(purifier)
        index.roots["study-purifier"] = purifier
        index.glows["study-purifier"] = ring
        index.fans["study-purifier"] = body
        attachPin(to: purifier, y: 0.52, index: index, id: "study-purifier")
    }

    private static func addEntry(to root: SCNNode, index: DeviceNodeIndex) {
        let door = Mesh.box(0.08, 1.15, 0.9, color: UIColor(red: 0.38, green: 0.26, blue: 0.18, alpha: 1), chamfer: 0.01)
        door.position = SCNVector3(-5.92, 0.58, -0.55)
        root.addChildNode(door)

        let lock = SCNNode()
        lock.name = DeviceNode.name(for: "entry-lock")
        lock.position = SCNVector3(-5.82, 0.7, -0.28)
        let plate = Mesh.box(0.04, 0.22, 0.1, color: UIColor(red: 0.75, green: 0.62, blue: 0.28, alpha: 1), chamfer: 0.01, roughness: 0.25, metalness: 0.8)
        lock.addChildNode(plate)
        root.addChildNode(lock)
        index.roots["entry-lock"] = lock
        index.glows["entry-lock"] = plate
        attachPin(to: lock, y: 0.28, index: index, id: "entry-lock")

        let camera = SCNNode()
        camera.name = DeviceNode.name(for: "entry-camera")
        camera.position = SCNVector3(-5.7, 1.05, -1.15)
        let body = Mesh.box(0.12, 0.1, 0.16, color: UIColor(white: 0.15, alpha: 1), chamfer: 0.02)
        camera.addChildNode(body)
        let lens = Mesh.sphere(radius: 0.04, color: UIColor(red: 0.2, green: 0.55, blue: 0.85, alpha: 1))
        lens.position = SCNVector3(0.08, 0, 0)
        camera.addChildNode(lens)
        root.addChildNode(camera)
        index.roots["entry-camera"] = camera
        index.glows["entry-camera"] = lens
        attachPin(to: camera, y: 0.22, index: index, id: "entry-camera")

        let shoe = Mesh.box(0.7, 0.28, 0.32, color: UIColor(red: 0.42, green: 0.32, blue: 0.24, alpha: 1), chamfer: 0.02)
        shoe.position = SCNVector3(-5.35, 0.17, -1.7)
        root.addChildNode(shoe)
    }

    // MARK: - Shared device builders

    private static func addCeilingLight(id: String, at: SCNVector3, to root: SCNNode, index: DeviceNodeIndex) {
        let node = SCNNode()
        node.name = DeviceNode.name(for: id)
        node.position = SCNVector3(at.x, 1.12, at.z)
        let disc = Mesh.cylinder(radius: 0.28, height: 0.06, color: UIColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1), roughness: 0.35)
        node.addChildNode(disc)
        let bulb = Mesh.sphere(radius: 0.08, color: UIColor(red: 1, green: 0.92, blue: 0.7, alpha: 1))
        bulb.position = SCNVector3(0, -0.08, 0)
        node.addChildNode(bulb)
        root.addChildNode(node)
        index.roots[id] = node
        index.glows[id] = bulb
        attachPin(to: node, y: 0.18, index: index, id: id)
        addRoomLight(id: id, at: SCNVector3(at.x, 1.0, at.z), to: root, index: index)
    }

    private static func addAirConditioner(id: String, at: SCNVector3, yaw: Float, to root: SCNNode, index: DeviceNodeIndex) {
        let node = SCNNode()
        node.name = DeviceNode.name(for: id)
        node.position = at
        node.eulerAngles.y = yaw
        let body = Mesh.box(0.92, 0.28, 0.22, color: UIColor(white: 0.92, alpha: 1), chamfer: 0.03, roughness: 0.35)
        node.addChildNode(body)
        let vent = Mesh.box(0.78, 0.06, 0.04, color: UIColor(white: 0.55, alpha: 1), chamfer: 0)
        vent.position = SCNVector3(0, -0.06, 0.12)
        node.addChildNode(vent)
        let fan = Mesh.cylinder(radius: 0.07, height: 0.02, color: UIColor(white: 0.4, alpha: 1))
        fan.eulerAngles.x = .pi / 2
        fan.position = SCNVector3(0.28, 0.02, 0.12)
        node.addChildNode(fan)
        root.addChildNode(node)
        index.roots[id] = node
        index.fans[id] = fan
        index.glows[id] = vent
        attachPin(to: node, y: 0.28, index: index, id: id)
    }

    private static func addCurtain(id: String, center: SCNVector3, width: Float, yaw: Float = 0, to root: SCNNode, index: DeviceNodeIndex) {
        let node = SCNNode()
        node.name = DeviceNode.name(for: id)
        node.position = center
        node.eulerAngles.y = yaw
        let fabric = UIColor(red: 0.72, green: 0.62, blue: 0.50, alpha: 1)
        let left = Mesh.box(CGFloat(width / 2 - 0.04), 1.05, 0.05, color: fabric, chamfer: 0.01, roughness: 0.9)
        left.position = SCNVector3(-width / 4, 0, 0)
        node.addChildNode(left)
        let right = Mesh.box(CGFloat(width / 2 - 0.04), 1.05, 0.05, color: fabric, chamfer: 0.01, roughness: 0.9)
        right.position = SCNVector3(width / 4, 0, 0)
        node.addChildNode(right)
        let rod = Mesh.cylinder(radius: 0.02, height: CGFloat(width + 0.1), color: UIColor(white: 0.35, alpha: 1), metalness: 0.7)
        rod.eulerAngles.z = .pi / 2
        rod.position = SCNVector3(0, 0.55, 0)
        node.addChildNode(rod)
        root.addChildNode(node)
        index.roots[id] = node
        index.curtainLeft[id] = left
        index.curtainRight[id] = right
        attachPin(to: node, y: 0.7, index: index, id: id)
    }

    private static func addRoomLight(id: String, at: SCNVector3, to root: SCNNode, index: DeviceNodeIndex) {
        let node = SCNNode()
        node.light = SCNLight()
        node.light?.type = .omni
        node.light?.intensity = 0
        node.light?.temperature = 3800
        node.light?.attenuationStartDistance = 0.6
        node.light?.attenuationEndDistance = 4.2
        node.position = at
        root.addChildNode(node)
        index.roomLights[id] = node.light
    }

    private static func attachPin(to parent: SCNNode, y: Float, index: DeviceNodeIndex, id: String) {
        let pin = SCNNode()
        pin.name = DeviceNode.name(for: id)
        let ball = Mesh.sphere(radius: 0.12, color: UIColor(red: 0.95, green: 0.74, blue: 0.32, alpha: 1))
        ball.renderingOrder = 10
        ball.geometry?.firstMaterial?.emission.contents = UIColor(red: 0.7, green: 0.5, blue: 0.15, alpha: 1)
        pin.addChildNode(ball)
        let stem = Mesh.cylinder(radius: 0.008, height: 0.16, color: UIColor.white.withAlphaComponent(0.55))
        stem.position = SCNVector3(0, -0.1, 0)
        pin.addChildNode(stem)
        pin.position = SCNVector3(0, y, 0)
        parent.addChildNode(pin)
    }

    private static func addRoomLabels(to root: SCNNode) {
        func label(_ text: String, x: Float, z: Float) {
            let geometry = SCNText(string: text, extrusionDepth: 0.4)
            geometry.font = UIFont.systemFont(ofSize: 8, weight: .semibold)
            geometry.flatness = 0.2
            geometry.firstMaterial = Mesh.material(UIColor.white.withAlphaComponent(0.78), roughness: 0.4)
            let node = SCNNode(geometry: geometry)
            node.scale = SCNVector3(0.035, 0.035, 0.035)
            let (min, max) = node.boundingBox
            node.pivot = SCNMatrix4MakeTranslation((min.x + max.x) / 2, 0, 0)
            node.position = SCNVector3(x, 0.08, z)
            node.eulerAngles.x = -.pi / 2
            root.addChildNode(node)
        }
        label("客厅", x: -3.05, z: -0.55)
        label("厨房", x: 3.1, z: -0.55)
        label("主卧", x: -3.1, z: 1.55)
        label("卫浴", x: 1.4, z: 2.15)
        label("书房", x: 4.4, z: 2.15)
    }

    private static func addSelectionRing(to root: SCNNode, index: DeviceNodeIndex) {
        let torus = SCNTorus(ringRadius: 0.28, pipeRadius: 0.018)
        torus.materials = [Mesh.material(UIColor(red: 0.95, green: 0.74, blue: 0.32, alpha: 1), roughness: 0.3, emission: UIColor(red: 0.9, green: 0.65, blue: 0.2, alpha: 1))]
        let node = SCNNode(geometry: torus)
        node.isHidden = true
        root.addChildNode(node)
        index.selectionRing = node
    }
}
