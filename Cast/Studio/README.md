# 小澜与巨鲸

[小澜工程](../Lan.blend) · [巨鲸工程](../Ocean.blend) · [小澜渲染](../Lan.png) · [巨鲸渲染](../Ocean.png)

Blender 4.5 LTS 工程使用米制单位。小澜的眼、眉、嘴、头、长发、手臂和裙边挂在独立的空物体下，裙片有 Standing、Seated 和 Released 形态键。刘海、胸前褶饰、围裙和裙片使用 [小澜效果图](../ArtDirection/Lan.png) 局部 UV，图像已打包。虹膜、眼睑、睫毛和嘴型为独立几何。巨鲸的胸鳍和尾鳍可独立旋转。模型在 Blender 中保存为展示姿势，动作由 App 的关节、形态键和尾部蒙皮驱动。

## 从脚本重建

从仓库根目录运行。重建会覆盖同名 .blend、渲染图和 App 网格，手改工程请先另存。

```sh
Tools/Blender.app/Contents/MacOS/Blender -b -t 6 --python-exit-code 1 -P Cast/Studio/build.py -- Lan
Tools/Blender.app/Contents/MacOS/Blender -b -t 6 --python-exit-code 1 -P Cast/Studio/build.py -- Ocean
```

在角色名后加 export 仅重建运行时网格。export.py 按关节和材质合并局部坐标网格，将坐标轴转换为 SceneKit 的 Y 朝上，输出 Tide/*.meshbin。Studio.swift 读取位置、法线、线性顶点色、UV 和可选的坐姿目标。Blender 的程序化微表面、天空和布光仅用于展示。运行时使用顶点色、贴图和 SceneKit 灯光。

## 在 Mac 上检查实际网格

```sh
swiftc Tide/{Studio,Giant,Companion,Atlas,Swim,Whale,Route}.swift Cast/main.swift -o /tmp/CastPreview
/tmp/CastPreview --animate
```

预览器要求两份网格均已加载。检查 Wave.png、Face.png、Sit.png、Giant.png、Companion.gif 和 Giant.gif。未包含手机摄像头与深度遮挡。

## 小澜近景检查

`Lan detail` 输出 [近景工程](../LanDetail.blend) 和 [近景图](../LanDetail.png)。`portrait.py` 控制头部与眼睑，`finery.py` 控制领结、镶边和褶饰。头部缩放与 `Companion.loadLan()` 保持一致。暖色背景只在 Blender 中使用。运行时对照 [面部](../Face.png)、[站姿](../Wave.png) 和 [坐姿](../Sit.png)。

```sh
Tools/Blender.app/Contents/MacOS/Blender -b -t 6 --python-exit-code 1 -P Cast/Studio/build.py -- Lan detail
```

### 面部曲面和表情

- `features.py` 定义脸部轮廓、鼻梁、上下眼睑、虹膜与睫毛。`smile.py` 定义笑口和表情形态键。眼睛和嘴巴的变形都按脸部曲面计算。局部坐标以米为单位。
- `portrait.py` 负责脸侧发丝与刘海。`build.py` 的 Portrait 材质使用顶点绘制的肤色和眼妆，导出后材质编号为 2。SceneKit 使用恒定光照保留插画颜色，头发与服饰仍受环境灯光影响。
- 眼睛的 Closed 和嘴部的 Soft smile 与衣裙的 Seated 按父节点分组。检查 [正面](../Front.png)、[斜侧面](../ThreeQuarter.png)、[侧面](../Profile.png)、[闭眼](../Blink.png) 和 [口型](../Talk.png)。

### 长发和全身动作

[对照原画](../FullBody.html) · [旋转预览](../Turn.gif) · [动作](../Companion.gif)

`flow.py` 生成后脑与长发。头顶随头部旋转，长发根部跟随躯干，Drift 形态键的位移随发长增加。App 用带阻尼的弹簧响应步态与转头。左右手腕各有一个关节。挥手时裙摆一侧提起，放手后混合到 Released，坐下时混合到 Seated。发丝与裙片未做逐帧碰撞解算。

`python3 Cast/Studio/check_face.py` 检查面部、长发和裙摆的形态键、网格索引及坐标有效性。App 按每顶点 12、15 或 18 个浮点数区分零个、一个或两个变形目标。
