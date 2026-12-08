extends RefCounted
## 小刀专用表现曲线。伤害/冷却仍由 main 与 WeaponView 信号管理。
const COMBO_WINDOW := 0.18
const BREATH_PERIOD := 2.8

static func arm_basis(s: float, kind: int) -> Basis:
	var drive := sin(clampf(s, 0.0, 1.0) * PI)
	var side := -1.0 if kind == 1 else 1.0
	return Basis.from_euler(Vector3(-0.10 * drive, side * 0.12 * drive, side * 0.06 * drive))

static func breath(clock: float, rest_weight: float) -> Transform3D:
	var phase := clock * TAU / BREATH_PERIOD
	return Transform3D(Basis.from_euler(Vector3(sin(phase) * deg_to_rad(0.8),
		cos(phase) * deg_to_rad(0.5), sin(phase) * deg_to_rad(0.5)) * rest_weight),
		Vector3(0.0, sin(phase) * 0.002, 0.0) * rest_weight)
