import SceneKit
import AppKit
import ImageIO
import UniformTypeIdentifiers
let scene=SCNScene(), camera=SCNNode()
let girl=Companion(), giant=Giant()
precondition(girl.node.name=="Lan" && giant.node.name=="Ocean","Missing studio meshes")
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
light(.ambient,Point(0,1,1),650)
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
look(Point(0.12,1.06,2.78),0.85)
for i in 0..<31 { girl.pose(Float(i)/30,act:.wave,speaking:false,gaze:camera.simdPosition) }
save("Wave",frame(1,780,1100))
func orbit(_ angle:Float) {
    look(Point(2.84*sin(angle),1.09,2.84*cos(angle)),0.845)
}
orbit(.pi)
save("Back",frame(1,600,860))
orbit(-.pi/2)
save("Side",frame(1,600,860))
if animated {
    gif("Turn",100) { i in
        orbit(Float(i)*2*Float.pi/100)
        return frame(1,450,640)
    }
}
look(Point(-0.045,1.442,1.026),1.365)
girl.pose(1.01,act:.wave,speaking:false,gaze:camera.simdPosition)
save("Face",frame(1,1000,1000))
for (label,yaw) in [("Front",0.0),("ThreeQuarter",0.68),("Profile",1.24)] {
    let p=Point(Float(sin(yaw))*0.76,1.46,Float(cos(yaw))*0.76)
    look(p,1.428)
    save(label,frame(1.01,720,720))
}
look(Point(0,1.46,0.78),1.425)
girl.pose(1.9,act:.wave,speaking:false,gaze:camera.simdPosition)
save("Blink",frame(1.9,600,600))
girl.pose(2.13,act:.wave,speaking:true,gaze:camera.simdPosition)
save("Talk",frame(2.13,600,600))
look(Point(1.4,1.09,1.88),0.67)
for i in 65...96 { girl.pose(Float(i)/30,act:.sit,speaking:false,gaze:camera.simdPosition) }
save("Sit",frame(3.2,550,660))
if animated {
    gif("Companion",175) { i in
        let t=3.2+Float(i)/15
        let d=min(1,max(0,(Float(i)-110)/49))
        let act:Companion.Act = i<16 ? .sit : i<43 ? .wave : i<96 ? .dance : i<152 ? .walk : .smile
        girl.node.simdPosition.z=d*1.38
        shade.simdPosition.z=d*1.38
        look(Point(0.39-0.39*d,1.28,2.82+0.32*sin(.pi*min(1,max(0,Float(i-30)/75)))),0.84+0.40*d)
        girl.pose(t,act:act,speaking:i>=152,gaze:camera.simdPosition)
        if i==68 { save("Dance",frame(t,580,820)) }
        if i==115 { save("Walk",frame(t,580,820)) }
        return frame(t,430,608)
    }
}
girl.node.isHidden=true; shade.isHidden=true; giant.node.isHidden=false
look(Point(-1.04,-1.84,-3.25),0)
camera.simdLook(at:Point(0,0,-0.67))
camera.simdLocalRotate(by:simd_quatf(angle:-1.96,axis:Point(0,0,1)))
camera.camera?.fieldOfView=54
giant.pose(2.1)
save("Giant",frame(16,700,924))
if animated {
    camera.camera?.fieldOfView=39
    gif("Giant",120) { i in
        let t=Float(i)/15
        look(Point(-4.25,-1.6,Float(i)*0.055-3.3),0)
        giant.pose(t)
        return frame(t+16,660,350)
    }
}
