## しらゆきの歩き。足の行き先を歩きの位相から決め、脚の角度は IK で出す。腕は振り子。
## 骨の角度は Skeleton2D の中の座標で計算して、親からの相対角に直して入れる。
extends Node2D

const D := preload("res://defs.gd")
const IK := preload("res://ik.gd")

@onready var skel: Skeleton2D = $Shirayuki/Skeleton2D

var bone := {}       # 名前 → Bone2D
var rest_rot := {}   # 名前 → 立ち姿の角度(親からの相対)
var rest_pos := {}
var rest_sole := {}  # "near"/"far" → 立ち姿の足の裏の位置
var targets := {}    # "near"/"far" → いまの足の行き先(骨の表示用)

var phase := 0.0     # 歩きの位相 0〜1。0 で手前の足が前に着地
var speed := 0.0
var dir := 1.0
var run := 0.0       # 0 = 歩き, 1 = 走り
var slow := false
var t := 0.0
var dot := true      # true = ドットの決まりを守って描く(dots.gd)、false = メッシュでなめらかに
var tick := 0.0      # ドット描きの段々の時計
var x := 0.0         # 体の位置(小数)。描くときだけ整数に丸める
var force_axis := 0.0  # 確認用(check.gd)。0 以外ならキー入力の代わりに使う


func _ready() -> void:
	x = position.x
	$Dots.setup($Shirayuki)
	set_dot(dot)
	for b in skel.find_children("*", "Bone2D", true, false):
		bone[b.name] = b
		rest_rot[b.name] = b.rotation
		rest_pos[b.name] = b.position
	for s in ["near", "far"]:
		var sh: Bone2D = bone["shin_" + s]
		var x := sk(sh)
		rest_sole[s] = x.origin + x.x.normalized() * sh.get_length()


## 骨の、Skeleton2D の中での変換
func sk(b: Node2D) -> Transform2D:
	return skel.global_transform.affine_inverse() * b.global_transform


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_S:
			slow = not slow
		elif e.keycode == KEY_P:
			set_dot(not dot)
		elif e.keycode == KEY_B:
			$Debug.visible = not $Debug.visible


func _process(delta: float) -> void:
	var dt := delta * (D.SLOW if slow else 1.0)
	t += dt
	var ax := force_axis if force_axis != 0.0 else Input.get_axis("ui_left", "ui_right")
	var running := Input.is_key_pressed(KEY_SHIFT)
	if ax != 0.0:
		dir = signf(ax)
	var want := absf(ax) * (D.RUN_SPEED if running else D.WALK_SPEED)
	speed = move_toward(speed, want, D.ACCEL * dt)
	run = clampf((speed - D.WALK_SPEED) / (D.RUN_SPEED - D.WALK_SPEED), 0.0, 1.0)
	x += dir * speed * dt
	if x > D.SCREEN_W + D.MARGIN:
		x = -D.MARGIN
	elif x < -D.MARGIN:
		x = D.SCREEN_W + D.MARGIN

	var step := lerpf(D.STEP, D.RUN_STEP, run)
	# 足が地面にいる間(位相の半分)に体が step 進む → 足が滑らない
	phase = fmod(phase + speed * dt / (2.0 * step), 1.0)
	if dot:
		# 体の位置と姿勢を、同じ瞬間にまとめて段々で進める(足が滑らない)
		tick += dt
		if tick < 1.0 / D.DOT_FPS:
			return
		tick = fmod(tick, 1.0 / D.DOT_FPS)
	position.x = roundf(x) if dot else x
	scale.x = dir
	pose(phase, clampf(speed / D.WALK_SPEED, 0.0, 1.0), step)
	if dot:
		$Dots.refresh()


func set_dot(on: bool) -> void:
	dot = on
	tick = 1.0  # 切り替えた直後に1回描く
	$Shirayuki/Parts.visible = not on
	$Dots.visible = on


func pose(ph: float, w: float, step: float) -> void:
	var lift := lerpf(D.LIFT, D.RUN_LIFT, run)
	var lean := D.LEAN * (1.0 + run)
	# 胴: 腰を沈めて上下させ、胸は前傾、頭は起こす
	bone.pelvis.position = rest_pos.pelvis + Vector2(0, lerpf(D.IDLE_DROP, D.DROP + D.BOB * cos(TAU * 2.0 * ph), w))
	bone.pelvis.rotation = rest_rot.pelvis + w * D.HIP_SWAY * sin(TAU * ph)
	bone.chest.rotation = rest_rot.chest + w * lean + (1.0 - w) * D.BREATH * sin(t * 2.2)
	bone.head.rotation = rest_rot.head - w * lean * 0.6

	# 脚: 足の行き先 → IK
	for s in ["near", "far"]:
		var p := fmod(ph + (0.0 if s == "near" else 0.5), 1.0)
		var off: Vector2
		if p < 0.5:  # 地面にいる: 前から後ろへまっすぐ
			off = Vector2(step * (0.5 - p * 2.0), 0)
		else:        # 振り出す: 後ろから前へ、持ち上げながら
			var u := (p - 0.5) * 2.0
			off = Vector2(step * (smoothstep(0.0, 1.0, u) - 0.5), -lift * sin(PI * u))
		targets[s] = rest_sole[s] + off * w
		var th: Bone2D = bone["thigh_" + s]
		var sh: Bone2D = bone["shin_" + s]
		var r: Array = IK.two_bone(sk(th).origin, targets[s], th.get_length(), sh.get_length(), 1.0)
		th.rotation = r[0] - sk(bone.pelvis).get_rotation()
		sh.rotation = r[1] - r[0]

	# 腕: 同じ側の脚と逆に振る(手前の脚が前 → 手前の腕は後ろ)
	var fwd := cos(TAU * ph)  # 手前の脚の前に出ている度合い
	for s in ["near", "far"]:
		var f := -fwd if s == "near" else fwd  # この腕の前に出ている度合い
		bone["arm_up_" + s].rotation = rest_rot["arm_up_" + s] - w * D.ARM_SWING * (1.0 + D.RUN_ARM * run) * f
		bone["arm_lo_" + s].rotation = rest_rot["arm_lo_" + s] - w * (D.ELBOW * (1.0 + 2.0 * run) + D.ELBOW_SWING * maxf(f, 0.0))
