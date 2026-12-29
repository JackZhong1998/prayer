import CoreImage
import CoreML
import SceneKit
let url = URL(fileURLWithPath:CommandLine.arguments[1])
let net = try SkyNetwork(url:url)
let box = CGRect(x:0,y:0,width:384,height:384)
let grad=CIFilter(name:"CILinearGradient",parameters:[
    "inputPoint0":CIVector(x:0,y:110),"inputPoint1":CIVector(x:0,y:384),
    "inputColor0":CIColor(red:0.85,green:0.92,blue:1),
    "inputColor1":CIColor(red:0.31,green:0.57,blue:0.9)])!
var img=grad.outputImage!.cropped(to:box)
for (i,h) in [95,140,88,260,105,193,60,115].enumerated() {
    let wall=CIImage(color:CIColor(red:0.23,green:0.26,blue:0.31)).cropped(to:CGRect(x:i*48,y:0,width:48,height:h))
    img=wall.composited(over:img)
}
let mask=try net.predict(img)
func sky(_ x:Int,_ y:Int) -> UInt8 { mask.pixels[y*384+x] }
print("Sky fraction",mask.skyFraction,"upper sky",sky(100,36),"tower",sky(168,180),"ground",sky(10,360))
precondition(sky(100,36)==1 && sky(168,180)==0 && sky(10,360)==0)
precondition(mask.shell(fx:1,fy:1,cx:0.5,cy:0.5) != nil)
print("PASS: Core ML skyline inference and depth mask mesh")
