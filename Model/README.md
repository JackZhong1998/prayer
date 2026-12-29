# 鲸游模型

- [Tide.usdz](Tide.usdz) 是可单独查看的静态模型。[苹果 SceneKit 回读预览](Check.png)
- [Tide.blend](Tide.blend) 是可编辑的 Blender 工程。躯干、眼睛和尾鳍等按父子关系组织，Fabric 为底布，Pile 为独立的短绒几何体。[Cycles 预览](Blender.png)
- 项目内的 [Blender 4.5.18 LTS](../Tools/Blender.app) 适用于这台 Intel Mac。App 不依赖 Blender。两个模型都不包含手机端的行为逻辑和实时动画。修改 Blender 文件不会自动更新手机工程。

## 从当前 Swift 模型重新导出

以下命令在项目根目录运行，会重新生成同名文件。若已在 Blender 中继续编辑，先将编辑稿另存。

```bash
work=$(mktemp -d)
swiftc Tide/{Swim,Route,Whale}.swift Model/main.swift -o "$work/export"
"$work/export" "$work"
python3 Model/finish_usd.py "$work"
python3 Model/atlas.py "$work"
usdchecker Model/Tide.usdz
Tools/Blender.app/Contents/MacOS/Blender -b -t 4 --factory-startup --python-exit-code 1 --python Model/create_blend.py -- "$work"
```

## 摄影棚精修

[Tide-Studio.blend](Tide-Studio.blend) 和 [Cycles 渲染图](Tide-Studio.png) 独立于手机版本。使用可编辑毛发曲线、短绒材质和摄影棚灯光。此版本暂未烘焙回实时模型。脚本从 Tide.blend 读取部件，重新运行会覆盖同名精修工程。

```bash
Tools/Blender.app/Contents/MacOS/Blender -b -t 4 --factory-startup Model/Tide.blend --python-exit-code 1 --python Model/groom.py --python-expr "import bpy; bpy.ops.render.render(write_still=True)"
```
