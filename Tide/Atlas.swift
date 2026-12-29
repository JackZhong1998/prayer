import Foundation
import simd

// A 4 m cube at 10 cm resolution. Arithmetic shift via floor handles negative coordinates.
struct Tile {
    var bytes = [UInt8](repeating:0,count:64000)
    var count = 0
    var dirty = false
    static func address(_ cell: Cell) -> (Cell,Int) {
        let t = Cell(floor(Point(cell)/40))
        let q = cell &- (t &* 40)
        return (t,Int(q.x + 40*q.y + 1600*q.z))
    }
    mutating func put(_ i: Int,_ value: UInt8) {
        if bytes[i] == value { return }
        if bytes[i] == 0 { count += 1 }
        bytes[i] = value
        dirty = true
    }
}

struct Atlas {
    var tiles = [Cell:Tile]()
    var loaded = Set<Cell>()
    var count: Int { tiles.values.reduce(0) { $0+$1.count } }
    subscript(_ cell:Cell) -> Bool? {
        get {
            let (t,i) = Tile.address(cell)
            guard let b = tiles[t]?.bytes[i], b != 0 else { return nil }
            return b == 1
        }
        set {
            let (t,i) = Tile.address(cell)
            tiles[t,default:Tile()].put(i,newValue == true ? 1 : 2)
        }
    }
    static func file(_ t:Cell,in dir:URL) -> URL {
        dir.appendingPathComponent("\(t.x)_\(t.y)_\(t.z).tile")
    }
    mutating func flush(_ dir: URL) throws {
        for t in Array(tiles.keys) where tiles[t]?.dirty == true {
            let raw = Data(tiles[t]!.bytes)
            let packed = try (raw as NSData).compressed(using:.lzfse)
            try (packed as Data).write(to:Self.file(t,in:dir),options:.atomic)
            tiles[t]?.dirty = false
        }
    }
    // Keep a working set around the observer and the animal. Far tiles stay on disk.
    mutating func focus(_ points:[Point],in dir:URL) throws {
        var needed = Set<Cell>()
        for p in points {
            let center = Cell(floor(p/4))
            for x:Int32 in -1...1 { for y:Int32 in -1...1 { for z:Int32 in -1...1 {
                needed.insert(center &+ Cell(x,y,z))
            }}}
        }
        if needed == loaded { return }
        if tiles.keys.contains(where:{!needed.contains($0)}) { try flush(dir) }
        tiles = tiles.filter { needed.contains($0.key) }
        for t in needed.subtracting(loaded) where tiles[t] == nil {
            let url = Self.file(t,in:dir)
            guard FileManager.default.fileExists(atPath:url.path),
                  let compressed = try? Data(contentsOf:url),
                  let raw = try? (compressed as NSData).decompressed(using:.lzfse),
                  raw.length == 64000 else { continue }
            let bytes = [UInt8](raw as Data)
            tiles[t] = Tile(bytes:bytes,count:bytes.filter{$0 != 0}.count)
        }
        loaded = needed
    }
}

struct Place: Codable {
    var location: Point?
    var heading: Point?
    var date: Date
    var map: Data
}
