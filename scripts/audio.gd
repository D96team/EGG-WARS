extends Node
## 音效：28 个真实素材（音效素材包 → audio/sfx/）
## 按交接文档做三件事：响度对齐（每段增益不同）、同 key 节流、多语音随机变调。

const DIR := "res://audio/sfx/"
## 整体音量。gain 已经把每段素材拉到同一响度基准，这里只做总衰减。
## 最终 RMS ≈ -14dB + 20log10(vol · MASTER)：vol 0.2 的高频动作约 -28dB，0.9 的一次性音效约 -16dB。
const MASTER := 0.85
const POOL := 24              # 并发语音数；激光 1.3 秒 × 每秒 10 发，池子要够大
## 高频动作：一局里会响几十上百次，必须额外压间隔，否则吵
const COMMON := ["shot", "kill", "hurt", "hatch"]
const EXTRA_GAP_MS := 500     # 常用动作：播完之后再等 0.5 秒才算「可以再次触发」
## 少数 key 用专属冷却（毫秒），不套用上面那套规则
const GAP := {
	"knife_swing": 180,
	"knife_hit": 100,
	"knife_finish": 100,
	# 命中音：自动步枪 0.075 秒一发，不设专属间隔会被叠成一坨噪音。
	# 95 毫秒 = 每秒最多 10 声，连射时听到的是「噗噗噗」而不是糊成一片。
	"hit": 95,
	# 骨头断的脆响：击杀叠音、打蛋都用它。素材只有 0.26 秒，按长度算冷却会把
	# 「打蛋后立刻杀鸡」那一声吞掉（老版本就有这个毛病），单独给个短间隔。
	"bone_break": 70,
}

## key -> [文件名, 响度增益]
## 增益来自文档的 ffmpeg volumedetect 实测，把这包 -2.6dB ~ -26.6dB 的差异拉平到 -14dB
const LIB := {
	"knife_swing": ["sfx_ice", 0.66],
	"knife_hit": ["sfx_fight_hit", 0.71],
	"knife_finish": ["sfx_bone_break", 0.84],
	"hit":           ["sfx_slap", 2.79],          # 打中但没打死：闷「噗」，和开火的脆响、击杀的惨叫完全不同
	"laser":         ["sfx_laser", 3.31],
	"shot":          ["sfx_bone_break", 0.84],   # 枪声：0.26 秒的干脆脆响，每秒 10 发也不会叠成噪音
	"kill":          ["sfx_hehe", 2.43],
	"bone_break":    ["sfx_bone_break", 0.84],
	"ice":           ["sfx_ice", 0.66],
	"thunder_laugh": ["sfx_thunder_laugh", 0.46],
	"hehe":          ["sfx_hehe", 2.43],
	"scream_f":      ["sfx_scream_f", 0.32],
	"scream_m":      ["sfx_scream_m", 0.51],
	"slap":          ["sfx_slap", 2.79],
	"oops":          ["sfx_oops", 0.62],
	"wow":           ["sfx_wow", 1.53],
	"boy_wow":       ["sfx_boy_wow", 2.00],
	"puke":          ["sfx_puke", 4.27],
	"zombie":        ["sfx_zombie", 0.64],
	"knock":         ["sfx_knock", 0.60],
	"metal_drop":    ["sfx_metal_drop", 0.27],
	"cry":           ["sfx_cry", 1.86],
	"huh":           ["sfx_huh", 1.02],
	"angry":         ["sfx_angry", 0.46],
	"crowd_laugh":   ["sfx_crowd_laugh", 0.58],
	"fight_hit":     ["sfx_fight_hit", 0.71],
	"blood_boom":    ["sfx_blood_boom", 1.00],
	"fart":          ["sfx_fart", 0.81],
	"engine":        ["sfx_engine", 0.64],
	"electric":      ["sfx_electric", 1.53],
	"what":          ["sfx_what", 1.08],
	"no":            ["sfx_no", 1.90],
	"private_laugh": ["sfx_private_laugh", 1.55],
	"wuwu":          ["sfx_wuwu", 0.97],
}

var muted := false
var volume := 1.0        # 用户音量（设置页），走 Master 总线，不动 LIB 里的响度校准

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _rr := 0
var _until := {}   # key -> 这个音效「最早可再次触发」的时间戳（播完 + 额外间隔）


func _ready() -> void:
	name = "Audio"
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)

	for k in LIB.keys():
		var path: String = DIR + String(LIB[k][0]) + ".mp3"
		if ResourceLoader.exists(path):
			_streams[k] = load(path)
		else:
			push_warning("[AUDIO] 缺文件 %s" % path)
	print("[AUDIO] 载入音效 %d / %d" % [_streams.size(), LIB.size()])


## 播一个音效。vol 是相对音量，pitch 是变调倍率（再叠加 ±3% 随机）。
##
## 触发规则：上一声必须**完整播完**才能再触发；常用动作再额外多等 0.5 秒。
## 用时间戳而不是 is_playing() 判断，因为切窗口/暂停时 is_playing 可能提前翻 false。
func play(key: String, vol := 1.0, pitch := 1.0) -> bool:
	if muted or not _streams.has(key):
		return false
	var stream: AudioStream = _streams[key]
	var now := Time.get_ticks_msec()
	# 这一声本身要占多久（变调会改变时长），常用动作再加上冷却
	var hold_ms: int
	if GAP.has(key):
		hold_ms = int(GAP[key])          # 专属冷却，不按素材长度算
	else:
		hold_ms = int(stream.get_length() * 1000.0 / maxf(0.1, pitch))
		if COMMON.has(key):
			hold_ms += EXTRA_GAP_MS
	if _until.has(key) and now < int(_until[key]):
		return false
	_until[key] = now + hold_ms

	var gain: float = float(LIB[key][1])
	var p: AudioStreamPlayer = _take()
	p.stream = stream
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.volume_db = linear_to_db(clampf(gain * vol * MASTER, 0.0001, 1.0))
	p.play()
	return true


## 多语音随机：元素可以是 "scream_m"，也可以是 ["scream_f", 1.15]（附带变调）
func play_any(keys: Array, vol := 1.0) -> bool:
	var pick: Variant = keys[randi() % keys.size()]
	if pick is Array:
		return play(String(pick[0]), vol, float(pick[1]))
	return play(String(pick), vol, 1.0)


func _take() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	# 池子全忙：抢轮转位置那个，宁可打断最老的也不丢音
	var old: AudioStreamPlayer = _pool[_rr]
	_rr = (_rr + 1) % _pool.size()
	return old


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))


func set_muted(on: bool) -> void:
	muted = on
	AudioServer.set_bus_mute(0, muted)


func toggle_mute() -> bool:
	set_muted(not muted)
	return muted
