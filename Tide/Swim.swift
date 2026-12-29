import simd

typealias Point = SIMD3<Float>
typealias Cell = SIMD3<Int32>

// Depth rays certify free space. Unknown cells cannot be entered.
struct Water {
    static let step: Float = 0.10
    var cells = Atlas()
    private var hits = Set<Cell>()
    var count: Int { cells.count }
    func key(_ p: Point) -> Cell { Cell(floor(p / Self.step)) }

    mutating func beginScan() { hits.removeAll(keepingCapacity: true) }
    mutating func ray(from origin: Point, to end: Point) {
        let delta = end - origin
        let length = simd_length(delta)
        guard length.isFinite, length > 0.15 else { return }
        let unit = delta / length
        if length < 3.6 { hits.insert(key(end)) }
        var d: Float = 0.15
        while d < min(3.6, length - 0.08) {
            cells[key(origin + d * unit)] = true
            d += 0.075
        }
    }
    mutating func finishScan() {
        for k in hits { cells[k] = false }
    }

    // Conservative hull around the body, including tail and fins.
    static let hull: [Cell] = (-3...3).flatMap { x in
        (-3...3).flatMap { y in
            (-3...3).compactMap { z -> Cell? in
                guard x*x + y*y + z*z <= 10 else { return nil }
                return Cell(Int32(x), Int32(y), Int32(z))
            }
        }
    }
    func clear(_ p: Point) -> Bool {
        let k = key(p)
        for offset in Self.hull where cells[k &+ offset] != true { return false }
        return true
    }
    func openPath(_ a: Point, _ b: Point) -> Bool {
        var cell = key(a)
        let end = key(b), delta = b-a
        guard clear(a) else { return false }
        // Traverse every crossed voxel, including short corner crossings.
        while cell != end {
            var first = Float.infinity, axis = -1
            for i in 0..<3 where cell[i] != end[i] && delta[i] != 0 {
                let edge = (Float(cell[i]) + (delta[i] > 0 ? 1 : 0))*Self.step
                let t = (edge-a[i])/delta[i]
                if t < first { axis = i; first = t }
            }
            guard axis >= 0 else { return false }
            // At a grid edge, reject both possible orders of crossing if
            // either touches a blocked cell. Frame rounding can flip the order.
            for i in 0..<3 where i != axis && cell[i] != end[i] && delta[i] != 0 {
                let edge = (Float(cell[i]) + (delta[i] > 0 ? 1 : 0))*Self.step
                if abs(edge-(a[i]+first*delta[i])) < 0.00005 {
                    var neighbor = cell
                    neighbor[i] += delta[i] > 0 ? 1 : -1
                    if !clear(center(neighbor)) { return false }
                }
            }
            cell[axis] += delta[axis] > 0 ? 1 : -1
            if !clear(center(cell)) { return false }
        }
        return true
    }
}

struct Viewer {
    let eye: Point
    let forward: Point
    let right: Point
}

struct Swim {
    enum Activity: String {
        case cruising = "自在巡游", approaching = "游过来看看", watching = "正在看你"
        case following = "跟着你游", leaving = "转身游开", playing = "翻个跟头", guided = "正在引导"
    }
    private(set) var activity = Activity.cruising
    private(set) var speed: Float = 0
    private(set) var bend: Float = 0
    private(set) var actionTime: Float = 0
    private(set) var stroke: Float = 0
    private var nextVisit: Float = 3.5
    private var side: Float = 1
    private var lastEye: Point?
    private var retarget: Float = 0
    private(set) var playCount = 0
    private mutating func enter(_ next: Activity) {
        activity = next
        actionTime = 0
        route = nil
        pending = []
        retry = 0
        waiting = false
    }
    private(set) var demoPending = false
    mutating func demonstrate(_ viewer: Viewer, in water: Water) -> Bool {
        guard activity != .playing else { return false }
        for distance: Float in [0.92,1.08,1.25,1.42] {
            let p = viewer.eye + viewer.forward*distance
            guard water.clear(p) else { continue }
            call(p)
            demoPending = true
            return true
        }
        return false
    }
    mutating func greet() {
        demoPending = false
        guard activity != .playing else { return }
        goal = nil
        speed = 0
        playCount += 1
        enter(.playing)
    }

    private mutating func turn(to unit: Point, dt: Float) -> Float {
        let axis = simd_cross(heading,unit)
        let angle = acos(max(-1,min(1,simd_dot(heading,unit))))
        guard angle > 0.001 else { return angle }
        let up = abs(heading.y) > 0.9 ? Point(1,0,0) : Point(0,1,0)
        let normal = simd_length(axis) < 0.0001 ? simd_normalize(simd_cross(heading,up)) : simd_normalize(axis)
        let step = min(angle,dt*min(2.4,angle*6+0.05))
        bend += normal.y*step
        heading = simd_normalize(simd_quatf(angle:step,axis:normal).act(heading))
        return angle
    }

    private mutating func leave(_ viewer: Viewer, water: Water) {
        side = -side
        enter(.leaving)
        for offset: Float in [0.48,-0.48,0] {
            let p = viewer.eye + viewer.forward*1.65 + viewer.right*(offset*side)
            if water.openPath(position,p) { route = p; break }
        }
    }

    // A spontaneous visit only uses verified line-of-sight space.
    // Explicit destinations retain priority and may use the full planner.
    private mutating func visit(_ viewer: Viewer, water: Water, dt: Float) -> Bool {
        retarget -= dt
        switch activity {
        case .guided: return false
        case .cruising:
            guard actionTime >= nextVisit else { return false }
            nextVisit = actionTime + 2
            for distance: Float in [0.92,1.10,1.32] {
                let p = viewer.eye + viewer.forward*distance + viewer.right*(side*0.105)
                if water.openPath(position,p) {
                    enter(.approaching)
                    route = p
                    break
                }
            }
        case .approaching, .following:
            if actionTime > 7 || route == nil {
                leave(viewer,water:water)
            } else if let p = route, simd_distance(position,p) < 0.035 {
                enter(.watching)
                lastEye = viewer.eye
            } else if activity == .following && retarget <= 0 {
                retarget = 0.45
                let p = viewer.eye + viewer.forward*1.05 + viewer.right*(side*0.10)
                if water.openPath(position,p) { route = p }
            }
        case .watching:
            if demoPending {
                if actionTime >= 1.1 { greet() }
            } else if actionTime > 3.4 { leave(viewer,water:water) }
            else if let lastEye, simd_distance(viewer.eye,lastEye) > 0.24 {
                let p = viewer.eye + viewer.forward*1.05 + viewer.right*(side*0.10)
                if water.openPath(position,p) {
                    enter(.following)
                    route = p
                    retarget = 0.45
                }
            }
        case .playing:
            if actionTime >= 1.8 {
                enter(.watching)
                lastEye = viewer.eye
            }
        case .leaving:
            if route == nil || actionTime > 6 {
                enter(.cruising)
                nextVisit = 8 + 3*sin(phase*0.35)
            }
        }
        if activity == .watching || activity == .playing {
            speed = 0
            // A small tilt keeps both front-facing button eyes visible.
            let offset = viewer.eye - position
            let look = offset - viewer.right*(0.09*side*simd_length(offset))
            if simd_length(look) > 0.001 { _ = turn(to:simd_normalize(look),dt:dt) }
            return true
        }
        return false
    }
    var position: Point
    var heading: Point
    private(set) var goal: Point?
    private var pending = [Point]()
    private(set) var waiting = false
    var needsPlan: Bool { goal != nil && route == nil && retry <= 0 }
    mutating func install(_ path: [Point]?) {
        pending = path ?? []
        waiting = pending.isEmpty
        route = waiting ? nil : pending.removeFirst()
        retry = waiting ? 1.2 : 0
    }
    private var route: Point?
    private var phase: Float = 0
    private var retry: Float = 0
    init(_ start: Point, _ forward: Point) {
        position = start
        heading = simd_normalize(forward)
    }
    mutating func call(_ p: Point) { demoPending = false; enter(.guided); goal = p }
    mutating func advance(_ dt: Float, water: Water, viewer: Viewer? = nil) {
        bend *= exp(-dt*5)
        stroke += dt*(2.3+speed*9)
        actionTime += dt
        phase += dt
        retry -= dt
        guard water.clear(position) else {
            speed = 0
            if goal != nil { install(nil) }
            route = nil
            return
        }
        if let g = goal, simd_distance(position,g) < 0.025 {
            goal = nil
            speed = 0
            if demoPending {
                enter(.watching)
                lastEye = viewer?.eye
            } else {
                enter(.cruising)
                nextVisit = 8
                retry = 1.8
            }
        }
        if let viewer, visit(viewer,water:water,dt:dt) { return }
        while let r = route, simd_distance(position,r) < 0.00001 {
            route = pending.isEmpty ? nil : pending.removeFirst()
        }
        if route == nil && retry <= 0 && (activity == .cruising || activity == .guided) {
            if let target = goal {
                if water.openPath(position,target) { install([target]) }
            } else {
                retry = 0.25
                var best: Float = -.infinity
                for i in 0..<32 {
                    let angle = Float(i) * 2.39996 + phase * 0.47
                    let v = simd_normalize(Point(cos(angle),sin(Float(i)*4.1)*0.42,sin(angle)))
                    for radius: Float in [0.67,0.36,0.18] {
                        let p = position + v * radius
                        let score = radius + simd_dot(v,heading)*0.32
                        if score > best && water.openPath(position,p) {
                            route = p; best = score; break
                        }
                    }
                }
            }
        }
        guard let r = route else { speed = 0; return }
        let ahead = position + simd_normalize(r-position)*min(0.12,simd_distance(position,r))
        guard water.openPath(position,ahead) else {
            route = nil; pending = []; retry = 0; speed = 0; return
        }
        let v = simd_normalize(r-position)
        let angle = turn(to:v,dt:dt)
        let maxSpeed: Float = activity == .cruising ? 0.18 + 0.013*sin(stroke) : 0.30
        let remaining = simd_distance(position,r)
        let target = min(maxSpeed,sqrt(1.1*remaining))*max(0,1-angle/0.65)
        speed += max(-dt*0.80,min(dt*0.52,target-speed))
        guard angle < 0.65 else { return }
        let next = simd_distance(position,r) <= dt*speed ? r : position + v * (dt*speed)
        if water.clear(next) { position = next } else { route = nil; retry = 0 }
    }
}
