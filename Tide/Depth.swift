import Metal
import ARKit
import SceneKit
import UIKit

extension Water {
    mutating func integrate(_ frame: ARFrame) {
        guard let depth = frame.sceneDepth, let confidence = depth.confidenceMap else { return }
        let map = depth.depthMap
        CVPixelBufferLockBaseAddress(map,.readOnly)
        CVPixelBufferLockBaseAddress(confidence,.readOnly)
        defer {
            CVPixelBufferUnlockBaseAddress(map,.readOnly)
            CVPixelBufferUnlockBaseAddress(confidence,.readOnly)
        }
        guard let base = CVPixelBufferGetBaseAddress(map),
              let quality = CVPixelBufferGetBaseAddress(confidence) else { return }
        let width = CVPixelBufferGetWidth(map), height = CVPixelBufferGetHeight(map)
        let camera = frame.camera, t = camera.transform, k = camera.intrinsics
        let sx = Float(camera.imageResolution.width) / Float(width)
        let sy = Float(camera.imageResolution.height) / Float(height)
        let origin = t.columns.3.xyz
        beginScan()
        for y in stride(from: 0,to: height,by: 3) {
            let row = base.advanced(by:y*CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to:Float.self)
            let q = quality.advanced(by:y*CVPixelBufferGetBytesPerRow(confidence)).assumingMemoryBound(to:UInt8.self)
            let dy = (k[2].y - Float(y)*sy)/k[1].y
            for x in stride(from: 0,to: width,by: 3) where q[x] > 0 {
                let d = row[x]
                guard d.isFinite, d > 0.15, d < 6 else { continue }
                let dx = (Float(x)*sx - k[2].x)/k[0].x
                let p = t * SIMD4<Float>(dx*d,dy*d,-d,1)
                ray(from:origin,to:p.xyz)
            }
        }
        finishScan()
    }
}

extension SIMD4 where Scalar == Float {
    var xyz: Point { Point(x,y,z) }
}

// Snapshot ARKit buffers. ARKit can reuse the underlying Metal storage.
final class Reef: NSObject, ARSCNViewDelegate {
    let mask = SCNMaterial()
    let lines = SCNMaterial()
    var failed: ((String) -> Void)?
    override init() {
        super.init()
        mask.colorBufferWriteMask = []
        mask.isDoubleSided = true
        mask.writesToDepthBuffer = true
        lines.fillMode = .lines
        lines.lightingModel = .constant
        lines.diffuse.contents = UIColor.systemMint
        lines.isDoubleSided = true
        lines.writesToDepthBuffer = false
        lines.colorBufferWriteMask = []
    }
    func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
        guard let mesh = anchor as? ARMeshAnchor else { return nil }
        let node = SCNNode()
        let wire = SCNNode()
        node.categoryBitMask = 2
        node.renderingOrder = -100
        wire.renderingOrder = -90
        node.addChildNode(wire)
        update(node,mesh)
        return node
    }
    func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
        if let mesh = anchor as? ARMeshAnchor { update(node,mesh) }
    }
    private func update(_ node: SCNNode,_ mesh: ARMeshAnchor) {
        let v = mesh.geometry.vertices, f = mesh.geometry.faces
        guard v.count > 0, f.count > 0 else { return }
        let data = Data(bytes:v.buffer.contents(),count:v.buffer.length)
        let vertices = SCNGeometrySource(data:data,semantic:.vertex,vectorCount:v.count,
            usesFloatComponents:true,componentsPerVector:3,bytesPerComponent:4,
            dataOffset:v.offset,dataStride:v.stride)
        let indices = Data(bytes:f.buffer.contents(),count:f.count*f.indexCountPerPrimitive*f.bytesPerIndex)
        let faces = SCNGeometryElement(data:indices,primitiveType:.triangles,
                                       primitiveCount:f.count,bytesPerIndex:f.bytesPerIndex)
        let shell = SCNGeometry(sources:[vertices],elements:[faces])
        shell.materials = [mask]
        node.geometry = shell
        let grid = SCNGeometry(sources:[vertices],elements:[faces])
        grid.materials = [lines]
        node.childNodes.first?.geometry = grid
    }
    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { self.failed?(error.localizedDescription) }
    }
}

// Face indices come from the same vertex and index order as the depth shell.
extension ARMeshAnchor {
    func surface(at face: Int) -> (name: String, above: Bool) {
        guard let source = geometry.classification, face >= 0, face < source.count else {
            return ("表面",false)
        }
        let value = source.buffer.contents().advanced(by:source.offset + face*source.stride)
            .load(as:UInt8.self)
        switch ARMeshClassification(rawValue:Int(value)) {
        case .table: return ("桌面",true)
        case .seat: return ("座椅",true)
        case .floor: return ("地面",true)
        case .door: return ("门",false)
        case .window: return ("窗",false)
        case .ceiling: return ("天花板",false)
        case .wall: return ("墙面",false)
        default: return ("表面",false)
        }
    }
}

extension Ocean {
    func updateRoomLight(_ frame: ARFrame, at point: Point) {
        let probes = frame.anchors.compactMap { $0 as? AREnvironmentProbeAnchor }
        let near = probes.filter { $0.environmentTexture != nil }.min {
            simd_distance_squared($0.transform.columns.3.xyz,point) < simd_distance_squared($1.transform.columns.3.xyz,point)
        }
        let texture = near?.environmentTexture
        if let image = texture {
            if (ocean.scene.lightingEnvironment.contents as? MTLTexture) !== image {
                ocean.scene.lightingEnvironment.contents = image
            }
        } else if roomReflection { ocean.scene.lightingEnvironment.contents = nil }
        if roomReflection != (texture != nil) {
            roomReflection = texture != nil
            whale.enumerateChildNodes { node,_ in
                if node.name == "softbox" { node.isHidden = self.roomReflection }
            }
        }
    }

    func placeShadow(_ frame: ARFrame, at point: Point) {
        var best: Float = 1.10
        var span: Float = 0
        for case let plane as ARPlaneAnchor in frame.anchors where plane.alignment == .horizontal {
            let local = (plane.transform.inverse*SIMD4<Float>(point,1)).xyz
            guard local.y > 0.09, local.y < best else { continue }
            let polygon = plane.geometry.boundaryVertices
            let n = polygon.count
            guard n >= 3 else { continue }
            let q = Point(local.x,0,local.z)
            var inside = false, margin: Float = 2
            for i in 0..<n {
                let a = polygon[i], b = polygon[(i+1)%n]
                let v = b-a
                if (a.z>q.z) != (b.z>q.z), q.x < a.x+(q.z-a.z)*v.x/v.z { inside.toggle() }
                let t = min(1,max(0,simd_dot(q-a,v)/max(0.000001,simd_length_squared(v))))
                margin = min(margin,simd_distance(q,a+t*v))
            }
            if inside { best = local.y; span = margin }
        }
        let width = 0.40+0.33*best
        let fade = min(1,span/(width*0.42))
        shade.isHidden = fade <= 0
        shade.simdPosition = point - Point(0,best-0.014,0)
        shade.simdScale = Point(width*fade,width*fade,1)
        shade.opacity = CGFloat(0.48*fade*pow(1-best/1.1,2))
    }
}
