import CoreML
import Vision
import CoreImage
import SceneKit
import simd
#if os(iOS)
import ARKit
#endif

struct SkyMask {
    static let size = 384
    let pixels:[UInt8]
    var skyFraction:Float { Float(pixels.reduce(0){$0+Int($1)})/Float(pixels.count) }

    // Rotate the portrait matte back into native camera coordinates. Each run
    // of non-sky pixels produces a depth-only quad, one metre from the eye.
    func shell(fx:Float,fy:Float,cx:Float,cy:Float) -> SCNGeometry? {
        let n = Self.size
        var vertices = [SCNVector3](), indices = [Int32]()
        func vertex(_ x:Int,_ y:Int) -> SCNVector3 {
            SCNVector3(SIMD3<Float>((Float(y)/Float(n)-cx)/fx,(cy-1+Float(x)/Float(n))/fy,-1))
        }
        for y in 0..<n {
            var x=0
            while x<n {
                if pixels[y*n+x] == 1 { x+=1; continue }
                let left=x
                while x<n && pixels[y*n+x] == 0 { x+=1 }
                let i=Int32(vertices.count)
                vertices += [vertex(left,y),vertex(x,y),vertex(left,y+1),vertex(x,y+1)]
                indices += [i,i+1,i+2,i+1,i+3,i+2]
            }
        }
        guard !indices.isEmpty else { return nil }
        let g = SCNGeometry(sources:[SCNGeometrySource(vertices:vertices)],elements:[SCNGeometryElement(indices:indices,primitiveType:.triangles)])
        let m=SCNMaterial()
        m.colorBufferWriteMask=[]
        m.isDoubleSided=true
        m.writesToDepthBuffer=true
        g.materials=[m]
        return g
    }
}

final class SkyNetwork {
    let context = CIContext(options:[.cacheIntermediates:false])
    let model:MLModel
    init(url: URL) throws {
        model = try MLModel(contentsOf:url)
    }
    func predict(_ image:CIImage) throws -> SkyMask {
        let n=SkyMask.size
        var input:CVPixelBuffer?
        CVPixelBufferCreate(nil,n,n,kCVPixelFormatType_32BGRA,
            [kCVPixelBufferIOSurfacePropertiesKey:[:] as [String:Any]] as CFDictionary,&input)
        guard let input else { throw CocoaError(.coderInvalidValue) }
        let scale = CGAffineTransform(scaleX:CGFloat(n)/image.extent.width,y:CGFloat(n)/image.extent.height)
        let atZero = image.transformed(by:CGAffineTransform(translationX:-image.extent.minX,y:-image.extent.minY))
        context.render(atZero.transformed(by:scale),to:input)
        let data = try MLDictionaryFeatureProvider(dictionary:["image":MLFeatureValue(pixelBuffer:input)])
        guard let output = try model.prediction(from:data).featureValue(for:"sky")?.imageBufferValue,
              CVPixelBufferGetWidth(output)==n, CVPixelBufferGetHeight(output)==n,
              CVPixelBufferGetPixelFormatType(output)==kCVPixelFormatType_OneComponent16Half,
              CVPixelBufferLockBaseAddress(output,.readOnly) == kCVReturnSuccess else { throw CocoaError(.coderInvalidValue) }
        defer { CVPixelBufferUnlockBaseAddress(output,.readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(output) else { throw CocoaError(.coderInvalidValue) }
        var pixels = [UInt8](repeating:0,count:n*n)
        for y in 0..<n {
            let row=base.advanced(by:y*CVPixelBufferGetBytesPerRow(output)).assumingMemoryBound(to:UInt16.self)
            // For nonnegative IEEE half-precision scores, 0x3800 is 0.5.
            for x in 0..<n where row[x] >= 0x3800 && row[x] <= 0x3c00 { pixels[y*n+x]=1 }
        }
        return SkyMask(pixels:pixels)
    }
}

#if os(iOS)
@MainActor final class Skyline {
    let node = SCNNode()
    private let worker = SkyWorker()
    var enabled=true
    var pending=false
    var epoch=UUID()
    var last=0.0, delivered=0.0
    var status="识别天空中"
    func hide() { node.isHidden=true }
    func reset() {
        epoch=UUID(); pending=false; last=0; delivered=0
        node.removeFromParentNode(); node.geometry=nil
        status="识别天空中"
    }
    func update(_ frame:ARFrame, root:SCNNode) {
        guard enabled else { hide(); return }
        let pose=frame.camera.transform
        node.simdPosition=pose.columns.3.xyz
        if frame.timestamp-delivered>0.55 || simd_dot(node.simdTransform.columns.2.xyz,pose.columns.2.xyz)<0.97 { hide() }
        guard !pending, frame.timestamp-last>0.09 else {return}
        if node.parent == nil { root.addChildNode(node) }
        pending=true
        last=frame.timestamp
        let token=epoch, stamp=last, input=ReadOnlyFrame(buffer:frame.capturedImage)
        let k=frame.camera.intrinsics
        let w=Float(frame.camera.imageResolution.width),h=Float(frame.camera.imageResolution.height)
        let worker=self.worker
        worker.queue.async {
            autoreleasepool {
                do {
                    let (mask,label)=try worker.run(input.buffer,stamp)
                    let g=mask.shell(fx:k[0].x/w,fy:k[1].y/h,cx:k[2].x/w,cy:k[2].y/h)
                    let ratio=mask.skyFraction
                    DispatchQueue.main.async {
                        guard self.epoch==token else {return}
                        self.pending=false
                        guard self.enabled else {return}
                        self.delivered=stamp
                        self.node.renderingOrder = -120
                        self.node.categoryBitMask = 32
                        self.node.geometry=g
                        self.node.simdOrientation=simd_quatf(pose)
                        self.node.isHidden=false
                        self.status = ratio<0.012 ? "未见天空，请抬高镜头" : label+" · 天空 "+String(Int(ratio*100))+"%"
                    }
                } catch {
                    DispatchQueue.main.async {
                        guard self.epoch==token else { return }
                        self.pending=false; self.hide()
                        self.status="遮挡不可用"; self.last=stamp+2
                    }
                }
            }
        }
    }
}

// One immutable camera buffer is retained per inference. Only the serial
// queue accesses the model and the cached label.
private struct ReadOnlyFrame: @unchecked Sendable { let buffer: CVPixelBuffer }
private final class SkyWorker: @unchecked Sendable {
    let queue=DispatchQueue(label:"tide.sky",qos:.userInitiated)
    var net:SkyNetwork?
    var lastLabel=0.0, label="天际线"
    func run(_ buffer:CVPixelBuffer,_ time:Double) throws -> (SkyMask,String) {
        if net == nil,let url=Bundle.main.url(forResource:"SkySegSmall",withExtension:"mlmodelc") {
            net=try SkyNetwork(url:url)
        }
        guard let net else {throw CocoaError(.fileNoSuchFile)}
        let mask=try net.predict(CIImage(cvPixelBuffer:buffer).oriented(.right))
        if abs(time-lastLabel)>1.25 {
            lastLabel=time
            let request=VNClassifyImageRequest()
            try? VNImageRequestHandler(cvPixelBuffer:buffer,orientation:.right).perform([request])
            let categories=Set((request.results ?? []).filter{$0.confidence>0.38}.map{$0.identifier})
            if categories.contains("skyscraper") {label="疑似高楼"}
            else if !categories.isDisjoint(with:["tower","building","cityscape","clock_tower","belltower"]) {label="建筑场景"}
            else {label="天际线"}
        }
        return (mask,label)
    }
}
#endif
