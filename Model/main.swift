import AppKit
import SceneKit
import Foundation

let scene = SCNScene()
let whale = makeWhale()
whale.name = "Tide"
scene.rootNode.addChildNode(whale)
let folder = URL(fileURLWithPath:"Model",isDirectory:true)
var records = [[String:Any]]()
var binary = Data()
func store(_ bytes: Data) -> [Int] {
    let start = binary.count
    binary.append(bytes)
    return [start,bytes.count]
}
func visit(_ node:SCNNode, parent:Int) {
    let id = records.count
    let m = node.simdTransform
    var entry:[String:Any] = ["name":node.name ?? "Detail", "parent":parent,
        "matrix":(0..<4).flatMap { i in (0..<4).map { j in m[j][i] } }]
    if let g = node.geometry {
        if let c = (g.firstMaterial?.diffuse.contents as? NSColor)?.usingColorSpace(.sRGB) {
            entry["color"] = [c.redComponent,c.greenComponent,c.blueComponent,1]
        }
        if let ball = g as? SCNSphere {
            entry["ball"] = ball.radius
        } else if let box = g as? SCNBox {
            entry["box"] = [box.width,box.height,box.length]
        } else {
            for (tag, semantic) in [("pos",SCNGeometrySource.Semantic.vertex),("colors",.color),("normals",.normal)] {
                guard let src = g.sources(for:semantic).first else { continue }
                precondition(src.dataStride == 16 && src.dataOffset == 0)
                entry[tag] = store(src.data)
            }
            let tris = g.elements[0]
            precondition(tris.bytesPerIndex == 4 && tris.primitiveType == .triangles)
            entry["faces"] = store(tris.data)
        }
    }
    records.append(entry)
    for child in node.childNodes { visit(child,parent:id) }
}
visit(whale,parent:-1)
let temp = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
try binary.write(to:temp.appendingPathComponent("mesh.bin"))
try JSONSerialization.data(withJSONObject:records).write(to:temp.appendingPathComponent("mesh.json"))
print("Parts",records.count,"Mesh bytes",binary.count)
let output = folder.appendingPathComponent("Tide.usdz")
if !scene.write(to:output,options:nil,delegate:nil,progressHandler:nil) { print("USDZ conversion unavailable") }
