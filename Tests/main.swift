import simd
var water = Water()
let origin = Point.zero
func scan(_ wall: Float) {
    water.beginScan()
    for i in -32...32 {
        for j in -24...24 {
            water.ray(from: origin, to: Point(Float(i)/40,Float(j)/40,-1)*wall)
        }
    }
    water.finishScan()
}
scan(2.4)
let start = Point(0,0,-1.4)
precondition(water.clear(start))
precondition(!water.clear(Point(0,0,-2.2)))
precondition(!water.clear(Point(3,0,-1)))
var fish = Swim(start,Point(1,0,0))
let target = Point(0.4,0,-1.4)
fish.call(target)
for _ in 0..<110 { fish.advance(0.02,water:water) }
precondition(simd_distance(target,fish.position) < 0.13)
scan(1.5)
precondition(!water.openPath(start,target))
scan(2.4)
for _ in 0..<1800 {
    let p = fish.position
    fish.advance(0.02,water:water)
    precondition(water.clear(fish.position))
    precondition(simd_distance(p,fish.position)<0.004)
}
print("PASS: scanned volume, wall clearance, unknown space, recall, obstacle update, 36s autonomous swim")
import Foundation
let time = Date()
var sample = Water()
for frame in 0..<10 {
    sample.beginScan()
    for y in stride(from:0,to:192,by:3) {
        for x in stride(from:0,to:256,by:3) {
            let p = Point(Float(x-128)/220,Float(96-y)/220,-1)*2.6
            sample.ray(from:.zero,to:p)
        }
    }
    sample.finishScan()
    if frame == 0 { precondition(sample.clear(Point(0,0,-1.25))) }
}
print("PASS: spawn in 2.6m room. Average scan (ms)",Date().timeIntervalSince(time)*100)

func room(wallHeight: Int) -> Water {
    var world = Water()
    world.beginScan()
    for x in -16...16 {
        for z in -10...10 {
            let top = world.center(Cell(Int32(x),15,Int32(z)))
            world.ray(from:top,to:top-Point(0,2.9,0))
        }
    }
    world.finishScan()
    world.beginScan()
    for y in -12...wallHeight {
        for z in -10...10 {
            let obstacle = world.center(Cell(0,Int32(y),Int32(z)))
            world.ray(from:obstacle-Point(0.2,0,0),to:obstacle)
        }
    }
    world.finishScan()
    return world
}
let cabinet = room(wallHeight:2)
let closed = room(wallHeight:12)
let a = Point(-0.95,0.05,0.05), b = Point(0.95,0.05,0.05)
precondition(!cabinet.openPath(a,b))
let detour = cabinet.path(from:a,to:b)!
precondition(detour.count > 1 && detour.contains { $0.y > 0.5 })
precondition(closed.path(from:a,to:b) == nil)
precondition(cabinet.path(from:a,to:Point(0,0,0)) == nil)
precondition(cabinet.path(from:a,to:b,budget:1) == nil)
precondition(cabinet.destination(eye:a,surface:Point(0,0.30,0),above:true)!.y > 0.6)
precondition(cabinet.destination(eye:Point(-1.2,0,0),surface:Point(0,0.05,0),above:false)!.x < -0.3)
var guide = Swim(a,Point(1,0,0))
guide.call(b)
guide.install([b])
var replans = 0
for frame in 0..<1000 {
    let map = frame < 170 ? closed : cabinet
    guide.advance(1/30,water:map)
    if guide.needsPlan {
        guide.install(map.path(from:guide.position,to:b))
        replans += 1
    }
    if frame == 155 { precondition(guide.waiting) }
    precondition(map.clear(guide.position))
    if guide.goal == nil { break }
}
precondition(replans >= 2 && simd_distance(guide.position,b) < 0.08)
print("PASS: 3D detour, blocked room, invalid goal, bounded search, guided tap, replanning after obstacle change")

// Regression: switching legs a centimetre early cut the corner of this cabinet.
func checkCabinetCorner() {
    var map = Water()
    map.beginScan()
    for x in -17...17 {
        for z in -10...10 {
            let p = map.center(Cell(Int32(x),16,Int32(z)))
            let height: Float = (-3...2).contains(x) ? 0.299 : -0.78
            map.ray(from:p,to:Point(p.x,height,p.z))
        }
    }
    map.finishScan()
    let start = Point(-1.1,0.01,0.05), end = Point(1.1,0.05,0.05)
    let path = map.path(from:start,to:end)!
    for rate: Float in [20,30,60] {
        var fish = Swim(start,Point(1,0,0))
        fish.call(end)
        fish.install(path)
        for _ in 0..<Int(rate*20) {
            fish.advance(1/rate,water:map)
            precondition(map.clear(fish.position))
            if fish.goal == nil { break }
        }
        precondition(simd_distance(fish.position,end) < 0.061)
    }
}
checkCabinetCorner()
print("PASS: cabinet corner at 20, 30 and 60 Hz")

func checkVisits() {
    var visitor = Swim(Point(-0.35,0,-1.40),Point(1,0,0))
    var viewer = Viewer(eye:.zero,forward:Point(0,0,-1),right:Point(1,0,0))
    var seen = Set<Swim.Activity>()
    var moved = false
    var greeted = false
    for _ in 0..<1000 {
        visitor.advance(1/30,water:water,viewer:viewer)
        seen.insert(visitor.activity)
        precondition(water.clear(visitor.position))
        precondition(abs(simd_length(visitor.heading)-1) < 0.001)
        if visitor.activity == .watching && visitor.actionTime > 0.6 {
            if !moved { viewer = Viewer(eye:Point(-0.27,0,0),forward:viewer.forward,right:viewer.right); moved = true }
            else if !greeted { visitor.greet(); greeted = true }
        }
        if seen.contains(.leaving) && visitor.activity == .cruising { break }
    }
    print("Visit states",seen.map { $0.rawValue }.sorted())
    precondition(seen.isSuperset(of:[.cruising,.approaching,.watching,.following,.leaving,.playing]))
    visitor.call(target)
    visitor.advance(1/30,water:water,viewer:viewer)
    precondition(visitor.activity == .guided && visitor.goal == target)
    visitor.greet()
    precondition(visitor.goal == nil && !visitor.needsPlan)
    visitor.greet()
    precondition(visitor.playCount == 2)
    let here = visitor.position
    visitor.advance(1/30,water:Water(),viewer:viewer)
    precondition(visitor.position == here)
}
checkVisits()
print("PASS: approach, observe, follow, tap response, leave, command priority and unknown space")

func checkDemo() {
    let viewer = Viewer(eye:.zero,forward:Point(0,0,-1),right:Point(1,0,0))
    var fish = Swim(start,Point(1,0,0))
    precondition(!fish.demonstrate(viewer,in:Water()))
    precondition(fish.demonstrate(viewer,in:water))
    fish.call(target)
    precondition(!fish.demoPending && fish.goal == target)
    precondition(fish.demonstrate(viewer,in:water))
    var states = [Swim.Activity]()
    for _ in 0..<700 {
        fish.advance(1/30,water:water,viewer:viewer)
        if fish.activity != states.last { states.append(fish.activity) }
        precondition(water.clear(fish.position))
        if fish.activity == .cruising { break }
    }
    precondition(states == [.guided,.watching,.playing,.watching,.leaving,.cruising])
    precondition(!fish.demoPending && fish.playCount == 1)
}
checkDemo()
print("PASS: one-tap demo sequence, insufficient space and cancellation")

func testAtlas() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    defer { try? FileManager.default.removeItem(at:dir) }
    var a = Atlas()
    try a.focus([.zero],in:dir)
    for x:Int32 in [-41,-40,-1,0,39,40,79] {
        let k = Cell(x,0,0)
        a[k] = true
        precondition(a[k] == true)
    }
    try a.focus([Point(20,0,0)],in:dir)
    precondition(a.count == 0)
    try a.focus([.zero],in:dir)
    precondition(a[Cell(-1,0,0)] == true && a[Cell(40,0,0)] == true)
    a[Cell(-1,0,0)] = false
    try a.flush(dir)
    var b = Atlas()
    try b.focus([.zero],in:dir)
    precondition(b[Cell(-1,0,0)] == false && b[Cell(0,0,0)] == true)
    print("PASS: negative coordinates, tile eviction/reload and obstacle updates")
}
try testAtlas()
