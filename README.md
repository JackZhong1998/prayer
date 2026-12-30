# Prayer Corner · iOS 17+

当前启动入口为 [Prayer.swift](Tide/Prayer.swift)。[PRD](AR-Prayer-PMF-PRD.md) 第 13 节是本版真机验收路径。保留 Tide 工程名、原 Bundle ID 和鲸游源码。使用同一签名安装会更新原应用，祷告数据使用独立文件。

## 首日体验验收

1. 相机放置后可直接祷告。首次保存写入本机日记并计为第 1 天。打开七日计划后点 Continue my journey 进入模拟订阅，或直接选择免费方案。模拟身份入口保留在头像下，无需真实登录。
2. 年付默认选中，展示 7 天模拟试用及后续价格。月付按月展示。结账可模拟失败、取消和成功。取消返回之前的选择，成功只改变本机模拟权益。无真实扣款、续订或订阅验证。设置可重置模拟身份和权益，不影响日记。
3. 跳过付费或模拟成功后，选择明日提醒时间或跳过。只有点击提醒时才请求权限。日记、普通祷告、首次回访保持免费。完整旅程从第 2 天起使用模拟 Plus 权益。
4. 真实体验请用空白测试安装。已有用户重新打开应用不会反复展示首日流程。不要为测试清除真实日记。

## DeepSeek 内测

- Debug 版在设置的 Private AI test pass 输入临时内测凭证并点 Enable AI testing。在情绪页主动打开 DeepSeek voice & journey，方会发送语音、意图和朗读文案。内测凭证与供应商密钥不同，保存在设备钥匙串。Release 不提供此入口。未启用时走本地流程。
- 项目根目录的 .env.prayer-demo 为本机私有内测凭证，已被 Git 忽略。不得放入 App、提交版本库或发送给其他人。服务器仅存指纹、到期时间和剩余额度。首轮额度共 100 次请求，每次朗读、识别、规划分别计数。凭证失效需重新签发。
- 首次开始祷告时并行生成计划与播放呼吸引导。完成保存时采用已通过校验的计划，超时、提前结束或失败使用本机主题方案。启用后用 Speak with DeepSeek 录制意图，转写可修改。播放控制命令仍为设备端识别。
- node Tests/deepseek-live.mjs 在本机用合成样例执行 TTS → ASR → 七日计划，消耗线上额度。node Tests/cloud.mjs 验证模拟授权范围。内测凭证只能访问三项 AI 动作，不能读写云端日记。
- 从 server 部署到 Vercel。Production 需 SUPABASE_URL、SUPABASE_PUBLISHABLE_KEY、DEEPSEEK_API_KEY。内测仅依赖 202612290002_prayer_demo.sql。202612290001_prayer.sql 用于未来正式账号和备份，不是内测依赖。

## 真机验收

1. 在支持 ARKit 世界跟踪的 iPhone 上运行 Tide。拒绝相机后应只能进入设置或重试。授权后缓慢扫描有纹理的桌面，拖动、缩放、旋转，点 Place Here。确认保存成功。
2. 切换场景，选择情绪，输入或说出英文事项。检查呼吸、经文、祷告、静默和 Amen。试用 Voice command 和 Set phone down。短暂遮挡镜头应保留当前步骤。英文语音输入需要系统支持本机识别。
3. 开启次日提醒并保存。重启后对准原位置，检查地图恢复和日记。次日检查通知、状态修改、再次祷告。按不同本地日期累计旅程，最多显示七天。
4. 检查删除单条、清空日记、删除空间分别生效。日记和地图使用 iOS 完整文件保护，排除系统备份。导出的 JSON 为明文，分享前请确认接收方。

运行 `bash Tests/prayer.sh` 验证数据模型。当前仅保存一个房间，重新放置成功后覆盖旧地图。经文及模板为待审核样例，风险提示仅做关键词匹配。尚未实现后台音频。

---

以下是保留的旧原型资料。

# 鲸游 0.8 · iPhone 17 Pro 原型

[打开 Xcode 工程](Tide.xcodeproj) · [主动互动演示](Preview/Visit.gif) · [模拟绕柜动图](Preview/Room.gif) · [模型转台](Preview/Whale.gif) · [斜侧面](Preview/Whale.png) · [正面](Preview/Front.png) · [侧面](Preview/Flukes.png) · [上一版模型](Preview/Whale-v05.png) · [AI 设计参考](Preview/Plush-reference.png) · [原始参考图](Tide/WhaleMark.png)

使用 Swift、ARKit 和 SceneKit，最低 iOS 17。需要支持 sceneDepth 和 mesh 的真机。空间记忆和天空分割均在本机处理。定位特征、体素和鲸鱼位置会自动写入应用支持目录，排除系统备份。可在「空间」菜单删除当前地图。参考图用于建模，运行时使用程序生成的三维网格。

## 0.8 空间与天际线

**毛绒鲸**。开网格，先拍摄有纹理的固定家具和墙角，等状态为「已保存」。在定位稳定且可以建图时，约每 10 秒保存一次 ARWorldMap 和鲸鱼位置。导航体素按 4 米立方块存储，约每 4 秒写入变化，离开工作区时也会保存。相机和鲸鱼各保留附近最多 27 块，远处块回访时从磁盘恢复。连续扫描沿用当前坐标，移动家具后重新扫过可以改变通行情况。长距离仍有漂移，未做城市级回环校正，跨远处未加载区域不能保证召回通路。ARKit 自身的定位地图没有按块卸载。

切回前台时，先对准原来见过的场景。定位正常且旧地图标记出现后才恢复鲸鱼和历史导航数据。遮挡网格按现场重新构建。若一直无法定位，可从「空间」切换或新建，旧空间按编号与保存时间保留。更新只反映实际观测，旧障碍后方需要多角度补扫。空间记忆只用于毛绒鲸。

**天空**。让镜头同时包含楼顶和天空，点「遮挡开 / 关」对比。Apple Vision 识别整幅画面里的疑似高楼或建筑场景，[SkySegSmall](https://huggingface.co/twistlabs/fotometis-sky) 为每个像素预测天空覆盖率。遮挡对树木等前景同样生效；不会测量远楼距离、确定楼名或建立地理锚点。逆光、夜景、玻璃反光和快速转动容易误判。模型许可见 [MIT 声明](Licenses/SkySegmentation.txt)。

Mac 可用 Metal 时，执行 `Tests/sky.sh` 可编译离线模型并对合成楼群运行分割测试。现场需要再验证重开定位、移动家具、切换空间、遮挡边缘和长时间运行发热。

## 角色切换

底部可切换四种模式。切换后重建 AR 会话，清除上个场景的定位和对话。当前在 iOS SDK 上编译，以下功能待真机验收。

| 模式 | 怎么使用 | 当前边界 |
|---|---|---|
| 毛绒鲸 | 扫描房间，点鲸鱼互动或引导它绕行 | 继续使用移动版网格。另有 [Blender 精修图](Model/Tide-Studio.png) 和 [独立精修工程](Model/Tide-Studio.blend) |
| 天花板 | 抬头扫描，点「尺寸」切换约 3 米与 1.6 米。点画面重新定向 | 优先按 ARKit 天花板平面定位，未识别时按启动时镜头上方 1.17 米估算顶面。按环形路线飞行，不做室内家具绕行 |
| 天空 | 在开阔处抬头，约 24 米与 14 米两档，点画面重新定向 | 以启动位置为中心，巨鲸在相对高度约 16 米、半径约 18 米的区域飞行。「遮挡开」按相机图像分割天空，楼体、树木等非天空区域挡住巨鲸。不能识别云层深度 |
| 伙伴 | 扫描地面，轻点已识别地面放置小澜。轻点另一处地面指定移动，点本人挥手 | 检查同高度地面和沿途网格，直线受阻时停下。坐下使用自带的虚拟凳子。近距离会转头看手机位置，无人脸追踪 |

[小澜近景](Cast/LanDetail.png) · [小澜全身](Cast/Lan.png) · [巨鲸仰视](Cast/Ocean.png) · [Blender 工程与重建说明](Cast/Studio/README.md)

[巨鲸动态预览](Cast/Giant.gif) · [伙伴动作预览](Cast/Companion.gif) · [参考图](Cast/Reference.png)

### 伙伴对话

- 「走动」切换附近自动走动。「坐下」再次点击站起。「跳舞」再次点击停止。「过来」在确认可通行的地面内靠近。「表情」可挥手、微笑、惊讶或恢复待机。
- 「对话」可输入文字。「语音对话」需要麦克风和设备端中文语音识别许可。首次授权后如未开始录音，再点一次。开始后等待停顿约 1.55 秒自动提交，或再按一次结束，最长 12 秒。不支持设备端识别可打字。
- 尝试「你好」「过来」「跳舞」「坐下」「站起来」「笑一笑」「你叫什么名字」。中文语音由系统合成，嘴型按朗读状态变化，当前未作逐音素同步。iOS 26 及以上且设备端 Foundation Models 可用时，其他问题交由本机语言模型回答。其余环境使用有限的预设中文互动。对话不上传摄像头画面，角色不能通过语言模型观察房间。
- 蓝发女生是根据单张参考图搭建的三维原型，衣饰、手部和发丝有简化。巨鲸使用程序生成的灰蓝渐变、斑纹、腹褶和骨骼动画，尚未达到照片级效果。

## 首次运行

1. 在 Mac 安装兼容手机系统的完整 [Xcode](https://developer.apple.com/xcode/)，打开一次完成 iOS 组件安装。连接并信任 iPhone。
2. 打开 Tide.xcodeproj，选择 Tide target，在 Signing & Capabilities 选择自己的 Team。若标识符不可用，将 com.yuani.tide.roomwhale 换成自己的唯一标识符。
3. 选择连接的 iPhone，在手机按提示开启[开发者模式](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/)，按 ⌘R。允许访问相机。模拟器不能验证 LiDAR。
4. 竖握手机，站在原地对准前方两米左右的开阔处，缓慢平移并左右扫描。找到足够净空后，鲸鱼自动出现。切回前台时会重建会话。

## iPhone 现场演示

1. 竖持手机，面向前方约两米的开阔区域，缓慢左右扫描。点「网格」查看深度、空间保存状态和附近已加载的地图块数。
2. 鲸鱼出现后关闭网格，点「演示」并保持镜头稳定。鲸鱼会游到镜头前，侧身观察、翻滚吐泡泡，再游开。点其他目的地或「召回」可改为手动引导。
3. 如提示空间不足或路线不可达，补扫鲸鱼到镜头之间的区域。连续走到隔壁房间时无需切换。另一个地点请在「空间」中新建。
4. 用已扫描的不透明柜子测试遮挡与绕行。网格出现只代表收到环境数据，真实遮挡效果需要目视检查。

仅验证 iPhone arm64 代码和资源时可运行以下命令。生成的 App 未签名，安装仍需 Xcode 选择 Team 并连接手机。

```bash
xcodebuild -project Tide.xcodeproj -target Tide -sdk iphoneos -configuration Debug ARCHS=arm64 CODE_SIGNING_ALLOWED=NO SYMROOT=/private/tmp/TidePhoneProducts OBJROOT=/private/tmp/TidePhoneObjects build
```

## 角色模型

0.6 使用灰蓝色短绒鲸，奶油色腹部、眼窝和拼缝有局部压痕，脸颊使用平行绣线，眼珠使用低粗糙度的物理材质。15 万根左右的三角形纤维按局部方向倒伏。触碰会触发带阻尼的回弹，转向时尾鳍和胸鳍略有延迟。AI 设计参考图不参与 App 渲染。

静态图用固定布光和柔和的模拟投影。转台与互动演示使用相同的模型和动画代码。手机上有 ARKit 环境纹理时通过探针更新反射，否则保留模拟窗光。投影使用下方 1.1 米以内的已识别水平面，随距离衰减，接近边缘时缩小。这是近似环境阴影，不追踪单个光源方向。真机应检查网格对投影的遮挡、反光变化、绒毛边缘和持续运行的帧率。

## 互动玩法

- 先扫一片开阔空间。鲸鱼先巡游，路线畅通时会主动靠近，在镜头前歪头观察约 3 秒，再游开。观察期间，手机移动超过约 24 厘米可触发短距离跟随。行为根据相机位姿和可通行空间判断，不使用人脸识别。
- 点鲸鱼可以打招呼，它会中断当前目标，翻滚、吐泡泡。点环境可以改为引导，召回会重新指定目的地。无法从前方找到空位时，继续对准开阔区域。
- 游动中会加减速，转弯带动身体倾斜与尾部弯曲，停留时继续眨眼和轻摆胸鳍。动作是程序动画。

## 真机验收清单（待实测）

- 观察靠近和游开动作。分别点鲸鱼、前方遮挡物和背景，核对打招呼和引导能否准确区分。
- 打开空间网格检查墙面、柜子和地面是否出现薄荷色三角网格，再关闭。网格表示已重建表面，导航另用深度采样计算可游动区域。
- 在开阔处生成鲸鱼。转开再转回，检查它仍在房间坐标中移动。观察尾鳍摆动和转向。
- 扫描稳定的不透明柜子及其两侧。在鲸鱼位于柜子后方时从侧面观察，确认柜子只遮住与鲸鱼重合的部分。不要边走边看屏幕。
- 轻点已扫描的桌面、座椅或地面，观察绿色目标点和顶部分类提示。优先选择表面上方 48 厘米的已知空位，空间不足时改用点击射线上靠近相机的空位。测试墙面、未扫描区域和连续改点。若没有分类支持或分类不明确，按普通表面处理。
- 依次扫描柜子的前方、上方和后方，再引导它游向另一侧。没有已知路线时应提示继续扫描。出现新障碍时，应在路径受阻后重新规划。不要用身体或手去挡传感器做测试。
- 对准已扫描的空地按召回，观察它能否游到镜头前。新建空间应保留旧地图，切回原空间验证位置。
- 检查拒绝相机权限、切后台恢复、低光、强反光表面和连续运行五分钟的帧率与温度。

## 当前边界

ARKit 重建的三角面仅写入深度缓冲来遮挡鲸鱼。每约 0.2 秒在后台将 LiDAR 深度射线写入 10 厘米体素，最远 3.6 米。净空检查会排除未扫描区域。自由巡游采用局部选路。点击和召回会先测试直线，再在后台执行三维 A* 搜索和路径简化。搜索上限 12000 个格子（含已排除格子），无路时约 1.2 秒后重试，复杂死角可能无法召回。突然有物体进入鲸鱼周围时会停游，移除障碍后重新扫描该区域或在「空间」新建地图。表面分类来自 ARKit 的网格面标签，不区分具体家具实例。未实现人物实时遮挡。细腿、玻璃、镜面和快速运动物体可能漏检。两种构建配置都开启 Swift 优化以降低体素处理耗时。

## Mac 验证

在项目根目录执行 `Tests/run.sh`。覆盖靠近、观察、跟随、打招呼、游开、手动引导优先级、合成扫描、自由巡游、直线召回、桌面目标、矮柜绕行、封闭墙、环境变化后的重规划及 20/30/60 Hz 转角回归测试。App.swift 和 Depth.swift 在没有 iOS SDK 时只检查语法。

互动演示在观察状态约一秒后模拟一次点击。两段演示动图使用真实的 Swift 寻路与动画代码、模拟房间和合成深度射线。绕柜演示中白点标出规划路径，绿色球为目的地。以每 0.1 秒轨迹显示 0.07 秒的速度加快播放。白点仅用于演示。真实相机画面、遮挡和传感器延迟需要真机验证。

在可访问 Metal 的 Mac 上重新渲染预览：

```bash
swiftc Tide/{Swim,Atlas,Route,Whale}.swift Preview/main.swift -o /tmp/tide-preview && /tmp/tide-preview
swiftc Tide/{Swim,Atlas,Route,Whale}.swift Preview/Visit/main.swift -o /tmp/tide-visit && /tmp/tide-visit
swiftc Tide/{Swim,Atlas,Route,Whale}.swift Preview/Room/main.swift -o /tmp/tide-room && /tmp/tide-room
```

### Today voice chat on iOS

Run `Tools/setup-prayer-asr.sh` once after a fresh checkout before building Tide. It verifies the two pinned archives and prepares the iOS libraries under Vendor/PrayerASR and the English model in Tide/EnglishASR. For an offline rebuild set ASR_CACHE to the directory holding ios.tar.bz2 and model.tar.bz2. These generated files are excluded from Git. The app bundles the quantized model (~68 MiB), so no model download occurs on the phone.

Today uses a local streaming English recognizer. Spoken text is submitted to the companion service at the end of a turn. With Faster voice replies enabled the English response is read in sentences by iOS. Disable the toggle in My Story settings for streamed DeepSeek audio. Full guided prayer keeps its separate dictation flow.

Dependencies: [sherpa-onnx 1.12.23](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.12.23), [ONNX Runtime 1.17.1](https://github.com/microsoft/onnxruntime/tree/v1.17.1) and [streaming English Zipformer](https://huggingface.co/Zengwei/icefall-asr-librispeech-streaming-zipformer-2023-05-17).
