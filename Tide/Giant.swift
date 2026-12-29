import SceneKit

// Local forward is -Z. Each joint rotates about its attachment point.
func makeLeviathan() -> SCNNode {
    let root = SCNNode()
    root.simdScale = Point(repeating: 1)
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
    let tail = joint(body,Point(0,-0.04,0.51),"tail")
    let flukes = joint(tail,Point(0,0.07,1.19),"flukes")
    flukes.simdEulerAngles.y = 0.0
    let left=joint(body,Point(-0.326,-0.046,-0.67),"port")
    let right=joint(body,Point(0.326,-0.046,-0.67),"starboard")
    if Studio.load("Ocean",joints:["body":body,"tail":tail,"flukes":flukes,"port":left,"starboard":right]) != nil {
        root.name="Ocean"
        return root
    }
    left.removeFromParentNode(); right.removeFromParentNode()
    typealias RGBA = SIMD4<Float>
    func ramp(_ x:Float) -> Float { let u = min(1,max(0,x)); return u*u*(3-2*u) }
    func mix(_ a:Point,_ b:Point,_ t:Float) -> Point { a+(b-a)*t }
    let indigo = Point(0.018,0.036,0.056)
    let azure = Point(0.074,0.122,0.146)
    let ivory = Point(0.43,0.51,0.51)

    // Closed rings share vertices along both seams. Colour is in linear RGB.
    func surface(_ parent: SCNNode, _ rings:Int, _ count:Int, _ reverse:Bool = false,
                 _ spine: Bool = false, sample:(Float,Float)->(Point,Point)) {
        var points = [Point](), colors = [RGBA](), indices = [Int32]()
        var weights = [RGBA](), bones = [SIMD4<UInt16>]()
        for j in 0...rings {
            for i in 0..<count {
                let (p,c) = sample(Float(j)/Float(rings),Float(i)/Float(count)*2*Float.pi)
                points.append(p)
                colors.append(RGBA(c,1))
                if spine {
                    let w = ramp((p.z-0.05)/1.16)
                    weights.append(RGBA(1-w,w,0,0))
                    bones.append(SIMD4<UInt16>(0,1,0,0))
                }
                if j == 0 { continue }
                let a = Int32((j-1)*count+i), b = Int32((j-1)*count+(i+1)%count)
                let c1 = a+Int32(count), d = b+Int32(count)
                indices += reverse ? [a,b,c1,b,d,c1] : [a,c1,b,b,c1,d]
            }
        }
        var normals = [SCNVector3]()
        for i in points.indices {
            let j = i/count, k = i%count
            let across = points[j*count+(k+1)%count]-points[j*count+(k+count-1)%count]
            let along = points[min(rings,j+1)*count+k]-points[max(0,j-1)*count+k]
            let normal = simd_cross(along,across)*(reverse ? -1 : Float(1))
            normals.append(SCNVector3(simd_normalize(normal)))
        }
        func source<T>(_ values:[T],_ type:SCNGeometrySource.Semantic,_ floating:Bool) -> SCNGeometrySource {
            let data = values.withUnsafeBytes { Data($0) }
            return SCNGeometrySource(data:data,semantic:type,vectorCount:values.count,
                usesFloatComponents:floating,componentsPerVector:4,bytesPerComponent:floating ? 4:2,
                dataOffset:0,dataStride:MemoryLayout<T>.stride)
        }
        let geo = SCNGeometry(sources:[SCNGeometrySource(vertices:points.map {SCNVector3($0)}),
            SCNGeometrySource(normals:normals),source(colors,.color,true)],
            elements:[SCNGeometryElement(indices:indices,primitiveType:.triangles)])
        let m = SCNMaterial()
        m.diffuse.contents = Pigment.white
        m.specular.contents = color(0x656966)
        m.shininess = 0.50
        m.lightingModel = .blinn
        m.isDoubleSided = true
        geo.materials = [m]
        let n = SCNNode(geometry:geo)
        parent.addChildNode(n)
        if spine {
            // The skin blends the two bones rather than intersecting rigid pieces.
            let bind = [NSValue(scnMatrix4:SCNMatrix4Identity),NSValue(scnMatrix4:SCNMatrix4Invert(tail.transform))]
            n.skinner = SCNSkinner(baseGeometry:geo,bones:[body,tail],boneInverseBindTransforms:bind,
                boneWeights:source(weights,.boneWeights,true),boneIndices:source(bones,.boneIndices,false))
            n.skinner?.skeleton = body
        }
    }

    // Length, centreline, beam, depth and ventral boundary for each station.
    let stations: [(Float,Float,Float,Float,Float)] = [
        (-2.06,0.024,0.003,0.003,1.57),(-2.04,0.024,0.139,0.052,1.65),
        (-1.98,0.025,0.21,0.093,1.75),(-1.85,0.026,0.267,0.135,1.80),
        (-1.6,0.035,0.315,0.20,1.83),(-1.31,0.035,0.334,0.263,1.79),
        (-1.05,0.022,0.346,0.312,1.67),(-0.83,0,0.354,0.342,1.74),
        (-0.54,-0.015,0.353,0.36,1.97),(-0.21,-0.02,0.327,0.356,2.08),
        (0.21,-0.024,0.28,0.297,2.15),(0.55,-0.03,0.212,0.235,2.22),
        (0.88,-0.04,0.147,0.178,2.38),(1.18,-0.035,0.09,0.124,2.55),
        (1.42,-0.012,0.063,0.09,2.67),(1.63,0.023,0.065,0.058,2.78),
        (1.76,0.03,0.039,0.033,2.82),(1.80,0.035,0.002,0.002,2.95)]
    func grain(_ p:Point) -> Float {
        let cell = floor(p)
        let d = p-cell
        let k = d*d*(3-2*d)
        func hash(_ v:Point)->Float {
            var q = SIMD3<Int32>(v)
            q = (q &* Cell(73856093,19349663,83492791))
            var x = UInt32(bitPattern:q.x ^ q.y ^ q.z)
            x = (x ^ (x >> 16)) &* 0x7feb352d
            return Float((x ^ (x >> 15)) & 65535)/65535
        }
        func layer(_ z:Float) -> Float {
            func row(_ y:Float) -> Float {
                let a=hash(cell+Point(0,y,z)), b=hash(cell+Point(1,y,z))
                return a+(b-a)*k.x
            }
            return row(0)*(1-k.y)+row(1)*k.y
        }
        return layer(0)*(1-k.z)+layer(1)*k.z
    }
    func section(_ t:Float) -> (Float,Float,Float,Float,Float) {
        let f = t*Float(stations.count-1), i = min(Int(f),stations.count-2)
        let a = stations[max(0,i-1)], b = stations[i], c = stations[i+1], d = stations[min(i+2,stations.count-1)]
        let u = f-Float(i)
        func cubic(_ x:Float,_ y:Float,_ z:Float,_ w:Float)->Float {
            let m = (z-x)*0.5, n = (w-y)*0.5
            let k = 2*(y-z)+m+n
            return y+u*(m+u*(3*(z-y)-2*m-n+u*k))
        }
        return (cubic(a.0,b.0,c.0,d.0),cubic(a.1,b.1,c.1,d.1),cubic(a.2,b.2,c.2,d.2),
                cubic(a.3,b.3,c.3,d.3),cubic(a.4,b.4,c.4,d.4))
    }
    surface(body,218,256,false,true) { t, theta in
        let (z,y,w,h,boundary) = section(t)
        let a = theta > .pi ? 2*Float.pi-theta : theta
        let sign:Float = theta > .pi ? -1 : 1
        // Concentrate rings of vertices along the mouth line.
        let u = a / Float.pi
        let angle = u < 0.5 ? boundary*u*2 : boundary+(u-0.5)*2*(Float.pi-boundary)
        let belly = max(0,2*u-1)
        let chin = ramp((-z+0.34)/0.75)*ramp((z+1.94)/0.42)
        let furrow = pow(max(0,cos(belly*Float.pi*24)),4)*chin*ramp(belly*6)
        let lip = ramp((-0.82-z)/0.15)*ramp((z+2.08)/0.08)
        let line = exp(-pow((u-0.50)*105,2))*lip
        let radius = 1-0.017*furrow-0.021*line
        let x = sign*w*sin(angle)*radius
        let p = Point(x,y+h*cos(angle)*radius,z)
        let patch = grain(p*9)*0.44+grain(p*27)*0.35+grain(p*64)*0.21
        let spot = ramp((patch-0.53)*6)
        let grainColor = (0.72+patch*0.50+grain(p*121)*0.13)
        var pigment = mix(indigo,azure,ramp(u*1.84))
        pigment += Point(0.068,0.080,0.077)*spot
        let pale = ivory*(1-0.38*furrow)
        let edge = ramp((u-0.53+0.044*(patch-0.5))*4.3)
        pigment = mix(pigment,pale,edge)*grainColor
        pigment = mix(pigment,Point(0.003,0.005,0.007),line)
        return (p,pigment)
    }

    // Broad horizontal flukes with a central notch and swept tips.
    for s: Float in [-1,1] {
        surface(flukes,44,32,s>0) { t,a in
            let chord = 0.09*(1-t)+0.12*sin(.pi*t)+0.002
            let center = 0.052+0.24*t*t-0.02*sin(.pi*t)
            let h = 0.041*(1-t)+0.022*sin(.pi*t)+0.002
            let z = center+chord*sin(a)
            let y = 0.025*t*t+0.05*z+h*cos(a)
            let c = mix(indigo,azure,0.48+0.28*t)
            return (Point(s*(0.6*t-0.009),y,z),mix(c,ivory,0.6*ramp(-cos(a)*3)*t))
        }
        let fin = joint(body,Point(s*0.298,-0.114,-0.66),s < 0 ? "port" : "starboard")
        surface(fin,54,32,s>0) { t,a in
            let chord = 0.095*(1-t)+0.047*sin(.pi*t)+0.003
            let h = 0.046*(1-t)+0.002*sin(.pi*t)+0.002
            let z = 0.53*t+0.13*t*t+chord*sin(a)
            let y = -0.23*t+0.044*sin(2*Float.pi*t)+h*cos(a)
            let x = s*(0.46*t+0.068*sin(.pi*t))
            let c = mix(azure,indigo,0.28+0.54*t)
            return (Point(x,y,z),mix(c,ivory,ramp(-cos(a)*3)*0.78))
        }
        shape(body,Point(s*0.347,-0.028,-0.976),Point(0.009,0.013,0.023),0x14181c)
        shape(body,Point(s*0.034,0.333,-1.042),Point(0.016,0.009,0.050),0x14232b).simdEulerAngles.y = s*0.25
    }
    surface(tail,30,32,true) { t,a in
        let z = 0.30+0.163*t*t+0.15*(1.005-t)*cos(a)
        let x = (0.03*(1-t)+0.001)*sin(a)
        return (Point(x,0.16+0.12*t-0.20*(z-0.3),z),mix(indigo,azure,0.20*t))
    }
    return root
}

final class Giant {
    let node = makeLeviathan()
    private lazy var tail = node.childNode(withName:"tail",recursively:true)!
    private lazy var flukes = node.childNode(withName:"flukes",recursively:true)!
    private lazy var fins = ["port","starboard"].map { node.childNode(withName:$0,recursively:true)! }
    func pose(_ t:Float) {
        let wave = t*1.42
        tail.simdEulerAngles = Point(0.24*sin(wave),0.085*cos(wave*0.48),0)
        flukes.simdEulerAngles.x = 0.34*sin(wave-1.2)
        if node.name=="Ocean" {
            flukes.simdEulerAngles.z = -0.22+0.19*sin(wave*0.7)
            fins[0].simdEulerAngles.z = 0.36
            fins[1].simdEulerAngles.z = -0.36
            fins[0].simdEulerAngles.y = 0.65
            fins[1].simdEulerAngles.y = -0.65
        }
        fins[0].simdEulerAngles.x = 0.23*sin(wave*0.58)
        fins[1].simdEulerAngles.x = 0.22*sin(wave*0.58+0.7)
    }
}
