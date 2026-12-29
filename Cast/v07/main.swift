import SceneKit
import AppKit
import ImageIO
import UniformTypeIdentifiers
let scene=SCNScene(), camera=SCNNode()
let girl=Companion(), giant=Giant()
scene.rootNode.addChildNode(girl.node)
scene.rootNode.addChildNode(giant.node)
camera.camera=SCNCamera()
camera.camera?.fieldOfView=39
camera.camera?.zNear=0.01
scene.rootNode.addChildNode(camera)
scene.background.contents=NSColor(red:0.81,green:0.87,blue:0.91,alpha:1)
func light(_ type:SCNLight.LightType,_ p:Point,_ intensity:CGFloat) {
    let n=SCNNode()
    n.light=SCNLight()
    n.light?.type=type
    n.light?.intensity=intensity
    n.simdPosition=p
    n.simdLook(at:.zero)
    scene.rootNode.addChildNode(n)
}
light(.ambient,Point(0,1,1),520)
light(.directional,Point(-4,6,3),660)
light(.directional,Point(3,1,-4),450)
let shade=plushShadow()
shade.simdScale=Point(1.25,0.72,1); shade.opacity=0.38
scene.rootNode.addChildNode(shade)
guard let device=MTLCreateSystemDefaultDevice() else { fatalError("Metal unavailable") }
let r=SCNRenderer(device:device,options:nil)
r.scene=scene; r.pointOfView=camera
func frame(_ t:Float,_ w:Int,_ h:Int) -> CGImage {
    let im=r.snapshot(atTime:Double(t),with:CGSize(width:w,height:h),antialiasingMode:.multisampling4X)
    return im.cgImage(forProposedRect:nil,context:nil,hints:nil)!
}
func save(_ name:String,_ img:CGImage) {
    try! NSBitmapImageRep(cgImage:img).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Cast/"+name+".png"))
}
func look(_ p:Point,_ y:Float) {
    camera.simdPosition=p
    camera.simdLook(at:Point(0,y,0))
}
func gif(_ name:String,_ n:Int,_ draw:(Int)->CGImage) {
    let url=URL(fileURLWithPath:"Cast/"+name+".gif")
    let dst=CGImageDestinationCreateWithURL(url as CFURL,UTType.gif.identifier as CFString,n,nil)!
    CGImageDestinationSetProperties(dst,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
    for i in 0..<n { autoreleasepool { CGImageDestinationAddImage(dst,draw(i),[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.07]] as CFDictionary) } }
    precondition(CGImageDestinationFinalize(dst))
}
let animated=CommandLine.arguments.contains("--animate")
giant.node.isHidden=true
look(Point(0.46,1.17,2.60),0.85)
for i in 0..<31 { girl.pose(Float(i)/30,act:.wave,speaking:false,gaze:camera.simdPosition) }
save("Wave",frame(1,580,820))
look(Point(0,1.48,0.93),1.36)
save("Face",frame(1,580,580))
look(Point(1.4,1.09,1.88),0.67)
for i in 31...68 { girl.pose(Float(i)/30,act:.sit,speaking:false,gaze:camera.simdPosition) }
save("Sit",frame(2.3,550,660))
if animated {
    gif("Companion",175) { i in
        let t=2.3+Float(i)/15
        let d=min(1,max(0,(Float(i)-110)/49))
        let act:Companion.Act = i<16 ? .sit : i<43 ? .wave : i<96 ? .dance : i<152 ? .walk : .smile
        girl.node.simdPosition.z=d*1.38
        shade.simdPosition.z=d*1.38
        look(Point(0.39-0.39*d,1.28,2.69),0.84+0.40*d)
        girl.pose(t,act:act,speaking:i>=152,gaze:camera.simdPosition)
        return frame(t,390,550)
    }
}
girl.node.isHidden=true; shade.isHidden=true; giant.node.isHidden=false
look(Point(-4.1,-1.04,-2.0),0)
giant.pose(0.9)
save("Giant",frame(16,990,546))
if animated {
    gif("Giant",120) { i in
        let t=Float(i)/15
        look(Point(-4.25,-1.6,Float(i)*0.055-3.3),0)
        giant.pose(t)
        return frame(t+16,660,350)
    }
}
