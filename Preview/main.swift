import SceneKit
import AppKit
import ImageIO
import UniformTypeIdentifiers

let scene = SCNScene()
let animal = makeWhale()
scene.rootNode.addChildNode(animal)
let shadow = plushShadow()
shadow.simdPosition = Point(-0.018,-0.089,0.006)
shadow.simdScale = Point(0.41,0.48,1)
shadow.opacity = 0.44
scene.rootNode.addChildNode(shadow)
let camera = SCNNode()
camera.camera = SCNCamera()
camera.camera?.zNear = 0.01
camera.camera?.fieldOfView = 31
scene.rootNode.addChildNode(camera)
scene.background.contents = NSColor(red:1.0,green:0.946,blue:0.88,alpha:1)
guard let device = MTLCreateSystemDefaultDevice() else { print("Metal unavailable"); exit(1) }
let renderer = SCNRenderer(device:device,options:nil)
renderer.scene = scene
renderer.pointOfView = camera
func light(_ type:SCNLight.LightType,_ from:Point,_ intensity:CGFloat,_ color:NSColor) {
    let n = SCNNode()
    n.light = SCNLight()
    n.light?.type = type
    n.light?.intensity = intensity
    n.light?.color = color
    n.simdPosition = from
    n.simdLook(at:.zero)
    scene.rootNode.addChildNode(n)
}
light(.ambient,Point(0,1,1),535,.white)
light(.directional,Point(3,4,-3),730,.white)
light(.directional,Point(-2,2,3),580,NSColor(red:0.58,green:0.9,blue:1,alpha:1))
light(.directional,Point(-1,-2,0),95,NSColor(red:0.72,green:0.9,blue:1,alpha:1))
func frame(_ view: Point, _ time:Double, _ width:Int) -> CGImage {
    camera.simdPosition = view
    camera.simdLook(at:Point(0,0,0.006))
    let size = CGSize(width:width,height:width*2/3)
    let img = renderer.snapshot(atTime:time,with:size,antialiasingMode:.multisampling4X)
    return img.cgImage(forProposedRect:nil,context:nil,hints:nil)!
}
func still(_ angle: Point,_ name:String) throws {
    let png = NSBitmapImageRep(cgImage:frame(angle,0,1080)).representation(using:.png,properties:[:])!
    try png.write(to:URL(fileURLWithPath:"Preview/"+name+".png"))
}
try still(Point(-0.35,0.091,-0.593),"Whale")
try still(Point(0.0,0.055,-0.62),"Front")
try still(Point(-0.74,0.21,-0.16),"Flukes")
if CommandLine.arguments.contains("--still") { exit(0) }
shadow.isHidden = true
let pose = WhalePose(animal)
let count = 144
let output = CGImageDestinationCreateWithURL(URL(fileURLWithPath:"Preview/Whale.gif") as CFURL,UTType.gif.identifier as CFString,count,nil)!
CGImageDestinationSetProperties(output,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
var fish = Swim(.zero,Point(0,0,-1))
let map = Water()
for i in 0..<count {
    autoreleasepool {
        let a = Float(i)*2*Float.pi/Float(count)
        fish.advance(6*Float.pi/(2.3*Float(count)),water:map)
        pose.show(fish,dt:1/18)
        let angle = a+0.35
        let view = Point(-0.80*cos(angle),0.12+0.22*sin(2*a),-0.80*sin(angle))
        let cg = frame(view,Double(i)/18,648)
        CGImageDestinationAddImage(output,cg,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.06]] as CFDictionary)
    }
}
precondition(CGImageDestinationFinalize(output))
