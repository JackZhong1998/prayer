import UIKit
import ARKit
import SceneKit
import AVFoundation


final class Ocean: UIViewController {
    let stage=Stage()
    let memory = RoomMemory()
    let skyline = Skyline()
    let bar=UIStackView()
    let ocean = ARSCNView(frame:.zero)
    let reef = Reef()
    let whale = makeWhale()
    let shade = plushShadow()
    var roomReflection = false
    lazy var pose = WhalePose(whale)
    let hint = UILabel()
    let stats = UILabel()
    let beacon = SCNNode(geometry: SCNSphere(radius:0.025))
    var routeID = UUID()
    var planning = false
    var mode = "正在召回"
    var noticeUntil = 0.0
    var clock: CADisplayLink?
    var water = Water()
    var scanID = UUID()
    var scanning = false
    var swim: Swim?
    var lastScan = 0.0, lastFrame = 0.0
    var recall = false
    var showingGrid = false
    var running = false
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        ocean.frame = view.bounds
        ocean.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        ocean.scene = SCNScene()
        ocean.delegate = reef
        ocean.autoenablesDefaultLighting = true
        ocean.automaticallyUpdatesLighting = true
        ocean.scene.rootNode.addChildNode(whale)
        ocean.scene.rootNode.addChildNode(shade)
        shade.isHidden = true
        whale.isHidden = true
        beacon.geometry?.firstMaterial?.lightingModel = .constant
        beacon.geometry?.firstMaterial?.diffuse.contents = UIColor.systemMint
        beacon.isHidden = true
        ocean.scene.rootNode.addChildNode(beacon)
        beacon.runAction(.repeatForever(.sequence([.scale(to:1.45,duration:0.55),.scale(to:0.8,duration:0.55)])))
        ocean.addGestureRecognizer(UITapGestureRecognizer(target:self,action:#selector(guide(_:))))
        view.addSubview(ocean)
        reef.failed = { [weak self] reason in
            self?.stop()
            self?.hint.text = reason
        }
        hint.numberOfLines = 0
        hint.textAlignment = .center
        hint.textColor = .white
        hint.font = .systemFont(ofSize:15,weight:.medium)
        hint.backgroundColor = UIColor.black.withAlphaComponent(0.62)
        hint.layer.cornerRadius = 18
        hint.clipsToBounds = true
        hint.text = "鲸游   ·   准备相机"
        stats.font = .monospacedDigitSystemFont(ofSize:13,weight:.medium)
        stats.backgroundColor = UIColor.black.withAlphaComponent(0.68)
        stats.textColor = .systemMint
        stats.textAlignment = .center
        stats.layer.cornerRadius = 12
        stats.clipsToBounds = true
        stats.isHidden = true
        stats.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stats)

        bar.spacing = 8
        bar.distribution = .fillEqually
        for (title,action) in [("网格",#selector(grid(_:))),("演示",#selector(demo)),("召回",#selector(bring)),("空间",#selector(places))] {
            let b = UIButton(type:.system)
            b.setTitle(title,for:.normal)
            b.setTitleColor(title == "演示" ? .black : .white,for:.normal)
            b.titleLabel?.font = .systemFont(ofSize:15,weight:.semibold)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.backgroundColor = title == "演示" ? .systemMint : UIColor.black.withAlphaComponent(0.66)
            b.layer.cornerRadius = 23
            b.addTarget(self,action:action,for:.touchUpInside)
            bar.addArrangedSubview(b)
        }
        for item in [hint,bar] as [UIView] {
            view.addSubview(item)
            item.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                item.leadingAnchor.constraint(equalTo:view.safeAreaLayoutGuide.leadingAnchor,constant:18),
                item.trailingAnchor.constraint(equalTo:view.safeAreaLayoutGuide.trailingAnchor,constant:-18),
                item.heightAnchor.constraint(greaterThanOrEqualToConstant:46)
            ])
        }
        NSLayoutConstraint.activate([
            stats.topAnchor.constraint(equalTo:hint.bottomAnchor,constant:6),
            stats.centerXAnchor.constraint(equalTo:hint.centerXAnchor),
            stats.widthAnchor.constraint(equalTo:hint.widthAnchor),
            stats.heightAnchor.constraint(equalToConstant:30)
        ])
        hint.topAnchor.constraint(equalTo:view.safeAreaLayoutGuide.topAnchor,constant:12).isActive = true
        bar.bottomAnchor.constraint(equalTo:view.safeAreaLayoutGuide.bottomAnchor,constant:-16).isActive = true
        installStage()
    }

    @objc func grid(_ button: UIButton) {
        showingGrid.toggle()
        reef.lines.colorBufferWriteMask = showingGrid ? .all : []
        stats.isHidden = !showingGrid
        button.setTitle(showingGrid ? "关网格" : "网格",for:.normal)
    }
    func notice(_ message: String) {
        noticeUntil = lastFrame + 2.0
        hint.text = message
    }
    func navigate(_ p: Point, label: String) {
        routeID = UUID()
        planning = false
        mode = label
        recall = false
        noticeUntil = 0
        swim?.call(p)
        beacon.simdPosition = p
        beacon.isHidden = false
    }
    @objc func guide(_ gesture: UITapGestureRecognizer) {
        if stage.mode != .plush {
            if running { stageTap(gesture.location(in:ocean)) }
            return
        }
        guard running, swim != nil, let frame = ocean.session.currentFrame,
              case .normal = frame.camera.trackingState else { return }
        let screen = gesture.location(in:ocean)
        let hits = ocean.hitTest(screen,options:[.categoryBitMask:6,.backFaceCulling:false,
                                                 .searchMode:SCNHitTestSearchMode.closest.rawValue])
        if let hit = hits.first, hit.node.categoryBitMask == 4 {
            guard swim?.activity != .playing else { return }
            routeID = UUID()
            planning = false
            recall = false
            swim?.greet()
            notice("小鲸鱼回应了你")
            UIImpactFeedbackGenerator(style:.light).impactOccurred()
            return
        }
        guard let hit = hits.first, let mesh = ocean.anchor(for:hit.node) as? ARMeshAnchor else {
            notice("还没扫到这里，请缓慢移动手机")
            return
        }
        let surface = mesh.surface(at:hit.faceIndex)
        let eye = frame.camera.transform.columns.3.xyz
        let point = Point(hit.worldCoordinates.x,hit.worldCoordinates.y,hit.worldCoordinates.z)
        guard let p = water.destination(eye:eye,surface:point,above:surface.above) else {
            notice(surface.name + "附近空间不足，请换个位置")
            return
        }
        navigate(p,label:"游向" + surface.name + "附近")
        UISelectionFeedbackGenerator().selectionChanged()
    }
    func planIfNeeded(_ fish: Swim) {
        guard fish.needsPlan, !planning, let target = fish.goal else { return }
        let start = fish.position, map = water, id = routeID
        planning = true
        DispatchQueue.global(qos:.userInitiated).async {
            let path = map.path(from:start,to:target)
            DispatchQueue.main.async {
                guard id == self.routeID else { return }
                self.planning = false
                guard self.swim?.goal == target, self.swim?.position == start else { return }
                self.swim?.install(path)
            }
        }
    }
    @objc func demo() {
        guard running, let frame = ocean.session.currentFrame,
              case .normal = frame.camera.trackingState else { return }
        guard var fish = swim else { notice("先对准开阔处，扫到鲸鱼出现"); return }
        guard fish.activity != .playing else { return }
        let camera = frame.camera
        let viewer = Viewer(eye:camera.transform.columns.3.xyz,
                            forward:-camera.transform.columns.2.xyz,
                            right:camera.viewMatrix(for:.portrait).inverse.columns.0.xyz)
        guard fish.demonstrate(viewer,in:water) else {
            notice("镜头前没有足够空间，请继续扫描")
            return
        }
        routeID = UUID()
        planning = false
        recall = false
        swim = fish
        mode = "向你游来"
        beacon.isHidden = true
        notice("演示开始 · 请保持镜头稳定")
        UISelectionFeedbackGenerator().selectionChanged()
    }
    @objc func bring() { recall = true; noticeUntil = 0 }
    @objc func reset() { stop(); start() }
    func stop() {
        finishRoom()
        skyline.reset()
        clock?.invalidate()
        clock = nil
        ocean.session.pause()
        running = false
        stage.reset()
        for n in ocean.scene.rootNode.childNodes where n.name=="guest" { n.isHidden=true }
        routeID = UUID()
        planning = false
        noticeUntil = 0
        scanID = UUID()
        scanning = false
    }
    func start() {
        loadViewIfNeeded()
        guard !running, UIApplication.shared.applicationState == .active else { return }
        guard ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh),
              ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) else {
            hint.text = "请使用配备激光雷达的 iPhone 真机"
            return
        }
        switch AVCaptureDevice.authorizationStatus(for:.video) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for:.video) { _ in
                DispatchQueue.main.async { self.start() }
            }
            return
        case .authorized: break
        default: hint.text = "请在系统设置中允许鲸游访问相机"; return
        }
        running = true
        beacon.isHidden = true
        water = Water()
        pose.reset()
        shade.isHidden = true
        ocean.scene.lightingEnvironment.contents = nil
        roomReflection = false
        whale.enumerateChildNodes { node,_ in
            if node.name == "softbox" { node.isHidden = false }
        }
        swim = nil
        recall = false
        whale.isHidden = true
        lastScan = 0
        lastFrame = 0
        hint.text = "缓慢移动手机，扫描前方两米的空间"
        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
            ? .meshWithClassification : .mesh
        if stage.mode == .sky { config.sceneReconstruction = [] }
        config.environmentTexturing = .automatic
        config.frameSemantics = .sceneDepth
        config.planeDetection = [.horizontal,.vertical]
        if stage.mode == .plush {
            memory.prepare(config)
            if memory.restoring { hint.text = "请对准上次扫描的位置 · 换地点请点空间" }
        }
        lastFrame = ocean.session.currentFrame?.timestamp ?? 0
        ocean.session.run(config,options:[.resetTracking,.removeExistingAnchors])
        let link = CADisplayLink(target:self,selector:#selector(tick))
        link.preferredFramesPerSecond = 30
        link.add(to:.main,forMode:.common)
        clock = link
    }
    @objc func tick() {
        guard let frame = ocean.session.currentFrame, frame.timestamp > lastFrame else { return }
        let dt = Float(min(0.06,frame.timestamp-lastFrame))
        lastFrame = frame.timestamp
        guard case .normal = frame.camera.trackingState else {
            skyline.hide()
            hint.text = memory.restoring && stage.mode == .plush ? "找回空间中 · 对准上次场景或点空间新建" : "正在定位，请对准光线充足、有纹理的区域"
            return
        }
        if stage.mode != .plush { tickStage(frame,dt); return }
        if memory.restoring {
            guard frame.anchors.contains(where:{ $0.name == memory.marker }) else {
                hint.text = "请对准原空间，或点「空间」新建"
                return
            }
            memory.restoring = false
            memory.status = "已定位"
            if let saved = memory.previous, let point = saved.location, let heading = saved.heading {
                swim = Swim(point,heading)
                notice("已恢复鲸鱼位置 · 找不到可点召回")
            }
        }
        remember(frame)
        if lastFrame-lastScan >= 0.20 {
            lastScan = lastFrame
            if let fish = swim { updateRoomLight(frame,at:fish.position) }
            if showingGrid {
                let depth = frame.sceneDepth == nil ? "等待深度" : "深度正常"
                let meshes = water.cells.tiles.count
                stats.text = "\(depth)  ·  记忆 \(memory.status)  ·  附近 \(meshes) 块"
            }
            if !scanning {
                scanning = true
                let id = scanID
                let snapshot = water
                let m = memory, folder = m.folder, persist = m.enabled
                let focus = [frame.camera.transform.columns.3.xyz,swim?.position].compactMap { $0 }
                let flush = frame.timestamp-m.lastFlush >= 4
                if flush { m.lastFlush = frame.timestamp }
                m.queue.async {
                    var updated = snapshot
                    do {
                        if persist { try updated.cells.focus(focus,in:folder) }
                        updated.integrate(frame)
                        if persist && flush { try updated.cells.flush(folder) }
                    } catch {
                        DispatchQueue.main.async {
                            if self.scanID == id { m.status = "分块读写失败" }
                        }
                    }
                    let result = updated
                    DispatchQueue.main.async {
                        guard id == self.scanID else { return }
                        self.water = result
                        self.scanning = false
                    }
                }
            }
            let t = frame.camera.transform
            if (swim == nil || recall) && lastFrame >= noticeUntil {
                let positions = [1.25,1.55,1.0,1.85].map { t.columns.3.xyz - t.columns.2.xyz * Float($0) }
                guard let p = positions.first(where:{ water.clear($0) }) else {
                    hint.text = "请对准开阔处，缓慢左右扫描"
                    return
                }
                if swim == nil {
                    let right = frame.camera.viewMatrix(for:.portrait).inverse.columns.0.xyz
                    swim = Swim(p,right)
                    notice("点鲸鱼打招呼，点周围引导它游动")
                } else { navigate(p,label:"正在召回") }
                recall = false
            }
            if let fish = swim, lastFrame >= noticeUntil {
                if !water.clear(fish.position) {
                    hint.text = "附近出现障碍，已停游 · 请补扫周围"
                } else if fish.waiting {
                    hint.text = "暂时无路可走，请扫描沿途空间或换个目标"
                } else {
                    let distance = String(format:"%.1f",simd_distance(fish.position,t.columns.3.xyz))
                    let status = fish.goal == nil ? fish.activity.rawValue : mode
                    hint.text = "鲸游   ·   " + status + "   /   " + distance + " 米"
                }
            }
        }
        guard var fish = swim, water.count > 0 else { return }
        let camera = frame.camera
        let viewer = Viewer(eye:camera.transform.columns.3.xyz,
                            forward:-camera.transform.columns.2.xyz,
                            right:camera.viewMatrix(for:.portrait).inverse.columns.0.xyz)
        fish.advance(dt,water:water,viewer:viewer)
        swim = fish
        planIfNeeded(fish)
        beacon.isHidden = fish.goal == nil || fish.demoPending
        pose.show(fish,dt:dt)
        placeShadow(frame,at:fish.position)
        whale.isHidden = false
    }
}
