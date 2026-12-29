import SceneKit

// Interleaved local-space vertices from Cast/Studio/export.py. No Blender runtime needed.
enum Studio {
    static func url(_ name:String,_ ext:String)->URL? {
        #if os(macOS)
        return URL(fileURLWithPath:"Tide/\(name).\(ext)")
        #else
        return Bundle.main.url(forResource:name,withExtension:ext)
        #endif
    }
    static func load(_ name:String, joints:[String:SCNNode])->[SCNNode]? {
        guard let path=url(name,"meshbin"),let file=try? Data(contentsOf:path,options:.mappedIfSafe),
              file.prefix(4)==Data("TID2".utf8) else { return nil }
        func int(_ offset:Int)->Int {
            file.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset:offset,as:UInt32.self)) }
        }
        var cursor=8, result=[(SCNNode,SCNNode)]()
        guard file.count>=8 else { return nil }
        for _ in 0..<int(4) {
            guard cursor+32<=file.count else {return nil}
            let key=String(decoding:file[cursor..<cursor+16].prefix(while:{$0 != 0}),as:UTF8.self)
            let materialID=int(cursor+16)
            let printed=materialID==1, stride=int(cursor+20)*4, n=int(cursor+24), count=int(cursor+28)
            cursor+=32
            guard let parent=joints[key], [48,60,72].contains(stride),cursor+n*stride+4*count<=file.count else {return nil}
            let data=file.subdata(in:cursor..<cursor+n*stride);cursor+=stride*n
            let faces=SCNGeometryElement(data:file.subdata(in:cursor..<cursor+4*count),primitiveType:.triangles,primitiveCount:count/3,bytesPerIndex:4)
            cursor+=4*count
            func source(_ semantic:SCNGeometrySource.Semantic,_ offset:Int,_ components:Int)->SCNGeometrySource {
                SCNGeometrySource(data:data,semantic:semantic,vectorCount:n,usesFloatComponents:true,componentsPerVector:components,bytesPerComponent:4,dataOffset:offset,dataStride:stride)
            }
            let geo=SCNGeometry(sources:[source(.vertex,0,3),source(.normal,12,3),source(.color,24,4),source(.texcoord,40,2)],elements:[faces])
            let mat=SCNMaterial()
            mat.isDoubleSided=true
            mat.diffuse.contents=Pigment.white
            if printed {mat.diffuse.contents=url("LanAtlas","png")}
            mat.lightingModel = name=="Ocean" ? .blinn : .lambert
            if materialID==2 { mat.lightingModel = .constant }
            if printed {
                mat.ambient.contents=mat.diffuse.contents
                mat.emission.contents=mat.diffuse.contents
                mat.emission.intensity=0.09
            }
            mat.specular.contents=Pigment(white:0.45,alpha:1)
            mat.shininess=0.38
            geo.materials=[mat]
            let part=SCNNode(geometry:geo)
            if stride>48 {
                let morph=SCNMorpher()
                morph.targets=Swift.stride(from:48,to:stride,by:12).map { offset in
                    SCNGeometry(sources:[source(.vertex,offset,3)],elements:[faces])
                }
                part.morpher=morph
            }
            if name=="Ocean",key=="body",n>10000,let tail=joints["tail"] {
                var weights=[SIMD4<Float>](),bones=[SIMD4<UInt16>]()
                data.withUnsafeBytes { bytes in
                    for i in 0..<n {
                        let z=bytes.loadUnaligned(fromByteOffset:i*stride+8,as:Float.self)
                        let t=min(1,max(0,(z-0.05)/1.16)),w=t*t*(3-2*t)
                        weights.append(SIMD4(1-w,w,0,0));bones.append(SIMD4(0,1,0,0))
                    }
                }
                func buffer<T>(_ arr:[T],_ sem:SCNGeometrySource.Semantic,_ f:Bool)->SCNGeometrySource {
                    SCNGeometrySource(data:arr.withUnsafeBytes{Data($0)},semantic:sem,vectorCount:n,usesFloatComponents:f,componentsPerVector:4,bytesPerComponent:f ? 4:2,dataOffset:0,dataStride:MemoryLayout<T>.stride)
                }
                part.skinner=SCNSkinner(baseGeometry:geo,bones:[parent,tail],boneInverseBindTransforms:[NSValue(scnMatrix4:SCNMatrix4Identity),NSValue(scnMatrix4:SCNMatrix4Invert(tail.transform))],boneWeights:buffer(weights,.boneWeights,true),boneIndices:buffer(bones,.boneIndices,false))
                part.skinner?.skeleton=parent
            }
            result.append((parent,part))
        }
        for (parent,part) in result {parent.addChildNode(part)}
        return result.map{$0.1}
    }
}
