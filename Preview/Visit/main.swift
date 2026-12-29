import SceneKit
import AppKit
import ImageIO
import UniformTypeIdentifiers

let scene = SCNScene()
let root = scene.rootNode
let camera = SCNNode()
camera.camera = SCNCamera()
camera.camera?.zNear = 0.025
camera.camera?.fieldOfView = 36
root.addChildNode(camera)
let whale = makeWhale()
let pose = WhalePose(whale)
root.addChildNode(whale)
func color(_ c:Int) -> NSColor {
    NSColor(red:CGFloat(c>>16)/255,green:CGFloat((c>>8)&255)/255,blue:CGFloat(c&255)/255,alpha:1)
}
func prop(_ pos:Point,_ shape:SCNGeometry,_ c:Int) -> SCNNode {
    let node = SCNNode(geometry:shape)
    node.simdPosition = pos
    shape.firstMaterial?.diffuse.contents = color(c)
    root.addChildNode(node)
    return node
}
func box(_ p:Point,_ scale:Point,_ c:Int) {
    _ = prop(p,SCNBox(width:CGFloat(scale.x),height:CGFloat(scale.y),length:CGFloat(scale.z),chamferRadius:0.007),c)
}
scene.background.contents = color(0xbddad8)
box(Point(0,0,-2.4),Point(4,2,0.03),0xb6d4d1)
box(Point(-0.83,0.36,-2.34),Point(0.88,1.1,0.05),0xfdf3dd)
box(Point(-0.83,0.36,-2.30),Point(0.78,1,0.02),0x357579)
_ = prop(Point(-0.83,0.44,-2.30),SCNSphere(radius:0.195),0xffcf89)
box(Point(0,-0.54,-2.06),Point(3,0.37,0.58),0xb67c52)
box(Point(0,-0.34,-2.06),Point(3,0.05,0.63),0xf6c793)
for i in 0..<4 {
    box(Point(0.67+Float(i)*0.048,-0.15,-2.12),Point(0.045,0.33,0.20),[0xd16b4b,0xffdcab,0x458987,0xd78c54][i])
}
_ = prop(Point(0.49,-0.197,-2.03),SCNSphere(radius:0.127),0xf3eee3)
_ = prop(Point(0.49,-0.072,-2.03),SCNCylinder(radius:0.061,height:0.125),0xf3eee3)
let light = SCNNode()
light.light = SCNLight()
light.light?.type = .ambient
light.light?.intensity = 540
root.addChildNode(light)
let sun = SCNNode()
sun.light = SCNLight()
sun.light?.type = .directional
sun.light?.intensity = 790
sun.simdPosition = Point(-2,3,1.5)
sun.simdLook(at:.zero)
root.addChildNode(sun)
var map = Water()
map.beginScan()
for x in -32...32 {
    for y in -24...24 {
        map.ray(from:.zero,to:Point(Float(x)/40,Float(y)/40,-1)*2.4)
    }
}
map.finishScan()
var fish = Swim(Point(-0.35,0,-1.4),Point(1,0,0))
let viewer = Viewer(eye:.zero,forward:Point(0,0,-1),right:Point(1,0,0))
var frames = [Swim]()
var tap = false
for frame in 0..<660 {
    if fish.activity == .watching && fish.actionTime > 0.95 && !tap { fish.greet(); tap = true }
    fish.advance(1/30,water:map,viewer:viewer)
    if frame%2 == 0 { frames.append(fish) }
    if fish.activity == .leaving && fish.actionTime > 3.1 { break }
}
precondition(tap && frames.last?.activity == .leaving)
guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal required") }
let renderer = SCNRenderer(device:device,options:nil)
renderer.scene = scene
renderer.pointOfView = camera
let url = URL(fileURLWithPath:"Preview/Visit.gif")
let out = CGImageDestinationCreateWithURL(url as CFURL,UTType.gif.identifier as CFString,frames.count,nil)!
CGImageDestinationSetProperties(out,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
for (i,state) in frames.enumerated() {
    autoreleasepool {
        pose.show(state,dt:1/15)
        let image = renderer.snapshot(atTime:Double(i)/15,with:CGSize(width:600,height:400),antialiasingMode:.multisampling4X)
        let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        CGImageDestinationAddImage(out,cg,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.06]] as CFDictionary)
        if state.activity == .playing && abs(state.actionTime-1.56)<0.035 || i == 13 {
            let file = i == 13 ? "Side" : "Visit"
            try! NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Preview/"+file+".png"))
        }
    }
}
precondition(CGImageDestinationFinalize(out))
print("Rendered",frames.count)
