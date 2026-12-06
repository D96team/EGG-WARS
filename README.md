# EGG WARS · 鸡窝迷宫

第一人称射击：8 间石室、32 个鸡窝。趁蛋孵化前打碎或吃掉，孵出的鸡会穿迷宫追你；守住鸡窝，撑到清场进入下一天。

**引擎**：Godot 4.7.2 · GDScript · 3D · GL Compatibility

---

## 1. 运行与导出

```powershell
# 从工程根目录运行。Godot 已加入 PATH 时可直接使用 godot。
$Godot = (Get-Command godot).Source   # 或填写本机 Godot 4.7.2 可执行文件的完整路径
& $Godot --headless --path . --import
& $Godot --path .

# 安装对应版本的导出模板后打包
New-Item -ItemType Directory -Force build | Out-Null
& $Godot --headless --path . --export-release "Windows Desktop" build/EGG-WARS.exe
```

---

## 2. 键位

| 操作 | 按键 |
|---|---|
| 移动 / 冲刺 / 跳跃 | WASD / Shift / 空格 |
| 瞄准 / 射击 | 鼠标（点击画面锁定指针）/ 左键按住连发 |
| 换弹 | R |
| 切物品栏 | 1–5 或鼠标滚轮（切枪有 0.2 秒冷却） |
| 交互（开门 / 买货 / 兑换 / 烤蛋 / 收蛋 / 拾枪） | F |
| 丢出 / 收回鸡笼 | 手持鸡笼按 F / 走近地上的笼子按 F |
| 吃手上那格的蛋 / 放 Boss 蛋 | E（只认手持那一格） |
| 丢掉手上这件东西 | Q（一次丢 1 个，1.5 秒内不会自动捡回） |
| 静音 | M |
| 设置页 / 释放鼠标 | Esc（点画面恢复） |

---

## 3. 核心规则

**地图**：51×51 格、每格 5.1 米，约 260 米见方，四周封闭。1 个中央广场 + 3 个空旷场所 + 4 个迷宫房，7 条通道各一扇石门；另有 14 条净宽 2.2 米的拐角暗巷。墙高 10 米，除中央广场外全部封顶，靠顶灯照明。出生点在「北 · 柱廊残响」`(25, 4)`，房内是紫色星空顶，地上没有光圈。

**昼夜**：每 60 秒切换、8 秒渐变。广场露天可见蓝天或星空满月，天空球跟随玩家；每局从白天开始。

**鸡窝与蛋**：每房 4 个窝，共 32 个。蛋 3–8 秒孵化：打碎 **+12 分 / +4 HP**，走近按 E 吃掉 **+5 分 / +12 HP**。5% 的蛋是 1/5 大小的迷你蛋，孵出迷你鸡。场上鸡与蛋合计上限 64。

**鸡与精英**：鸡用 BFS 距离场绕迷宫追人，贴脸啄 7 点伤害（冷却 1.4 秒），死亡后尸体留 5 秒。所有鸡的基础移速本轮 **+20%**（第 1 天约 2.64 m/s，随天数涨，封顶 6.0）。普通鸡里 **18% 是「开智鸡」**——模样和普通鸡完全一样，但靠近玩家时每 1.6 秒掷一次 **50%**，中了就冲刺：移速再 **×1.2**，同时沿正弦横向摆动走 **S 形**，直线瞄它很容易打空（精英鸡与迷你鸡不会出开智鸡）。孵出的鸡有概率成为绿色精英：10% 起，每关 +2%，25% 封顶；它吃同伴尸体，每吃一次血量翻倍、移速 −15%、体型 ×1.18，最多吃 5 次。第 3 天起进入清场阶段，只剩 1–3 只鸡时它们头顶会亮起隔墙可见的金色光点。

**关卡**：一关 15 秒，配额 `23 × 1.15^(天数-1)`。第 1、2 天到点直接进下一天；第 3 天起必须清空全场鸡和蛋才能进下一天，进入清场时回满血。

**商店与功能站**：中央广场西墙边的骷髅摊，准星对准货架按 F 购买：平底锅 50（解锁烤炉，煎蛋 +30 HP）、Boss 蛋 150、鸡笼 120。**鸡笼**是唯一可回收道具：手持时按 **F** 丢出去，落地会倒扣住最近的一只鸡，让它无限期不追人不啄人（但仍可被枪打死，清场不会卡死）；走近笼子再按 **F** 收回，鸡恢复自由，笼子回物品栏。Boss 蛋是**召唤蛋**：选中后按 **E** 放在脚前地上，自然孵化 **3 分钟**破壳；用枪打地上那颗蛋能加速，按伤害折算（步枪一发 42 伤 −5 秒，手枪 25 伤 −2.98 秒）。摊子南侧两座站各消耗 **1 颗鲨鱼鸡宝宝蛋**（只有击杀召唤出来的 Boss 才掉）：**基因提取站**（孵一只宠物 / 换一瓶基因药剂：生命上限 +10%、伤害 +7%、移速 +8%，单局最多 5 瓶）、**装备兑换站**（换鲨鱼榴弹）。击杀 Boss 掉 **75 金币（蛋价的一半）**；**每种 Boss 只有首杀再掉 1 颗宝宝蛋**（之后再杀只给金币，材料不能无限刷）。兑换只认**手上那一格**：先用 1–5 把宝宝蛋切到手上，按 F 才生效。第 4 天中央房间刷一把步枪，走近按 F 捡。

### 武器

| 武器 | 伤害 | 弹匣 | 射速 | 射程 | 获得 |
|---|---|---|---|---|---|
| 手枪 | 25 | 12 | 0.105 s | 70 m | 初始 |
| 小刀 | 80 | — | 0.40 s | 2.4 m | 初始 |
| 步枪 | 42 | 30 | 0.075 s | 90 m | 第 4 天刷新 |
| 鲨鱼榴弹 | 120（弹体） | 4 | 0.85 s | 60 m | 装备兑换站 1 颗宝宝蛋 |

鲨鱼榴弹发射一只贴地弹跳的小鲨鱼，自动扑向最近的鸡；咬中后叼着鸡做 3 秒咀嚼动作再消失，没咬到则 18 秒后自行散去。

爆头 ×1.5 伤害。命中/击杀有顿帧、击退、X 形命中标记与分层音效；枪口火光、弹道线和动态准星都跟着散布实时变化。

---

## 4. 设置

Esc 打开设置页，游戏暂停并释放鼠标；改动即时生效，关闭时写入 `user://settings.cfg`（`%APPDATA%/Godot/app_userdata/EGG WARS/settings.cfg`）。

| 页 | 项目 |
|---|---|
| 手感 | 视野 FOV、命中顿帧开关 |
| 操作 | 鼠标灵敏度、反转 Y 轴、准星开关 |
| 音频 | 主音量、静音 |
| 画面 | 阴影开关、全屏、抗锯齿（关 / 2× / 4× / 8× MSAA） |

底部有「恢复默认」和「重新开始」。按 M 静音。

---

## 5. 开发速查

常用数值都在脚本顶部的常量区，改数值不用改逻辑：

| 想调整 | 位置 |
|---|---|
| 地图尺寸 / 格子宽度 / 墙高 | `scripts/world.gd` 的 `GRID = 51`、`CELL = 5.1`、`WALL_H = 10.0`（`GRID` 必须是奇数，并同步 `HALF_F`） |
| 房间布局 / 鸡窝位置 / 暗巷 | `scripts/world.gd` 的 `PLAZA`、`ARENA_*`、`MAZE_*`、`NEST_OFFS*`、`ALLEY_*` |
| 一关时长 / 配额 / 孵化时间 | `scripts/main.gd` 的 `DAY_TIME`、`QUOTA_BASE`、`QUOTA_GROWTH`、`HATCH_MIN/MAX` |
| 实体上限 / 精英刷新 / 清场光点 | `scripts/main.gd` 的 `ENTITY_CAP`、`ELITE_*`、`XRAY_AT` |
| 价格 / 回血 / 得分 | `scripts/main.gd` 的 `PAN_COST`、`BOSS_EGG_COST`、`EAT_HEAL`、`FRIED_HEAL`、`EGG_SCORE`、`KILL_SCORE`、`EAT_SCORE` |
| 移速 / 散布 | `scripts/player.gd` 的 `SPEED`、`SPRINT_SPEED` 与散布常量 |
| 武器伤害 / 弹匣 / 射速 | `scripts/weapon_view.gd` 的 `DEFS` |
| 各枪后坐力 / 枪身表现 | `scripts/weapon_view.gd` 的 `DEFS[枪].recoil` 与 `.view`；兜底值在 `scripts/player.gd` 的 `RECOIL_DEFAULTS` |
| 视距 / 雾 / 阴影 | `scripts/player.gd` 的 `camera.far = 320`；`scripts/main.gd` 的 `SKY_SPHERE_RADIUS = 260`（必须小于 far）、`_setup_environment()`、`_setup_sun()` |
| 墙面 / 地面亮度 | `scripts/world.gd` 的 `_wall_material()` 与 `_build_floor()` |
| HUD 位置 / 锚点 | `scripts/main.gd` 的 `_place()` 与 `_setup_hud()`（左上分数/加分飘字一组刻意用绝对坐标，别移进容器） |
| HUD 装饰（卡片 / 体素图标 / 分段血条） | `scripts/ui/voxel_deco.gd`（`COPPER` 主色、`panel()`、`icon()`）、`scripts/ui/hud_plate.gd`、`scripts/ui/hp_bar.gd` |

**后坐力硬规则（第二轮已定稿）**：

> 后坐力是武器/代码级参数，**不在玩家设置页出现**。`player.gd` 的 `recoil_scale` 与 `aim_recoil_factor` 保持代码默认值，不写进 `settings.cfg`，改手感请改 `DEFS[枪].recoil/.view`。

- **竖直累积 `recoil` 不自动回正**，只被玩家主动下压（压枪）消耗。玩家鼠标下压多少，`apply_look_drop()` 就从 `recoil` 里扣多少，剩余部分才改 `pitch`；画面朝向 `pitch + recoil` 的下压总量精确等于玩家输入。水平 `recoil_yaw` 仍按 `recover` 回正。
- **弹道跟随枪口**：`aim_recoil_factor` 默认 **1.0**，`aim_dir()` 把 `recoil` / `recoil_yaw` / `recoil_pulse` 乘进去，子弹真实飞向枪口指向。设成 0 时子弹不走后坐力（判定最稳），但枪口照常上抬 —— 那种组合会变成「视觉骗人」，只在调试对照时用。
- **垂直累积不设上限**：`recoil` 每枪持续累加、不自动回正，只被玩家下压消耗。旧的 `recoil_max` 会在顶到上限后把增量 clamp 成 0，已移除；`recoil_pulse` 仍是每枪重新触发的瞬时上抬（约 0.15 秒衰减完，幅度 = 单发 `kick` × `PULSE_RATIO` 0.8），只决定单发冲击形状，不改变长期净累积。
- **别把 `recoil_pulse` 改回累加或 `maxf`**：累加会饱和，`maxf` 会让残留值挡住下一枪 —— 两种都会复现「没后坐力」。必须每枪赋值重新触发。
- **累积不封顶，但画面不翻过天顶**：`recoil` 本身没有上限，但相机 `rotation.x` 与 `aim_dir()` 的渲染朝向用 `minf(pitch + recoil + pulse, VIEW_PITCH_MAX ≈ 89°)` 挡住（超过 90° 视线会翻到背后），向下仍用 `PITCH_DOWN_LIMIT = -1.5`。顶到 89° 后画面不再抬高，但 `recoil` 一分不少地继续累积，压枪仍等量抵扣累积值；画面要等累积降到 89° 以下才会跟着下降。这是「无限累积」与「不翻面」之间的取舍。手动抬头也钳在 89° 内。水平偏摆仍受 `yaw_max` 约束、按 `recover` 回正，强度参数没动。
- `recover` 只影响水平回正速度（手枪 11 / 步枪 15 / 鲨鱼 4.8），不动竖直。
- 每把枪独立配在 `DEFS[枪].recoil` 与 `.view`；兜底值在 `player.gd` 的 `RECOIL_DEFAULTS`。

改完代码必须重跑自测，再考虑导出，详见 `HANDOFF-NEXT.md` 的验收清单。

### Git 工作流（2–3 人团队）

用 GitHub Flow：一个长期分支 `main`，功能走短分支 + PR，不上 Git Flow，不建 `develop`。

- `main` 保持可运行，**不直接 push**，所有改动走 PR。GitHub 上给 `main` 开分支保护：require PR + 至少 1 人 approve；合并方式只留 **Squash and merge**（一个 PR 一个提交）。
- 从最新的 `main` 开分支，名字带作者避免撞名：`feature/<名字>-<简述>`、`fix/<名字>-<简述>`、`chore/<名字>-<简述>`。
- 分支活超过一天就 `git rebase main` 一次，少攒冲突。
- 提交前跑自测（`--auto` + `gen_test.gd`），PR 描述里写清改了什么、自测结果、影响范围。
- 队友 approve 后在 GitHub 点 Squash merge，删掉远端分支；本地 `git pull` 同步。
- 到可发布节点打 tag，如 `v0.1.0`。

```bash
git switch main && git pull
git switch -c feature/splinchi-mcp        # 名字换成自己的
# 开发、跑自测
git push -u origin feature/splinchi-mcp
# 到 GitHub 发 PR → 队友 approve → Squash and merge → 删远端分支
git switch main && git pull
git tag -a v0.1.0 -m "首个可玩版本" && git push --tags
```

**Godot 合并注意**：`project.godot` 会被编辑器自动重写（丢注释、删默认值键），两人同时改必冲突，以手工维护的那份为准，别无脑接受一方；`.tscn` 场景文件同一时间只让一人改，否则节点树会互相覆盖。

---

## 6. 测试（不抢鼠标）

```powershell
# 沿用第 1 节的 $Godot，在工程根目录运行（Python 3）
python tools/run_checks.py --godot $Godot

# Windows 成品采样：1280×720，空广场、64 只鸡、Boss 与两只宠物
# 每组预热 3 秒、采样 60 秒，重复三次。汇总取三次 P95 的中位数。
& ./build/EGG-WARS.exe --resolution 1280x720 --windowed --log-file build/benchmark.log -- --benchmark
```

测试入口默认不会锁定鼠标：`--auto`、`--demo`、`--write-movie` 自动放开指针；手动带窗口调试可加 `--no-capture` 或设环境变量 `EGG_WARS_NO_CAPTURE=1`（只认 `1/true/yes/on`）。正式游玩不带这些开关时仍然锁鼠标。

验收"鼠标没被抓走"时加上 `--fixed-fps 30 --verify-capture`，日志每秒一条 `[CAPTURE] mouse_mode=VISIBLE ...`；不带 `--fixed-fps` 时 `--quit-after` 的帧数与日志条数对不上。

### Windows 成品性能复测（2026-12-01）

RTX 4060 Laptop GPU，1280×720，GL Compatibility。每个场景预热 3 秒后采样 60 秒，共三轮。下表为三轮 P95 帧时间的中位数，单位为毫秒，越低越流畅。首轮使用已接入石门与召唤修复的开发版。

| 场景 | 首轮导出 | 最终导出 |
|---|---:|---:|
| 空广场 | 7.61 | 7.53 |
| 64 只鸡追击 | 18.61 | 10.28 |
| Boss 与两只宠物 | 7.69 | 7.65 |

满场追击时，鸡的移动和推挤现在按身体覆盖的网格查询碰撞，遇到暗巷与门洞时再检查实体边界。20 万处固定采样位置的新旧碰撞结果一致。本机满场 P95 降低约 45%。使用其他显卡、分辨率或电源模式时，可用上面的命令建立各自的基线。

### MCP（可选）

工程已装 `addons/godot_mcp/`，`project.godot` 里已启用插件；端口是 `9085`（本机默认 9080 被 NahimicService 占用）。用户级 `~/.workbuddy/mcp.json` 已配置 `godot-mcp`，需在 WorkBuddy 连接器管理里信任一次才会生效。该版本只提供日志/报错读取与场景构建，**没有** `run_project`，跑游戏仍走上面的 CLI。

---

## 7. 文档索引

- `HANDOFF-NEXT.md`：当前交接状态、硬规则、下一步注意事项（优先看）。
- `HANDOFF.md`：完整开发历史、技术决策、踩坑记录（需要查历史时再看）。

最新一次自测结果：`--auto` 全部通过；地图断言为房间 8/8、通道 7/7、死胡同 0、鸡窝 32 个且全部可达、石门 7 扇、暗巷 14 条。
