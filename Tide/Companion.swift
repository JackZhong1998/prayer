import SceneKit

// Metres, +Y up, +Z toward the viewer. Joint origins are anatomical pivots.
final class Companion {
    enum Act: String { case idle="等你", walk="走动", sit="坐下", wave="挥手", dance="跳舞", smile="微笑", surprise="惊讶" }
    let node = SCNNode(), stool = SCNNode(), badge = SCNNode()
    let hips = SCNNode(), torso = SCNNode(), head = SCNNode(), train = SCNNode(), tail = SCNNode()
    private var eyes=[SCNNode](), brows=[SCNNode](), shoulders=[SCNNode](), elbows=[SCNNode]()
    private var thighs=[SCNNode](), knees=[SCNNode](), skirts=[SCNMorpher]()
    private var mouth = SCNNode(), grin = SCNNode()
    private let hair=0x334171, lightHair=0x739ec4, navy=0x222347, dress=0x424d80, white=0xfff8f2
    private let skin=0xffd6c5, dark=0x271e38, gold=0xe6b87c
    private var paints = [Int:SCNMaterial]()
    private func paint(_ c:Int) -> SCNMaterial {
        if let m = paints[c] { return m }
        let m = SCNMaterial()
        let ink = Pigment(red:CGFloat(c>>16)/255,green:CGFloat((c>>8)&255)/255,blue:CGFloat(c&255)/255,alpha:1)
        m.diffuse.contents=ink
        m.emission.contents=ink
        m.emission.intensity=0.24
        m.isDoubleSided=true
        m.lightingModel = .lambert
        paints[c]=m
        return m
    }
    @discardableResult private func put(_ parent:SCNNode,_ pos:Point,_ n:SCNNode=SCNNode()) -> SCNNode {
        parent.addChildNode(n); n.simdPosition=pos; return n
    }
    @discardableResult private func oval(_ parent:SCNNode,_ pos:Point,_ r:Point,_ c:Int,_ tilt:Float=0) -> SCNNode {
        let g = SCNSphere(radius:1)
        g.segmentCount = 20; g.materials=[paint(c)]
        let n=put(parent,pos,SCNNode(geometry:g)); n.simdScale=r; n.simdEulerAngles.z=tilt
        return n
    }
    private func grid(_ rows:Int,_ sides:Int,_ c:Int,_ sample:(Float,Float)->Point) -> SCNGeometry {
        var v=[Point](), idx=[Int32](), normals=[SCNVector3]()
        for j in 0...rows {
            for i in 0..<sides {
                v.append(sample(Float(j)/Float(rows),Float(i)*2*Float.pi/Float(sides)))
                if j == 0 { continue }
                let a=Int32((j-1)*sides+i), b=Int32((j-1)*sides+(i+1)%sides), k=Int32(sides)
                idx += [a,a+k,b,b,a+k,b+k]
            }
        }
        for i in v.indices {
            let j=i/sides, k=i%sides
            let a=v[min(rows,j+1)*sides+k]-v[max(0,j-1)*sides+k]
            let b=v[j*sides+(k+1)%sides]-v[j*sides+(k+sides-1)%sides]
            let n=simd_cross(a,b)
            normals.append(SCNVector3(simd_length_squared(n)>1e-22 ? simd_normalize(n):Point(0,0,1)))
        }
        let g=SCNGeometry(sources:[SCNGeometrySource(vertices:v.map {SCNVector3($0)}),SCNGeometrySource(normals:normals)],
                          elements:[SCNGeometryElement(indices:idx,primitiveType:.triangles)])
        g.materials=[paint(c)]
        return g
    }
    // A variable-width curved ribbon with an elliptical cross-section.
    @discardableResult private func lock(_ parent:SCNNode,_ points:[Point],_ widths:[Float],_ c:Int,_ depth:Float=0.65)->SCNNode {
        let m=points.count-1
        func sample(_ t:Float)->(Point,Float) {
            let f=max(0,min(1,t))*Float(m), i=min(m-1,Int(f)), u=f-Float(i)
            let a=points[max(i-1,0)], b=points[i], d=points[i+1], e=points[min(i+2,m)]
            let s=(d-a)*0.5, end=(e-b)*0.5
            let h=(b-d)*2+s+end
            let mid:Point = (d-b)*3 - s*2 - end
            let q:Point = b+(s+(mid+h*u)*u)*u
            return (q,widths[i]*(1-u)+widths[i+1]*u)
        }
        var previous=Point(1,0,0), axis=Point.zero, other=Point.zero, center=Point.zero
        let g=grid(m*5,10,c) { t,a in
            if a == 0 {
                let (p,r)=sample(t)
                let dir=simd_normalize(sample(t+0.004).0-sample(t-0.004).0)
                var lateral=simd_cross(dir,previous)
                if simd_length(lateral)<0.00001 { lateral=simd_cross(dir,Point(0,1,0)) }
                lateral=simd_normalize(lateral)
                previous=simd_cross(lateral,dir)
                axis=previous*r; other = -lateral*r*depth; center=p
            }
            return center+axis*cos(a)+other*sin(a)
        }
        return put(parent,.zero,SCNNode(geometry:g))
    }
    private func trim(_ parent:SCNNode,_ y:Float,_ r:Float,_ h:Float,_ c:Int) {
        let g=grid(3,48,c) { t,a in Point(r*sin(a),y-t*h,r*cos(a)) }
        put(parent,.zero,SCNNode(geometry:g))
    }
    private var lids=[[SCNMorpher]]()
    private var lips=[SCNMorpher]()
    private var wrists=[SCNNode]()
    private var locks=[SCNMorpher]()
    private var drift:Float=0.25, speed:Float=0
    private var hems=[SCNNode]()
    private var studio=false
    private func loadLan()->Bool {
        var joints=["hips":hips,"torso":torso,"head":head,"train":train,"tail":tail,"mouth":mouth,"grin":grin]
        for i in 0..<2 {
            for base in ["eye","brow","arm","low","leg","knee","hem","wrist"] { joints[base+String(i)]=SCNNode() }
        }
        guard let parts=Studio.load("Lan",joints:joints) else { return false }
        skirts=parts.filter{$0.parent === hips}.compactMap{$0.morpher}
        locks=train.childNodes.compactMap{$0.morpher}
        lips=mouth.childNodes.compactMap{$0.morpher}
        put(head,Point(0,-0.083,0.115),mouth)
        put(head,Point(0,-0.083,0.115),grin)
        for i in 0..<2 {
            let s:Float=i==0 ? -1:1
            func attach(_ name:String,_ par:SCNNode,_ p:Point)->SCNNode {
                put(par,p,joints[name+String(i)]!)
            }
            hems.append(attach("hem",hips,Point(s*0.202,-0.496,0.373)))
            let eye=attach("eye",head,Point(s*0.057,-0.021,0.11354))
            let brow=attach("brow",head,Point(s*0.057,0.026,0.11273))
            lids.append(eye.childNodes.compactMap{$0.morpher})
            eyes.append(eye);brows.append(brow)
            let arm=attach("arm",torso,Point(s*0.164,0.352,0))
            shoulders.append(arm);elbows.append(attach("low",arm,Point(0,-0.255,0)))
            wrists.append(attach("wrist",elbows[i],Point(0,-0.232,0)))
            let leg=attach("leg",hips,Point(s*0.078,0,0))
            thighs.append(leg);knees.append(attach("knee",leg,Point(0,-0.395,0)))
        }
        head.simdScale=Point(0.91,0.925,0.91)
        node.name="Lan"
        return true
    }
    init() {
        put(node,Point(0,0.86,0),hips)
        put(hips,.zero,torso)
        put(torso,Point(0,0.59,0.008),head)
        put(torso,Point(0,0.52,-0.065),train)
        put(hips,Point(0,0.04,-0.13),tail)
        put(node,Point(0,0,-0.1),stool)
        let cushion=SCNCylinder(radius:0.19,height:0.07)
        cushion.materials=[paint(hair)]
        put(stool,Point(0,0.386,0),SCNNode(geometry:cushion))
        trim(stool,0.38,0.192,0.012,gold)
        for x: Float in [-0.12,0.12] {
            for z: Float in [-0.10,0.10] {
                let leg=SCNCylinder(radius:0.016,height:0.36)
                leg.materials=[paint(0x674736)]
                put(stool,Point(x,0.18,z),SCNNode(geometry:leg))
            }
        }
        stool.isHidden=true
        studio=loadLan()
        if !studio {
            makeHead()
            outfit()
            for s:Float in [-1,1] { limbs(s) }
        }
        node.enumerateChildNodes { n,_ in n.categoryBitMask=16 }
    }
    private func makeHead() {
        let face=grid(32,48,skin) { t,a in
            let polar=0.006+t*3.129, h=cos(polar), k=sin(polar)
            let taper = 1+min(0,h+0.27)*0.32
            return Point(0.145*k*taper*sin(a),0.158*h,0.138*k*cos(a))
        }
        put(head,.zero,SCNNode(geometry:face))
        oval(head,Point(0,0.038,-0.042),Point(0.17,0.17,0.158),hair)
        for s:Float in [-1,1] {
            let center=put(head,Point(s*0.057,-0.016,0.127))
            center.simdEulerAngles.y=s*0.40
            let eye=put(center,.zero)
            eyes.append(eye)
            oval(eye,.zero,Point(0.037,0.029,0.009),white)
            oval(eye,Point(-s*0.002,0,0.006),Point(0.024,0.029,0.007),0x253051)
            oval(eye,Point(-s*0.002,-0.006,0.010),Point(0.021,0.021,0.006),0x448bc0)
            oval(eye,Point(0,0.002,0.014),Point(0.011,0.017,0.004),0x172445)
            oval(eye,Point(-0.009,0.011,0.018),Point(repeating:0.0067),0xffffff)
            oval(eye,Point(0.008,-0.012,0.017),Point(repeating:0.0038),0xe1ffff)
            lock(eye,[Point(-s*0.036,0.007,0.011),Point(0,0.024,0.013),Point(s*0.031,0.017,0.012),Point(s*0.046,0.025,0.006)],[0.001,0.004,0.006,0.0005],dark)
            brows.append(lock(center,[Point(-s*0.025,0.042,0.001),Point(0,0.048,0.002),Point(s*0.029,0.042,0.001)],[0.001,0.003,0.0005],hair))
            oval(center,Point(0,-0.039,-0.008),Point(0.026,0.008,0.003),0xfcacab)
            oval(head,Point(s*0.137,-0.033,0),Point(0.015,0.027,0.015),skin)
            lock(head,[Point(s*0.122,0.025,-0.016),Point(s*0.181,-0.009,-0.045),Point(s*0.268,-0.04,-0.08)],[0.046,0.04,0.002],navy)
            lock(head,[Point(s*0.161,0,-0.003),Point(s*0.199,-0.019,-0.034),Point(s*0.26,-0.04,-0.071)],[0.012,0.014,0.001],0xd8e6fa)
            lock(head,[Point(s*0.052,0.15,0.055),Point(s*0.135,0.073,0.083),Point(s*0.131,-0.053,0.085),Point(s*0.094,-0.143,0.128),Point(s*0.146,-0.243,0.148)],[0.045,0.043,0.026,0.014,0.001],0x43578e)
            lock(head,[Point(s*0.138,-0.036,0.104),Point(s*0.104,-0.105,0.135),Point(s*0.095,-0.165,0.136)],[0.011,0.009,0.001],lightHair)
        }
        mouth=oval(head,Point(0,-0.084,0.118),Point(0.022,0.012,0.005),0x9c394e)
        oval(mouth,Point(0,-0.36,0.88),Point(0.72,0.43,0.32),0xff8491)
        grin=lock(head,[Point(-0.021,-0.079,0.119),Point(0,-0.085,0.120),Point(0.021,-0.079,0.119)],[0.0015,0.0022,0.0015],0x933f54)
        for i in -2...2 {
            let x=Float(i)*0.042
            lock(head,[Point(x*0.44,0.168,0.043),Point(x,0.113,0.12-abs(x)*0.21),Point(x+0.012,0.067,0.147-abs(x)*0.3),Point(x+0.026,0.01+abs(x)*0.4,0.144-abs(x)*0.22)],[0.029,0.037,0.025,0.001],i%2 == 0 ? 0x3c4d82:0x465991)
        }
        for i in -7...7 {
            let a=Float(i)*0.182
            oval(head,Point(0.172*sin(a),0.183*cos(a)+0.028,0.002),Point(0.021,0.027,0.035),white,-a)
        }
        lock(head,[Point(0.01,0.16,0),Point(-0.066,0.261,-0.018),Point(-0.144,0.217,-0.02),Point(-0.13,0.186,0)],[0.009,0.006,0.003,0.001],hair)
        bow(head,Point(-0.16,0.083,0.067),0.039,0x51a5bf)
        for i in -5...5 {
            let s=Float(i)/5, r=sin(Float(i)*1.7)
            let points=[Point(0.13*s,0.081,-0.018),Point(0.166*s,-0.17,-0.085),Point(0.211*s+0.032*r,-0.40,-0.123),Point(0.278*s-0.051*r,-0.57,-0.24),Point(0.34*s+0.084*r,-0.77+0.10*abs(s),-0.27)]
            lock(train,points,[0.052,0.051,0.044,0.037,0.002],i%2==0 ? hair:0x46568a)
            lock(train,[points[2],points[3]+Point(0,0,0.014),points[4]+Point(0.03,0,0.012)],[0.016,0.025,0.001],lightHair)
        }
    }
    private func bow(_ parent:SCNNode,_ p:Point,_ r:Float,_ c:Int) {
        for s:Float in [-1,1] {
            oval(parent,p+Point(s*r*0.61,0,0),Point(r*0.68,r*0.42,r*0.23),c,s*0.41)
        }
        oval(parent,p+Point(0,0,r*0.21),Point(repeating:r*0.245),gold)
    }
    private func outfit() {
        oval(torso,Point(0,0.44,0),Point(0.059,0.115,0.054),skin)
        oval(torso,Point(0,0.24,0),Point(0.153,0.208,0.10),navy)
        oval(torso,Point(0,0.312,0.057),Point(0.128,0.122,0.083),white)
        oval(torso,Point(0,0.17,0.025),Point(0.139,0.091,0.108),navy)
        for s:Float in [-1,1] {
            for j in 0..<6 {
                let t=Float(j)/5
                oval(torso,Point(s*(0.117+t*0.018),0.252+t*0.151,0.088-t*0.045),Point(0.021,0.022,0.018),white)
            }
            for y:Float in [0.148,0.20] { oval(torso,Point(s*0.062,y,0.122),Point(repeating:0.009),gold) }
        }
        for y:Float in [0.27,0.304,0.338] { oval(torso,Point(0,y,0.140),Point(repeating:0.007),navy) }
        bow(torso,Point(0,0.396,0.117),0.058,navy)
        trim(torso,0.126,0.142,0.046,white)
        // Same topology for the standing and seated dress. The seated front
        // follows the thighs and then drops over the knees.
        func cloth(_ c:Int,_ begin:Float,_ end:Float,_ extra:Float,_ span:Float=Float.pi,_ bib:Bool=false) {
            func build(_ sit:Bool)->SCNGeometry {
                grid(28,80,c) { row,theta in
                    let a = (theta/Float.pi-1)*span
                    let u = begin+(end-begin)*row
                    let ripple = 0.021*sin(a*17)+0.009*sin(a*9)
                    let flounce = c == white && begin>0.85 ? 0.014*cos(a*28) : 0
                    let r = 0.137+0.263*pow(u,0.82)+extra+u*(ripple+flounce)
                    let f = cos(a)
                    var y = 0.10-0.721*u+u*0.014*cos(a*12)
                    if bib { y += u*0.20*pow(abs(a/span),4) }
                    var x = r*sin(a), z = r*f
                    if sit {
                        let front = max(0,f)
                        let lap = min(1,u*2.35)
                        x *= 1-0.27*u
                        z = z*(1-0.44*lap)+front*lap*0.335
                        y = 0.10-0.12*lap-0.38*max(0,(u-0.42)/0.58)
                        y += 0.09*front*lap
                    }
                    return Point(x,y,z)
                }
            }
            let n=put(hips,.zero,SCNNode(geometry:build(false)))
            let m=SCNMorpher(); m.targets=[build(true)]; n.morpher=m; skirts.append(m)
        }
        cloth(dress,0,0.954,0)
        cloth(white,0.946,1.025,0.017)
        cloth(gold,0.903,0.916,0.021)
        cloth(navy,0,0.92,0.009,0.002+Float.pi)
        cloth(dress,0.06,0.914,0.014,0.63)
        cloth(white,0,0.60,0.023,0.69,true)
        cloth(0xe6d9df,0.60,0.632,0.024,0.69,true)
        put(hips,Point(0,-0.24,0.312),badge)
        oval(badge,.zero,Point(0.034,0.021,0.009),hair)
        oval(badge,Point(-0.018,0.004,0.009),Point(repeating:0.003),white)
        for s:Float in [-1,1] {
            oval(badge,Point(0.034+s*0.006,0.019,0.005),Point(0.012,0.006,0.004),navy,s*0.7)
        }
        lock(tail,[.zero,Point(-0.30,-0.09,-0.16),Point(-0.48,-0.055,-0.25),Point(-0.53,0.13,-0.34)],[0.063,0.054,0.034,0.024],hair)
        for s:Float in [-1,1] {
            lock(tail,[Point(-0.53,0.126,-0.34),Point(-0.53+s*0.065,0.16,-0.35),Point(-0.53+s*0.137,0.262,-0.37)],[0.021,0.046,0.001],navy)
        }
    }
    private func limbs(_ s:Float) {
        let arm=put(torso,Point(0.171*s,0.351,0))
        shoulders.append(arm)
        oval(arm,Point(0,-0.04,0),Point(0.071,0.082,0.069),navy)
        oval(arm,Point(0,-0.15,0),Point(0.043,0.148,0.042),navy)
        let low=put(arm,Point(0,-0.262,0))
        elbows.append(low)
        oval(low,Point(0,-0.12,0),Point(0.045,0.163,0.046),hair)
        trim(low,-0.205,0.05,0.061,white)
        trim(low,-0.201,0.051,0.009,gold)
        oval(low,Point(0,-0.289,0),Point(0.035,0.061,0.023),skin)
        for j in 0..<4 {
            let d=Float(j)-1.5
            oval(low,Point(d*0.017,-0.350+abs(d)*0.007,0),Point(0.008,0.043-abs(d)*0.004,0.009),skin,d*0.079)
        }
        oval(low,Point(-s*0.035,-0.308,0.011),Point(0.013,0.038,0.013),skin,-s*0.62)
        let thigh=put(hips,Point(s*0.078,0,0))
        thighs.append(thigh)
        oval(thigh,Point(0,-0.19,0),Point(0.063,0.22,0.065),white)
        let knee=put(thigh,Point(0,-0.395,0))
        knees.append(knee)
        oval(knee,Point(0,-0.208,0),Point(0.041,0.226,0.043),white)
        oval(knee,Point(0,-0.425,0.047),Point(0.054,0.040,0.105),navy)
        oval(knee,Point(0,-0.397,0.029),Point(0.055,0.025,0.018),navy)
    }
    private var seated:Float=0
    private var last:Float=0
    private var phase:Float=0
    private var gather:Float=0
    private var effort:Float=0
    private var joy:Float=0
    func pose(_ t:Float, act:Act, speaking:Bool, gaze:Point) {
        let dt=min(0.06,max(0,t-last)); last=t
        let dancing=act == .dance
        let move:Float = dancing ? 1 : (act == .walk ? 0.83 : 0)
        effort += (move-effort)*min(1,dt*10)
        joy += ((dancing || act == .smile || act == .wave ? 1:Float(0))-joy)*dt*6
        seated += min(dt*1.25,max(-dt*1.25,(act == .sit ? 1 : Float(0))-seated))
        let sit=seated*seated*(3-2*seated)
        phase += dt*(dancing ? 5.6:4.65)
        let beat=sin(phase), sway=effort*beat
        let bounce=abs(beat)*effort*(dancing ? 0.055:0.026)
        hips.simdPosition=Point((dancing ? 0.068:0.018)*sway,0.86-0.395*sit+bounce,-0.08*sit)
        let stance=(1-sit)*(1-effort)
        let angle:Float=studio ? stance*(0.11+0.135*joy):0
        hips.simdEulerAngles.y=angle
        torso.simdEulerAngles=Point(0.026*sin(t*2.4)-0.08*sit,0.17*sway+angle*0.26,-0.12*sway+0.073*joy*stance)
        let to=node.simdConvertPosition(gaze,from:nil)-Point(0,hips.simdPosition.y+0.59,0)
        let yaw=atan2(to.x,to.z)
        let pitch=atan2(to.y,max(0.2,hypot(to.x,to.z)))
        head.simdEulerAngles=Point(-min(0.32,max(-0.35,pitch))+0.045*sin(t*4),max(-0.66,min(0.66,yaw-angle*1.26))-0.12*sway,joy*0.193+0.04*sin(t*1.6))
        // Damped response of the tips to the gait, head turn and ambient movement.
        let target=0.30+0.18*sin(t*1.51)+0.21*effort+0.17*sway+0.12*head.simdEulerAngles.y
        speed += ((target-drift)*47-speed*9)*dt
        drift = min(1,max(0,drift+speed*dt))
        for m in locks { m.setWeight(CGFloat(drift),forTargetAt:0) }
        train.simdEulerAngles.z=0.028*sin(t*2.1)+sway*0.06
        train.simdEulerAngles.x=0.045+sit*0.32
        tail.simdEulerAngles.z=0.07*sin(t*2.9)
        tail.simdEulerAngles.y = -0.24+0.11*sin(t*1.65)
        badge.simdPosition = Point(0,-0.24+0.235*sit,0.317+0.206*sit)
        badge.simdEulerAngles.x = -sit*0.12
        stool.isHidden = sit<0.01
        stool.simdScale = Point(repeating:min(1,sit*3))
        let grip:Float = act == .wave ? 1 : 0
        gather += (grip-gather)*min(1,dt*8)
        let release=(1-sit)*(1-gather)
        for m in skirts {
            m.setWeight(CGFloat(sit),forTargetAt:0)
            if m.targets.count>1 { m.setWeight(CGFloat(release),forTargetAt:1) }
        }
        for i in 0..<2 {
            let s:Float=i==0 ? -1:1
            if studio {
                hems[i].simdPosition=Point(s*(0.183-0.035*sit),-0.449+0.241*sit,0.335+0.189*sit)
            }
            let step=s*sway
            let lean=stance*joy
            thighs[i].simdEulerAngles=Point(-sit*1.55+step*0.36-s*0.12*lean,s*0.075*lean,-s*0.025*lean)
            knees[i].simdEulerAngles.x = sit*1.55+0.38*max(0,-s*cos(phase))*effort
            let waving=act == .wave && i == 1
            let hold:Float=i==0 ? gather*stance:0
            let lift:Float=waving ? 0.54 : (dancing ? 1.42+0.66*step : 0.52-0.31*sit-0.21*hold)
            let aim=Point(-0.28-0.28*sit-step*0.29,0,s*lift)
            shoulders[i].simdEulerAngles += (aim-shoulders[i].simdEulerAngles)*min(1,dt*10)
            let bend:Float=waving ? -0.35 : -0.58-0.19*sit-0.13*hold
            let fore=Point(bend,0,waving ? 2.08+0.105*sin(7*t):s*(0.22+0.36*hold-0.82*sit))
            elbows[i].simdEulerAngles += (fore-elbows[i].simdEulerAngles)*min(1,dt*10)
            if studio {
                let wrist=waving ? Point(0.06,-0.14,-0.19+0.22*sin(7*t-0.5)) : Point(0.10+0.39*hold+0.07*sit,-s*(0.18-0.73*hold-0.55*sit),0.36*hold-0.23*s*sit)
                wrists[i].simdEulerAngles += (wrist-wrists[i].simdEulerAngles)*min(1,dt*13)
            }
            let blink=min(1,0.055+abs(t.truncatingRemainder(dividingBy:3.8)-1.9)*9)
            if studio && !lids[i].isEmpty {
                let closed = min(1,(1-blink)/0.945)
                for m in lids[i] { m.setWeight(CGFloat(closed),forTargetAt:0) }
                eyes[i].simdScale.y = act == .surprise ? 1.10:1
            } else {
                eyes[i].simdScale.y = blink*(act == .surprise ? 1.17:1-joy*0.025)
            }
            brows[i].simdPosition.y=(studio ? 0.026:0)+(act == .surprise ? 0.014:joy*0.005)
        }
        if studio {
            mouth.isHidden = !speaking && act != .surprise && joy<0.46
            grin.isHidden = !mouth.isHidden
            let closure:Float = speaking ? 0.95*(1-abs(sin(t*13)*cos(t*7))) : 0
            for m in lips {m.setWeight(CGFloat(closure),forTargetAt:0)}
            mouth.simdScale.y = lips.isEmpty ? 1-closure : 1
            mouth.simdScale.x = act == .surprise ? 0.6 : 1
            return
        }
        mouth.isHidden = !speaking && (act == .wave || (act != .surprise && joy<0.46))
        grin.isHidden = !mouth.isHidden
        mouth.simdScale.y = speaking ? 0.005+0.015*abs(sin(t*13)*cos(t*7)) : 0.014
        mouth.simdScale.x = act == .surprise ? 0.013 : 0.025
    }
}
