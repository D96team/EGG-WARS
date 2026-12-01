# EGG-WARS 交接文档（2026-11-30，可直接粘贴到下一轮开头）

## 0. 一句话现状
Godot 4.7.2 体素肉鸽 FPS。8 房间 + 暗巷 + 鸡窝地图已完成；体素面绕序 bug 已修；鲨鱼鸡敌对 Boss 全链路已完成；四格物品栏（枪蛋混装）、货架商店（准星对准按 F 直接买、不再暂停）、宠物鲨鱼蛋都已上线；切刀 0.2 秒冷却、鸡窝蛋可收进物品栏也已做完。本轮（11-30 20:40）把烤炉改成**即时出餐**：按一下 F 就出煎蛋，先塞物品栏，栏满则码到锅旁木桌上（最多 9 个），桌上满了不消耗生蛋。已导出并覆盖桌面 exe。

## 1. 工程坐标
- 工程根：`C:/Users/15035/Desktop/EggWars`
- Godot：`C:/Users/15035/Godot/Godot_v4.7.2-stable_win64_console.exe`（4.7.2，`gl_compatibility`）
- 导出口：`build/EGG-WARS.exe` → 同步到 `C:/Users/15035/Desktop/EGG-WARS.exe`（137 MB，2026-11-30 20:39）
- 验收命令（改完必跑）：
  - `--headless --script res://scripts/gen_test.gd`（地图：可达格 / 死胡同 / 暗巷 14 / 鸡窝 32）
  - `--headless --script res://scripts/chicken_probe.gd`（鸡碰撞 4 用例）
  - `--headless -- --auto`（全量自动化，含物品栏切格）
  - `--headless -- --shop`（货架购买 + 物品栏 + 宠物 + Boss + 切枪冷却/收蛋/煎蛋即时出餐/满栏码桌/取回，33 项）
  - `--headless --script res://tools/boss_probe.gd`（Boss 绕喷泉 / 追击 / 咬人）
  - `--headless --script res://tools/review_probe.gd`（重开一局：烤箱 / 货架已售 / 石门是否复位）
- 采景脚本：`tools/preview_chicken.gd`（鸡环绕）、`preview_shop.gd`（货架/烤炉/鲨鱼/宠物，已更新）、`preview_new.gd`、`preview_alley.gd`、`preview_spawn.gd`、`plaza_map.gd`（打印广场网格）、`winding_check.gd`（绕序对照）；HUD 采景用 `--write-movie ... -- --shopui`

## 2. 核心目标（用户原话）
1. 「制作一份大致地图，是 3d 的，参考死亡细胞，元气骑士，空洞骑士…一款肉鸽密闭空间…一个空旷场所挨着一个有少量或大量障碍物的迷宫，一共设计三个空旷场所和四个障碍物场景，中间是一个大公园广场的场景」
2. 「按照 125% 的比例放大整个地图，之后把鸡窝放在每个关卡的柱子或者掩体后面，每关增加一个或三个只够两个人宽的小路，里面有一个拐弯点，把鸡窝放在里面」
3. 「实装到我的游戏里，之后提出你的发展建议和优化建议」
4. 「把复活点的紫色光圈删掉，只剩五只鸡的时候有 bug，鸡会不动，有时候鸡还会穿模」
5. 「把得分减去一个 0，之后做一个货币系统，中心花园的水池旁增加一个商店，老板是一个骷髅，售卖平底锅，买了之后商店旁边增加一个烤炉，可以用来烤鸡蛋，售价 50，之后还售卖一个 boss 蛋，丢出去可以孵化一只鲨鱼鸡」
6. 「这些鸡也有视觉问题，看不到角色面对的那一面。看起来就像透视或者空心的」
7. 「鲨鱼鸡设定成敌对目标，移速不要超过玩家，设定的慢一点，但是有冲刺技能，骷髅商店的位置改到中心花园的墙旁边，背贴着墙，鲨鱼鸡的血量设定成步枪要打四个弹夹，把 boss 血量显示在屏幕下方，击杀鲨鱼鸡可以获得 200 金币和一颗 boos 蛋，掉落在地上等玩家拾取，boss 出现的时候暂停刷普通鸡和蛋直到 boss 死亡，boss 会攻击所有生物，优先攻击最近的生物，boss 吃鸡可以 回复 10% 的血量，可以突破血量上限」
8. 「在屏幕下方做个物品栏，暂时设计成有四个栏位，可以装枪或者拾取蛋，boss掉落的蛋修改为宠物鲨鱼蛋，可以孵化出一只四分之三普通鸡大小的宠物鲨鱼鸡，设定可以帮助玩家打鸡，攻击速度为一秒攻击三下，两下可以击杀一只普通鸡的伤害，把骷髅商店修改一下，把物品摆在货架上，玩家对着物品按f可以直接购买，让玩家的交互感更强」

## 3. 关键约束（硬规则，别违反）
| 约束 | 落地值 / 位置 |
|---|---|
| Boss 移速必须慢于玩家 | `SPEED=3.55` < 玩家走 `5.15`（冲刺 `7.30`） |
| Boss 血量 = 步枪 4 个弹夹 | `MAX_HP=5040` = 30 发 × 42 伤 × 4 |
| 吃鸡回血可突破上限 | `hp += max_hp*0.1`，**不夹上限**（实测 5444 > 5040） |
| Boss 存活期间不刷鸡不刷蛋 | `boss_alive()` 为真时 `_update_nests` / `_update_eggs` / `_update_day` 三处空转 |
| 场上只允许一只 Boss | `_throw_boss_egg()` 里拦，提示「先解决它」 |
| 网格与几何分离 | `is_wall()` 把暗巷格当**空地**；`point_solid()` 才判实体 |
| 喷泉不在 grid 里 | 必须靠 `_avoid_fountain()` 切线转向绕圆柱，光侧滑绕不过 |
| 手写三角形绕序 | `(b-a)×(c-a)` 必须与法线**反向**（Godot 正面 = 从外面看顺时针） |
| 宠物移速 > 玩家、只咬鸡 | `SPEED=5.35`（跟得上玩家）、`ATK_PER_SEC=3.0`、`ATK_DMG=13`（25 血鸡两口味）、体型 `SCALE=0.58`（身高 0.97 m ≈ 普通鸡 3/4） |
| 煎蛋**即时**出餐 | 按 F 立刻出餐，没有计时器（`BAKE_TIME` / `baking` / `bake_t` 已删）；煎蛋 `+30 HP`，**不加分不加币** |
| 煎蛋的去处有优先级 | 先 `_bag_add(ITEM_FRIED)`（叠 9）；栏满 → `world.table_add()`（桌上限 `TABLE_CAP=9`）；两处都满 → **拒绝且不消耗生蛋**（先算 `_bag_room` + `table_room` 再动手） |
| 宠物最多带 2 只 | `PET_MAX=2`，`_throw_egg` 拦、`_spawn_pet` 拦 |
| Q 只用「手上那格」的蛋 | `_use_held()` 按 `bag[slot]` 分发；蛋格选中时收枪（`_hand_refresh` → `show_weapon("")`） |
| 商店不再暂停 | 货架购买走 `_shop_aim()`（视线射线 × `shop_items` 包围球）+ `_buy_item()`，全程不 `get_tree().paused` |
| 拾取受物品栏容量限制 | `_collect_pickup` 返回 bool：`_bag_room(kind)<=0` 时不收且**不移出 pickups**（旧版会留下一个捡不起来的幽灵节点） |
| 切枪有 0.2 秒冷却 | `SWITCH_CD=0.2`、`switch_cd` 在 `_update_weapon` 递减；冷却期内 `_switch_slot` 直接 return |
| 切枪不许刷新攻速 | `_hand_refresh(false)` 保留 `fire_cd`（只有重开/初始化才清零），所以连切刀不能绕过刀 0.4s 间隔 |
| 生蛋只能靠烤炉换血 | `ITEM_EGG` 可叠 9、F 收进物品栏；`_try_oven` 优先消耗栏内蛋；煎蛋 `+30 HP`，**不加分不加金币**（`FRIED_SCORE`/`FRIED_COIN` 已删） |
| 重开必须复位世界进度 | `world.reset_state()` 在 `_start_game` 里调：删烤箱、货架 sold 归零+模型重现+价签复原、石门 kill 补间+门扇归位+碰撞恢复 |

## 4. 已做出的决定
- **鲨鱼鸡技能已定**：冲刺（`CHARGE_SPEED=7.8` / 前摇 `0.45s` / 持续 `0.45s` / CD `5.5s` / 撞人 28 伤 / 触发距离 3.6–11 米）。此前「A 鱼跃扑击 / B 护主 / C 鲨吼」三方案**作废**。
- **商店定在西墙**：`SHOP_CELL=(21,26)`、`SHOP_FACE=(1,0,0)`（朝东对喷泉）、`SHOP_WALL_GAP=1.05`（篷子后沿正好压墙面 x=-22.95）、`OVEN_OFFSET=(2.9,0,-0.35)`。已确认不压西走廊门洞、四个火盆、四个鸡窝棚、广场三条暗巷口。
- **商店改为货架式（本轮）**：暂停面板 `shop.gd` 已从主流程退役（文件还在但 main 不再加载）；两件货摆在柜台上的双层货架（平底锅左低板 / Boss 蛋右高板），各带 3D 价签 + 脚下光环，被瞄准时光环变亮、骷髅老板点头。买过的锅会「已售罄」。
- **物品栏模型（本轮）**：`bag: Array[4]`，元素 `{"id": 键, "n": 数量}`；枪（pistol/knife/rifle）一格一把不叠，蛋（boss_egg/pet_egg）一格叠 9。`_bag_add` 先叠同种再找空格；1–4 键直切、滚轮跳空格；蛋格选中时手上不挂枪、不能开火。
- **Boss 蛋 → 宠物鲨鱼蛋（本轮）**：Boss 死掉落 `pet_egg`（青绿壳、青绿光），捡到入物品栏，Q 扔出破壳孵宠物鲨鱼鸡（复用 Boss 网格、青项圈 + 地面青环）。敌对 Boss 仍可花 150 金币从货架买 Boss 蛋招出。
- **宠物不吃玩家准星反馈**：`_pet_bite()` 直接 `take_damage`，不走 `_chicken_hit`（不弹命中标记、不顿帧），击杀分数金币照算在玩家头上。
- **掉落做成实体**：`pickup.gd`，金币袋 / 蛋落在地上发光浮动，走近 2 米自动拾取。
- **计分口径（已减一个 0）**：`KILL_SCORE=6`、`EGG_SCORE=12`、`EAT_SCORE=5`；煎蛋**不计分**（`FRIED_SCORE` 已删）。
- **金币口径**：`COIN_KILL=3`、`COIN_EGG=2`、`COIN_EAT=2`、`BOSS_COIN_DROP=200`；煎蛋**不给金币**（`FRIED_COIN` 已删，避免「一颗蛋 = 25 币」印钞）。
- **商店价目**：`PAN_COST=50`（买完出烤炉）、`BOSS_EGG_COST=150`。

## 5. 已完成事项
- [x] 地图：`GRID=51`、`CELL=5.1`、`ALLEY_W=2.2`、`WALL_H=10`；8 房间十字布局，整体 ×125%
- [x] 暗巷 14 条（广场 3 / 竞技场 1 / 空旷房 3 / 密集房 1 等），两人宽、带一个拐弯，巷底放鸡窝
- [x] 鸡窝 32 个：巷底 + 柱子/掩体后
- [x] 鸡碰撞修复：8 点采样 + `point_solid`、`_push_out`、`_stuck_t` 0.18s 走流场、`_slide_side` 0.5s 侧滑；穿模 0 / 卡死 0
- [x] 复活点紫光圈删除（`_build_spawn_halo` 与 `_build_room_rings` 两处都跳过）
- [x] **体素绕序修复**：`art.gd` 的 `_add_box` 三角形改 `[0,2,1]/[0,3,2]`，一处修好全部体素道具（鸡 / 骷髅 / 货架 / 烤炉），光照也掰正
- [x] 鲨鱼鸡牙齿副作用修复：上排牙挂到下巴下沿、下颚节点下移 0.12、`JAW_REST=0.34` 默认微张
- [x] 商店挪到广场西墙、背贴墙（桌位 / 交互点 / 烤炉位置全部跟走）
- [x] Boss 系统：敌对 AI（每帧在「玩家 + 所有活鸡」里取最近）、冲刺、咬人 20、咬鸡 40、吃鸡回 10% 上限血且嚼 0.95 秒
- [x] HUD 底部正中 Boss 血条（600×24，y=584，「鲨鱼鸡 BOSS 当前/上限」，血越低越偏橙红，无 Boss 时隐藏）
- [x] 子弹 / 近战都能打 Boss（`_raycast_shot` kind=2，`_shark_hit`，爆头 ×1.5）
- [x] 击杀掉落 200 金币 + 1 颗 Boss 蛋 → 地面拾取
- [x] 刷怪闸门（不刷蛋 / 孵化冻结 / 关卡倒计时冻结），Boss 死后恢复
- [x] `--shop` 扩到 22 项、`gen_test`（396 可达 / 死胡同 0 / 暗巷 14 / 鸡窝 32）、`chicken_probe`、`--auto`、`boss_probe` 全过
- [x] 重新导出 `build/EGG-WARS.exe` 并覆盖桌面
- [x] `HANDOFF.md` 已更新：§4.3b 鸡碰撞、§4.3c 体素绕序判据、§4.8 商店与 Boss、§5 常量表、§6.4b/§6.4c 需求对照

### 本轮新增（2026-11-30）
- [x] **四格物品栏** `scripts/hotbar.gd`：屏幕底部居中 64px 四格，手绘体素图标（手枪/小刀/步枪/Boss 蛋/宠物蛋），选中格金色描边 + 箭头 + 呼吸光，买入/捡到闪一下；main 侧 `bag` 数据模型 + `_hotbar_sync()` 差量重绘
- [x] **枪蛋混装逻辑**：1–4 直切 / 滚轮跳空格；蛋格选中收枪、不能开火；步枪 F 拾取进当前格；`_lb_bag` 只在手持蛋时提示 Q
- [x] **货架商店**：`world.gd` `_build_shelf()` / `_shelf_add()` / `shop_tick`（骷髅转头 + 货浮动）/ `shop_highlight`（光环）/ `shop_mark_sold` / `shop_nod`；main 侧 `_shop_aim()` 视线射线判货、`_buy_item()` 扣钱发货，全程不暂停
- [x] **宠物鲨鱼蛋 + 宠物鲨鱼鸡** `scripts/pet_shark.gd`：Boss 掉落改 `pet_egg`（青绿）；孵化出场弹跳动画；跟随玩家（掉队 34 m 瞬移、卡墙侧滑 + 找最近格心）；自动扑 15 m 内最近的鸡；`_pet_bite` 结算伤害
- [x] **Boss 蛋 / 宠物蛋统一抛物线**：`boss_egg.gd` 双材质（金 / 青绿）+ `pet` 标记，`hatched` 信号 bind(pet) 分流 `_spawn_shark` / `_spawn_pet`
- [x] `--shop` 重写扩到 26 项（货架瞄准 ×2 / 不暂停 / 切格收枪 / 宠物体型 / 两口一只鸡）；`--auto` 物品栏切枪项更新；`preview_shop.gd` 更新（货架特写 / 双蛋近景 / 宠物正面）
- [x] 采景目检通过：货架（价签清晰、高低错落、无穿模）、物品栏 HUD（四格 / 图标 / 金色选中 / 不压血条弹药）、宠物正脸（鲨鱼吻 + 项圈 + 青环）
- [x] 重新导出并覆盖桌面 exe（134 MB），成品 exe 冒烟 `--shop` 全过

### 本轮新增（2026-11-30 晚 · 冷却 / 收蛋 / bug 修复）
- [x] **切刀 0.2 秒冷却**：`switch_cd` 挡掉冷却期内的键/滚轮/手点切格；`_hand_refresh(reset_cd)` 让切枪**不再清零 `fire_cd`** —— 根因就是旧版每次切枪都清冷却，连按 1/2 能把刀 0.4s 间隔刷成 0，攻速无限叠加
- [x] **状态一致性**：`_start_game` / `_bag_init` 都把 `switch_cd` 归零；`_update_weapon` 顶部统一递减 `fire_cd` 与 `switch_cd`，拿蛋时也照常走
- [x] **生蛋可拾取**：新增 `ITEM_EGG`（叠 9），F 键优先级「货架 > 烤炉 > 石门 > 收蛋 > 步枪」；烤炉优先吃掉物品栏里的蛋；煎蛋 `+30 HP`、不加分不加金币；物品栏图标是带灰斑的白蛋，HUD 左上角显示「生鸡蛋 ×N · 拿去烤炉」
- [x] **P0-1 重开不重置世界**：新增 `world.reset_state()`（`_start_game` 调用）—— `tools/review_probe.gd` 复检：重开后烤炉消失、锅可再买、门全部关上，4 项全绿
- [x] **P0-2 满栏捡蛋卡死**：`_collect_pickup` 改返回 bool，收不下时留在 `pickups` 里继续躺地上（旧版节点留在场景但已脱离列表，永久捡不起来）
- [x] **P0-3 叠加溢出吞蛋**：`_bag_add` 改循环填格（一格满就落下一格），不再只填剩余容量就 return
- [x] **P0-4 Boss 咬鸡给玩家记分**：`_chicken_hit(..., by_player)`、`_hit_by_player` 标记；Boss 调用传 `false`，击杀不加分不掉币（宠物咬的仍算玩家的）
- [x] **破壳特效**：碎片改挂到世界根下（临时 holder，0.9s 自清），不再跟蛋一起被 `queue_free` 秒删
- [x] **扔完最后一颗蛋自动收枪**：`_auto_equip()`，不留空手；`_try_pickup` 步枪优先进空格，栏满时拒绝而不是顶掉整摞蛋
- [x] **宠物不隔墙咬**：咬之前要求 `world.visible_from(pet, target)`
- [x] `--shop` 新增 5 组用例（切枪冷却 0.2s / 连切后 `fire_cd` 不变 / F 收蛋 / 栏内蛋上锅且零收益 / 满栏不吞蛋 / 叠加分格），全过；`review_probe`、`gen_test`、`chicken_probe`、`--auto`、`boss_probe` 全过
- [x] 采景目检通过：`--shopui` 四格（手枪 / 小刀 / 生鸡蛋×3 / Boss 蛋），金框选中第 3 格
- [x] 重新导出 `build/EGG-WARS.exe` 并覆盖桌面（成品 exe 冒烟 `--shop` 全过）

### 本轮新增（2026-11-30 20:40 · 煎蛋即时出餐 + 煎蛋桌）
- [x] **烤炉改即时**：`_try_oven()` 一按就出餐，`BAKE_TIME` / `baking` / `bake_t` / `_update_oven` 的计时分支全部删除（`_update_oven` 只留炉火呼吸）；地上那套 `fried_eggs` 实体（`_make_fried` / `_nearest_fried` / `_eat_fried`）一并退役
- [x] **煎蛋进物品栏**：新增 `ITEM_FRIED`（叠 9），`hotbar.gd` 加「煎蛋」图标（不规则白边 + 流心蛋黄）、名称、数量角标；HUD 显示「［Q］煎蛋 ×N · 吃一颗 +30 HP」
- [x] **吃法**：Q 吃手上/栏里的煎蛋（`_eat_bag_fried`，血满时提示留着不浪费）；E 仍然是「吃地上的生蛋」入口，栏里有煎蛋时优先吃煎蛋
- [x] **煎蛋桌**：`world.gd` 新增 `_build_oven_table()`（跟着 `spawn_oven()` 一起建，锅右手边 `TABLE_OFFSET=(1.30,0,0.52)`，带碰撞）+ 3×3 九个煎蛋槽位 + API `table_count/table_room/table_cap/table_add/table_take/table_clear`
- [x] **满栏溢出**：煎蛋先入物品栏；栏满码桌（≤9，`TABLE_CAP`）；两处都满时**先算容量再动手**，拒绝且不消耗生蛋；腾出格子后在炉边按 F 先取回桌上的煎蛋
- [x] **重开复位**：`world.reset_state()` 调 `table_clear()`；`_clear_all()` 也清一遍（`table_add` 有槽位保护，不会越界）
- [x] `--shop` 新增 2 组用例（满栏连煎 10 次 → 桌上 9、生蛋只少 9；腾格后取回 9 个），全过；`gen_test` / `chicken_probe` / `--auto` / `boss_probe` / `review_probe` 全过
- [x] 采景目检通过：煎蛋桌 3×3 码放整齐不穿模、HUD 第 4 格煎蛋图标与 ×4 角标清晰
- [x] 重新导出 `build/EGG-WARS.exe`（137 MB）覆盖桌面，成品 exe 冒烟 `--shop` 全过

## 6. 待处理 / 未决1. **鸡会穿过关着的石门** —— 已知未修，当时担心修完造成卡关。
2. **Boss 视觉穿过小道具** —— 碰撞只算墙 + 喷泉，所以会穿过商店柜台、火盆、鸡窝棚。修法：给它们加圆形避让（用户说「你说一声我就加」，尚未拍板）。
3. **金币溢出后的后续商品** —— 备选：回血 30 / 加速 40 / 延寿 +15s 60，未实现未定（货架 `_shelf_add` 是通用的，加商品只需在 `_build_shelf` 再摆一件 + `_buy_item` 加一档）。
4. **Boss 是否还要第二个技能** —— 目前只有冲刺一个；用户此前留白，未追加需求。
5. **宠物更细的行为** —— 现在只会咬鸡：不给宠物血量（不可被 Boss / 玩家伤害）、不主动捡拾、Boss 不把宠物当目标；要不要让 Boss 会咬宠物、宠物会不会挡 Boss 冲刺，等用户拍板。
6. **`scripts/shop.gd` 已退役** —— 暂停面板不再被 main 加载，文件暂留；确认不要了可以删。
7. **石门对鸡 / Boss / 开门交互仍是「透明」的** —— `point_solid` 只认网格墙，门是 StaticBody：鸡和 Boss 会穿关着的门，玩家也能隔着门在 6 米内按 F 开它。修法要把门格接进流场（`compute_flow` 视 opened 决定可通行），属寻路改动，未做。
8. **手枪实际是全自动** —— `interval=0.105` + 按住连发，DPS 238，压过小刀。要不要改单发/加长间隔，等拍板。


## 7. 下一轮注意事项
- **跑游戏前先想鼠标**：`--auto` / `--demo` / `--write-movie` 已自动不捕获鼠标；手动带窗口调试用 `--no-capture` 或 `EGG_WARS_NO_CAPTURE=1`。别再往 `main.gd` 里散写 `Input.mouse_mode = ...`，一律走 `_set_mouse_mode()` 收口，否则又会把桌面指针拽进窗口。
- **MCP 端口是 9085，不是默认 9080**：本机 `NahimicService` 占用 9080，插件会 listen 失败。改端口要同时改 `project.godot` 的 `[godot_mcp] server_port` 和 `~/.workbuddy/mcp.json` 的 `GODOT_WS_PORT`。
- 画面调参集中在 `main.gd` 的 `_setup_environment()` / `_setup_sun()`、`world.gd` 的 `_wall_material()` / `_build_floor()`。**雾色不能比环境光亮**，否则远景被刷成白灰（原来的「雾蒙蒙」就是这么来的）；另外 `FOG_MODE_DEPTH` 在 Compatibility 渲染器下会把整个画面压黑（2026-12-01 实测），只能用指数雾。
- 相机 `far` 改大时，必须同步 `main.gd` 的 `SKY_SPHERE_RADIUS`（当前 far 320 / 天空球 260），天空球半径一旦超过 far 会被整颗裁掉。
- 改完任何逻辑，**四条验收 + boss_probe 必须全跑**，再重新导出并覆盖桌面 exe，别只改源码。
- 场景改动后**必须采景目检**（`--write-movie` + ViewImage），体素/UI 问题光看代码发现不了。
- 新增手写网格时，先跑 `tools/winding_check.gd` 对一次绕序，别再造出「里朝外」。
- Boss 相关数值都集中在 `shark_chicken.gd` 顶部常量区；宠物数值在 `pet_shark.gd` 顶部常量区；玩法数值在 `main.gd` 第 21–94 行，改数值只动常量。
- 暗巷判定永远是两套：`is_wall`（格子可通行）与 `point_solid`（几何实体），别混用。
- 物品栏数据模型只有一份：`main.gd` 的 `bag`；`hotbar.gd` 只负责画，状态每帧由 `_hotbar_sync()` 喂，别在 hotbar 里存第二份真值。
- `HANDOFF.md` 是长期文档，改了机制要同步；`.workbuddy/` 是项目数据，不要删。
