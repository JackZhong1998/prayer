import ARKit

@MainActor enum SacredWall {
    static func install(on root: SCNNode, window: Bool, glow: SCNNode) {
        glow.light = SCNLight()
        glow.light?.type = .omni
        glow.light?.intensity = 65
        glow.light?.attenuationEndDistance = 1.5
        glow.light?.color = UIColor(red:1,green:0.78,blue:0.48,alpha:1)
        glow.position = SCNVector3(0,0.22,0.54)
        root.addChildNode(glow)
        if window { portal(root) } else { sanctuary(root) }
    }

    @discardableResult static func put(_ parent: SCNNode, _ shape: SCNGeometry,
                                       _ tint: UIColor, _ x: Float, _ y: Float, _ z: Float) -> SCNNode {
        let node = SCNNode(geometry:shape)
        node.position = SCNVector3(x,y,z)
        shape.firstMaterial?.diffuse.contents = tint
        parent.addChildNode(node)
        return node
    }

    static let gold = UIColor(red:0.85,green:0.57,blue:0.23,alpha:1)
    static let stone = UIColor(red:0.96,green:0.84,blue:0.67,alpha:1)

    // Reuse one satin finish and one porous limestone texture across scene rebuilds.
    static let satin = finish(metal:true)
    static let limestone = finish(metal:false)

    static func finish(metal: Bool) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size:CGSize(width:768,height:768),format:format).image { ctx in
            let c = ctx.cgContext
            let shades: [CGFloat] = metal ? [0.57,1,0.68,0.92,0.48] : [0.96,0.88,1]
            let palette = shades.map { v in
                (metal ? UIColor(red:v,green:v*0.68,blue:v*0.27,alpha:1) :
                    UIColor(red:v,green:v*0.86,blue:v*0.70,alpha:1)).cgColor
            }
            let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:palette as CFArray,locations:nil)!
            c.drawLinearGradient(gradient,start:.zero,end:CGPoint(x:500,y:768),options:[.drawsAfterEndLocation])
            var seed: UInt32 = 1234
            func sample() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat(seed)/CGFloat(UInt32.max)
            }
            for _ in 0..<(metal ? 4000 : 32000) {
                c.setFillColor(gray:sample(),alpha:metal ? 0.1 : 0.16)
                let x = sample()*768, y = sample()*768
                c.fillEllipse(in:CGRect(x:x,y:y,width:metal ? 115 : 1+sample()*4,height:metal ? 0.7 : 1+sample()*2))
            }
        }
    }

    static func cross(_ root: SCNNode, scale: Float, x: Float, y: Float, z: Float) {
        let path = UIBezierPath()
        path.move(to:CGPoint(x:-3,y:42))
        for (u,v) in [(3,42),(3,3),(42,3),(42,-3),(3,-3),(3,-102),(-3,-102),(-3,-3),(-42,-3),(-42,3),(-3,3)] {
            path.addLine(to:CGPoint(x:u,y:v))
        }
        path.close()
        let shape = SCNShape(path:path,extrusionDepth:5)
        shape.chamferRadius = 1.15
        let node = put(root,shape,gold,x,y,z)
        node.simdScale = SIMD3(repeating:scale*0.01)
        let m = shape.firstMaterial!
        m.diffuse.contents = satin
        m.lightingModel = .blinn
        m.specular.contents = UIColor(red:1,green:0.9,blue:0.64,alpha:1)
        m.shininess = 0.42
        m.emission.contents = UIColor(red:0.24,green:0.12,blue:0.03,alpha:1)
    }

    static func luminous(_ root: SCNNode, image: UIImage, width: CGFloat, height: CGFloat,
                         x: Float, y: Float, z: Float) -> SCNNode {
        let node = put(root,SCNPlane(width:width,height:height),.white,x,y,z)
        let m = node.geometry!.firstMaterial!
        m.lightingModel = .constant
        m.diffuse.contents = image
        m.blendMode = .add
        m.writesToDepthBuffer = false
        node.renderingOrder = 10
        return node
    }

    static func sanctuary(_ root: SCNNode) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let light = UIGraphicsImageRenderer(size:CGSize(width:1536,height:2048),format:format).image { ctx in
            let c = ctx.cgContext
            c.translateBy(x:768,y:720)
            let amber = UIColor(red:1,green:0.64,blue:0.24,alpha:1)
            for blur: CGFloat in [170,75,28] {
                c.setShadow(offset:.zero,blur:blur,color:amber.cgColor)
                amber.setFill()
                c.fill(CGRect(x:-28,y:-418,width:56,height:1436))
                c.fill(CGRect(x:-418,y:-28,width:836,height:56))
            }
            c.setShadow(offset:.zero,blur:0,color:nil)
            UIColor(red:1,green:0.82,blue:0.49,alpha:0.85).setFill()
            for i in 0..<56 {
                c.rotate(by:.pi/28)
                if i % 14 == 13 { continue }
                let ray = UIBezierPath()
                ray.move(to:CGPoint(x:48,y:-2.1))
                ray.addLine(to:CGPoint(x:i.isMultiple(of:2) ? 315 : 408,y:0))
                ray.addLine(to:CGPoint(x:48,y:2.1))
                ray.fill()
            }
        }
        _ = luminous(root,image:light,width:1.536,height:2.048,x:0,y:-0.004,z:0.002)
        cross(root,scale:1,x:0,y:0.30,z:0.046)
        let verse = SCNText(string:"Be still, and know that I am God.",extrusionDepth:0.4)
        verse.font = UIFont(name:"Baskerville",size:40)
        verse.flatness = 0.22
        let text = put(root,verse,gold,0,-0.833,0.008)
        let (lo,hi) = text.boundingBox
        text.pivot = SCNMatrix4MakeTranslation((hi.x+lo.x)/2,0,0)
        text.simdScale = SIMD3(repeating:0.82/(hi.x-lo.x))
        verse.firstMaterial?.emission.contents = gold.withAlphaComponent(0.45)

        put(root,SCNBox(width:0.42,height:0.024,length:0.17,chamferRadius:0.006),gold,0.60,-0.99,0.085)
        let halo = UIGraphicsImageRenderer(size:CGSize(width:256,height:256),format:format).image { ctx in
            let colors = [UIColor.white.cgColor, UIColor.orange.withAlphaComponent(0.23).cgColor, UIColor.clear.cgColor]
            let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:[0,0.19,1])!
            let p = CGPoint(x:128,y:128)
            ctx.cgContext.drawRadialGradient(gradient,startCenter:p,startRadius:0,endCenter:p,endRadius:128,options:[])
        }
        for (i,h) in [Float(0.09),0.17,0.13,0.215,0.105].enumerated() {
            let x = 0.45+Float(i)*0.075
            let z: Float = i.isMultiple(of:2) ? 0.12 : 0.054
            let wax = SCNCylinder(radius:0.037,height:CGFloat(h))
            put(root,wax,stone,x,-0.978+h/2,z)
            wax.firstMaterial?.emission.contents = UIColor(red:0.49,green:0.24,blue:0.05,alpha:1)
            let fire = put(root,SCNSphere(radius:0.006),.white,x,-0.96+h,z)
            fire.scale.y = 2.7
            fire.geometry?.firstMaterial?.emission.contents = UIColor.white
            let bloom = luminous(root,image:halo,width:0.23,height:0.23,x:x,y:-0.96+h,z:z+0.009)
            let period = 0.15+Double(i)*0.024
            bloom.runAction(.repeatForever(.sequence([.fadeOpacity(to:0.61,duration:period),.fadeIn(duration:period*1.4)])))
            fire.runAction(.repeatForever(.sequence([.rotateBy(x:0,y:0,z:0.2,duration:period),.rotateBy(x:0,y:0,z:-0.2,duration:period)])))
        }
    }

    // Paths use centimetres. Local z = 0 lies on the real wall.
    static func arch(_ inset: CGFloat) -> UIBezierPath {
        let r = 71-inset
        let p = UIBezierPath()
        p.move(to:CGPoint(x:-r,y:-88+inset))
        p.addLine(to:CGPoint(x:r,y:-88+inset))
        p.addArc(withCenter:CGPoint(x:0,y:22),radius:r,startAngle:0,endAngle:.pi,clockwise:true)
        p.close()
        p.flatness = 0.06
        return p
    }

    static func portal(_ root: SCNNode) {
        // Only write depth outside the opening. The camera feed remains visible there.
        let mask = UIBezierPath(rect:CGRect(x:-5000,y:-5000,width:10000,height:10000))
        mask.append(arch(-2).reversing())
        mask.usesEvenOddFillRule = true
        let blocker = put(root,SCNShape(path:mask,extrusionDepth:0),.black,0,0,0)
        blocker.simdScale = SIMD3(repeating:0.01)
        blocker.name = "portalMask"
        blocker.renderingOrder = -100
        let depth = blocker.geometry!.firstMaterial!
        depth.colorBufferWriteMask = []
        depth.isDoubleSided = true
        depth.writesToDepthBuffer = true

        let rim = arch(-7)
        rim.append(arch(0).reversing())
        rim.usesEvenOddFillRule = true
        let frame = SCNShape(path:rim,extrusionDepth:19)
        frame.chamferRadius = 0.65
        let border = put(root,frame,stone,0,0,-0.067)
        frame.firstMaterial?.diffuse.contents = limestone
        border.simdScale = SIMD3(repeating:0.01)
        put(root,SCNBox(width:1.61,height:0.055,length:0.31,chamferRadius:0.008),stone,0,-0.903,-0.005)
        put(root,SCNCylinder(radius:0.046,height:0.012),gold,0.43,-0.87,0.064)
        cross(root,scale:0.134,x:0.43,y:-0.728,z:0.064)

        // Independent world-space layers provide binocular and motion parallax.
        let sky = put(root,SCNPlane(width:10,height:6.67),.white,0,0.21,-3.9)
        sky.geometry?.firstMaterial?.lightingModel = .constant
        sky.geometry?.firstMaterial?.diffuse.contents = UIImage(named:"Wallsky")
        for i in 0...1 {
            let near = i == 1
            let bank = put(root,SCNPlane(width:6,height:3.2),.white,near ? -0.48 : 0.12,
                           near ? -0.77 : -0.64,near ? -0.53 : -1.42)
            let m = bank.geometry!.firstMaterial!
            m.lightingModel = .constant
            m.diffuse.contents = UIImage(named:"Wallcloud")
            m.writesToDepthBuffer = false
            bank.renderingOrder = i+1
            let drift = SCNAction.moveBy(x:near ? 1.15 : 0.66,y:0.036,z:0,duration:near ? 49 : 71)
            drift.timingMode = .easeInEaseOut
            bank.runAction(.repeatForever(.sequence([drift,drift.reversed()])))
        }
        // A colourless hit target keeps dragging independent of the distant scenery.
        let target = put(root,SCNPlane(width:1.4,height:1.26),.clear,0,-0.21,0.001)
        target.name = "opening"
        target.geometry?.firstMaterial?.writesToDepthBuffer = false
        for i in 0...1 { dove(root,index:i) }
    }

    static func dove(_ root: SCNNode, index: Int) {
        let bird = SCNNode()
        root.addChildNode(bird)
        func oval(_ parent: SCNNode, _ x: Float, _ y: Float, _ z: Float, _ scale: SCNVector3) -> SCNNode {
            let sphere = SCNSphere(radius:0.01)
            sphere.segmentCount = 12
            sphere.firstMaterial?.emission.contents = UIColor(white:0.95,alpha:1)
            let n = put(parent,sphere,.white,x,y,z)
            n.scale = scale
            return n
        }
        _ = oval(bird,0,0,0,SCNVector3(2.6,1.15,1.05))
        _ = oval(bird,0.021,0.009,0,SCNVector3(0.86,0.86,0.86))
        _ = oval(bird,-0.029,-0.003,0,SCNVector3(1.9,0.36,1.25))
        for side: Float in [-1,1] {
            let wing = SCNNode()
            bird.addChildNode(wing)
            _ = oval(wing,0,0,side*0.021,SCNVector3(1.65,0.46,2.4))
            let tip = SCNNode()
            tip.position.z = side*0.034
            wing.addChildNode(tip)
            for j in 0..<5 {
                let f = Float(j)
                let feather = oval(tip,-0.018+0.006*f,0,side*(0.009+f*0.003),SCNVector3(0.49,0.18,1.55+0.21*f))
                feather.eulerAngles.y = side*(f-3)*0.17
            }
            let phase = Float(index)*2
            wing.runAction(.repeatForever(.customAction(duration:1.6) { n,t in
                let a = Float(t)*Float.pi*5+phase
                n.eulerAngles.x = -side*(0.39+0.74*cos(a))
                n.childNodes.last?.eulerAngles.x = side*0.47*sin(a)
            }))
        }
        bird.runAction(.repeatForever(.customAction(duration:18) { n,t in
            let a = Float(t)*Float.pi/9+Float(index)*0.68
            n.position = SCNVector3(0.81*sin(a),0.30+Float(index)*0.15+0.085*sin(2*a),-1.85+0.62*cos(a))
            n.eulerAngles.y = atan2(0.62*sin(a),0.81*cos(a))
            n.eulerAngles.z = 0.16*cos(2*a)
            n.eulerAngles.x = 0.27
        }))
    }
}
