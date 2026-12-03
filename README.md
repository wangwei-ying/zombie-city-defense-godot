# Deadlock City Defense 3D (Godot 4 Forward+ · macOS Metal)

写实 3D 城市防线与丧尸蹂躏指挥官游戏 — 基于 **Godot 4.3+ (Forward+ / macOS Metal)** 与 **Blender 4.0 PBR `.glb` 资产**。

## ✨ 核心特性
- **真实 3D 渲染管线（Godot 4 Forward+）**
  - ACES Filmic 电影级色调映射 + 程序化末日晚霞天空光照
  - 4096 级联软阴影（PSSM 4 Splits）、SSAO、SSIL、HDR Glow 泛光、体积雾
  - **23 套 Blender 4.0 导出带倒角平滑 `.glb` 高模** + **20 张 512×512 真实无缝 PBR 贴图**（法线、粗糙度、混凝土/战损装甲钢/丧尸腐肉次表面散射 SSS）
  - 自定义 GLSL 空间着色器：湿润积水柏油路面（`shaders/wet_asphalt.gdshader`）+ 动态翻涌海面（`shaders/realistic_ocean.gdshader`）
- **重度血腥与原生 Decal 贴花系统**
  - Godot 4 原生 `Decal` 持久湿润猩红血泊（带法线+低粗糙度反光）、余烬焦黑弹坑、毒液腐蚀池
  - 3D 物理弹跳碎尸肉块（落地自动溅出二次血泊）+ 屏幕血雾暗角 + 核爆全屏白光
- **8 种高攻拆线丧尸**
  - 普通感染者、高移速狂奔尸、毒池自爆胖、**跳墙猎手**（飞跃防爆墙扑拆后排）、**攻城撞锤巨汉**、**自杀炸弹狂魔**、**低空翼魔**（无视地面防线直扑庇护所）、以及 **16m 骨肋血肉尸王 Boss**
- **5 种动态防线 + 6 种大场面蹂躏武器**
  - `[1-5]` 钢筋防爆墙 / 液压弹射板 / 旋转带刺绞肉机 / 防空双联6管加特林 / 高压特斯拉电塔
  - `[Q/E/R/F/T/G]` M1A2 主战坦克 / 3 架隐身机巡航导弹洗地 / 可自由拖烧轨道死星激光 / 万剑归宗天雷 / 空投 22m 机械巨兽 / 战术核弹 NUKE（3D 蘑菇云）
- **3 张可实时切换的大地图**
  - 🏙 失陷都市主干道
  - 🌉 跨海悬索大桥（弹射板可直接把丧尸弹飞坠入下方动态大海！）
  - ✈️ 末日国际机场跑道（可轰爆 4 座巨型航空储油罐触发连环火海！）

---

## 🍎 macOS 本地运行指南（2 分钟上手）

1. **安装 Godot 4.3+（标准版即可，无需 .NET）**：
   ```bash
   brew install --cask godot
   ```
   或直接去官网下载 macOS Universal 版：https://godotengine.org/download/macos/

2. **克隆本仓库**：
   ```bash
   git clone https://github.com/wangwei-ying/zombie-city-defense-godot.git
   ```

3. **打开并运行**：
   - 启动 Godot 4 → 点击 **Import（导入）** → 选中本仓库根目录的 `project.godot` → 点击 **Import & Edit**。
   - 等待约 3 秒自动导入 `.glb` 与 PBR `.png` 贴图，点击右上角 **▶️（或按 `Cmd + B`）** 立即开玩！

---

## 🕹️ 操作说明
- **左键**：部署选中的防线 / 召唤大招（选择 `[R] 轨道激光` 时可按住左键自由拖烧）
- **右键拖拽**：自由旋转 3D 战术视角
- **WASD / 方向键**：平移战场镜头
- **滚轮**：缩放拉近看血腥细节 / 拉远统筹全局
- **快捷键**：`1-5` 切换防线，`Q / E / R / F / T / G` 切换大招

## 🛠 重新生成模型或贴图（可选）
```bash
# 重新生成 512x512 PBR 贴图与 Decal
python3 tools/generate_pbr_textures.py

# 重新通过 Blender 导出 23 套 .glb 模型
blender --background --python blender/generate_godot_assets.py
```
