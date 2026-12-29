import UIKit
import AVFoundation
import Speech
import SceneKit
import ARKit
#if canImport(FoundationModels)
import FoundationModels
#endif

enum StageMode: Int { case plush, ceiling, sky, companion }

@MainActor final class Stage {
    var mode=StageMode.plush
    let selector=UISegmentedControl(items:["毛绒鲸","天花板","天空","伙伴"])
    let controls=UIStackView()
    lazy var giant=Giant()
    lazy var actor=Companion()
    let contact=plushShadow()
    let speech=AVSpeechSynthesizer()
    var origin: Point?
    var forward = Point(0,0,-1)
    var right = Point(1,0,0)
    var time:Float=0, flight:Float=0
    var paused=false, large=true, slow=false
    var action=Companion.Act.idle
    var destination:Point?
    var facing:Float=0
    var deadline:Float=0, resumeWalk:Float=0
    var line="", lineUntil:Float=0
    var turn=UUID()
    var conversation:Any?
    var reply:Task<Void,Never>?
    var actualHeight:Float?
    let mic=LocalVoice()
    let listenButton=UIButton(type:.system)
    var floorY:Float?
    var lastGoal:Float=0
    var dialogOpen=false
    var autoWalk=false
    var companionReady:Bool { mode == .companion && origin != nil }

    func reset() {
        speech.stopSpeaking(at:.immediate)
        reply?.cancel(); conversation=nil; turn=UUID()
        origin=nil; time=0; flight=0; action = .idle; destination=nil
        actualHeight=nil; mic.stop(); floorY=nil; lineUntil=0; facing=0; paused=false
        autoWalk=false; dialogOpen=false; lastGoal=0; resumeWalk=0; deadline=0
        contact.isHidden=true
    }
    func caption(_ text:String, seconds:Float=3) { line=text; lineUntil=time+seconds }
    func perform(_ act: Companion.Act) {
        destination=nil; action=act; deadline=time+4
        if act == .dance { deadline=time+10 }
        if act == .sit || act == .idle { deadline = .infinity }
        autoWalk=false
    }
    func speak(_ text:String) {
        caption(text,seconds:max(4,Float(text.count)*0.32))
        speech.stopSpeaking(at:.immediate)
        let line=AVSpeechUtterance(string:text)
        line.voice=AVSpeechSynthesisVoice(language:"zh-CN")
        line.rate=0.50
        line.pitchMultiplier=1.08
        speech.speak(line)
    }
    func answer(_ text:String) {
        reply?.cancel()
        let token=UUID(); turn=token
        if text.contains("跳舞") { perform(.dance); speak("好呀，给你跳一小段！"); return }
        if text.contains("坐下") { perform(.sit); speak("那我坐一会儿，听你说。"); return }
        if text.contains("挥手") || text.contains("你好") { perform(.wave); speak("你好呀，今天想去哪里看鲸鱼？"); return }
        if text.contains("笑") { perform(.smile); speak("这样笑好看吗？"); return }
        if text.contains("惊讶") { perform(.surprise); speak("哇！你也看到了吗？"); return }
        if text.contains("站起") { perform(.idle); speak("好，我站起来啦。"); return }
        if action != .sit { perform(.idle) }
        #if canImport(FoundationModels)
        if #available(iOS 26.0,*), SystemLanguageModel.default.isAvailable {
            let session = (conversation as? LanguageModelSession) ?? LanguageModelSession(instructions:
                "你是虚拟鲸鱼伙伴小澜。用自然简短的中文和用户聊天，每次回答一两句。你看不到相机画面，不假装能看到真实环境。")
            conversation=session
            caption("小澜正在想…",seconds:18)
            reply=Task { [weak self] in
                do {
                    let result = try await session.respond(to:text)
                    guard let self, self.turn==token, !Task.isCancelled else {return}
                    self.speak(String(result.content.prefix(150)))
                } catch {
                    guard let self, self.turn==token else {return}
                    self.conversation=nil
                    self.local(text)
                }
            }
            return
        }
        #endif
        local(text)
    }
    private func local(_ text:String) {
        if text.contains("名字") { speak("我叫小澜，是住在鲸鱼身边的伙伴。") }
        else if text.contains("鲸") { speak("我最喜欢抬头看巨鲸游过。你可以试试天空模式。") }
        else if text.contains("再见") { perform(.wave); speak("下次见，记得回来找我呀。") }
        else { speak("现在只能听懂简单的指令。你可以让我挥手、坐下，或者跳舞。") }
    }
}

extension Ocean {
    func installStage() {
        let picker=stage.selector
        picker.selectedSegmentIndex=0
        picker.backgroundColor=UIColor.black.withAlphaComponent(0.6)
        picker.selectedSegmentTintColor = .systemMint
        picker.setTitleTextAttributes([.foregroundColor:UIColor.white],for:.normal)
        picker.setTitleTextAttributes([.foregroundColor:UIColor.black],for:.selected)
        picker.addTarget(self,action:#selector(changeMode),for:.valueChanged)
        for v in [picker as UIView,stage.controls] {
            v.translatesAutoresizingMaskIntoConstraints=false
            view.addSubview(v)
            NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo:hint.leadingAnchor),v.trailingAnchor.constraint(equalTo:hint.trailingAnchor)])
        }
        stage.controls.spacing=6
        stage.controls.distribution = .fillEqually
        stage.controls.isHidden=true
        NSLayoutConstraint.activate([picker.bottomAnchor.constraint(equalTo:bar.topAnchor,constant:-12),
            picker.heightAnchor.constraint(equalToConstant:37),stage.controls.topAnchor.constraint(equalTo:bar.topAnchor),
            stage.controls.bottomAnchor.constraint(equalTo:bar.bottomAnchor)])
        let talk=stage.listenButton
        talk.setTitle("语音对话",for:.normal)
        talk.setTitleColor(.black,for:.normal)
        talk.backgroundColor = .systemMint
        talk.layer.cornerRadius=21
        talk.isHidden=true
        talk.translatesAutoresizingMaskIntoConstraints=false
        talk.addTarget(self,action:#selector(listen),for:.touchUpInside)
        view.addSubview(talk)
        NSLayoutConstraint.activate([talk.centerXAnchor.constraint(equalTo:picker.centerXAnchor),
            talk.bottomAnchor.constraint(equalTo:picker.topAnchor,constant:-10),
            talk.widthAnchor.constraint(equalToConstant:144),talk.heightAnchor.constraint(equalToConstant:42)])
        ocean.scene.rootNode.addChildNode(stage.contact)
        stage.contact.isHidden=true
    }
    @objc func changeMode() {
        stage.mode=StageMode(rawValue:stage.selector.selectedSegmentIndex) ?? .plush
        if stage.mode == .companion && stage.actor.node.parent == nil {
            stage.actor.node.name="guest"
            ocean.scene.rootNode.addChildNode(stage.actor.node)
        }
        if (stage.mode == .ceiling || stage.mode == .sky) && stage.giant.node.parent == nil {
            stage.giant.node.name="guest"
            ocean.scene.rootNode.addChildNode(stage.giant.node)
        }
        stage.listenButton.isHidden=stage.mode != .companion
        let other=stage.mode != .plush
        bar.isHidden=other
        stage.controls.isHidden = !other
        showingGrid=false; stats.isHidden=true; reef.lines.colorBufferWriteMask=[]
        (bar.arrangedSubviews.first as? UIButton)?.setTitle("网格",for:.normal)
        for n in stage.controls.arrangedSubviews { n.removeFromSuperview() }
        let names = stage.mode == .companion ? ["走动","坐下","跳舞","过来","对话","表情"] : ["重定位","暂停","慢游","尺寸"]
        let items = stage.mode == .sky ? names + [skyline.enabled ? "遮挡开":"遮挡关"] : names
        for (index,title) in items.enumerated() {
            let b=UIButton(type:.system)
            b.setTitle(title,for:.normal)
            b.tag=index
            b.setTitleColor(.white,for:.normal)
            b.titleLabel?.font = .systemFont(ofSize:14,weight:.semibold)
            b.titleLabel?.adjustsFontSizeToFitWidth=true
            b.backgroundColor=UIColor.black.withAlphaComponent(0.68)
            b.layer.cornerRadius=17
            b.addTarget(self,action:#selector(stageAction(_:)),for:.touchUpInside)
            stage.controls.addArrangedSubview(b)
        }
        stage.slow=false; stage.large=true
        reset()
    }
    @objc func stageAction(_ button:UIButton) {
        guard let frame=ocean.session.currentFrame, running else {return}
        let s=stage
        s.mic.stop()
        if s.mode != .companion {
            switch button.tag {
            case 0: s.origin=nil; s.flight=0; s.giant.node.isHidden=true; s.actualHeight=nil
            case 1: s.paused.toggle(); button.setTitle(s.paused ? "继续":"暂停",for:.normal)
            case 2: s.slow.toggle(); button.setTitle(s.slow ? "常速":"慢游",for:.normal)
            case 4:
                skyline.enabled.toggle()
                skyline.reset()
                button.setTitle(skyline.enabled ? "遮挡开":"遮挡关",for:.normal)
            default: s.large.toggle()
            }
            return
        }
        guard s.companionReady else { s.caption("请先轻点扫描到的地面"); return }
        switch button.tag {
        case 0:
            if s.autoWalk { s.perform(.idle); return }
            s.perform(.idle); s.autoWalk=true; s.lastGoal = -10
        case 1: s.perform(s.action == .sit ? .idle : .sit)
        case 2: s.perform(s.action == .dance ? .idle : .dance)
        case 3: comeCloser(frame)
        case 4: chat()
        default:
            let a=UIAlertController(title:"表情与动作",message:nil,preferredStyle:.alert)
            for act in [Companion.Act.wave,.smile,.surprise,.idle] {
                a.addAction(UIAlertAction(title:act.rawValue,style:.default){ _ in s.perform(act) })
            }
            a.addAction(UIAlertAction(title:"取消",style:.cancel))
            present(a,animated:true)
        }
    }
    func chat() {
        let s=stage
        guard presentedViewController==nil else {return}
        s.speech.stopSpeaking(at:.immediate)
        s.dialogOpen=true
        if s.action != .sit {s.perform(.idle)}
        let a=UIAlertController(title:"和小澜说话",message:"输入文字或用键盘听写。可试试「过来」「跳舞」「你叫什么名字」。",preferredStyle:.alert)
        a.addTextField { $0.placeholder="想说些什么？" }
        a.addAction(UIAlertAction(title:"取消",style:.cancel){ _ in s.dialogOpen=false })
        a.addAction(UIAlertAction(title:"发送",style:.default){ [weak self,weak a] _ in
            s.dialogOpen=false
            guard let self,let t=a?.textFields?.first?.text?.trimmingCharacters(in:.whitespacesAndNewlines),!t.isEmpty else {return}
            if t.contains("过来"), let f=self.ocean.session.currentFrame {self.comeCloser(f)}
            else {s.answer(String(t.prefix(320)))}
        })
        present(a,animated:true)
    }
}

extension Ocean {
    private func horizontal(_ c:ARCamera) -> Point {
        let f = -c.transform.columns.2.xyz
        if hypot(f.x,f.z)>0.12 { return simd_normalize(Point(f.x,0,f.z)) }
        let x=c.viewMatrix(for:.portrait).inverse.columns.0.xyz
        return simd_normalize(Point(x.z,0,-x.x))
    }
    func tickStage(_ frame:ARFrame,_ dt:Float) {
        let s=stage
        s.time+=dt
        let eye=frame.camera.transform.columns.3.xyz
        if s.mode == .companion {
            tickGirl(frame,dt)
        } else {
            let sky=s.mode == .sky
            if sky { skyline.update(frame,root:ocean.scene.rootNode) }
            let giant=s.giant
            if s.origin == nil {
                s.forward=horizontal(frame.camera)
                s.right=simd_cross(s.forward,Point(0,1,0))
                s.origin=eye
            }
            guard let home=s.origin else {return}
            if !sky && s.actualHeight == nil {
                let ceilings=frame.anchors.compactMap { $0 as? ARPlaneAnchor }.filter {
                    $0.alignment == .horizontal && $0.classification == .ceiling && $0.transform.columns.3.y>eye.y+0.42
                }
                if let top=ceilings.map({$0.transform.columns.3.y}).min() { s.actualHeight=top }
            }
            if !s.paused { s.flight += dt*(s.slow ? 0.42:1) }
            let length:Float = sky ? (s.large ? 24:14) : (s.large ? 3:1.6)
            let t=s.flight
            let a=t*(sky ? 0.126:0.24)
            let radius:Float=sky ? 18:1.05
            let center=home+s.forward*(sky ? 4:0.13)
            var p=center+s.right*(radius*sin(a))+s.forward*(radius*cos(a))
            let top=s.actualHeight ?? (home.y+1.17)
            let height=sky ? home.y+16 : top-length*0.15
            p.y=height+sin(t*0.69)*(sky ? 1.1:0.04)
            let direction=s.right*cos(a)-s.forward*sin(a)+Point(0,0.05*cos(t*0.69),0)
            giant.node.simdScale=Point(repeating:length/4.1)
            giant.node.simdPosition=p
            giant.node.simdLook(at:p+direction)
            giant.pose(t)
            giant.node.isHidden=false
            let elevation=simd_dot(-frame.camera.transform.columns.2.xyz,simd_normalize(p-eye))
            let prompt=(!sky && s.actualHeight==nil) ? "高度为估算值，抬头扫描天花板" : (elevation<0.62 ? "抬头转动手机寻找巨鲸" : "轻点画面重新定位")
            hint.text="约"+String(format:"%g",length)+" 米 · "+prompt
            if sky && skyline.enabled { hint.text=skyline.status+" · "+prompt }
            if frame.timestamp-lastScan>0.5 {lastScan=frame.timestamp; updateRoomLight(frame,at:p)}
        }
        if s.lineUntil>s.time {hint.text=s.line}
        if s.mode == .companion {
            s.listenButton.setTitle(s.mic.active ? "结束并发送":"语音对话",for:.normal)
            if s.mic.active { hint.text="正在听 · "+(s.mic.text.isEmpty ? "请说话":s.mic.text) }
        }
    }
    func stageTap(_ pos:CGPoint) {
        let s=stage
        guard let frame=ocean.session.currentFrame else {return}
        guard s.mode == .companion else {
            s.origin=nil; s.flight=0; s.actualHeight=nil
            return
        }
        s.mic.stop()
        if s.companionReady {
            let hits=ocean.hitTest(pos,options:[.categoryBitMask:18,.backFaceCulling:false,.searchMode:SCNHitTestSearchMode.closest.rawValue])
            if hits.first?.node.categoryBitMask==16 {s.perform(.wave);s.speak("嗨，我在这里！");return}
        }
        guard let query=ocean.raycastQuery(from:pos,allowing:.existingPlaneGeometry,alignment:.horizontal),
              let hit=ocean.session.raycast(query).first,let plane=hit.anchor as? ARPlaneAnchor else {
            s.caption("请对准地面慢慢扫描，再点地面");return
        }
        let p=hit.worldTransform.columns.3.xyz
        let eye=frame.camera.transform.columns.3.xyz
        let usable:Bool
        switch plane.classification {
        case .floor: usable=true
        case .none: usable=eye.y-p.y>0.85
        default: usable=false
        }
        if !usable {s.caption("请点地面，避开桌面和座椅");return}
        if s.origin==nil {
            s.origin=p; s.floorY=p.y; s.lastGoal=s.time
            s.actor.node.simdPosition=p
            s.facing=atan2(eye.x-p.x,eye.z-p.z)
            s.actor.node.isHidden=false
            s.perform(.wave)
            s.speak("你好，我叫小澜！点地面，我会走过去。")
        } else {
            s.autoWalk=false
            if !walk(to:p,in:frame) { s.caption("请先扫描通道或选择同一片空地") }
        }
    }
    private func onFloor(_ p:Point,_ plane:ARPlaneAnchor) -> Bool {
        let v=(plane.transform.inverse*SIMD4<Float>(p,1)).xyz
        let vertices=plane.geometry.boundaryVertices
        var inside=false
        for i in vertices.indices {
            let a=vertices[i], b=vertices[(i+1)%vertices.count]
            if (a.z>v.z) != (b.z>v.z),v.x < a.x+(v.z-a.z)*(b.x-a.x)/(b.z-a.z) {inside.toggle()}
        }
        return inside
    }
    private func blocked(_ a:Point,_ b:Point) -> Bool {
        let d=b-a
        guard simd_length(d)>0.001 else {return false}
        let lateral=simd_normalize(simd_cross(d,Point(0,1,0)))
        for h: Float in [0.21,0.68,1.12,1.52] {
            for width:Float in [-0.18,0,0.18] {
                let shift=Point(0,h,0)+lateral*width
                let start=SCNVector3(a+shift), end=SCNVector3(b+shift+simd_normalize(d)*0.18)
                if !ocean.scene.rootNode.hitTestWithSegment(from:start,to:end,options:[SCNHitTestOption.categoryBitMask.rawValue:2,SCNHitTestOption.backFaceCulling.rawValue:false,SCNHitTestOption.searchMode.rawValue:SCNHitTestSearchMode.any.rawValue]).isEmpty {return true}
            }
        }
        return false
    }
    private func walk(to p:Point,in frame:ARFrame) -> Bool {
        let s=stage
        guard let height=s.floorY, abs(p.y-height)<0.12 else {return false}
        let start=s.actor.node.simdPosition
        let goal=Point(p.x,height,p.z)
        guard simd_distance(goal,start)<6,simd_distance(goal,start)>0.08 else {return false}
        let planes=frame.anchors.compactMap{$0 as? ARPlaneAnchor}.filter {
            $0.alignment == .horizontal && abs($0.transform.columns.3.y-height)<0.12
        }
        let steps=Int(ceil(simd_distance(start,goal)/0.16))
        for i in 0...steps {
            let q=start+(goal-start)*(Float(i)/Float(steps))
            if !planes.contains(where:{onFloor(q,$0)}) {return false}
        }
        guard !blocked(start,goal) else {return false}
        s.resumeWalk=s.time+(s.action == .sit ? 0.87:0)
        s.destination=goal;s.action = .idle;s.deadline = .infinity
        return true
    }
    func comeCloser(_ frame:ARFrame) {
        let s=stage
        guard let floor=s.floorY else {return}
        s.autoWalk=false
        let eye=frame.camera.transform.columns.3.xyz
        var direction=horizontal(frame.camera)
        let start=s.actor.node.simdPosition
        let away=Point(start.x-eye.x,0,start.z-eye.z)
        if simd_length(away)<1.35 {s.perform(.wave);s.speak("我就在你旁边。想聊点什么？");return}
        if simd_length(away)>0.01 {direction=simd_normalize(away)}
        for distance:Float in [1.06,1.35,1.65] {
            let q=Point(eye.x,floor,eye.z)+direction*distance
            if distance < simd_length(away) && walk(to:q,in:frame) {
                s.speak("好，我过来啦。");return
            }
        }
        s.caption("前面没有确认可走的路线，请扫一下脚下和沿途地面")
    }
    private func tickGirl(_ frame:ARFrame,_ dt:Float) {
        let s=stage
        guard let center=s.origin else {hint.text="后退约两米，扫地面并轻点放置小澜";return}
        let girl=s.actor
        let eye=frame.camera.transform.columns.3.xyz
        var p=girl.node.simdPosition
        if s.time>s.deadline { s.action = .idle }
        if s.autoWalk && s.destination==nil && s.time-s.lastGoal>3.4 {
            s.lastGoal=s.time
            for i in 0..<7 {
                let a=s.time+Float(i)*2.4
                let q=center+Point(0.82*sin(a),0,0.76*cos(a))
                if walk(to:q,in:frame) {break}
            }
            if s.destination == nil {s.caption("附近没有通路，请继续扫描地面")}
        }
        let target=s.destination ?? eye
        let yaw=atan2(target.x-p.x,target.z-p.z)
        let delta=atan2(sin(yaw-s.facing),cos(yaw-s.facing))
        if s.action != .sit { s.facing += min(3.2*dt,max(-3.2*dt,delta)) }
        if let goal=s.destination,s.time>=s.resumeWalk,abs(delta)<0.52 {
            let dist=simd_distance(goal,p)
            if dist < 0.032 {
                s.destination=nil; s.action = .idle; s.lastGoal=s.time
                if !s.autoWalk {s.perform(.smile)}
            } else {
                let dir=(goal-p)/dist
                if frame.timestamp-lastScan>0.24 && blocked(p,p+dir*min(dist,0.35)) {
                    s.perform(.idle);s.caption("前方有障碍，请换个位置")
                } else {
                    s.action = .walk
                    p += dir*min(dist,dt*0.52)
                }
            }
        }
        if frame.timestamp-lastScan>0.24 {lastScan=frame.timestamp;updateRoomLight(frame,at:p)}
        girl.node.simdPosition=p
        girl.node.simdEulerAngles.y=s.facing
        s.contact.isHidden=false
        s.contact.simdPosition=p+Point(0,0.016,0)
        s.contact.simdScale=Point(0.94,0.71,1)
        s.contact.opacity=0.38
        girl.pose(s.time,act:s.action,speaking:s.speech.isSpeaking,gaze:eye)
        hint.text="小澜 · "+(s.speech.isSpeaking ? s.line:s.action.rawValue)+"  ·  轻点地面移动"
        if let b=s.controls.arrangedSubviews.first as? UIButton {b.setTitle(s.autoWalk ? "停止":"走动",for:.normal)}
        if let b=s.controls.arrangedSubviews[1] as? UIButton {b.setTitle(s.action == .sit ? "站起":"坐下",for:.normal)}
    }
}

// One user-initiated utterance. Never send captured audio to a remote recognizer.
@MainActor final class LocalVoice {
    private let recognizer: SFSpeechRecognizer?
    init(language: String = "zh-CN") { recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) }
    private let engine=AVAudioEngine()
    private var task:SFSpeechRecognitionTask?
    private var request:SFSpeechAudioBufferRecognitionRequest?
    private var silence:DispatchWorkItem?
    private var token=UUID()
    private var installed=false
    private var result:((String)->Void)?
    private var fail:((String)->Void)?
    private(set) var active=false
    private(set) var text=""
    func stop() {
        token=UUID()
        silence?.cancel();silence=nil
        if installed {
            engine.stop()
            engine.inputNode.removeTap(onBus:0)
            installed=false
        }
        request?.endAudio(); request=nil
        task?.cancel();task=nil
        if active {
            let audio=AVAudioSession.sharedInstance()
            try? audio.setActive(false,options:.notifyOthersOnDeactivation)
            try? audio.setCategory(.playback,mode:.spokenAudio)
        }
        active=false
        result=nil; fail=nil
    }
    func finish() {
        guard active else {return}
        let done=result, error=fail
        let line=text
        stop()
        if line.isEmpty {error?("没有听清，请重试或点「对话」输入文字")}
        else {done?(line)}
    }
    func start(success:@escaping (String)->Void, failure:@escaping (String)->Void) {
        stop()
        guard let recognizer,recognizer.supportsOnDeviceRecognition else {
            failure("本机暂不支持中文离线识别，请点「对话」输入文字");return
        }
        let id=token
        Task { [weak self] in
            let permission=await withCheckedContinuation { c in
                SFSpeechRecognizer.requestAuthorization { status in c.resume(returning:status) }
            }
            guard permission == .authorized else {failure("请允许语音识别，或点「对话」输入文字");return}
            let allowed=await AVAudioApplication.requestRecordPermission()
            guard allowed else {failure("请允许麦克风权限，或点「对话」输入文字");return}
            guard let self, self.token==id, UIApplication.shared.applicationState == .active else {
                failure("授权完成后请再点一次语音对话");return
            }
            self.begin(recognizer,success:success,failure:failure)
        }
    }
    private func begin(_ recognizer:SFSpeechRecognizer,success:@escaping (String)->Void, failure:@escaping (String)->Void) {
        let id=token
        result=success;fail=failure;active=true;text=""
        do {
            let audio=AVAudioSession.sharedInstance()
            try audio.setCategory(.playAndRecord,mode:.measurement,options:.defaultToSpeaker)
            try audio.setActive(true)
            let input=engine.inputNode
            let format=input.outputFormat(forBus:0)
            guard format.channelCount>0,format.sampleRate>0 else {stop();failure("没有可用的麦克风");return}
            let req=SFSpeechAudioBufferRecognitionRequest()
            req.requiresOnDeviceRecognition=true
            req.shouldReportPartialResults=true
            request=req
            input.installTap(onBus:0,bufferSize:1024,format:format) { buffer,_ in req.append(buffer) }
            installed=true
            engine.prepare()
            try engine.start()
            task=recognizer.recognitionTask(with:req) { [weak self] answer,error in
                let phrase=answer?.bestTranscription.formattedString
                let ended=answer?.isFinal == true || error != nil
                DispatchQueue.main.async {
                    guard let self,self.token==id else {return}
                    if let phrase,!phrase.isEmpty {
                        self.text=phrase
                        self.silence?.cancel()
                        let work=DispatchWorkItem { [weak self] in if self?.token==id {self?.finish()} }
                        self.silence=work
                        DispatchQueue.main.asyncAfter(deadline:.now()+1.55,execute:work)
                    }
                    if ended { self.finish() }
                }
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+12) { [weak self] in if self?.token==id {self?.finish()} }
        } catch {stop();failure("录音暂时不可用，请点「对话」输入文字")}
    }
}

extension Ocean {
    @objc func listen() {
        let s=stage
        guard s.companionReady else {s.caption("先扫描并轻点地面放置小澜");return}
        if s.mic.active {s.mic.finish();return}
        s.turn=UUID();s.reply?.cancel()
        s.speech.stopSpeaking(at:.immediate)
        if s.action != .sit { s.perform(.idle) }
        s.mic.start(success:{ [weak self] text in
            guard let self,self.stage.companionReady else {return}
            if text.contains("过来"),let f=self.ocean.session.currentFrame {self.comeCloser(f)}
            else {self.stage.answer(text)}
        },failure:{ [weak self] reason in self?.stage.caption(reason,seconds:4) })
    }
}
