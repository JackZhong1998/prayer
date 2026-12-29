import SwiftUI
import ARKit

struct RoomCamera: UIViewRepresentable {
    let room: Corner
    func makeUIView(context: Context) -> ARSCNView { room.camera }
    func updateUIView(_ view: ARSCNView, context: Context) {}
}

@MainActor final class Corner: NSObject, ObservableObject {
    enum Phase { case scan, preview, saving, restoring, placed }
    @Published var phase = Phase.scan
    @Published var hint = ""
    @Published var style = UserDefaults.standard.integer(forKey: "corner.style")
    let camera = ARSCNView(frame: .zero)
    private let altar = SCNNode()
    private let glow = SCNNode()
    private let file = URL.applicationSupportDirectory.appendingPathComponent("PrayerRoom.map")
    private var generation = UUID()
    private var running = false
    private var scale: Float = 1
    private var yaw: Float = 0
    private var started = Date()

    override init() {
        super.init()
        camera.scene = SCNScene()
        camera.autoenablesDefaultLighting = true
        camera.scene.rootNode.addChildNode(altar)
        camera.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(move)))
        camera.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(resize)))
        camera.addGestureRecognizer(UIRotationGestureRecognizer(target: self, action: #selector(turn)))
        build()
    }

    func build() {
        UserDefaults.standard.set(style, forKey: "corner.style")
        altar.childNodes.forEach { $0.removeFromParentNode() }
        let gold = UIColor(red: 0.94, green: 0.62, blue: 0.24, alpha: 1)
        let ivory = UIColor(red: 1, green: 0.93, blue: 0.78, alpha: 1)
        let brass = UIColor(red: 0.83,green: 0.51,blue: 0.19,alpha: 1)
        @discardableResult func add(_ shape: SCNGeometry, _ color: UIColor, _ x: Float, _ y: Float, _ z: Float) -> SCNNode {
            let node = SCNNode(geometry: shape)
            shape.firstMaterial?.diffuse.contents = color
            if color == gold || color == brass {
                shape.firstMaterial?.specular.contents = UIColor.white
                shape.firstMaterial?.shininess = 0.65
                shape.firstMaterial?.emission.contents = UIColor(red:0.19,green:0.08,blue:0.01,alpha:1)
            }
            node.position = SCNVector3(x,y,z)
            altar.addChildNode(node)
            return node
        }
        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .ambient
        fill.light?.intensity = 410
        altar.addChildNode(fill)
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 680
        key.eulerAngles = SCNVector3(-0.6,-0.5,0)
        altar.addChildNode(key)
        let walnut = UIColor(red: 0.22,green: 0.105,blue: 0.065,alpha: 1)
        let leather = UIColor(red: 0.27,green: 0.045,blue: 0.04,alpha: 1)
        func ring(_ radius: CGFloat,_ wire: CGFloat,_ y: Float) {
            add(SCNTorus(ringRadius:radius,pipeRadius:wire),brass,0,y,0)
        }
        let base = add(SCNCylinder(radius:0.155,height:0.014),walnut,0,0.007,0)
        base.geometry?.firstMaterial?.diffuse.contents = Self.wood()
        ring(0.154,0.0012,0.011)
        ring(0.149,0.0008,0.014)
        ring(0.144,0.0004,0.014)
        let shadow = add(SCNPlane(width:0.39,height:0.39),.black,0,0.0006,0)
        shadow.eulerAngles.x = -.pi/2
        shadow.geometry?.firstMaterial?.diffuse.contents = Self.halo(.black, contact:true)
        shadow.geometry?.firstMaterial?.writesToDepthBuffer = false

        if style != 2 {
            // A brass halo, radiating finials and a walnut cross with an inset edge.
            let size: Float = style == 1 ? 1.23 : 1
            let center: Float = 0.014 + 0.134*size
            for radius: CGFloat in [0.054,0.059] {
                let hoop = add(SCNTorus(ringRadius:radius*CGFloat(size),pipeRadius:0.00085),gold,0,center,-0.103)
                hoop.eulerAngles.x = .pi/2
                hoop.geometry?.firstMaterial?.emission.contents = UIColor(red:0.38,green:0.19,blue:0.04,alpha:1)
            }
            for i in 0..<48 {
                let theta = Float(i) * .pi/24
                let length: CGFloat = i.isMultiple(of: 3) ? 0.015 : 0.006
                let r = (0.061+Float(length)/2)*size
                let ray = add(SCNCylinder(radius:0.00058,height:length*CGFloat(size)),gold,r*sin(theta),center+r*cos(theta),-0.103)
                ray.eulerAngles.z = -theta
            }
            for inset in [false,true] {
                let width: CGFloat = (inset ? 0.012 : 0.018)*CGFloat(size)
                let z: Float = inset ? -0.082 : -0.090
                let depth: CGFloat = inset ? 0.002 : 0.014
                let tint = inset ? walnut : brass
                add(SCNBox(width:width,height:0.205*CGFloat(size),length:depth,chamferRadius:0.0008),tint,0,0.014+0.1025*size,z)
                add(SCNBox(width:0.122*CGFloat(size),height:width,length:depth,chamferRadius:0.0008),tint,0,center,z+0.0001)
            }
            add(SCNCylinder(radius:0.028,height:0.012),brass,0,0.020,-0.09)
            add(SCNSphere(radius:0.005),gold,0,center,-0.079)
        }
        if style == 0 {
            let book = SCNNode()
            book.position = SCNVector3(0,0.035,0.05)
            book.eulerAngles.x = 0.21
            altar.addChildNode(book)
            for side: Float in [-1,1] {
                let cover = SCNNode(geometry:SCNBox(width:0.096,height:0.004,length:0.126,chamferRadius:0.0018))
                cover.geometry?.firstMaterial?.diffuse.contents = leather
                cover.position = SCNVector3(side*0.048,0,0)
                book.addChildNode(cover)
                book.addChildNode(Self.pages(side))
            }
            let ribbon = SCNNode(geometry:SCNBox(width:0.006,height:0.0008,length:0.084,chamferRadius:0.0003))
            ribbon.geometry?.firstMaterial?.diffuse.contents = leather
            ribbon.position = SCNVector3(0,0.014,0.035)
            book.addChildNode(ribbon)
        }
        let candles: [(Float,Float,Float)] = style == 2 ? [(0,0,0.105)] :
            [(-0.108,-0.043,0.084),(0.108,-0.043,0.059)]
        for (x,z,h) in candles {
            add(SCNCylinder(radius:0.028,height:0.006),brass,x,0.017,z)
            add(SCNTorus(ringRadius:0.025,pipeRadius:0.002),gold,x,0.021,z)
            add(SCNCylinder(radius:0.019,height:CGFloat(h)),ivory,x,0.02+h/2,z)
            add(SCNTorus(ringRadius:0.017,pipeRadius:0.002),ivory,x,0.02+h,z)
            add(SCNCylinder(radius:0.0009,height:0.008),walnut,x,0.024+h,z)
            let flame = add(SCNCone(topRadius:0,bottomRadius:0.005,height:0.019),gold,x,0.036+h,z)
            flame.geometry?.firstMaterial?.emission.contents = UIColor.yellow
            let heart = add(SCNSphere(radius:0.0048),ivory,x,0.028+h,z)
            heart.geometry?.firstMaterial?.emission.contents = UIColor.white
            flame.runAction(.repeatForever(.sequence([.rotateBy(x:0,y:0,z:0.15,duration:0.39),.rotateBy(x:0,y:0,z:-0.15,duration:0.53)])))
            let aura = add(SCNPlane(width:0.135,height:0.135),gold,x,0.034+h,z)
            aura.constraints = [SCNBillboardConstraint()]
            let mat = aura.geometry?.firstMaterial
            mat?.lightingModel = .constant
            mat?.diffuse.contents = Self.halo(.orange,contact:false)
            mat?.blendMode = .add
            mat?.writesToDepthBuffer = false
            aura.runAction(.repeatForever(.sequence([.fadeOpacity(to:0.62,duration:0.68),.fadeOpacity(to:1,duration:0.94)])))
        }
        let x: Float = 0, z: Float = 0.08
        glow.light = SCNLight()
        glow.light?.type = .omni
        glow.light?.temperature = 2400
        glow.light?.intensity = 65
        glow.position = SCNVector3(x,0.14,z)
        altar.addChildNode(glow)
    }

    func amen() {
        glow.light?.intensity = 350
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 3
        glow.light?.intensity = 65
        SCNTransaction.commit()
        for _ in 0..<18 {
            let spark = SCNNode(geometry: SCNSphere(radius: 0.002))
            spark.geometry?.firstMaterial?.emission.contents = UIColor.orange
            spark.position = SCNVector3(Float.random(in: -0.12...0.12),0.04,Float.random(in: -0.08...0.08))
            altar.addChildNode(spark)
            spark.runAction(.sequence([.moveBy(x: 0,y: 0.25,z: 0,duration: .random(in: 1...3)),.fadeOut(duration: 0.5),.removeFromParentNode()]))
        }
    }

    func pause() {
        running = false
        generation = UUID()
        camera.session.pause()
    }

    func start(reset: Bool = false) {
        guard !running || reset else { return }
        guard ARWorldTrackingConfiguration.isSupported else { hint = "This device requires AR world tracking."; return }
        running = true
        generation = UUID()
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            config.frameSemantics.insert(.personSegmentationWithDepth)
        }
        if !reset, let data = try? Data(contentsOf: file),
           let map = try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARWorldMap.self, from: data) {
            config.initialWorldMap = map
        }
        started = Date()
        phase = config.initialWorldMap == nil ? .scan : .restoring
        hint = phase == .scan ? "Slowly scan your bedside table, wall or floor." : "Look around your saved prayer space."
        altar.isHidden = true
        camera.session.run(config, options: [.resetTracking,.removeExistingAnchors])
    }

    func tick() {
        guard running, let frame = camera.session.currentFrame else { return }
        guard case .normal = frame.camera.trackingState else {
            hint = "Move slowly in good light. Look for familiar details."
            return
        }
        switch phase {
        case .restoring:
            guard let anchor = frame.anchors.first(where: { $0.name == "PrayerCorner" }) else { return }
            altar.simdTransform = anchor.transform
            scale = UserDefaults.standard.float(forKey: "corner.scale")
            altar.simdScale = SIMD3(repeating: max(0.4,scale))
            altar.isHidden = false
            phase = .placed
            hint = "Welcome back."
        case .scan:
            locate(CGPoint(x: camera.bounds.midX,y: camera.bounds.midY))
        case .placed:
            if Date().timeIntervalSince(started) > 5 { hint = "" }
        case .preview: break
        case .saving: break
        }
    }

    private func locate(_ point: CGPoint) {
        guard let query = camera.raycastQuery(from: point, allowing: .existingPlaneGeometry, alignment: .any),
              let hit = camera.session.raycast(query).first else { return }
        let p = hit.worldTransform.columns.3
        altar.simdPosition = SIMD3(p.x,p.y,p.z)
        if let eye = camera.session.currentFrame?.camera.transform.columns.3 {
            yaw = atan2(eye.x-p.x,eye.z-p.z)
            if hit.targetAlignment == .vertical {
                altar.simdPosition += SIMD3(sin(yaw),0,cos(yaw))*0.155*scale
            }
        }
        altar.eulerAngles.y = yaw
        altar.isHidden = false
        phase = .preview
        hint = "Drag to move · Pinch to resize · Twist to rotate"
    }
    @objc private func move(_ g: UIPanGestureRecognizer) {
        if phase == .preview && g.numberOfTouches == 1 { locate(g.location(in: camera)) }
    }
    @objc private func turn(_ g: UIRotationGestureRecognizer) {
        guard phase == .preview else { return }
        yaw -= Float(g.rotation)
        altar.eulerAngles.y = yaw
        g.rotation = 0
    }
    @objc private func resize(_ g: UIPinchGestureRecognizer) {
        guard phase == .preview else { return }
        scale = min(2,max(0.4,scale*Float(g.scale)))
        altar.simdScale = SIMD3(repeating: scale)
        g.scale = 1
    }

    func erase() throws {
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        start(reset: true)
    }

    func save() {
        guard phase == .preview else { return }
        phase = .saving
        hint = "Saving your space…"
        let token = generation
        var pose = simd_float4x4(altar.simdOrientation)
        pose.columns.3 = SIMD4(altar.simdPosition,1)
        camera.session.getCurrentWorldMap { [weak self, pose] map, _ in
            DispatchQueue.main.async {
                guard let self, self.generation == token else { return }
                do {
                    guard let map else { throw CocoaError(.fileWriteUnknown) }
                    map.anchors.removeAll { $0.name == "PrayerCorner" }
                    map.anchors.append(ARAnchor(name: "PrayerCorner", transform: pose))
                    let dir = self.file.deletingLastPathComponent()
                    try FileManager.default.createDirectory(at: dir,withIntermediateDirectories: true)
                    let data = try NSKeyedArchiver.archivedData(withRootObject: map,requiringSecureCoding: true)
                    try data.write(to: self.file,options: [.atomic,.completeFileProtection])
                    var values = URLResourceValues()
                    values.isExcludedFromBackup = true
                    var url = self.file
                    try url.setResourceValues(values)
                    UserDefaults.standard.set(self.scale,forKey: "corner.scale")
                    self.started = Date()
                    self.hint = "Prayer corner saved in this room."
                    self.phase = .placed
                } catch {
                    self.phase = .preview
                    self.hint = "Couldn’t save. Scan more of the room and try again."
                }
            }
        }
    }
}

private extension Corner {
    static func halo(_ color: UIColor, contact: Bool) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size:CGSize(width:256,height:256),format:format).image { ctx in
            let opacity: [CGFloat] = contact ? [0.68,0.51,0] : [1,0.32,0]
            let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                colors:opacity.map { color.withAlphaComponent($0).cgColor } as CFArray,
                locations: [0,contact ? 0.77 : 0.2,1])!
            let c = CGPoint(x:128,y:128)
            ctx.cgContext.drawRadialGradient(gradient,startCenter:c,startRadius:0,endCenter:c,endRadius:128,options:[])
        }
    }

    static func wood() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:format).image { ctx in
            for i in -14..<526 {
                let y = CGFloat(i)
                let t = 0.08*sin(y*0.12)+0.032*sin(y*3.1)
                UIColor(red:0.37+t,green:0.19+t*0.8,blue:0.11+t*0.6,alpha:1).setStroke()
                let g = ctx.cgContext
                g.move(to:CGPoint(x:0,y:y))
                g.addCurve(to:CGPoint(x:512,y:y+5),control1:CGPoint(x:145,y:y+32*sin(y*0.04)),control2:CGPoint(x:350,y:y-20))
                g.setLineWidth(2)
                g.strokePath()
            }
        }
    }

    static func leaf(_ side: Float) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size:CGSize(width:512,height:680),format:format).image { ctx in
            UIColor(red:1,green:0.94,blue:0.8,alpha:1).setFill()
            ctx.fill(CGRect(x:0,y:0,width:512,height:680))
            UIColor.brown.setStroke()
            ctx.cgContext.stroke(CGRect(x:24,y:24,width:464,height:632),width:2)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            func write(_ text: String,_ y: CGFloat,_ size: CGFloat) {
                let font = UIFont(name:"Baskerville",size:size) ?? .systemFont(ofSize:size)
                (text as NSString).draw(in:CGRect(x:49,y:y,width:414,height:640-y),
                    withAttributes:[.font:font,.foregroundColor:UIColor(red:0.19,green:0.1,blue:0.045,alpha:1),.paragraphStyle:paragraph])
            }
            let reading = side < 0 ? Mood.anxiety.reading : Mood.sleep.reading
            write("✦",66,36)
            write(reading.source,130,34)
            write(reading.words,218,side < 0 ? 47 : 36)
        }
    }

    static func pages(_ side: Float) -> SCNNode {
        var points = [SCNVector3](), uv = [CGPoint](), indices = [Int32]()
        for i in 0...32 {
            let t = Float(i)/32
            let x = side*0.092*t
            let y = 0.010+0.01*sin(t * .pi*0.86)
            for z: Float in [-0.06,0.06] {
                points.append(SCNVector3(x,y,z))
                uv.append(CGPoint(x:CGFloat(side < 0 ? 1-t : t),y:z < 0 ? 0 : 1))
            }
            if i < 32 {
                let k = Int32(2*i)
                indices += [k,k+1,k+2,k+1,k+3,k+2]
            }
        }
        let geometry = SCNGeometry(sources:[SCNGeometrySource(vertices:points),SCNGeometrySource(textureCoordinates:uv)],
                                  elements:[SCNGeometryElement(indices:indices,primitiveType:.triangles)])
        let stack = SCNNode()
        // Close the gilded fore-edge and both curved ends against the cover.
        var rim = [SCNVector3](), faces = [Int32]()
        for i in 0...64 {
            let a = points[i], b = points[i == 64 ? 65 : i+2]
            let k = Int32(rim.count)
            rim += [a,b,SCNVector3(a.x,0.002,a.z),SCNVector3(b.x,0.002,b.z)]
            faces += [k,k+1,k+2,k+1,k+2,k+3]
        }
        let edge = SCNGeometry(sources:[SCNGeometrySource(vertices:rim)],elements:[SCNGeometryElement(indices:faces,primitiveType:.triangles)])
        edge.firstMaterial?.isDoubleSided = true
        edge.firstMaterial?.lightingModel = .constant
        edge.firstMaterial?.diffuse.contents = UIColor(red:0.74,green:0.51,blue:0.24,alpha:1)
        stack.addChildNode(SCNNode(geometry:edge))
        for layer in 0...4 {
            let node = SCNNode(geometry:geometry.copy() as? SCNGeometry)
            let material = SCNMaterial()
            material.isDoubleSided = true
            material.lightingModel = .constant
            if layer == 0 { material.diffuse.contents = leaf(side) }
            else { material.diffuse.contents = UIColor(red:0.87,green:0.68,blue:0.4,alpha:1) }
            node.geometry?.materials = [material]
            node.position.y = -0.0017*Float(layer) - 0.0001
            if layer > 0 { node.scale = SCNVector3(1.002,1,1.002) }
            stack.addChildNode(node)
        }
        return stack
    }
}
