import AppKit
import SceneKit
import ImageIO
import UniformTypeIdentifiers

let scene = SCNScene()
let root = scene.rootNode
func tint(_ hex:Int) -> NSColor {
    NSColor(red:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1)
}
func box(_ center: Point, _ size: Point, _ color:Int, _ radius:CGFloat = 0.008) {
    let b = SCNBox(width:CGFloat(size.x),height:CGFloat(size.y),length:CGFloat(size.z),chamferRadius:radius)
    b.firstMaterial?.diffuse.contents = tint(color)
    let n = SCNNode(geometry:b)
    n.simdPosition = center
    root.addChildNode(n)
}
func dot(_ p:Point, _ r:CGFloat, _ color:Int) -> SCNNode {
    let ball = SCNSphere(radius:r)
    ball.firstMaterial?.diffuse.contents = tint(color)
    let n = SCNNode(geometry:ball)
    n.simdPosition = p
    root.addChildNode(n)
    return n
}
let camera = SCNNode()
camera.camera = SCNCamera()
camera.camera?.fieldOfView = 31
camera.simdPosition = Point(0.78,0.98,3.32)
camera.simdLook(at:Point(0,0.28,0.08))
root.addChildNode(camera)
scene.background.contents = tint(0xcfe6ee)
let ambient = SCNNode()
ambient.light = SCNLight()
ambient.light?.type = .ambient
ambient.light?.intensity = 540
root.addChildNode(ambient)
let sun = SCNNode()
sun.light = SCNLight()
sun.light?.type = .directional
sun.light?.intensity = 860
sun.light?.castsShadow = true
sun.light?.shadowRadius = 5
sun.light?.shadowColor = NSColor.black.withAlphaComponent(0.18)
sun.simdPosition = Point(-2,3,1.5)
sun.simdLook(at:.zero)
root.addChildNode(sun)
box(Point(0,0,-1.08),Point(9,6,0.08),0xc3d9df)
box(Point(0,-0.71,-1.01),Point(9,0.13,0.055),0xf2ebdb)
for i in -12...12 { box(Point(Float(i)*0.36,-0.815,0),Point(0.358,0.08,6),0xe9d5b9) }
box(Point(-1.36,0.73,-1.01),Point(0.84,1.04,0.055),0xfff9f0)
box(Point(-1.36,0.73,-0.97),Point(0.71,0.91,0.02),0x3e827f)
_ = dot(Point(-1.36,0.74,-0.966),0.177,0xfbd791)
let cabinet = Point(0,0.30,0)
box(Point(0,-0.25,0),Point(0.62,1.02,1.90),0xb16b44,0.022)
box(Point(0,0.265,0),Point(0.67,0.07,1.97),0xf1bb83)
for y:Float in [0.064,-0.261,-0.586] {
    box(Point(0,y,0.958),Point(0.565,0.295,0.038),0xdf9b62)
    box(Point(0,y+0.04,0.995),Point(0.20,0.026,0.038),0x684537)
}
var map = Water()
map.beginScan()
for x in -17...17 {
    for z in -10...10 {
        let p = map.center(Cell(Int32(x),16,Int32(z)))
        let height:Float = (-3...2).contains(x) ? 0.299 : -0.78
        map.ray(from:p,to:Point(p.x,height,p.z))
    }
}
map.finishScan()
let start = Point(-1.1,0.01,0.05), goal = Point(1.1,0.05,0.05)
let whale = makeWhale()
root.addChildNode(whale)
var fish = Swim(start,Point(1,0,0))
fish.call(goal)
let path = map.path(from:start,to:goal)!
fish.install(path)
var previous = start
var dots = [(SCNNode,Point)]()
for waypoint in path {
    let count = Int(ceil(simd_distance(previous,waypoint)/0.092))
    for j in 1...count {
        let p = previous + (waypoint-previous)*Float(j)/Float(count)
        dots.append((dot(p,0.012,0xffffff),p))
    }
    previous = waypoint
}
let target = dot(goal,0.05,0x00b298)
guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal required") }
let renderer = SCNRenderer(device:device,options:nil)
renderer.scene = scene
renderer.pointOfView = camera
let pose = WhalePose(whale)
var frames = [Swim]()
for _ in 0..<720 {
    frames.append(fish)
    fish.advance(1/30,water:map)
    precondition(map.clear(fish.position))
    if fish.goal == nil { break }
}
precondition(fish.goal == nil)
let url = URL(fileURLWithPath:"Preview/Room.gif")
let count = (frames.count+2)/3
let out = CGImageDestinationCreateWithURL(url as CFURL,UTType.gif.identifier as CFString,count,nil)!
CGImageDestinationSetProperties(out,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
for i in stride(from:0,to:frames.count,by:3) {
    autoreleasepool {
        let p = frames[i].position
        pose.show(frames[i],dt:0.1)
        target.simdScale = Point(repeating:1+0.16*sin(Float(i)/5))
        for (n,d) in dots where simd_distance(p,d) < 0.13 { n.isHidden = true }
        let image = renderer.snapshot(atTime:Double(i)/30,with:CGSize(width:640,height:392),antialiasingMode:.multisampling4X)
        let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        let delay = i+3 >= frames.count ? 0.8 : 0.07
        CGImageDestinationAddImage(out,cg,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:delay]] as CFDictionary)
        if i == (frames.count/6)*3 {
            try! NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Preview/Room.png"))
        }
    }
}
precondition(CGImageDestinationFinalize(out))
print("Rendered",count,"frames",path)
