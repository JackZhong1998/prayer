import SceneKit
#if os(iOS)
import UIKit
typealias Pigment = UIColor
#else
import AppKit
typealias Pigment = NSColor
#endif

// Local forward is -Z. Each joint rotates about its attachment point.
func makeWhale() -> SCNNode {
    let root = SCNNode()
    root.simdScale = Point(repeating: 0.096)
    func color(_ rgb: Int) -> Pigment {
        Pigment(red: CGFloat(rgb >> 16)/255, green: CGFloat((rgb >> 8) & 255)/255,
                blue: CGFloat(rgb & 255)/255, alpha: 1)
    }
    @discardableResult
    func shape(_ parent: SCNNode, _ at: Point, _ size: Point, _ tint: Int) -> SCNNode {
        let sphere = SCNSphere(radius: 1)
        sphere.segmentCount = 32
        let m = SCNMaterial()
        m.diffuse.contents = color(tint)
        m.lightingModel = .blinn
        m.specular.contents = color(0x333f47)
        m.shininess = 0.35
        sphere.materials = [m]
        let n = SCNNode(geometry: sphere)
        n.simdScale = size
        n.simdPosition = at
        parent.addChildNode(n)
        return n
    }
    func joint(_ parent: SCNNode, _ at: Point, _ name: String) -> SCNNode {
        let n = SCNNode()
        n.name = name
        n.simdPosition = at
        parent.addChildNode(n)
        return n
    }
    let body = joint(root,.zero,"body")
    let tail = joint(body,Point(0,0.08,0.64),"tail")
    let flukes = joint(tail,Point(0,0.87,0.92),"flukes")
    flukes.simdEulerAngles.y = 0.71
    let sky = Point(0.35,0.54,0.81)
    let milk = Point(1,0.84,0.66)
    var seed: UInt32 = 6121
    func random() -> Float {
        seed = seed &* 1664525 &+ 1013904223
        return Float(seed >> 8)/16777216
    }
    func fabric(_ parent: SCNNode, _ center: Point, _ size: Point, _ tint: Point,
                _ count: Int, _ length: Float, belly: Bool = false) -> SCNNode {
        let node = SCNNode()
        node.simdPosition = center
        parent.addChildNode(node)
        var vertices = [Point](), normals = [Point](), colors = [SIMD4<Float>]()
        var faces = [Int32]()
        let capacity = count*3+7000
        vertices.reserveCapacity(capacity)
        normals.reserveCapacity(capacity)
        colors.reserveCapacity(capacity)
        faces.reserveCapacity(capacity+30000)
        // Shape the stuffed panels and tuck fabric under the piping and eyes.
        func panel(_ v:Point) -> (Point,Point,Float) {
            if !belly {
                let roll = 0.006*sin(8*v.z+5*v.x)*cos(4*v.y)
                let tuck = exp(-abs(v.y)*42)
                let factor = 1 + roll - 0.022*tuck
                return (size*v*factor,tint*(0.92-0.16*tuck),1-0.35*tuck)
            }
            let ax = abs(v.x)
            let seam = v.y + 0.20 + 0.084*v.z - 0.018*v.x*v.x
            let fold = exp(-abs(seam)*53)
            let dart = exp(-abs(v.x)*49)*max(0,v.y-0.33)
            let d = Point(ax-0.435,v.y-0.057,0)
            let socket = v.z < 0 ? exp(-simd_length_squared(d)*57) : 0
            let armpit = exp(-18*(pow(v.y+0.20,2)+pow(v.z-0.12,2)))
            let crease = 0.012*fold+0.012*dart+0.055*socket+0.055*armpit
            let fill = 1 - crease + 0.007*sin(v.x*9+v.y*6)*cos(8*v.z)
            var pos = size*v*fill
            pos.y += 0.20*pow(max(0,-v.y),6)
            pos.x *= 1-0.056*v.y
            let occlusion = 1-0.31*fold-0.15*dart-0.63*socket-0.53*armpit
            let tintHere = seam < 0 ? milk : tint
            return (pos,tintHere*occlusion,1-0.36*fold-0.48*socket-0.28*dart)
        }
        func point(_ p: Point,_ n: Point,_ c: Point) {
            vertices.append(p)
            normals.append(n)
            colors.append(SIMD4<Float>(c,1))
        }
        // The velvet backing and its pile share one material and draw call.
        let rings = belly ? 80 : 26, slices = belly ? 112 : 44
        for j in 0...rings {
            let latitude = Float.pi*(Float(j)/Float(rings)-0.5)
            for i in 0..<slices {
                let a = 2*Float.pi*Float(i)/Float(slices)
                let unit = Point(cos(latitude)*sin(a),sin(latitude),cos(latitude)*cos(a))
                let (p,backing,_) = panel(unit)
                point(p,simd_normalize(unit/size),backing*0.76)
                if j == 0 { continue }
                let a0 = Int32((j-1)*slices+i), b = Int32((j-1)*slices+(i+1)%slices)
                let c = a0+Int32(slices), d = b+Int32(slices)
                faces += [a0,b,c,b,d,c]
            }
        }
        // Short tapered fibres lean together in small patches. Fixed seed keeps
        // the nap attached to the cloth across camera moves and animation.
        for i in 0..<count {
            let y = 2*(Float(i)+random())/Float(count)-1
            let angle = Float(i)*2.3999632 + (random()-0.5)*0.045
            let radius = sqrt(max(0,1-y*y))
            let unit = Point(radius*sin(angle),y,radius*cos(angle))
            let (p,pigment,compression) = panel(unit)
            let normal = simd_normalize(unit/size)
            let axis = abs(normal.y)>0.9 ? Point(1,0,0) : Point(0,1,0)
            let tangent = simd_normalize(simd_cross(normal,axis))
            let bitangent = simd_cross(normal,tangent)
            let curl = sin(13*p.x+5*p.z+1.6*sin(11*p.y+3*p.z))
            let wave = cos(16*p.z+10*p.y+1.5*sin(9*p.x))
            let nap = Point(0.36*curl+0.61*p.x,-0.75+0.29*wave,0.65+0.24*wave)
            let lean = nap-normal*simd_dot(normal,nap)
            let jitter = tangent*(random()-0.5)+bitangent*(random()-0.5)
            let direction = normal*0.61+lean*0.87+jitter*0.46
            let lateral = simd_cross(direction,normal)
            let width = length*(0.055+random()*0.060)
            let edge = simd_normalize(lateral+tangent*0.001)*width
            let trim = compression*(0.80+0.12*wave+0.10*curl)
            let tip = p+direction*(length*trim*(0.66+0.56*random()))
            let shade = simd_normalize(normal+jitter*0.21+lean*0.105)
            let fiber = pigment*(0.85+random()*0.29+0.025*curl)
            let base = p-normal*0.001
            let v = Int32(vertices.count)
            point(base-edge,shade,fiber*0.72)
            point(base+edge,shade,fiber*0.72)
            point(tip,shade,fiber*1.22+Point(repeating:0.027))
            faces += [v,v+1,v+2]
        }
        func source<T>(_ a:[T],_ type:SCNGeometrySource.Semantic,_ components:Int) -> SCNGeometrySource {
            SCNGeometrySource(data:a.withUnsafeBytes { Data($0) },semantic:type,vectorCount:a.count,
                usesFloatComponents:true,componentsPerVector:components,bytesPerComponent:4,
                dataOffset:0,dataStride:MemoryLayout<T>.stride)
        }
        let geometry = SCNGeometry(sources:[source(vertices,.vertex,3),source(normals,.normal,3),source(colors,.color,4)],
                                   elements:[SCNGeometryElement(indices:faces,primitiveType:.triangles)])
        let cloth = SCNMaterial()
        cloth.lightingModel = .lambert
        cloth.diffuse.contents = Pigment.white
        cloth.isDoubleSided = true
        geometry.materials = [cloth]
        node.geometry = geometry
        return node
    }
    let center = Point(0,0,-0.23)
    let size = Point(1.1,1.06,1.25)
    _ = fabric(body,center,size,sky,122000,0.075,belly:true)
    let stem = fabric(tail,Point(0,0.35,0.36),Point(0.35,0.34,0.77),sky,7200,0.055)
    stem.simdEulerAngles.x = -0.78
    for s:Float in [-1,1] {
        let lobe = fabric(flukes,Point(s*0.32,0.12,0.015),Point(0.44,0.222,0.20),sky,4800,0.055)
        lobe.simdEulerAngles.z = s*0.56
        let fin = joint(body,Point(s*0.945,-0.14,-0.1),s < 0 ? "port" : "starboard")
        let paddle = fabric(fin,Point(s*0.19,-0.12,0.14),Point(0.405,0.228,0.268),sky,5600,0.055)
        paddle.simdEulerAngles = Point(0,-s*0.61,-s*0.52)
    }
    func front(_ x: Float,_ y: Float,_ depth: Float) -> Point {
        let u = x/size.x, v = y/size.y
        return Point(x,y,center.z-size.z*sqrt(max(0,1-u*u-v*v))-depth)
    }
    for s:Float in [-1,1] {
        let eye = joint(body,front(s*0.478,0.065,0.001),s < 0 ? "leftEye" : "rightEye")
        eye.simdEulerAngles.y = -s*0.47
        let bead = shape(eye,.zero,Point(0.109,0.111,0.087),0x181115)
        bead.name = "glass"
        let resin = bead.geometry!.firstMaterial!
        resin.lightingModel = .physicallyBased
        resin.roughness.contents = 0.13
        resin.metalness.contents = 0.08
        // Softbox catchlight for previews or until a room probe is available.
        for dx:Float in [-1,1] {
            for dy:Float in [-1,1] {
                let x:Float = 0.026+dx*0.011
                let y:Float = 0.042+dy*0.012
                let z = -0.087*sqrt(1-pow(x/0.109,2)-pow(y/0.111,2))
                let tile = SCNBox(width:0.019,height:0.021,length:0.003,chamferRadius:0.001)
                let glint = SCNNode(geometry:tile)
                glint.name = "softbox"
                glint.simdPosition = Point(x,y,z-0.002)
                glint.simdEulerAngles = Point(0.33,-0.23,0.08)
                tile.firstMaterial?.lightingModel = .constant
                tile.firstMaterial?.diffuse.contents = color(0xe5e0da)
                eye.addChildNode(glint)
            }
        }
        let cheek = joint(body,front(s*0.639,-0.066,0.041),"blush")
        cheek.simdEulerAngles.y = -s*0.67
        let patch = shape(cheek,.zero,Point(0.128,0.057,0.021),0xda7b83)
        patch.geometry?.firstMaterial?.lightingModel = .lambert
        for i in -14...14 {
            let u = Float(i)/15
            let k = sqrt(1-u*u)
            let thread = shape(cheek,Point(u*0.126,0,-0.020*k),Point(0.005,k*0.057,0.005),
                               i%3 == 0 ? 0xfda8a5 : 0xf39599)
            (thread.geometry as? SCNSphere)?.segmentCount = 8
            thread.simdEulerAngles.z = -0.15
        }
    }
    // A short arc of dark thread across the muzzle.
    for i in -12...12 {
        let u = Float(i)/12
        let stitch = shape(body,front(u*0.114,-0.037+0.054*u*u,0.042),
                           Point(0.019,0.016,0.016),0x452a25)
        stitch.geometry?.firstMaterial?.lightingModel = .lambert
    }
    root.enumerateChildNodes { node,_ in node.categoryBitMask = 4 }
    return root
}

// Same pose evaluation on the phone and in the offline previews.
final class WhalePose {
    let root, body, tail, flukes, port, starboard, leftEye, rightEye: SCNNode
    let bubbles = SCNNode()
    private var burst = -1
    private var elapsed: Float = 0
    private var age: Float = 0
    private var previousSpeed: Float = 0
    private var compression: Float = 0
    private var velocity: Float = 0
    private var finLag: Float = 0
    init(_ node: SCNNode) {
        root = node
        func part(_ name: String) -> SCNNode { node.childNode(withName:name,recursively:true)! }
        body = part("body")
        tail = part("tail")
        flukes = part("flukes")
        port = part("port")
        starboard = part("starboard")
        leftEye = part("leftEye")
        rightEye = part("rightEye")
        for i in 0..<8 {
            let sphere = SCNSphere(radius:CGFloat(0.008 + Double(i%3)*0.004))
            let m = SCNMaterial()
            m.diffuse.contents = Pigment(red:0.42,green:0.91,blue:1,alpha:0.55)
            m.specular.contents = Pigment.white
            m.lightingModel = .blinn
            m.writesToDepthBuffer = false
            sphere.materials = [m]
            let bubble = SCNNode(geometry:sphere)
            bubble.isHidden = true
            bubbles.addChildNode(bubble)
        }
    }
    func reset() {
        previousSpeed = 0; compression = 0; velocity = 0; finLag = 0
        age = 0; elapsed = 0; burst = -1
        bubbles.isHidden = true
    }
    func show(_ fish: Swim, dt: Float) {
        if bubbles.parent == nil { root.parent?.addChildNode(bubbles) }
        age += dt
        root.simdPosition = fish.position
        let up = abs(fish.heading.y) > 0.995 ? Point(0,0,1) : Point(0,1,0)
        root.simdLook(at:fish.position+fish.heading,up:up,localFront:Point(0,0,-1))
        let t = fish.actionTime
        let playing = fish.activity == .playing
        let watching = fish.activity == .watching
        let u = min(1,max(0,(t-0.22)/1.32))
        let roll: Float = playing ? (2*Float.pi)*u*u*(3-2*u) : 0
        let tilt: Float = watching ? 0.27*sin(min(1,t/3.4)*Float.pi) : 0
        let stroke = fish.stroke
        let power = 0.45+fish.speed*2
        let flex = max(-0.4,min(0.4,fish.bend))
        // Damped stuffing response with approximately constant volume.
        let step = min(dt,0.04)
        velocity += (previousSpeed-fish.speed)*1.2
        previousSpeed = fish.speed
        if playing && burst != fish.playCount { velocity -= 1.5 }
        velocity += (-116*compression-9.5*velocity)*step
        compression = min(0.1,max(-0.115,compression+velocity*step))
        let height = 1+compression+0.012*sin(age*2.4)
        let width = 1/sqrt(height)
        body.simdScale = Point(width,height,width)
        finLag += (flex-finLag)*min(1,dt*6)
        body.simdEulerAngles = Point(0.045*sin(stroke),0.12*flex,roll+tilt-0.65*flex)
        body.simdPosition.y = 0.055*sin(stroke*0.66)
        tail.simdEulerAngles = Point(0.26*power*sin(stroke-0.6),-0.80*flex,0)
        flukes.simdEulerAngles = Point(0.39*power*sin(stroke-1.35),0.71-0.54*finLag,0)
        let flap = 0.22*sin(stroke*0.8)
        port.simdEulerAngles.x = flap + finLag
        starboard.simdEulerAngles.x = flap - finLag
        let blinkTime = (age+1.6).truncatingRemainder(dividingBy:4.3)
        let blink = playing ? abs(t-0.18) : abs(blinkTime-0.12)
        let lid = min(1,0.09+blink*8)
        leftEye.simdScale.y = lid
        rightEye.simdScale.y = lid
        if playing && burst != fish.playCount {
            burst = fish.playCount
            elapsed = 0
            bubbles.isHidden = false
            bubbles.simdWorldPosition = root.simdConvertPosition(Point(0,0.65,-1.24),to:nil)
        }
        guard burst >= 0 else { return }
        elapsed += dt
        bubbles.isHidden = elapsed > 2.4
        guard !bubbles.isHidden else { return }
        for (i,n) in bubbles.childNodes.enumerated() {
            let f = Float(i)
            let a = elapsed-f*0.103
            n.isHidden = a < 0 || a > 1.6
            guard !n.isHidden else { continue }
            n.simdPosition = Point(sin(a*4+f)*0.045,a*(0.15+0.012*f),cos(f*2)*0.043)
            n.opacity = CGFloat(min(1,(1.6-a)*2.6))
            n.simdScale = Point(repeating:min(1,a*6))
        }
    }
}

// A soft footprint for diffuse overhead light. World units are metres.
func plushShadow() -> SCNNode {
    let mesh = SCNPlane(width:1,height:1)
    let m = SCNMaterial()
    let side = 128
    let space = CGColorSpaceCreateDeviceRGB()
    if let ctx = CGContext(data:nil,width:side,height:side,bitsPerComponent:8,bytesPerRow:side*4,
                           space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) {
        let stops:[CGFloat] = [0,0.25,0.5,0.75,1]
        let values:[CGFloat] = [0.09,0.05,0.03,0.95, 0.09,0.05,0.03,0.72,
                                0.09,0.05,0.03,0.30, 0.09,0.05,0.03,0.06, 0,0,0,0]
        if let ramp = CGGradient(colorSpace:space,colorComponents:values,locations:stops,count:5) {
            let center = CGPoint(x:64,y:64)
            ctx.drawRadialGradient(ramp,startCenter:center,startRadius:0,endCenter:center,endRadius:64,options:[])
        }
        m.diffuse.contents = ctx.makeImage()
    } else { m.transparency = 0 }
    m.lightingModel = .constant
    m.writesToDepthBuffer = false
    m.blendMode = .alpha
    mesh.materials = [m]
    let node = SCNNode(geometry:mesh)
    node.simdEulerAngles.x = -.pi/2
    node.categoryBitMask = 8
    node.renderingOrder = -1
    return node
}
