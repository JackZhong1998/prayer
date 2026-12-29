import simd

private struct Frontier {
    struct Entry {
        let cell: Cell
        let cost: Int
        let score: Int
    }
    var heap = [Entry]()
    mutating func push(_ e: Entry) {
        var i = heap.count
        heap.append(e)
        while i > 0 {
            let parent = (i-1)/2
            if heap[parent].score <= e.score { break }
            heap[i] = heap[parent]
            i = parent
        }
        heap[i] = e
    }
    mutating func pop() -> Entry? {
        guard let first = heap.first else { return nil }
        let last = heap.removeLast()
        guard !heap.isEmpty else { return first }
        var i = 0
        while 2*i+1 < heap.count {
            var child = 2*i+1
            if child+1 < heap.count && heap[child+1].score < heap[child].score { child += 1 }
            if last.score <= heap[child].score { break }
            heap[i] = heap[child]
            i = child
        }
        heap[i] = last
        return first
    }
}

extension Water {
    func center(_ cell: Cell) -> Point { (Point(cell)+0.5)*Self.step }

    // Six-connected A* avoids slipping diagonally through touching obstacles.
    // Smooth only across verified free space. Bound search work on large maps.
    func path(from start: Point, to goal: Point, budget: Int = 12000) -> [Point]? {
        guard clear(start), clear(goal) else { return nil }
        if openPath(start,goal) { return [goal] }
        let source = key(start), end = key(goal)
        let moves: [Cell] = [.init(1,0,0),.init(-1,0,0),.init(0,0,1),.init(0,0,-1),.init(0,1,0),.init(0,-1,0)]
        var queue = Frontier()
        var costs = [source:0]
        var parents = [Cell:Cell]()
        var closed = Set<Cell>()
        queue.push(.init(cell:source,cost:0,score:0))
        while closed.count < budget, let candidate = queue.pop() {
            let c = candidate.cell
            guard closed.insert(c).inserted else { continue }
            if c == end {
                var back = [goal]
                var step = c
                while let previous = parents[step] {
                    back.append(center(step))
                    step = previous
                }
                back.append(center(source))
                var anchor = start
                var result = [Point]()
                while !back.isEmpty {
                    var i = back.count-1
                    guard openPath(anchor,back[i]) else { return nil }
                    while i > 0 && openPath(anchor,back[i-1]) { i -= 1 }
                    anchor = back[i]
                    result.append(anchor)
                    back.removeSubrange(i...)
                }
                // Pull intermediate corners inward if both adjoining legs stay clear.
                if result.count > 1 {
                    for i in (0..<(result.count-1)).reversed() {
                        let before = i == 0 ? start : result[i-1]
                        let after = result[i+1]
                        for fraction: Float in [0.75,0.5,0.25,0.125] {
                            let p = result[i] + ((before+after)*0.5-result[i])*fraction
                            if openPath(before,p) && openPath(p,after) { result[i] = p; break }
                        }
                    }
                }
                return result
            }
            for move in moves {
                let next = c &+ move
                let g = candidate.cost + 1
                if closed.contains(next) || g >= costs[next,default:Int.max] { continue }
                if !clear(center(next)) { closed.insert(next); continue }
                let d = next &- end
                let h = Int(abs(d.x)+abs(d.y)+abs(d.z))
                costs[next] = g
                parents[next] = c
                queue.push(.init(cell:next,cost:g,score:(g+h)*1024+h))
            }
        }
        return nil
    }

    // Choose a point in front of the tapped surface. Never place inside it.
    func destination(eye: Point, surface: Point, above: Bool) -> Point? {
        let delta = surface-eye
        let distance = simd_length(delta)
        guard distance.isFinite, distance > 0.6 else { return nil }
        if above {
            let p = surface + Point(0,0.48,0)
            if simd_distance(eye,p) > 0.6 && clear(p) { return p }
        }
        let v = delta/distance
        for d in stride(from:min(3.0,distance-0.45),through:0.6,by:-0.10) {
            let p = eye + d*v
            if clear(p) { return p }
        }
        return nil
    }
}
