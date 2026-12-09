extends Node3D

# 모든 장이 함께 쓰는 공통 부분: 주인공, 카메라, 화면, 대화, 미니게임 틀, 소리, 3D 부품.
# 장마다 다른 맵과 이야기는 chapter1.gd, chapter2.gd ... 가 이 파일을 이어받아 만들어요.


const SPEED := 6.0
var speed_boost := 0.0   # 남은 시간(초) 동안 빨라져요
const JUMP := 8.0
const GRAVITY := 20.0
const REACH := 2.6
const MAP_HALF := 40.0
const PIECE_TOTAL := 7
const HERB_TOTAL := 3
const MISCHIEF_NEED := 3
const RICH_COINS := 80       # 엽전이 이만큼 모이면 숨겨진 선택지가 나타나요
const ENDING_COUNT := 4
# 글자 크기: 숫자를 줄이면 글자가 커져요 (16 이면 더 크게, 22 면 더 작게)
const TEXT_DIVIDER := 18.0
const INK := Color(0.2, 0.13, 0.08)
const PAPER := Color(0.98, 0.94, 0.84)

enum { Q_NOLBU, Q_MEET, Q_RICE, Q_VILLAGE, Q_SNAKE, Q_HERB, Q_GIVE, Q_SEASON, Q_SEED, Q_GOURD, Q_NOLBU2, Q_DOKKAEBI, Q_RETURN, Q_END }

# ---------- 진행 상태 ----------
var quest := Q_NOLBU
var coins := 0
var herbs_found := 0
var gourds_done := 0
var pieces_found := 0
var mischief := {}
var mischief_done := 0
var laundry_found := 0
var hide_state := 0
var hiders_found := 0
var axe_done := false
var helped_nolbu := false
var axe_lied := false
var ending_id := ""
var has_yeot := false
var has_shoes := false
var has_sickle := false
var has_hanbok := false

# ---------- 3D ----------
var player: CharacterBody3D
var player_body: Node3D
var cam: Camera3D
var cam_yaw := 0.0
var cam_yaw_target := 0.0
var jump_wanted := false
var npcs := {}
var things: Array = []
var current_thing: Dictionary = {}
var hut: Node3D
var nolbu_gourd: Node3D
var bush_col: CollisionShape3D
var saw_thing: Dictionary = {}
var rng := RandomNumberGenerator.new()
# 살아있는 느낌(흔들림, 물결, 나비, 구름)용
# 폰이 버벅이면 아래 두 값을 줄여 보세요 (그림자 끄기: false, 풀 개수: 800)
const SHADOWS_ON := true
const GRASS_COUNT := 2600
var light_mode := OS.has_feature("web") or OS.has_feature("mobile")  # 폰/웹은 가볍게
const CAM_OFFSET := Vector3(0, 7.0, 7.2)   # 카메라가 캐릭터 뒤 위에서 따라와요 (작을수록 가까워요)
var grass_mat: StandardMaterial3D
var sand_mat: StandardMaterial3D
var forest_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var cam_zoom := 1.0        # 1 보다 작으면 가까이, 크면 멀리
var cam_zoom_target := 1.0
var pinch_points := {}
var pinch_start_dist := 0.0
var pinch_start_zoom := 1.0
const ZOOM_MIN := 0.3
# 가까이 당기면 카메라가 낮아져 하늘이 보여요 (주인공 뒤 어깨 높이)
const CAM_NEAR := Vector3(0, 1.5, 4.0)
var pinch_start_angle := 0.0
var pinch_start_yaw := 0.0
var pinch_rotating := false
var cam_hint_seen := false
var cam_hint_timer := 0.0
const ZOOM_MAX := 1.8
var anim_t := 0.0
var people := []         # 눈 깜빡임 등을 위한 모든 사람 몸
var limb_amt := 0.0       # 팔다리 흔들림 세기 (걷는 중이면 1)
var arm_up_amt := 0.0     # 점프할 때 팔 번쩍
var sway_items := []      # [노드, 처음 위치, 종류(0 둥실, 1 살랑), 위상, 세기]
var lantern_mats := []    # [재질, 위상]
var npc_bodies := []      # [몸, 처음 높이, 위상]
var creek_mat: StandardMaterial3D
var foam_mm: MultiMesh
var foam_data := []
var butterflies := []
var clouds := []

# ---------- 효과 (소리, 흔들림, 튀는 글자) ----------
var sounds := {}
var sound_players: Array = []
var sound_index := 0
var fx_layer: Control
var flash_rect: ColorRect
var shake_amt := 0.0
var shown_coins := 0
var walk_phase := 0.0
var gait_run := 0.0
var step_count := 0
var was_on_floor := true
var idle_time := 0.0

# ---------- 화면 ----------
var font: Font
var font_size := 32
var drag_range := 100.0
var short_side := 1000.0
var touching := false
var touch_start := Vector2.ZERO
var move_input := Vector2.ZERO

var ui_layer: CanvasLayer
var action_button: Button
var jump_button: Button
var turn_button: Button
var quest_label: Label
var quest_panel: PanelContainer
var dialog_panel: PanelContainer
var name_label: Label
var text_label: Label
var next_hint: Label
var options_box: VBoxContainer
var talking := false
var asking := false
var line_index := 0
var current_lines: Array = []
var talk_done := Callable()
var ask_done := Callable()
var last_advance_ms := 0

var card_overlay: ColorRect
var card_label: Label
var in_card := false
var card_done := Callable()

# ---------- 미니게임 그림 (동그라미 대신 진짜 장면을 그려요) ----------

var mg_art: Control
var mg_fx: Array = []   # [종류, 위치, 나이, 방향]

func art_key() -> String:
	return mg_cfg.get("art", "")

func ell_pts(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts

func d_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, outline: float = 4.0) -> void:
	ci.draw_colored_polygon(pts, col)
	if outline > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, col.darkened(0.4), outline, true)

func d_ell(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, rot: float = 0.0, outline: float = 4.0) -> void:
	d_poly(ci, ell_pts(c, rx, ry, rot), col, outline)

func d_box(ci: CanvasItem, c: Vector2, size: Vector2, rot: float, col: Color, outline: float = 4.0) -> void:
	var h := size / 2.0
	var pts := PackedVector2Array([c + Vector2(-h.x, -h.y).rotated(rot), c + Vector2(h.x, -h.y).rotated(rot), c + Vector2(h.x, h.y).rotated(rot), c + Vector2(-h.x, h.y).rotated(rot)])
	d_poly(ci, pts, col, outline)

func d_shadow(ci: CanvasItem, c: Vector2, rx: float) -> void:
	ci.draw_colored_polygon(ell_pts(c, rx, rx * 0.22), Color(0, 0, 0, 0.16))

func d_line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_line(a, b, col, w, true)

# 꼬인 줄 (실, 새끼줄)
func d_rope(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var n := int(a.distance_to(b) / 10.0) + 2
	var side := (b - a).normalized().orthogonal() * w * 0.35
	for strand in 2:
		var pts := PackedVector2Array()
		for i in n + 1:
			var t := float(i) / n
			pts.append(a.lerp(b, t) + side * sin(t * n * 1.2 + strand * PI + anim_t * 8.0))
		ci.draw_polyline(pts, col if strand == 0 else col.darkened(0.2), w * 0.6, true)

func mg_center() -> Vector2:
	return Vector2(mg_overlay.size.x * 0.5, mg_overlay.size.y * (0.62 if mg_type == "tap" else 0.6))

func node_center(c: Control) -> Vector2:
	return c.position + c.size / 2.0

func pop_scale(c: Control) -> float:
	return c.scale.x if is_instance_valid(c) else 1.0

# --- 등장인물과 물건 ---

# 막기 놀이에서 공격(앞발)이 화면 어디에 얼마나 크게 있는지: [위치, 반지름, 가운데]
func swipe_geom(a: Dictionary, W: float, H: float, jitter: bool) -> Array:
	var c := Vector2(W * 0.5, H * 0.55)
	var edge := {"left": Vector2(W * 0.17, H * 0.55), "right": Vector2(W * 0.83, H * 0.55), "up": Vector2(W * 0.5, H * 0.42)}   # 위쪽은 제목 칸에 가리지 않게
	var p: Vector2 = edge[a["dir"]]
	var tm: float = a["time"]
	var grow := 0.6
	if a["phase"] == "tele":
		grow = 0.55 + tm * 0.5
		if jitter:
			p += Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
	elif a["phase"] == "strike":
		grow = 1.25
		p = p.lerp(c, minf(1.0, tm * 1.4) * 0.35)
	else:
		grow = maxf(0.2, 0.9 - tm * 1.6)
	return [p, font_size * 1.6 * grow, c]

# 3D 호랑이 앞발 (고양이 손 모양). 화면의 앞발 자리에 진짜 입체 앞발을 띄워요
var paw3d: Node3D
var paw3d_claws: Node3D

func make_paw3d() -> void:
	paw3d = Node3D.new()
	world_node(paw3d)
	var org := Color(0.88, 0.45, 0.1)
	var stripe := Color(0.22, 0.12, 0.07)
	var fur := Color(1.0, 0.96, 0.9)
	var bean := Color(1.0, 0.55, 0.66)
	# 굵고 짧은 팔, 손목 쪽은 하얀 털
	var arm := [
		[Vector3(0, 1.2, -0.1), Vector3(0.86, 2.0, 0.72), org],
		[Vector3(0, 0.36, -0.02), Vector3(0.82, 0.5, 0.68), fur],
	]
	# 호랑이 줄무늬: 원판처럼 감지 않고, 보이는 쪽 겉에 양옆에서 들어오는 뾰족한 무늬로
	var bands := [[0.75, 0.0], [1.12, 0.06], [1.5, -0.04], [1.86, 0.05]]
	for band in bands:
		var y: float = band[0]
		var sh: float = band[1]
		for sx in [-1.0, 1.0]:
			arm.append([Vector3(sx * 0.24 + sh, y, 0.18), Vector3(0.36, 0.075, 0.16), stripe, Vector3(0, 0, sx * -22.0)])
	add_blobs(paw3d, arm)
	# 발: 하얀 털에 분홍 젤리. 광주리 쪽으로 손을 뻗어 움켜쥐려는 각도 (발바닥이 앞을 보며 살짝 이쪽으로)
	var hand := Node3D.new()
	paw3d.add_child(hand)
	hand.rotation = Vector3(0.5, 0.25, 0.0)
	var items := [
		[Vector3(0, 0, 0), Vector3(0.98, 0.82, 0.64), fur],
		[Vector3(0, 0.02, 0.3), Vector3(0.42, 0.32, 0.1), bean],
	]
	for k in 4:
		var x := -0.34 + k * 0.227
		var y := -0.36 - (0.04 if k == 1 or k == 2 else 0.0)
		items.append([Vector3(x, y, 0.04), Vector3(0.3, 0.32, 0.5), fur])
		items.append([Vector3(x, y - 0.03, 0.29), Vector3(0.15, 0.13, 0.08), bean])
	add_blobs(hand, items)
	paw3d_claws = Node3D.new()
	hand.add_child(paw3d_claws)
	var cl := []
	for k in 4:
		var x2 := -0.34 + k * 0.227
		cl.append([Vector3(x2, -0.58, 0.12), Vector3(0.07, 0.2, 0.07), Color(0.98, 0.97, 0.92)])
	add_blobs(paw3d_claws, cl)
	for mi in paw3d.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update_paw3d() -> void:
	if not mg_world or mg_cfg.get("scene", "") != "paws" or cam == null:
		return
	if paw3d == null or not is_instance_valid(paw3d):
		make_paw3d()
	var a: Dictionary = cg.get("atk", {})
	if a.is_empty():
		paw3d.visible = false
		return
	var geo := swipe_geom(a, mg_overlay.size.x, mg_overlay.size.y, false)
	var base := mg_overlay.global_position
	var p: Vector2 = base + geo[0]
	var c: Vector2 = base + geo[2]
	var depth := 4.0
	if w.has("basket"):
		depth = maxf(1.5, cam.global_position.distance_to(w["basket"]) * 0.8)
	var wp := cam.project_position(p, depth)
	var wr := cam.project_position(p + Vector2(geo[1], 0), depth).distance_to(wp)
	var to_cam := (cam.global_position - wp).normalized()
	var out := (wp - cam.project_position(c, depth)).normalized()   # 가운데에서 앞발 쪽 (팔이 뻗어 나온 쪽)
	out = (out - to_cam * out.dot(to_cam)).normalized()
	var xb := out.cross(to_cam).normalized()
	paw3d.global_transform = Transform3D(Basis(xb, out, to_cam).scaled(Vector3.ONE * wr / 0.46), wp)
	paw3d.visible = true
	paw3d_claws.visible = a["phase"] == "strike"

# 고양이 손 같은 호랑이 앞발: 줄무늬 팔 끝에 말랑한 발, 분홍 젤리 발바닥. 내려칠 땐 발톱이 쏙
func draw_cat_paw(ci: CanvasItem, p: Vector2, toward: Vector2, r: float, claws: bool) -> void:
	var d := (toward - p).normalized()
	var n := d.orthogonal()
	var ang := d.angle()
	var org := Color(0.96, 0.56, 0.18)
	var bean := Color(1.0, 0.6, 0.7)
	var arm_end := p - d * r * 3.2
	d_poly(ci, PackedVector2Array([arm_end + n * r * 0.62, p + n * r * 0.62, p - n * r * 0.62, arm_end - n * r * 0.62]), org, 5.0)
	for k in 3:
		d_box(ci, p - d * r * (0.95 + k * 0.6), Vector2(r * 0.16, r * 1.16), ang, Color(0.25, 0.14, 0.08), 0.0)
	if claws:
		for k in 4:
			var a := -0.75 + k * 0.5
			var dir := d.rotated(a)
			var base := p + dir * r * 0.75
			var w := dir.orthogonal() * r * 0.1
			d_poly(ci, PackedVector2Array([base + w, p + dir * r * 1.3, base - w]), Color(0.97, 0.95, 0.88), 3.0)
	d_ell(ci, p, r * 0.85, r * 0.95, Color(1.0, 0.9, 0.76), ang, 5.0)
	d_ell(ci, p - d * r * 0.18, r * 0.34, r * 0.42, bean, ang, 3.0)
	for k in 4:
		var a2 := -0.75 + k * 0.5
		d_ell(ci, p + d.rotated(a2) * r * 0.55, r * 0.15, r * 0.13, bean, ang + a2, 3.0)

func draw_swallow(ci: CanvasItem, c: Vector2, s: float, prog: float, ouch: bool) -> void:
	var navy := Color(0.17, 0.2, 0.38)
	d_shadow(ci, c + Vector2(0, s * 0.95), s * 0.8)
	# 꼬리 (제비 꼬리는 가위 모양)
	d_poly(ci, PackedVector2Array([c + Vector2(s * 0.45, -s * 0.05), c + Vector2(s * 1.15, -s * 0.38), c + Vector2(s * 0.75, s * 0.02), c + Vector2(s * 1.12, s * 0.3), c + Vector2(s * 0.45, s * 0.12)]), navy)
	# 몸통, 배, 날개
	d_ell(ci, c, s * 0.66, s * 0.44, navy, -0.12)
	d_ell(ci, c + Vector2(-s * 0.05, s * 0.14), s * 0.46, s * 0.26, Color(0.98, 0.96, 0.9), -0.12, 0.0)
	d_ell(ci, c + Vector2(s * 0.12, -s * 0.1), s * 0.5, s * 0.2, navy.lightened(0.12), 0.32)
	# 다리 (다친 다리에 부목 + 실 감기)
	var hip := c + Vector2(s * 0.08, s * 0.36)
	var foot := hip + Vector2(s * 0.02, s * 0.42)
	d_line(ci, c + Vector2(-s * 0.18, s * 0.38), c + Vector2(-s * 0.2, s * 0.75), Color(0.85, 0.55, 0.35), s * 0.06)
	d_line(ci, hip, foot, Color(0.85, 0.55, 0.35), s * 0.07)
	d_box(ci, hip.lerp(foot, 0.5) + Vector2(s * 0.07, 0), Vector2(s * 0.06, s * 0.5), 0.0, Color(0.72, 0.52, 0.3), 2.0)
	var wraps := int(prog * 9.0)
	for i in wraps:
		var y := hip.y + s * 0.06 + i * s * 0.04
		d_line(ci, Vector2(hip.x - s * 0.06, y + s * 0.03), Vector2(hip.x + s * 0.13, y - s * 0.02), Color(1, 1, 1), s * 0.035)
	# 머리
	var head := c + Vector2(-s * 0.55, -s * 0.3)
	d_ell(ci, head, s * 0.32, s * 0.3, navy)
	d_ell(ci, head + Vector2(s * 0.04, s * 0.2), s * 0.15, s * 0.1, Color(0.88, 0.32, 0.26), 0.0, 0.0)
	d_poly(ci, PackedVector2Array([head + Vector2(-s * 0.26, -s * 0.02), head + Vector2(-s * 0.48, s * 0.05), head + Vector2(-s * 0.25, s * 0.09)]), Color(1.0, 0.7, 0.2), 2.0)
	var eye := head + Vector2(-s * 0.1, -s * 0.06)
	if ouch:
		d_line(ci, eye + Vector2(-s * 0.06, -s * 0.05), eye + Vector2(s * 0.05, 0), Color(1, 1, 1), 4)
		d_line(ci, eye + Vector2(-s * 0.06, s * 0.05), eye + Vector2(s * 0.05, 0), Color(1, 1, 1), 4)
	else:
		ci.draw_circle(eye, s * 0.075, Color(1, 1, 1))
		ci.draw_circle(eye + Vector2(-s * 0.01, s * 0.01), s * 0.05, Color(0.05, 0.05, 0.08))
		ci.draw_circle(eye + Vector2(-s * 0.025, -s * 0.02), s * 0.018, Color(1, 1, 1))
	ci.draw_circle(head + Vector2(s * 0.1, s * 0.08), s * 0.05, Color(1, 0.6, 0.6, 0.7))
	if prog >= 0.99:
		for k in 3:
			ci.draw_circle(c + Vector2(-s * 0.8 + k * s * 0.18, -s * 0.85 - sin(anim_t * 6.0 + k) * 6.0), 5, Color(1, 0.9, 0.4))

func draw_sandal(ci: CanvasItem, c: Vector2, s: float, prog: float) -> void:
	var straw := Color(0.9, 0.76, 0.42)
	d_shadow(ci, c + Vector2(0, s * 0.85), s * 0.6)
	# 다 삼은 모양 (희미한 밑그림)
	ci.draw_colored_polygon(ell_pts(c, s * 0.42, s * 0.8), Color(1, 1, 1, 0.25))
	var rows := 20
	for i in rows:
		if float(i) / rows > prog:
			break
		var y := c.y + s * 0.78 - i * (s * 1.56 / rows)
		var t := (y - c.y) / (s * 0.8)
		var half := s * 0.42 * sqrt(maxf(0.0, 1.0 - t * t))
		var col := straw if i % 2 == 0 else straw.darkened(0.12)
		d_line(ci, Vector2(c.x - half, y), Vector2(c.x + half, y), col, s * 1.56 / rows + 1.0)
	# 날줄 (세로 새끼줄 네 가닥)
	for k in 4:
		var x := c.x + (k - 1.5) * s * 0.16
		var top := c.y + s * 0.78 - prog * s * 1.56
		d_line(ci, Vector2(x, c.y + s * 0.76), Vector2(x, top), Color(0.62, 0.46, 0.22), 3)
	if prog > 0.35:
		var rim := ell_pts(c, s * 0.42, s * 0.8)
		rim.append(rim[0])
		ci.draw_polyline(rim, Color(0.7, 0.54, 0.26), 7, true)
	if prog > 0.85:
		d_ell(ci, c + Vector2(0, -s * 0.72), s * 0.1, s * 0.07, Color(0.75, 0.58, 0.3))
		for sx in [-1.0, 1.0]:
			d_rope(ci, c + Vector2(sx * s * 0.38, -s * 0.1), c + Vector2(0, -s * 0.7), Color(0.78, 0.62, 0.32), 8)
	# 옆에 놓인 짚 다발
	for k in 7:
		var a := -0.3 + k * 0.1
		d_line(ci, c + Vector2(s * 0.85, s * 0.8), c + Vector2(s * 0.85, s * 0.8) + Vector2(0, -s * 0.9).rotated(a), straw.darkened(0.05 * (k % 3)), 5)
	d_line(ci, c + Vector2(s * 0.72, s * 0.5), c + Vector2(s * 0.98, s * 0.5), Color(0.6, 0.42, 0.2), 6)

func jar_pts(c: Vector2, s: float) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		var y := c.y - s * 0.78 + t * s * 1.56
		var half := s * (0.34 + 0.46 * sin(PI * pow(t, 0.75)))
		if t > 0.92:
			half *= 1.0 - (t - 0.92) * 2.0
		right.append(Vector2(c.x + half, y))
		left.append(Vector2(c.x - half, y))
	left.reverse()
	return right + left

func draw_jar(ci: CanvasItem, c: Vector2, s: float, prog: float, ouch: bool) -> void:
	d_shadow(ci, c + Vector2(0, s * 0.8), s * 0.75)
	var body := Color(0.5, 0.29, 0.16)
	d_poly(ci, jar_pts(c, s), body, 5)
	d_ell(ci, c + Vector2(-s * 0.36, -s * 0.15), s * 0.1, s * 0.34, Color(1, 1, 1, 0.22), 0.15, 0.0)
	d_line(ci, c + Vector2(-s * 0.72, -s * 0.28), c + Vector2(s * 0.72, -s * 0.28), body.lightened(0.1), 4)
	d_ell(ci, c + Vector2(0, -s * 0.78), s * 0.36, s * 0.08, body.darkened(0.3))
	d_ell(ci, c + Vector2(0, -s * 0.86), s * 0.4, s * 0.1, Color(0.4, 0.22, 0.12))
	# 금 (지그재그) + 진흙으로 메운 자리
	var crack := PackedVector2Array([Vector2(0.12, -0.6), Vector2(-0.02, -0.4), Vector2(0.1, -0.2), Vector2(-0.06, 0.02), Vector2(0.08, 0.22), Vector2(-0.04, 0.45)])
	var pts := PackedVector2Array()
	for p in crack:
		pts.append(c + p * s)
	ci.draw_polyline(pts, Color(0.12, 0.06, 0.03), 7 if not ouch else 10, true)
	var n := pts.size() - 1
	for k in n:
		if float(k) / n < prog:
			d_ell(ci, pts[k].lerp(pts[k + 1], 0.5), s * 0.14, s * 0.12, Color(0.68, 0.5, 0.33), 0.4, 2.0)

func draw_nest(ci: CanvasItem, c: Vector2, s: float) -> void:
	d_shadow(ci, c + Vector2(0, s * 0.45), s * 0.8)
	for k in 3:
		var bc := c + Vector2((k - 1) * s * 0.32, -s * 0.18 - absf(sin(anim_t * 7.0 + k)) * s * 0.08)
		d_ell(ci, bc, s * 0.17, s * 0.16, Color(0.17, 0.2, 0.38))
		d_poly(ci, PackedVector2Array([bc + Vector2(-s * 0.1, -s * 0.06), bc + Vector2(0, -s * 0.28), bc + Vector2(s * 0.1, -s * 0.06)]), Color(1.0, 0.78, 0.2), 2)
		d_poly(ci, PackedVector2Array([bc + Vector2(-s * 0.06, -s * 0.06), bc + Vector2(0, -s * 0.16), bc + Vector2(s * 0.06, -s * 0.06)]), Color(1.0, 0.4, 0.3), 0)
		ci.draw_circle(bc + Vector2(-s * 0.07, s * 0.0), s * 0.03, Color(0, 0, 0))
		ci.draw_circle(bc + Vector2(s * 0.07, s * 0.0), s * 0.03, Color(0, 0, 0))
	d_ell(ci, c + Vector2(0, s * 0.12), s * 0.82, s * 0.36, Color(0.55, 0.4, 0.25))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for k in 16:
		var a := Vector2(r.randf_range(-0.75, 0.75), r.randf_range(-0.15, 0.35)) * s + c
		d_line(ci, a, a + Vector2(r.randf_range(0.15, 0.3) * s, 0).rotated(r.randf_range(-0.4, 0.4)), Color(0.85, 0.7, 0.4) if k % 2 == 0 else Color(0.4, 0.28, 0.16), 4)

func draw_snake(ci: CanvasItem, head: Vector2, toward: Vector2, s: float, danger: float) -> void:
	var dir := (toward - head).normalized()
	var side := dir.orthogonal()
	var col := Color(0.42, 0.62, 0.26).lerp(Color(0.75, 0.3, 0.2), danger)
	var pts := PackedVector2Array()
	for i in 12:
		var t := float(i) / 11.0
		pts.append(head - dir * t * s * 2.2 + side * sin(t * 7.0 + anim_t * 9.0) * s * 0.28 * t)
	ci.draw_polyline(pts, col.darkened(0.4), s * 0.42, true)
	ci.draw_polyline(pts, col, s * 0.32, true)
	ci.draw_polyline(pts, col.lightened(0.35), s * 0.08, true)
	d_ell(ci, head, s * 0.32, s * 0.24, col, dir.angle())
	for sx in [-1.0, 1.0]:
		var e: Vector2 = head + dir * s * 0.08 + side * sx * s * 0.12
		ci.draw_circle(e, s * 0.07, Color(1, 0.95, 0.5))
		ci.draw_circle(e, s * 0.035, Color(0, 0, 0))
	var tip := head + dir * s * 0.32
	if fmod(anim_t * 3.0, 1.0) < 0.5:
		d_line(ci, tip, tip + dir * s * 0.2, Color(0.9, 0.2, 0.25), 3)
		d_line(ci, tip + dir * s * 0.2, tip + dir * s * 0.28 + side * s * 0.07, Color(0.9, 0.2, 0.25), 3)
		d_line(ci, tip + dir * s * 0.2, tip + dir * s * 0.28 - side * s * 0.07, Color(0.9, 0.2, 0.25), 3)

func draw_stump(ci: CanvasItem, c: Vector2, s: float) -> void:
	d_shadow(ci, c + Vector2(0, s * 0.62), s * 0.9)
	var bark := Color(0.45, 0.3, 0.18)
	d_box(ci, c + Vector2(0, s * 0.3), Vector2(s * 1.4, s * 0.6), 0.0, bark, 0)
	d_ell(ci, c + Vector2(0, s * 0.6), s * 0.7, s * 0.22, bark)
	d_ell(ci, c, s * 0.7, s * 0.24, Color(0.86, 0.7, 0.48))
	for k in 3:
		ci.draw_arc(c, s * (0.15 + k * 0.17), 0, TAU, 32, Color(0.7, 0.52, 0.32), 2, true)
	# 꽂힌 도끼
	var hand_a := c + Vector2(s * 0.12, -s * 0.05)
	d_line(ci, hand_a, hand_a + Vector2(s * 0.75, -s * 0.55), Color(0.62, 0.42, 0.24), s * 0.08)
	d_poly(ci, PackedVector2Array([c + Vector2(-s * 0.18, -s * 0.1), c + Vector2(s * 0.18, -s * 0.2), c + Vector2(s * 0.2, s * 0.02), c + Vector2(-s * 0.12, s * 0.06)]), Color(0.65, 0.68, 0.72), 3)

func draw_log(ci: CanvasItem, c: Vector2, s: float, danger: float) -> void:
	d_shadow(ci, c + Vector2(0, s * 0.85), s * 0.8)
	d_ell(ci, c, s * 0.88, s * 0.88, Color(0.42, 0.28, 0.16).lerp(Color(0.7, 0.25, 0.2), danger * 0.6))
	d_ell(ci, c, s * 0.7, s * 0.7, Color(0.9, 0.74, 0.5), 0.0, 0.0)
	for k in 3:
		ci.draw_arc(c + Vector2(s * 0.03, 0), s * (0.16 + k * 0.17), 0, TAU, 28, Color(0.74, 0.55, 0.34), 2.5, true)
	d_line(ci, c + Vector2(-s * 0.05, -s * 0.6), c + Vector2(s * 0.04, -s * 0.2), Color(0.55, 0.38, 0.22), 3)

func draw_pumpkin(ci: CanvasItem, c: Vector2, s: float, stake: bool, danger: float) -> void:
	d_shadow(ci, c + Vector2(0, s * 0.62), s * 0.85)
	var o := Color(0.94, 0.5, 0.1)
	d_ell(ci, c + Vector2(-s * 0.36, 0), s * 0.42, s * 0.58, o.darkened(0.08))
	d_ell(ci, c + Vector2(s * 0.36, 0), s * 0.42, s * 0.58, o.darkened(0.08))
	d_ell(ci, c, s * 0.46, s * 0.62, o)
	d_ell(ci, c + Vector2(-s * 0.15, -s * 0.22), s * 0.08, s * 0.2, Color(1, 1, 1, 0.3), 0.0, 0.0)
	d_box(ci, c + Vector2(0, -s * 0.66), Vector2(s * 0.12, s * 0.22), 0.2, Color(0.4, 0.45, 0.2), 3)
	d_ell(ci, c + Vector2(s * 0.3, -s * 0.66), s * 0.25, s * 0.12, Color(0.3, 0.58, 0.25), -0.4)
	if stake:
		var wood := Color(0.6, 0.42, 0.24).lerp(Color(0.8, 0.3, 0.25), danger * 0.6)
		d_box(ci, c + Vector2(s * 0.05, -s * 0.55), Vector2(s * 0.2, s * 0.85), 0.15, wood, 3)
		d_poly(ci, PackedVector2Array([c + Vector2(-s * 0.06, -s * 0.97), c + Vector2(s * 0.21, -s * 1.0), c + Vector2(s * 0.1, -s * 1.1)]), wood.darkened(0.15), 2)

func draw_gourd2d(ci: CanvasItem, c: Vector2, s: float, col: Color, prog: float) -> void:
	d_shadow(ci, c + Vector2(0, s * 0.95), s)
	d_ell(ci, c, s, s * 0.92, col)
	for k in 4:
		var x := (k - 1.5) * s * 0.42
		d_ell(ci, c + Vector2(x, 0), s * 0.2, s * 0.86 * sqrt(1.0 - pow(x / s, 2.0)), col.lightened(0.06 if k % 2 == 0 else -0.04), 0.0, 0.0)
	d_ell(ci, c + Vector2(-s * 0.45, -s * 0.4), s * 0.16, s * 0.25, Color(1, 1, 1, 0.35), 0.4, 0.0)
	d_box(ci, c + Vector2(0, -s * 0.98), Vector2(s * 0.12, s * 0.22), 0.1, Color(0.45, 0.4, 0.22), 3)
	# 톱이 지나간 자리 (하얀 속살)
	var depth := prog * s * 1.8
	if depth > 2.0:
		d_box(ci, c + Vector2(0, -s * 0.9 + depth / 2.0), Vector2(s * 0.08, depth), 0.0, Color(0.98, 0.98, 0.92), 2)

func draw_saw(ci: CanvasItem, c: Vector2, blade_len: float, in_sync: bool) -> void:
	var blade := Color(0.78, 0.8, 0.84) if not in_sync else Color(0.85, 0.95, 0.85)
	var top := c.y - 10.0
	var pts := PackedVector2Array([Vector2(c.x - blade_len / 2.0, top), Vector2(c.x + blade_len / 2.0, top), Vector2(c.x + blade_len / 2.0, top + 22.0)])
	var teeth := 22
	for i in range(teeth, -1, -1):
		var x := c.x - blade_len / 2.0 + blade_len * i / teeth
		pts.append(Vector2(x, top + (30.0 if i % 2 == 0 else 22.0)))
	d_poly(ci, pts, blade, 3)
	for sx in [-1.0, 1.0]:
		d_box(ci, Vector2(c.x + sx * (blade_len / 2.0 + 16.0), c.y), Vector2(26, 70), 0.0, Color(0.6, 0.4, 0.22), 3)

func draw_ditch(ci: CanvasItem, c: Vector2, s: float, prog: float) -> void:
	var w := s * 2.6
	# 왼쪽 물길, 가운데 흙둑(물꼬), 오른쪽 메마른 논
	d_box(ci, c + Vector2(-w * 0.3, s * 0.2), Vector2(w * 0.5, s * 0.5), 0.0, Color(0.42, 0.66, 0.9), 3)
	var paddy := Color(0.78, 0.68, 0.48).lerp(Color(0.5, 0.72, 0.9), prog)
	d_box(ci, c + Vector2(w * 0.3, s * 0.2), Vector2(w * 0.5, s * 0.7), 0.0, paddy, 3)
	for k in 3:
		for j in 2:
			var p := c + Vector2(w * 0.12 + k * w * 0.12, s * 0.02 + j * s * 0.3)
			d_line(ci, p, p + Vector2(-4, -s * 0.16), Color(0.4, 0.68, 0.3), 4)
			d_line(ci, p, p + Vector2(6, -s * 0.14), Color(0.48, 0.74, 0.32), 4)
	var mound := maxf(0.05, 1.0 - prog)
	d_ell(ci, c + Vector2(0, s * 0.3 - s * 0.25 * mound), s * 0.38, s * 0.5 * mound + 4.0, Color(0.55, 0.4, 0.24))
	if prog > 0.15:
		var flow := minf(1.0, prog * 1.4)
		for k in 4:
			var y := c.y + s * 0.12 + k * s * 0.08
			var ph := fmod(anim_t * 2.0 + k * 0.3, 1.0)
			d_line(ci, Vector2(c.x - s * 0.3 + ph * s * 0.6 * flow, y), Vector2(c.x - s * 0.1 + ph * s * 0.6 * flow, y), Color(0.85, 0.95, 1.0, flow), 4)

func draw_shovel(ci: CanvasItem, tip: Vector2, s: float) -> void:
	d_line(ci, tip + Vector2(0, -s * 0.2), tip + Vector2(s * 0.1, -s * 1.2), Color(0.62, 0.42, 0.24), 9)
	d_box(ci, tip + Vector2(s * 0.1, -s * 1.25), Vector2(s * 0.3, 10), 0.08, Color(0.55, 0.36, 0.2), 3)
	d_poly(ci, PackedVector2Array([tip + Vector2(-s * 0.16, -s * 0.24), tip + Vector2(s * 0.16, -s * 0.2), tip + Vector2(s * 0.1, s * 0.08), tip + Vector2(-s * 0.02, s * 0.14), tip + Vector2(-s * 0.13, s * 0.06)]), Color(0.6, 0.62, 0.66), 3)

func draw_bucket(ci: CanvasItem, c: Vector2, s: float, prog: float) -> void:
	d_rope(ci, c + Vector2(0, -s * 0.9), Vector2(c.x, mg_overlay.size.y * 0.31), Color(0.78, 0.66, 0.42), 7)
	d_line(ci, c + Vector2(-s * 0.55, -s * 0.35), c + Vector2(0, -s * 0.9), Color(0.5, 0.36, 0.2), 5)
	d_line(ci, c + Vector2(s * 0.55, -s * 0.35), c + Vector2(0, -s * 0.9), Color(0.5, 0.36, 0.2), 5)
	var pts := PackedVector2Array([c + Vector2(-s * 0.62, -s * 0.35), c + Vector2(s * 0.62, -s * 0.35), c + Vector2(s * 0.48, s * 0.5), c + Vector2(-s * 0.48, s * 0.5)])
	d_poly(ci, pts, Color(0.66, 0.46, 0.27), 4)
	var lvl := clampf(prog, 0.0, 1.0)
	if lvl > 0.02:
		var y := lerpf(c.y + s * 0.42, c.y - s * 0.28, lvl)
		d_ell(ci, Vector2(c.x, y), s * lerpf(0.5, 0.58, lvl), s * 0.1, Color(0.55, 0.8, 0.98), 0.0, 2.0)
	for k in 3:
		var x := c.x + (k - 1) * s * 0.36
		d_line(ci, Vector2(x, c.y - s * 0.33), Vector2(x * 0.98 + c.x * 0.02, c.y + s * 0.48), Color(0.55, 0.38, 0.22), 2)
	for yy in [-0.12, 0.3]:
		var hw := lerpf(0.62, 0.48, (yy + 0.35) / 0.85)
		d_line(ci, c + Vector2(-s * hw, s * yy), c + Vector2(s * hw, s * yy), Color(0.35, 0.33, 0.3), 6)

func draw_dipper(ci: CanvasItem, c: Vector2, s: float, prog: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		pts.append(c + Vector2(cos(a) * s * 0.75, sin(a) * s * 0.55 - s * 0.1))
	d_poly(ci, pts, Color(0.95, 0.88, 0.62), 4)
	if prog > 0.02:
		var hh := s * 0.32 * clampf(prog, 0.0, 1.0)
		d_ell(ci, c + Vector2(0, -s * 0.1), s * 0.62, hh + 3.0, Color(1, 1, 0.97), 0.0, 2.0)
		for k in 8:
			ci.draw_circle(c + Vector2((k - 3.5) * s * 0.13, -s * 0.1 - hh * 0.5 + (k % 2) * 4.0), 4, Color(0.92, 0.9, 0.82))
	d_ell(ci, c + Vector2(0, -s * 0.1), s * 0.75, s * 0.1, Color(0.85, 0.75, 0.48), 0.0, 3.0)

func draw_drop(ci: CanvasItem, c: Vector2, s: float) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -s * 1.3)])
	for i in 13:
		var a := -0.25 * PI + 1.5 * PI * i / 12.0
		pts.append(c + Vector2(cos(a), sin(a)) * s * 0.75 + Vector2(0, s * 0.15))
	d_poly(ci, pts, Color(0.45, 0.75, 0.98), 3)
	ci.draw_circle(c + Vector2(-s * 0.25, -s * 0.05), s * 0.15, Color(1, 1, 1, 0.8))

func draw_pebble(ci: CanvasItem, c: Vector2, s: float, rot: float) -> void:
	var pts := PackedVector2Array()
	var bumps := [1.0, 0.85, 1.05, 0.9, 1.1, 0.8, 0.95, 1.0]
	for i in 8:
		var a := TAU * i / 8.0 + rot
		pts.append(c + Vector2(cos(a), sin(a) * 0.8) * s * float(bumps[i]))
	d_poly(ci, pts, Color(0.6, 0.6, 0.64), 3)
	ci.draw_circle(c + Vector2(-s * 0.3, -s * 0.25), s * 0.15, Color(1, 1, 1, 0.3))

func draw_rice(ci: CanvasItem, c: Vector2, s: float) -> void:
	for k in 7:
		var a := k * TAU / 7.0
		d_ell(ci, c + Vector2(cos(a), sin(a)) * s * 0.45, s * 0.32, s * 0.2, Color(1, 1, 0.97), a, 2.0)
	d_ell(ci, c, s * 0.4, s * 0.3, Color(1, 1, 0.98), 0.0, 2.0)

func draw_paddle(ci: CanvasItem, c: Vector2, s: float, rot: float) -> void:
	d_line(ci, c, c + Vector2(0, s * 1.4).rotated(rot), Color(0.62, 0.42, 0.24), s * 0.32)
	d_ell(ci, c, s * 0.7, s * 0.85, Color(0.82, 0.62, 0.36), rot)
	ci.draw_circle(c + Vector2(-s * 0.15, -s * 0.2).rotated(rot), s * 0.12, Color(1, 1, 0.97))

# 손가락 위치에 들고 있는 도구
func draw_cursor(ci: CanvasItem) -> void:
	if not (is_instance_valid(mg_a) and mg_a.visible and mg_touch):
		return
	var p := mg_pos
	match art_key():
		"heal":
			d_rope(ci, mg_center() + Vector2(mg_r * 0.1, mg_r * 0.55), p, Color(1, 1, 1), 5)
			d_ell(ci, p, 18, 14, Color(0.95, 0.92, 0.85))
		"straw":
			d_rope(ci, mg_center() + Vector2(0, mg_r * (0.78 - mg_progress * 1.56)), p, Color(0.88, 0.74, 0.4), 10)
			for k in 5:
				d_line(ci, p, p + Vector2(0, -34).rotated(-0.5 + k * 0.25), Color(0.9, 0.78, 0.45), 5)
		"ong":
			d_ell(ci, p, 26, 20, Color(0.66, 0.48, 0.3), 0.3)
			d_ell(ci, p + Vector2(-6, -6), 8, 5, Color(1, 1, 1, 0.3), 0.0, 0.0)

func draw_mg_art() -> void:
	var ci: CanvasItem = mg_art
	var key := art_key()
	var c := mg_center()
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var ouch := mg_warn_time > 0.0
	match key:
		"heal":
			draw_swallow(ci, c, mg_r * pop_scale(mg_big), mg_progress, ouch)
		"straw":
			draw_sandal(ci, c, mg_r * pop_scale(mg_big), mg_progress)
		"ong":
			draw_jar(ci, c, mg_r * pop_scale(mg_big), mg_progress, ouch)
		"saw", "ditch":
			var s := mg_r * pop_scale(mg_big)
			var in_sync := is_instance_valid(mg_b) and mg_b.modulate.r < 0.9
			var tool_x := c.x + (mg_pos.x - w * 0.5) * 0.55
			if key == "saw":
				draw_gourd2d(ci, c, s, mg_cfg.get("color", PAPER), mg_progress)
				draw_saw(ci, Vector2(tool_x, c.y - s * 0.9 + mg_progress * s * 1.8), s * 2.3, in_sync)
			else:
				draw_ditch(ci, c, s, mg_progress)
				draw_shovel(ci, Vector2(tool_x, c.y + s * 0.3), s)
			# 박자 길잡이: 나무 판 위 손잡이 두 개
			var ty := h * 0.78
			d_box(ci, Vector2(w * 0.5, ty), Vector2(w * 0.82, 18), 0.0, Color(0.68, 0.5, 0.3), 3)
			if is_instance_valid(mg_a):
				var gx := node_center(mg_a).x
				d_box(ci, Vector2(gx, ty), Vector2(30, 66), 0.0, Color(0.55, 0.35, 0.18), 4)
				ci.draw_string(font, Vector2(gx - 26, ty - 44), tr("흥부") if key == "saw" else tr("첨지"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.5), INK)
			if mg_touch:
				d_box(ci, Vector2(mg_pos.x, ty), Vector2(30, 66), 0.0, Color(0.6, 0.95, 0.6) if in_sync else Color(0.98, 0.95, 0.85), 4)
		"world":
			draw_world_ui(ci)
		"fish":
			draw_pond_scene(ci)
		"plant":
			draw_plant_scene(ci)
		"snake", "wood", "kim", "sparrow":
			var s := mg_r * 0.8 * pop_scale(mg_big)
			if key == "sparrow":
				draw_rice_field(ci)
				draw_scarecrow2d(ci, c, s * 1.1)
			elif key == "snake":
				draw_nest(ci, c, s)
			elif key == "wood":
				draw_stump(ci, c, s)
			else:
				draw_pumpkin(ci, c, s * 1.1, false, 0.0)
			var life: float = mg_cfg.get("life", 1.5)
			for it in mg_items:
				var b: Control = it[0]
				if not is_instance_valid(b):
					continue
				var p := node_center(b)
				var r := b.size.x * 0.5 * b.scale.x
				var danger := clampf(float(it[1]) / life, 0.0, 1.0)
				if key == "sparrow":
					draw_sparrow2d(ci, p, r * 0.9, danger, sin(anim_t * 20.0) * 0.2 * danger)
				elif key == "snake":
					draw_snake(ci, p, c, r, danger)
				elif key == "wood":
					draw_log(ci, p, r, danger)
				else:
					draw_pumpkin(ci, p, r * 1.15, true, danger)
		"water", "rice":
			for it in mg_items:
				var node: Control = it[0]
				if not is_instance_valid(node):
					continue
				var p := node_center(node)
				var r := node.size.x * 0.5
				if key == "water":
					if it[1]:
						draw_pebble(ci, p, r, p.y * 0.01)
					else:
						draw_drop(ci, p, r)
				else:
					if it[1]:
						draw_paddle(ci, p, r, p.y * 0.02)
					else:
						draw_rice(ci, p, r)
			var bp := Vector2(mg_pos.x, h * 0.78)
			var bs := short_side * 0.11 * pop_scale(mg_a)
			if key == "water":
				draw_bucket(ci, bp, bs, mg_progress)
			else:
				draw_dipper(ci, bp, bs, mg_progress)
	# 효과: 쪼개진 장작, 뽑힌 말뚝, 달아나는 구렁이
	for f in mg_fx:
		var p: Vector2 = f[1]
		var age: float = f[2]
		var a := 1.0 - age / 0.6
		match f[0]:
			"split":
				var r := mg_r * 0.5
				for sx in [-1.0, 1.0]:
					var off := Vector2(sx * age * 260.0, -age * 120.0 + age * age * 500.0)
					var pts := PackedVector2Array()
					for i in 13:
						var an := -PI / 2.0 + PI * i / 12.0
						pts.append(Vector2(cos(an) * sx, sin(an)) * r)
					var rot: float = sx * age * 5.0
					var moved := PackedVector2Array()
					for q in pts:
						moved.append(p + off + q.rotated(rot))
					d_poly(ci, moved, Color(0.9, 0.74, 0.5, a), 3)
			"stake":
				d_box(ci, p + Vector2(age * 80.0, -age * 420.0 + age * age * 300.0), Vector2(mg_r * 0.14, mg_r * 0.6), age * 9.0, Color(0.6, 0.42, 0.24, a), 3)
			"sparrow":
				var sdir: Vector2 = f[3]
				draw_sparrow2d(ci, p + Vector2(sdir.x * 300.0, -420.0) * age, mg_r * 0.3, 0.0, sin(age * 60.0) * 0.9)
			"snake":
				var dir: Vector2 = f[3]
				draw_snake(ci, p + dir * age * 500.0, p + dir * (age * 500.0 + 10.0), mg_r * 0.35, 0.0)
	draw_cursor(ci)

func add_mg_fx(kind: String, at: Vector2) -> void:
	mg_fx.append([kind, at, 0.0, (at - mg_center()).normalized()])

# ---------- 미니게임 공통 ----------
var mg_overlay: ColorRect
var mg_title: Label
var mg_bar: ProgressBar
var mg_info: Label
var mg_stage: Control
var mg_active := false
var mg_type := ""
var mg_cfg: Dictionary = {}
var mg_done := Callable()
var mg_progress := 0.0
var mg_lives := 3
var mg_perfect := true
var mg_count := 0
var mg_timer := 0.0
var mg_touch := false
var mg_started := false
var mg_pos := Vector2.ZERO
var mg_phase := 0.0
var mg_off := 0.0
var mg_frame_angle := 0.0
var mg_speed := 0.0
var mg_last_angle := 0.0
var mg_has_last := false
var mg_warn_time := 0.0
var mg_items: Array = []
var mg_a: Panel
var mg_b: Panel
var mg_c: ColorRect
var mg_r := 100.0
var mg_big: Panel
var mg_step := 0
var mg_trail := 0.0
var mg_dir := 1.0

# ---------- 마을 사람들 (놀부 심술 수습) ----------
var villagers := {
	"dori": {
		"name": tr("돌이"),
		"ask": [[tr("돌이"), tr("으아앙! 놀부 아저씨가 내 엿을 뺏어 먹었어!")], [tr("돌이"), tr("엿 먹고 싶어... 장터 아저씨가 파는데...")]],
		"wait": tr("훌쩍... 엿은 장터 아저씨가 팔아."),
		"done": tr("우와, 엿이다! 고마워! 이제 안 울게."),
	},
	"suni": {
		"name": tr("순이 엄마"),
		"ask": [[tr("순이 엄마"), tr("놀부가 빨랫줄을 끊어 놔서 빨래가 개울가에 다 흩어졌지 뭐니.")], [tr("순이 엄마"), tr("개울 따라 세 장만 찾아 주겠니?")]],
		"wait": tr("빨래는 개울가를 따라 흩어졌단다."),
		"done": tr("아이고, 다 찾아 왔구나! 고맙다."),
	},
	"kim": {
		"name": tr("김 서방"),
		"ask": [[tr("김 서방"), tr("놀부가 다 익은 호박마다 말뚝을 박아 놨지 뭐냐!")], [tr("김 서방"), tr("말뚝이 보이면 재빨리 눌러서 뽑아 다오.")]],
		"fail": tr("말뚝이 너무 깊이 들어갔구나. 다시 해 보자."),
		"done": tr("호박이 살았다! 고맙다, 얘야."),
		"game": "tap",
		"cfg": {"title": tr("호박에 박힌 말뚝을\n사라지기 전에 눌러 뽑아요"), "goal": 8, "interval": 0.9, "life": 1.9, "target": tr("말뚝"), "center": tr("호박"), "color": Color(0.95, 0.6, 0.2), "art": "world", "world": true, "scene": "kim"},
	},
	"ong": {
		"name": tr("옹기 할멈"),
		"ask": [[tr("옹기 할멈"), tr("놀부가 지나가다 장독을 발로 차서 금이 갔단다.")], [tr("옹기 할멈"), tr("진흙을 살살 돌려 발라 주겠니? 세게 하면 또 깨진단다.")]],
		"fail": tr("에구, 금이 더 갔구나. 다시 살살 해 보자."),
		"done": tr("감쪽같구나! 장맛을 지켰다."),
		"game": "circle",
		"cfg": {"title": tr("깨진 장독 둘레에\n진흙을 살살 돌려 발라요"), "label": tr("장독"), "turns": 5.0, "max_speed": 10.0, "warn": tr("너무 세게 바르면 깨져요!"), "color": Color(0.5, 0.33, 0.2), "art": "world", "world": true, "scene": "ong", "trail": Color(0.66, 0.48, 0.3)},
	},
	"park": {
		"name": tr("박 첨지"),
		"ask": [[tr("박 첨지"), tr("놀부가 제 논에만 물을 대려고 우리 물꼬를 막아 버렸어!")], [tr("박 첨지"), tr("나랑 박자 맞춰 삽질 좀 해 다오.")]],
		"fail": tr("박자가 안 맞아 삽이 엇나갔구나. 다시 해 보자."),
		"done": tr("물이 콸콸 들어온다! 올해 농사는 살았다."),
		"game": "follow",
		"cfg": {"art": "world", "world": true, "scene": "ditch", "title": tr("박 첨지와 박자 맞춰 삽질!\n아래 손잡이를 좌우로 따라가세요"), "slow": 2.0, "tol": 0.4, "goal": 5.0, "patience": 4.0, "color": Color(0.4, 0.6, 0.85)},
	},
}


# ---------- 시작 ----------

# ---------- 언어 (한국어 / English) ----------
# 브라우저나 기기 언어가 한국어면 한국어, 그 밖은 영어로 시작해요. 설정에서 바꾸면 user://lang.cfg 에 남아요.
const LANG_PATH := "user://lang.cfg"

func lang() -> String:
	var cf := ConfigFile.new()
	if cf.load(LANG_PATH) == OK:
		var l: String = cf.get_value("lang", "code", "")
		if l != "":
			return l
	var sys := OS.get_locale_language()
	if OS.has_feature("web"):
		var nl = JavaScriptBridge.eval("(navigator.languages && navigator.languages[0]) || navigator.language || ''", true)
		if nl is String and nl != "":
			sys = nl.substr(0, 2).to_lower()
	return "ko" if sys == "ko" else "en"

func ensure_lang() -> void:
	if Engine.has_meta("jr_lang_ready"):
		return
	Engine.set_meta("jr_lang_ready", true)
	var t := Translation.new()
	t.locale = "en"
	var en: Dictionary = preload("res://lang_en.gd").EN
	for k in en:
		t.add_message(k, en[k])
	TranslationServer.add_translation(t)
	TranslationServer.set_locale(lang())

func set_lang(l: String) -> void:
	var cf := ConfigFile.new()
	cf.set_value("lang", "code", l)
	cf.save(LANG_PATH)
	TranslationServer.set_locale(l)
	leaving_scene = true
	get_tree().reload_current_scene()

# 표 안의 글자만 지금 언어로 바꾼 사본 (id 같은 키는 그대로)
func trd(v: Variant) -> Variant:
	ensure_lang()
	if v is String:
		return TranslationServer.translate(v) if v != "" else v
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = trd(v[k])
		return d
	if v is Array:
		var a := []
		for x in v:
			a.append(trd(x))
		return a
	return v

func _ready() -> void:
	ensure_lang()
	# 어떤 폰에서도 글자와 버튼이 같은 비율로 보이도록 화면 기준을 고정해요
	var window := get_tree().root
	window.content_scale_size = Vector2i(720, 1280)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	short_side = 720.0
	font_size = int(short_side / TEXT_DIVIDER)
	drag_range = short_side / 6.0
	mg_r = short_side * 0.2
	rng.seed = 7
	# 동화책 느낌의 둥글둥글한 글꼴(주아체)을 코드 안에 넣어 두었어요 (아래 FONT_B64)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Apple SD Gothic Neo", "sans-serif"])
	var ff := FontFile.new()
	ff.data = Marshalls.base64_to_raw(FONT_B64).decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	ff.fallbacks = [sf]
	font = ff

	ENDINGS = {}
	for t in ENDINGS_KO:
		var arr := []
		for e in ENDINGS_KO[t]:
			arr.append([e[0], tr(e[1]), tr(e[2]), tr(e[3])])
		ENDINGS[t] = arr
	migrate_save()
	load_controls()
	# 마지막으로 있던 장이 다른 장이면 그리로 바로 가요 (처음 켤 때 1장 화면이 열리므로)
	var want := saved_chapter()
	if want != "" and want != chapter_id() and CHAPTER_SCENES.has(want) and chapter_id() != "":
		leaving_scene = true
		get_tree().change_scene_to_file.call_deferred(CHAPTER_SCENES[want])
		return
	load_world()
	make_sounds()
	build_chapter()
	start_weather()
	apply_ground_splat()
	apply_distance_culling(self)
	if light_mode:
		# 3D 화면은 조금 낮은 해상도로 그리고, 글자와 버튼은 그대로 또렷하게
		get_viewport().scaling_3d_scale = 0.7
	make_player()
	make_ui()
	make_book_ui()
	make_settings_ui()
	make_walk_hint()
	apply_hand()
	after_ui()
	make_game_ui()
	make_fx_ui()
	card_overlay = make_overlay(1.0)
	card_overlay.gui_input.connect(on_card_input)
	card_label = add_label(card_overlay, "", 0.92, 0.13, 0.26, 0.87, 0.74)
	resumed = restore_progress()
	var from := take_entry()
	if from != "":
		arrive_from(from)
	update_quest_text()

	cam = Camera3D.new()
	cam.fov = 64.0
	add_child(cam)
	cam.make_current()
	make_card_scroll()
	make_hero_choice_ui()
	if not hero_chosen and chapter_id() != "":
		# 처음 켰을 때만: 함께 떠날 주인공을 먼저 골라요
		open_hero_choice(start_chapter)
	else:
		start_chapter()

# ---------- 3D 부품 ----------

func make_color(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func add_box(parent: Node3D, c: Color, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = make_color(c)
	mi.position = pos
	if maxf(size.x, size.z) > 30.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func add_ball(parent: Node3D, c: Color, radius: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	mi.mesh = sphere
	mi.material_override = make_color(c)
	mi.position = pos
	parent.add_child(mi)
	return mi

func add_capsule(parent: Node3D, c: Color, solid: bool) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	body.mesh = CapsuleMesh.new()
	body.material_override = make_color(c)
	body.position.y = 1.0
	parent.add_child(body)
	if solid:
		var col := CollisionShape3D.new()
		col.shape = CapsuleShape3D.new()
		col.position.y = 1.0
		parent.add_child(col)
	return body

func add_tag(parent: Node3D, text: String, height: float) -> void:
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 96
	tag.position.y = height
	parent.add_child(tag)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font = font

# 부딪히는 상자. c 의 투명도가 0 이면 보이지 않는 벽
func add_solid(pos: Vector3, size: Vector3, c: Color) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	if c.a > 0.0:
		add_box(body, c, size, Vector3.ZERO)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	return col

func add_thing(node: Node3D, kind: String, id: String) -> void:
	things.append({"node": node, "kind": kind, "id": id})

func make_spot(pos: Vector3, kind: String, id: String, label: String, shown: bool) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	if label != "":
		add_tag(n, label, 1.8)
	n.visible = shown
	add_thing(n, kind, id)
	return n

# 둥근 지붕(반구). 가로·높이·세로 크기를 따로 정해요
func add_dome(parent: Node3D, c: Color, rx: float, ry: float, rz: float, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 1.0
	sp.is_hemisphere = true
	sp.radial_segments = 24
	sp.rings = 10
	mi.mesh = sp
	mi.material_override = make_color(c)
	mi.position = pos
	mi.scale = Vector3(rx, ry, rz)
	parent.add_child(mi)

# 납작한 원기둥(처마 두께, 돌단 등)
func add_disc(parent: Node3D, c: Color, rx: float, h: float, rz: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.0
	cy.bottom_radius = 1.0
	cy.height = h
	cy.radial_segments = 24
	mi.mesh = cy
	mi.material_override = make_color(c)
	mi.position = pos
	mi.scale = Vector3(rx, 1.0, rz)
	parent.add_child(mi)
	return mi

# 새끼줄 띠(얇은 고리)
func add_ring(parent: Node3D, c: Color, rx: float, rz: float, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.97
	t.outer_radius = 1.03
	t.rings = 24
	t.ring_segments = 8
	mi.mesh = t
	mi.material_override = make_color(c)
	mi.position = pos
	mi.scale = Vector3(rx, 3.0, rz)
	parent.add_child(mi)

func add_lantern(parent: Node3D, pos: Vector3) -> void:
	add_box(parent, Color(0.3, 0.2, 0.12), Vector3(0.28, 0.06, 0.28), pos + Vector3(0, 0.28, 0))
	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.55
	mi.mesh = sp
	var mat := make_color(Color(1.0, 0.95, 0.75))
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.5)
	mat.emission_energy_multiplier = 0.6
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	lantern_mats.append([mat, pos.x * 1.7 + pos.z])

# 문살 있는 한지 문 한 짝
func add_door(parent: Node3D, pos: Vector3, w: float, h: float) -> void:
	var wood := Color(0.5, 0.33, 0.2)
	add_box(parent, wood, Vector3(w, h, 0.1), pos)
	add_box(parent, Color(0.97, 0.93, 0.8), Vector3(w - 0.16, h - 0.16, 0.14), pos)
	add_box(parent, wood, Vector3(0.06, h - 0.16, 0.18), pos)
	add_box(parent, wood, Vector3(w - 0.16, 0.06, 0.18), pos + Vector3(0, h * 0.18, 0))
	add_box(parent, wood, Vector3(w - 0.16, 0.06, 0.18), pos + Vector3(0, -h * 0.18, 0))

# ---------- 고운 질감: 코드로 직접 그린 그림들 ----------
# 한옥. style: "thatch" 초가집 / "tile" 기와집. 앞쪽은 +z 방향

func tex_from(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# 0~1 사이 값이 부드럽게 오르내리는 줄 (짚결, 나뭇결에 써요)
func rand_row(r: RandomNumberGenerator, n: int, passes: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		a[i] = r.randf()
	for p in passes:
		var b := a.duplicate()
		for i in n:
			a[i] = (b[(i + n - 1) % n] + b[i] * 2.0 + b[(i + 1) % n]) * 0.25
	var lo := 1.0
	var hi := 0.0
	for v in a:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	for i in n:
		a[i] = (a[i] - lo) / maxf(hi - lo, 0.001)
	return a

# 초가지붕 짚: 결이 아래로 흐르고, 층층이 덮인 그늘이 있어요
func make_thatch_tex() -> ImageTexture:
	var n := 256
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var fine := rand_row(r, n, 0)
	var mid := rand_row(r, n, 2)
	var coarse := rand_row(r, n, 8)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var dark := Color(0.58, 0.41, 0.18)
	var light := Color(1.0, 0.87, 0.5)
	for y in n:
		var band := fposmod(float(y), 64.0) / 64.0
		var shade := 0.86 + 0.14 * smoothstep(0.0, 0.25, band)
		var shift := int(y / 64) * 53 + int(sin(y * 0.11) * 2.0) + n * 4
		for x in n:
			var xi := (x + shift) % n
			var s := fine[xi] * 0.35 + mid[xi] * 0.4 + coarse[xi] * 0.25
			var c := dark.lerp(light, s)
			img.set_pixel(x, y, Color(c.r * shade, c.g * shade, c.b * shade))
	return tex_from(img)

# 기와: 둥근 수키와 줄 + 한 장 한 장 끝의 그늘
func make_tile_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		var row := fposmod(float(y), 32.0) / 32.0
		var edge := 0.6 + 0.4 * smoothstep(0.0, 0.2, row)
		for x in n:
			var ux := fposmod(float(x), 32.0) / 32.0
			var ridge := 0.5 + 0.5 * pow(sin(ux * PI), 0.7)
			var v := ridge * edge
			img.set_pixel(x, y, Color(v, v, v * 1.02))
	return tex_from(img)

# 나뭇결 (세로 결). plank_every > 0 이면 마루 널빤지 이음매가 생겨요
func make_wood_tex(seed_v: int, plank_every: int) -> ImageTexture:
	var n := 128
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var grain := rand_row(r, n, 1)
	var wave := rand_row(r, n, 5)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var wob := int(sin(y * 0.05 + wave[x] * 6.0) * 3.0)
			var g := grain[(x + wob + n) % n]
			var v := 0.76 + 0.24 * g
			if plank_every > 0:
				var px := x % plank_every
				if px < 2:
					v *= 0.55
				elif px < 4:
					v *= 1.08
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.93))
	return tex_from(img)

# 문살과 창호지 (아래쪽은 나무 판)
func make_lattice_tex() -> ImageTexture:
	var w := 128
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var paper := Color(0.98, 0.95, 0.86)
	var wood := Color(0.47, 0.3, 0.17)
	var panel_top := int(h * 0.8)
	for y in h:
		for x in w:
			var c := paper
			var frame := x < 7 or x >= w - 7 or y < 7 or y >= h - 7
			if frame or y >= panel_top:
				c = wood
				if y >= panel_top and not frame and (y == panel_top + 3 or x == w / 2):
					c = wood.darkened(0.3)
			elif (x - 7) % 15 < 2 or (y - 7) % 15 < 2:
				c = wood.lightened(0.08)
			else:
				var k := 0.96 + 0.04 * sin(x * 0.9 + y * 0.37)
				c = Color(paper.r * k, paper.g * k, paper.b * k)
			img.set_pixel(x, y, c)
	return tex_from(img)

# 대나무 바구니 엮음
func make_weave_tex() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var horiz := ((x / 8) + (y / 8)) % 2 == 0
			var t := fposmod(float(y if horiz else x), 8.0) / 8.0
			var v := 0.62 + 0.38 * sin(t * PI)
			img.set_pixel(x, y, Color(0.88 * v, 0.7 * v, 0.42 * v))
	return tex_from(img)

var stone_mat: StandardMaterial3D
var stone_blob_mat: StandardMaterial3D
var thatch_blob_mat: StandardMaterial3D
var thatch_dark_mat: StandardMaterial3D
var wood_mat: StandardMaterial3D
var dark_wood_mat: StandardMaterial3D
var plank_mat: StandardMaterial3D
var lattice_mat: StandardMaterial3D
var basket_mat: StandardMaterial3D
var thatch_tex: ImageTexture
var thatch_img: Texture2D
var tile_tex: ImageTexture
var plaster_tex: Texture2D
var house_rects: Array = []

# 블렌더/파이썬으로 미리 그려 둔 질감이 있으면 그걸 쓰고, 없으면 코드로 그려요
func tex_or(name: String, fallback: Texture2D) -> Texture2D:
	var path := "res://textures/%s.png" % name
	if ResourceLoader.exists(path):
		return load(path)
	return fallback

func make_village_materials() -> void:
	var stone_tex: Texture2D = tex_or("stone", make_noise_tex(Color(0.62, 0.62, 0.62), Color(1.0, 1.0, 1.0), 0.09, 17))
	stone_mat = make_tex_material(Color(0.86, 0.84, 0.8), stone_tex, 0.6)
	stone_blob_mat = make_tex_material(Color(1.0, 1.0, 1.0), stone_tex, 0.9)
	stone_blob_mat.vertex_color_use_as_albedo = true
	thatch_tex = make_thatch_tex()
	thatch_img = tex_or("thatch", thatch_tex)
	thatch_blob_mat = make_tex_material(Color(1, 1, 1), thatch_tex, 0.7)
	thatch_blob_mat.vertex_color_use_as_albedo = true
	thatch_dark_mat = make_tex_material(Color(0.8, 0.72, 0.6), thatch_img, 0.8)
	var wtex: Texture2D = tex_or("wood", make_wood_tex(41, 0))
	wood_mat = make_tex_material(Color(0.78, 0.55, 0.36), wtex, 0.7)
	dark_wood_mat = make_tex_material(Color(0.52, 0.35, 0.22), wtex, 0.7)
	plank_mat = make_tex_material(Color(0.95, 0.72, 0.5), tex_or("plank", make_wood_tex(43, 32)), 0.45)
	tile_tex = make_tile_tex()
	lattice_mat = StandardMaterial3D.new()
	lattice_mat.albedo_texture = make_lattice_tex()
	lattice_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lattice_mat.roughness = 1.0
	basket_mat = make_tex_material(Color(1, 1, 1), make_weave_tex(), 2.2)
	plaster_tex = tex_or("plaster", make_noise_tex(Color(0.88, 0.86, 0.82), Color(1, 1, 1), 0.035, 23))
	load_rocks()

func plaster_mat(c: Color) -> StandardMaterial3D:
	return make_tex_material(c, plaster_tex, 0.5)

func glossy_mat(c: Color) -> StandardMaterial3D:
	var m := make_color(c)
	m.roughness = 0.34
	m.metallic_specular = 0.45
	return m

func add_mbox(parent: Node3D, mat: Material, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := add_box(parent, Color.WHITE, size, pos)
	mi.material_override = mat
	return mi

func add_mcyl(parent: Node3D, mat: Material, top_r: float, bottom_r: float, h: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = top_r
	cy.bottom_radius = bottom_r
	cy.height = h
	cy.radial_segments = 16
	mi.mesh = cy
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

# 두 점을 잇는 막대 (밧줄, 지붕 마루 등)
func add_beam(parent: Node3D, mat: Material, a: Vector3, b: Vector3, w: float, h: float) -> MeshInstance3D:
	var mi := add_mbox(parent, mat, Vector3(w, h, a.distance_to(b)), (a + b) / 2.0)
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up)
	return mi

func mesh_tri(st: SurfaceTool, pts: Array) -> void:
	for p in pts:
		st.set_uv(p[1])
		st.add_vertex(p[0])

# 초가지붕: 둥글게 부푼 짚더미 모양 + 두툼한 처마
func build_thatch_roof(rx: float, rz: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na := 56
	var nt := 16
	var urep := maxf(2.0, roundf((rx + rz) * 1.15))
	var vrep := (maxf(rx, rz) + h) / 2.2
	var rows := []
	for it in nt + 3:
		var row := []
		for ia in na + 1:
			var th := TAU * ia / na
			var c := cos(th)
			var s := sin(th)
			var bx := rx * signf(c) * pow(absf(c), 0.6)
			var bz := rz * signf(s) * pow(absf(s), 0.6)
			var p := Vector3.ZERO
			var v := 0.0
			if it <= nt:
				var t := float(it) / nt
				p = Vector3(bx * t, h * pow(cos(t * PI * 0.5), 0.62), bz * t)
				v = t * vrep
			elif it == nt + 1:
				p = Vector3(bx * 1.02, -0.14, bz * 1.02)
				v = vrep + 0.06
			else:
				p = Vector3(bx * 0.96, -0.28, bz * 0.96)
				v = vrep + 0.12
			row.append([p, Vector2(float(ia) / na * urep, v)])
		rows.append(row)
	for it in rows.size() - 1:
		for ia in na:
			var a: Array = rows[it][ia]
			var b: Array = rows[it][ia + 1]
			var c2: Array = rows[it + 1][ia]
			var d: Array = rows[it + 1][ia + 1]
			mesh_tri(st, [a, b, c2])
			mesh_tri(st, [b, d, c2])
	st.index()
	st.generate_normals()
	return st.commit()

# 기와지붕 높이: 가운데 용마루에서 오목하게 내려가고, 네 귀퉁이 처마가 하늘로 들려요
func tile_roof_y(x: float, z: float, rxx: float, rz: float, ridge: float, h: float, lift: float) -> float:
	var ax := absf(x)
	var dz := absf(z) / rz
	var dx := clampf((ax - ridge) / (rxx - ridge), 0.0, 1.0)
	var d := maxf(dz, dx)
	var y := h * pow(1.0 - d, 1.55)
	y += lift * pow((ax / rxx) * dz, 2.0)
	y += lift * 0.35 * pow(ax / rxx, 4.0) * d
	return y

func build_tile_roof(rx: float, rz: float, h: float, lift: float, edge_mat: Material) -> Dictionary:
	var nz := 12
	var step := rz / nz
	var nxh := int(ceil(rx / step))
	var rxx := nxh * step
	var ridge := maxf(rxx - rz, step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for iz in range(-nz, nz + 1):
		var row := []
		for ix in range(-nxh, nxh + 1):
			var x := ix * step
			var z := iz * step
			var dz := absf(z) / rz
			var dx := clampf((absf(x) - ridge) / (rxx - ridge), 0.0, 1.0)
			var y := tile_roof_y(x, z, rxx, rz, ridge, h, lift)
			var uv := Vector2(x / 1.4, (1.0 - dz) * rz / 1.6)
			if dx > dz:
				uv = Vector2(z / 1.4, (1.0 - dx) * (rxx - ridge) / 1.6)
			row.append([Vector3(x, y, z), uv])
		rows.append(row)
	for iz in rows.size() - 1:
		for ix in rows[0].size() - 1:
			var a: Array = rows[iz][ix]
			var b: Array = rows[iz][ix + 1]
			var c: Array = rows[iz + 1][ix]
			var d: Array = rows[iz + 1][ix + 1]
			mesh_tri(st, [a, b, c])
			mesh_tri(st, [b, d, c])
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	# 처마 두께 (가장자리를 아래로 내린 띠)
	var edge := []
	var nx: int = rows[0].size()
	for ix in nx:
		edge.append(rows[0][ix][0])
	for iz in range(1, rows.size()):
		edge.append(rows[iz][nx - 1][0])
	for ix in range(nx - 2, -1, -1):
		edge.append(rows[rows.size() - 1][ix][0])
	for iz in range(rows.size() - 2, -1, -1):
		edge.append(rows[iz][0][0])
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in edge.size() - 1:
		var p0: Vector3 = edge[i]
		var p1: Vector3 = edge[i + 1]
		var down := Vector3(0, -0.26, 0)
		mesh_tri(st2, [[p0, Vector2.ZERO], [p1, Vector2.ZERO], [p0 + down, Vector2.ZERO]])
		mesh_tri(st2, [[p1, Vector2.ZERO], [p1 + down, Vector2.ZERO], [p0 + down, Vector2.ZERO]])
	st2.generate_normals()
	st2.commit(mesh)
	mesh.surface_set_material(1, edge_mat)
	return {"mesh": mesh, "rxx": rxx, "ridge": ridge}

func add_lattice(parent: Node3D, pos: Vector3, w: float, h: float, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	q.mesh = qm
	q.material_override = lattice_mat
	q.position.z = 0.02
	root.add_child(q)
	var f := 0.09
	add_mbox(root, dark_wood_mat, Vector3(w + f * 2.0, f, 0.1), Vector3(0, h / 2.0 + f / 2.0, 0))
	add_mbox(root, dark_wood_mat, Vector3(w + f * 2.0, f, 0.1), Vector3(0, -h / 2.0 - f / 2.0, 0))
	add_mbox(root, dark_wood_mat, Vector3(f, h, 0.1), Vector3(w / 2.0 + f / 2.0, 0, 0))
	add_mbox(root, dark_wood_mat, Vector3(f, h, 0.1), Vector3(-w / 2.0 - f / 2.0, 0, 0))

# 블렌더로 만든 초가집 모델 (models/choga.glb). 없으면 코드로 그린 집을 써요
var choga_scene: PackedScene = null
var choga_tried := false

func thatch_roof_mat(roof: Color) -> StandardMaterial3D:
	var tm := StandardMaterial3D.new()
	tm.albedo_texture = thatch_img
	tm.albedo_color = Color(1, 1, 1).lerp(roof * 1.25, 0.12)
	tm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.roughness = 1.0
	return tm

var house_scenes := {}
var house_ao_cache := {}
var endgrain_cache: StandardMaterial3D

# 나이테가 보이는 나무 단면 (UV로 붙여요)
func endgrain_mat() -> StandardMaterial3D:
	if endgrain_cache == null:
		endgrain_cache = StandardMaterial3D.new()
		endgrain_cache.albedo_texture = tex_or("endgrain", null)
		endgrain_cache.albedo_color = Color(1.0, 0.95, 0.88)
		endgrain_cache.roughness = 0.95
	return endgrain_cache

# 블렌더로 만든 소품 하나를 놓아요 (재질 이름에 맞춰 게임 재질을 입혀요)
func place_prop(parent: Node3D, file: String, pos: Vector3, s: float = 1.0, c: Color = Color(0.45, 0.27, 0.16), rot_y: float = 0.0) -> bool:
	if not ResourceLoader.exists("res://models/%s.glb" % file):
		return false
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)
	return make_choga_from_model(holder, Vector3(s, s, s), c, Color(0.8, 0.66, 0.3), file, Vector3(1, 1, 1))

func make_choga_from_model(house: Node3D, size: Vector3, wall: Color, roof: Color, file: String = "choga", base: Vector3 = Vector3(4.5, 2.8, 3.5)) -> bool:
	if not house_scenes.has(file):
		house_scenes[file] = null
		if ResourceLoader.exists("res://models/%s.glb" % file):
			house_scenes[file] = load("res://models/%s.glb" % file)
	if house_scenes[file] == null:
		return false
	var inst := (house_scenes[file] as PackedScene).instantiate() as Node3D
	inst.scale = Vector3(size.x / base.x, size.y / base.y, size.z / base.z)
	house.add_child(inst)
	var paper := make_color(Color(0.98, 0.95, 0.86))
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.95, 0.8)
	paper.emission_energy_multiplier = 0.12
	var tile_base := make_color(roof.darkened(0.25))
	tile_base.cull_mode = BaseMaterial3D.CULL_DISABLED
	var map := {
		"Thatch": thatch_roof_mat(roof), "ThatchDark": thatch_dark_mat, "Plaster": plaster_mat(wall),
		"Wood": wood_mat, "DarkWood": dark_wood_mat, "Plank": plank_mat, "Stone": stone_mat, "Paper": paper,
		"Rope": make_color(Color(0.5, 0.37, 0.2)), "Clay": make_tex_material(Color(0.66, 0.52, 0.38), plaster_tex, 0.6),
		"Straw": make_tex_material(Color(1.0, 0.94, 0.82), thatch_img, 1.0),
		"Tile": glossy_mat(Color(minf(roof.r * 1.35, 1.0), minf(roof.g * 1.35, 1.0), minf(roof.b * 1.35, 1.0))),
		"TileBase": tile_base, "Lime": make_color(Color(0.95, 0.94, 0.9)),
		"Paint": make_color(Color(0.32, 0.58, 0.48)), "PaintRed": make_color(Color(0.72, 0.28, 0.22)),
		"PaintBlack": make_color(Color(0.1, 0.09, 0.09)), "Bark": dark_wood_mat,
		"Onggi": glossy_mat(wall), "OnggiDark": glossy_mat(wall.darkened(0.3)),
		"Iron": make_color(Color(0.48, 0.5, 0.54)), "EndGrain": endgrain_mat(),
	}
	var hanji: Texture2D = tex_or("hanji", null)
	if hanji != null:
		paper.albedo_texture = hanji
		paper.uv1_triplanar = true
		paper.uv1_world_triplanar = true
		paper.uv1_scale = Vector3(1.5, 1.5, 1.5)
	var mottle: Texture2D = tex_or("tile_mottle", null)
	if mottle != null:
		var tile_m: StandardMaterial3D = map["Tile"]
		tile_m.albedo_texture = mottle
		tile_m.uv1_triplanar = true
		tile_m.uv1_world_triplanar = true
		tile_m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	# 블렌더에서 구운 그늘(꼭짓점 색)을 곱해 줘요
	if not house_ao_cache.has(file):
		house_ao_cache[file] = {}
	var cache: Dictionary = house_ao_cache[file]
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var has_ao := false
		for i in mi.mesh.get_surface_count():
			var arrays: int = mi.mesh.surface_get_format(i)
			if arrays & Mesh.ARRAY_FORMAT_COLOR:
				has_ao = true
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var key := m.resource_name if m != null else ""
			if map.has(key):
				var use: Material = map[key]
				if has_ao and use is StandardMaterial3D:
					var ck := "%s|%d" % [key, (use as Object).get_instance_id()]
					if not cache.has(ck):
						var dup := (use as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.vertex_color_use_as_albedo = true
						cache[ck] = dup
					use = cache[ck]
				mi.set_surface_override_material(i, use)
	return true

# 가난한 흥부네 초가: 바랜 나무, 기운 창호지, 금 간 벽, 군데군데 삭은 지붕, 받침대로 버틴 처마
func make_hut_shabby(house: Node3D) -> void:
	var weather := Color(0.8, 0.76, 0.7)
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		m3.rotation.z = 0.022
		m3.rotation.x = -0.012
		for i in m3.mesh.get_surface_count():
			var cur := m3.get_surface_override_material(i)
			if cur is StandardMaterial3D:
				var d := (cur as StandardMaterial3D).duplicate() as StandardMaterial3D
				var key := ""
				var base_m := m3.mesh.surface_get_material(i)
				if base_m != null:
					key = base_m.resource_name
				var tint := weather
				if key == "Paper":
					tint = Color(0.92, 0.86, 0.7)
					d.emission_energy_multiplier = 0.03
				# 볕과 비에 바래서 잿빛이 도는 나무와 짚
				var greys := {"Wood": Color(0.5, 0.43, 0.37), "DarkWood": Color(0.36, 0.31, 0.27), "Plank": Color(0.56, 0.49, 0.42),
					"Thatch": Color(0.64, 0.6, 0.56), "ThatchDark": Color(0.5, 0.46, 0.42), "Straw": Color(0.66, 0.6, 0.54)}
				if greys.has(key):
					d.albedo_color = greys[key]
				else:
					d.albedo_color = d.albedo_color * tint
				m3.set_surface_override_material(i, d)
	var dirt := Color(0.36, 0.3, 0.24)
	# 창호지 기운 자국과 구멍
	for pt in [[Vector2(-1.45, 1.55), Vector2(0.26, 0.2), Color(0.74, 0.64, 0.45)], [Vector2(-0.95, 0.95), Vector2(0.2, 0.24), Color(0.8, 0.72, 0.54)],
			[Vector2(0.75, 1.7), Vector2(0.3, 0.18), Color(0.72, 0.62, 0.44)], [Vector2(1.15, 1.05), Vector2(0.18, 0.2), Color(0.78, 0.7, 0.52)],
			[Vector2(-1.15, 1.85), Vector2(0.09, 0.07), Color(0.18, 0.14, 0.1)], [Vector2(0.95, 0.75), Vector2(0.07, 0.1), Color(0.18, 0.14, 0.1)]]:
		var v: Vector2 = pt[0]
		var sz: Vector2 = pt[1]
		add_box(house, pt[2], Vector3(sz.x, sz.y, 0.012), Vector3(v.x, v.y, 1.8))
	# 벽의 금 (지그재그)
	for crack in [[Vector3(-0.05, 2.3, 1.76), [Vector2(0.06, -0.25), Vector2(-0.08, -0.22), Vector2(0.05, -0.3)]],
			[Vector3(1.95, 1.9, 1.76), [Vector2(-0.1, -0.2), Vector2(0.07, -0.28), Vector2(-0.05, -0.2), Vector2(0.06, -0.25)]],
			[Vector3(2.25, 2.2, 0.9), [Vector2(-0.12, -0.24), Vector2(0.1, -0.3), Vector2(-0.08, -0.26)]],
			[Vector3(2.25, 1.3, -0.6), [Vector2(0.15, -0.22), Vector2(-0.1, -0.2)]]]:
		var at: Vector3 = crack[0]
		var side_wall := at.x > 2.2
		for seg in crack[1]:
			var dv: Vector2 = seg
			var to := at + (Vector3(0, dv.y, dv.x) if side_wall else Vector3(dv.x, dv.y, 0))
			add_beam(house, make_color(Color(0.3, 0.25, 0.2)), at, to, 0.018, 0.018)
			at = to
	# 흙으로 덕지덕지 메운 벽
	# (2026-12-02) 공을 납작하게 붙이던 것을 흙손으로 펴 바른 흙 반죽 자국으로
	for pt in [[Vector3(1.55, 0.75, 1.76), 0.0, Vector3(1.3, 0.66, 1.0)], [Vector3(2.26, 0.9, 0.2), PI / 2.0, Vector3(1.6, 0.85, 1.0)], [Vector3(-2.25, 1.4, 0.6), -PI / 2.0, Vector3(1.3, 0.72, 1.0)]]:
		var pm := kit_instance(house, clay_patch_mesh(), pt[0])
		pm.rotation.y = pt[1]
		pm.scale = pt[2]
	# 처마가 내려앉아 막대기로 받쳐 놨어요
	var pole_mat := make_color(Color(0.45, 0.36, 0.26))
	add_beam(house, pole_mat, Vector3(2.95, 0.0, 2.55), Vector3(2.85, 2.5, 2.45), 0.08, 0.08)
	add_beam(house, make_color(Color(0.55, 0.45, 0.3)), Vector3(2.78, 1.5, 2.43), Vector3(2.98, 1.62, 2.55), 0.04, 0.1)
	add_beam(house, pole_mat, Vector3(-3.0, 0.0, 2.5), Vector3(-2.9, 2.45, 2.42), 0.07, 0.07)
	# 깨진 독과 낡은 지게
	var jar := Node3D.new()
	jar.position = Vector3(-2.75, 0, 1.2)
	house.add_child(jar)
	# 옆으로 쓰러져 금 간 옹기 (물독과 같은 모양을 작게) + 깨진 조각
	var jm := kit_instance(jar, water_jar_mesh(), Vector3(0.0, 0.2, 0.0))
	jm.scale = Vector3.ONE * 0.55
	jm.rotation = Vector3(0, 0.5, PI / 2.0 - 0.12)
	var jg := kit_material().duplicate() as StandardMaterial3D
	jg.roughness = 0.3
	jm.material_override = jg
	add_beam(jar, make_color(Color(0.14, 0.1, 0.08)), Vector3(0.02, 0.36, 0.12), Vector3(0.1, 0.3, 0.2), 0.012, 0.012)
	add_beam(jar, make_color(Color(0.14, 0.1, 0.08)), Vector3(0.1, 0.3, 0.2), Vector3(0.05, 0.22, 0.26), 0.012, 0.012)
	var shard := add_mbox(jar, glossy_mat(Color(0.36, 0.2, 0.12)), Vector3(0.18, 0.025, 0.12), Vector3(0.42, 0.015, 0.2))
	shard.rotation = Vector3(0.1, 0.6, 0.15)

func make_house(pos: Vector3, size: Vector3, wall: Color, roof: Color, style: String = "thatch") -> Node3D:
	var house := StaticBody3D.new()
	house.position = pos
	add_child(house)
	house_rects.append(Rect2(pos.x - size.x / 2.0 - 0.7, pos.z - size.z / 2.0 - 0.7, size.x + 1.4, size.z + 2.6))
	var modeled := false
	if style == "thatch":
		modeled = make_choga_from_model(house, size, wall, roof)
	else:
		modeled = make_choga_from_model(house, size, wall, roof, "giwa", Vector3(9, 4, 6))
	if modeled:
		var mcol := CollisionShape3D.new()
		var mshape := BoxShape3D.new()
		mshape.size = size
		mcol.shape = mshape
		mcol.position.y = size.y / 2.0
		house.add_child(mcol)
		return house
	var r := RandomNumberGenerator.new()
	r.seed = int(pos.x * 13.0 + pos.z * 7.0 + size.x)
	var base_h := 0.32
	var body_h := size.y - base_h
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	# 돌 기단 + 앞쪽 둥근 돌
	add_mbox(house, stone_mat, Vector3(size.x + 0.5, base_h, size.z + 0.5), Vector3(0, base_h / 2.0, 0))
	var rim := []
	var x := -hx - 0.25
	while x < hx + 0.2:
		var w := r.randf_range(0.42, 0.7)
		rim.append([Vector3(x + w / 2.0, base_h * 0.5, hz + 0.26), Vector3(w * 1.06, base_h * 0.98, 0.24), stone_color(r)])
		x += w
	add_blobs(house, rim, stone_blob_mat)
	# 회벽
	add_mbox(house, plaster_mat(wall), Vector3(size.x - 0.06, body_h, size.z - 0.06), Vector3(0, base_h + body_h / 2.0, 0))
	# 기둥
	var post := 0.26
	var xs: Array = [-hx, hx]
	if size.x > 5.5:
		xs += [-hx / 3.0, hx / 3.0]
	else:
		xs += [0.0]
	xs.sort()
	for px in xs:
		add_mbox(house, wood_mat, Vector3(post, body_h, post), Vector3(px, base_h + body_h / 2.0, hz))
	for px in [-hx, hx]:
		add_mbox(house, wood_mat, Vector3(post, body_h, post), Vector3(px, base_h + body_h / 2.0, -hz))
	# 도리 (지붕 아래 가로 나무)와 아랫단
	add_mbox(house, wood_mat, Vector3(size.x + 0.3, 0.26, 0.3), Vector3(0, size.y - 0.13, hz))
	add_mbox(house, wood_mat, Vector3(size.x + 0.3, 0.26, 0.3), Vector3(0, size.y - 0.13, -hz))
	add_mbox(house, wood_mat, Vector3(0.3, 0.26, size.z), Vector3(hx, size.y - 0.13, 0))
	add_mbox(house, wood_mat, Vector3(0.3, 0.26, size.z), Vector3(-hx, size.y - 0.13, 0))
	add_mbox(house, wood_mat, Vector3(size.x, 0.12, 0.16), Vector3(0, base_h + 0.06, hz + 0.02))
	# 문과 창 (문살 + 창호지)
	var dh := body_h * 0.7
	var door_y := base_h + 0.14 + dh / 2.0
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		var cx := (x0 + x1) / 2.0
		var bw := x1 - x0 - post
		if xs.size() == 4 and i != 1:
			add_lattice(house, Vector3(cx, base_h + body_h * 0.55, hz), bw * 0.62, body_h * 0.4, 0.0)
		elif xs.size() == 4:
			add_lattice(house, Vector3(cx - bw * 0.24, door_y, hz), bw * 0.44, dh, 0.0)
			add_lattice(house, Vector3(cx + bw * 0.24, door_y, hz), bw * 0.44, dh, 0.0)
		else:
			add_lattice(house, Vector3(cx, door_y, hz), bw * 0.64, dh, 0.0)
	for sx in [-1.0, 1.0]:
		add_lattice(house, Vector3(sx * hx, base_h + body_h * 0.56, 0), minf(size.z * 0.35, 1.2), body_h * 0.34, sx * PI / 2.0)
	# 툇마루와 디딤돌
	var maru_d := 0.95
	var mz := hz + 0.25 + maru_d / 2.0
	add_mbox(house, plank_mat, Vector3(size.x - 0.2, 0.13, maru_d), Vector3(0, base_h, mz))
	for lx in [-hx + 0.35, 0.0, hx - 0.35]:
		add_mbox(house, dark_wood_mat, Vector3(0.15, base_h, 0.15), Vector3(lx, base_h / 2.0, mz + maru_d / 2.0 - 0.14))
	add_blobs(house, [[Vector3(0, 0.08, mz + maru_d / 2.0 + 0.42), Vector3(1.3, 0.16, 0.62), Color(0.84, 0.82, 0.78)]], stone_blob_mat, true)
	# 등롱
	for sx in [-1.0, 1.0]:
		if sx < 0.0 and pos.is_equal_approx(Vector3(-13, 0, -2)) and style == "thatch":
			continue
		var lp := Vector3(sx * (hx - 0.45), size.y - 0.8, hz + 0.42)
		add_box(house, Color(0.3, 0.22, 0.15), Vector3(0.025, 0.5, 0.025), lp + Vector3(0, 0.5, 0))
		add_lantern(house, lp)
	# 지붕
	var roof_mi := MeshInstance3D.new()
	if style == "thatch":
		var rx := hx + 0.95
		var rz := hz + 0.95
		var rh := size.y * 0.58 + 0.3
		roof_mi.mesh = build_thatch_roof(rx, rz, rh)
		var tm := StandardMaterial3D.new()
		tm.albedo_texture = thatch_tex
		tm.albedo_color = Color(1, 1, 1).lerp(roof * 1.25, 0.2)
		tm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tm.cull_mode = BaseMaterial3D.CULL_DISABLED
		tm.roughness = 1.0
		roof_mi.material_override = tm
		roof_mi.position.y = size.y - 0.04
		house.add_child(roof_mi)
		# 용마름 (꼭대기 짚 두루마리)과 새끼줄
		var top := size.y - 0.04 + rh
		var ridge := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.24
		cap.height = rx * 1.0
		ridge.mesh = cap
		ridge.material_override = thatch_dark_mat
		ridge.rotation.z = PI / 2.0
		ridge.position.y = top - 0.02
		house.add_child(ridge)
		var rope := make_color(Color(0.42, 0.3, 0.17))
		for i in 5:
			var rxp := (i - 2) * rx * 0.22
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.24
			tor.outer_radius = 0.28
			ring.mesh = tor
			ring.material_override = rope
			ring.rotation.z = PI / 2.0
			ring.position = Vector3(rxp, top - 0.02, 0)
			house.add_child(ring)
	else:
		var rx := hx + 1.25
		var rz := hz + 1.15
		var rh := size.y * 0.62
		var lift := 0.6
		var edge := make_color(roof.darkened(0.45))
		edge.cull_mode = BaseMaterial3D.CULL_DISABLED
		var data := build_tile_roof(rx, rz, rh, lift, edge)
		roof_mi.mesh = data["mesh"]
		var tm := StandardMaterial3D.new()
		tm.albedo_texture = tile_tex
		tm.albedo_color = Color(minf(roof.r * 1.7, 1.0), minf(roof.g * 1.7, 1.0), minf(roof.b * 1.7, 1.0))
		tm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tm.cull_mode = BaseMaterial3D.CULL_DISABLED
		tm.roughness = 0.55
		tm.metallic_specular = 0.55
		roof_mi.set_surface_override_material(0, tm)
		var base_y := size.y + 0.08
		roof_mi.position.y = base_y
		house.add_child(roof_mi)
		var rxx: float = data["rxx"]
		var rdg: float = data["ridge"]
		var dark := make_color(roof.darkened(0.35))
		var lime := make_color(Color(0.95, 0.94, 0.9))
		# 용마루 (흰 줄 + 짙은 기와)
		add_box(house, Color(0.95, 0.94, 0.9), Vector3(rdg * 2.0 + 0.5, 0.14, 0.62), Vector3(0, base_y + rh + 0.02, 0)).material_override = lime
		add_mbox(house, dark, Vector3(rdg * 2.0 + 0.4, 0.3, 0.44), Vector3(0, base_y + rh + 0.2, 0))
		for sx in [-1.0, 1.0]:
			var tip := add_mbox(house, dark, Vector3(0.5, 0.26, 0.42), Vector3(sx * (rdg + 0.35), base_y + rh + 0.36, 0))
			tip.rotation.z = -sx * 0.6
			# 내림마루 (용마루 끝에서 네 귀퉁이로)
			for sz in [-1.0, 1.0]:
				var prev := Vector3(sx * rdg, base_y + rh + 0.1, 0)
				for k in range(1, 5):
					var f := float(k) / 4.0
					var px: float = sx * (rdg + (rxx - rdg) * f)
					var pz: float = sz * rz * f
					var cur := Vector3(px, base_y + tile_roof_y(px, pz, rxx, rz, rdg, rh, lift) + 0.12, pz)
					add_beam(house, dark, prev, cur, 0.26, 0.2)
					prev = cur
		# 서까래 끝 (처마 아래 줄지어 보이는 나무)
		var rafters := []
		var rx2 := -hx - 0.6
		while rx2 <= hx + 0.6:
			for sz in [-1.0, 1.0]:
				rafters.append([Vector3(rx2, size.y + 0.02, sz * (hz + 0.65)), Vector3(0.13, 0.13, 1.3), Color(0.5, 0.33, 0.2)])
			rx2 += 0.38
		add_blobs(house, rafters)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y / 2.0
	house.add_child(col)
	return house

# 멀리 있는 작은 물건은 그리지 않아요 (안개에 가려 어차피 잘 안 보여요)
func apply_distance_culling(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			var g := c as GeometryInstance3D
			var size := g.get_aabb().size
			var big := maxf(size.x, maxf(size.y, size.z))
			if big < 1.5:
				g.visibility_range_end = 30.0 if light_mode else 45.0
			elif big < 6.0:
				g.visibility_range_end = 55.0 if light_mode else 80.0
		apply_distance_culling(c)

# ---------- 이야기 속 물건들 (박, 둥지, 약초, 조각, 빨래, 보물) ----------

var soft_gloss_mat: StandardMaterial3D

func blob_gloss() -> StandardMaterial3D:
	if soft_gloss_mat == null:
		soft_gloss_mat = StandardMaterial3D.new()
		soft_gloss_mat.vertex_color_use_as_albedo = true
		soft_gloss_mat.roughness = 0.55
		soft_gloss_mat.metallic_specular = 0.35
	return soft_gloss_mat

# 넓적한 잎사귀 몇 장 (땅에 깔림)
func leaf_items(center: Vector3, count: int, size: float, r: RandomNumberGenerator, c: Color) -> Array:
	var items := []
	for i in count:
		var a := i * TAU / count + r.randf_range(-0.3, 0.3)
		var d := size * r.randf_range(0.7, 1.0)
		items.append([center + Vector3(cos(a) * d, 0.06 + r.randf() * 0.06, sin(a) * d), Vector3(size * 1.1, 0.06, size * 0.8), c.lightened(r.randf() * 0.12), Vector3(r.randf_range(-12, 12), -rad_to_deg(a), 0)])
	return items

# 가시덤불: 작은 잎 뭉치와 삐죽한 가시 가지
func make_thorn_shrubs(parent: Node3D, size: Vector3, c: Color) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(parent.position.x * 7.0 + parent.position.z * 3.0)
	if not tree_tried:
		load_trees()
	var n := int(maxf(size.x, size.z) * 6.0) + 4
	var mi := MeshInstance3D.new()
	mi.mesh = leaf_bush_mesh(size, c, n, r)
	mi.material_override = leaf_mat
	parent.add_child(mi)
	# 가시 돋친 덩굴 가지
	var thorn := make_color(Color(0.36, 0.24, 0.16))
	var spike := make_color(Color(0.62, 0.5, 0.36))
	for i in int(n / 2):
		var a := Vector3(r.randf_range(-0.5, 0.5) * size.x, r.randf_range(-0.45, 0.2) * size.y, r.randf_range(-0.5, 0.5) * size.z)
		var b := a + Vector3(r.randf_range(-0.6, 0.6), r.randf_range(0.3, 0.7), r.randf_range(-0.6, 0.6))
		var m := (a + b) * 0.5 + Vector3(r.randf_range(-0.15, 0.15), 0.12, r.randf_range(-0.15, 0.15))
		add_beam(parent, thorn, a, m, 0.025, 0.025)
		add_beam(parent, thorn, m, b, 0.02, 0.02)
		for k in 3:
			var at := a.lerp(m, 0.3 + k * 0.35) if k < 2 else m.lerp(b, 0.5)
			var out := Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 0.6), r.randf_range(-1, 1)).normalized() * 0.09
			add_beam(parent, spike, at, at + out, 0.012, 0.004)

# 잎 그림 카드를 엇갈려 꽂아 만든 덤불 (나무 잎과 같은 그림)
func leaf_bush_mesh(size: Vector3, tint: Color, n: int, r: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var regions := [Rect2(0.02, 0.03, 0.47, 0.45), Rect2(0.52, 0.56, 0.47, 0.42)]
	for i in n:
		var ctr := Vector3(r.randf_range(-0.5, 0.5) * size.x, r.randf_range(-0.42, 0.3) * size.y, r.randf_range(-0.5, 0.5) * size.z)
		var sz := r.randf_range(0.8, 1.2)
		var reg: Rect2 = regions[r.randi() % 2]
		var col := tint.lightened(r.randf() * 0.2 + (ctr.y / size.y + 0.5) * 0.25)
		var yaw := r.randf() * PI
		for q in 2:
			var bas := Basis(Vector3.UP, yaw + q * PI / 2.0) * Basis(Vector3(1, 0, 0), r.randf_range(-0.35, 0.35))
			var rx := bas * Vector3(sz * 0.5, 0, 0)
			var ry := bas * Vector3(0, sz * 0.5, 0)
			var nrm := bas * Vector3(0, 0.4, 1).normalized()
			var corners := [[ctr - rx - ry, Vector2(reg.position.x, reg.end.y)], [ctr + rx - ry, reg.end], [ctr + rx + ry, Vector2(reg.end.x, reg.position.y)], [ctr - rx + ry, reg.position]]
			for idx in [0, 1, 2, 0, 2, 3]:
				var v: Array = corners[idx]
				st.set_color(col)
				st.set_normal(nrm)
				st.set_uv(v[1])
				st.add_vertex(v[0])
	return st.commit()

# ---------- 맵 가장자리: 둘러 심은 나무, 다음 이야기로 가는 장승과 이정표 ----------

func make_jangseung(pos: Vector3, female: bool) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation.y = randf_range(-0.08, 0.08)
	add_child(root)
	var carved := place_prop(root, "prop_jangseung_f" if female else "prop_jangseung_m", Vector3.ZERO)
	if carved:
		var col2 := CollisionShape3D.new()
		var cs2 := CylinderShape3D.new()
		cs2.radius = 0.32
		cs2.height = 2.8
		col2.shape = cs2
		col2.position.y = 1.4
		root.add_child(col2)
		var lab2 := Label3D.new()
		lab2.text = tr("지\n하\n여\n장\n군") if female else tr("천\n하\n대\n장\n군")
		lab2.font = font
		lab2.font_size = 44
		lab2.modulate = Color(0.15, 0.08, 0.05)
		lab2.outline_size = 0
		lab2.position = Vector3(0, 1.0, 0.25)
		lab2.pixel_size = 0.0042
		root.add_child(lab2)
		return
	add_mcyl(root, wood_mat, 0.26, 0.3, 2.6, Vector3(0, 1.3, 0))
	add_mcyl(root, make_color(Color(0.65, 0.15, 0.12) if female else Color(0.12, 0.1, 0.1)), 0.3, 0.28, 0.42, Vector3(0, 2.75, 0))
	add_mcyl(root, make_color(Color(0.65, 0.15, 0.12) if female else Color(0.12, 0.1, 0.1)), 0.42, 0.42, 0.06, Vector3(0, 2.55, 0))
	var face := []
	for sx in [-1.0, 1.0]:
		face.append([Vector3(sx * 0.12, 2.2, 0.22), Vector3(0.18, 0.16, 0.08), Color(1, 1, 1)])
		face.append([Vector3(sx * 0.12, 2.2, 0.26), Vector3(0.08, 0.08, 0.05), Color(0.08, 0.06, 0.05)])
		face.append([Vector3(sx * 0.13, 2.36, 0.22), Vector3(0.2, 0.05, 0.06), Color(0.1, 0.08, 0.07), Vector3(0, 0, sx * -18.0)])
		face.append([Vector3(sx * 0.15, 2.0, 0.24), Vector3(0.1, 0.07, 0.04), Color(0.85, 0.3, 0.25)])
	face.append([Vector3(0, 2.05, 0.28), Vector3(0.1, 0.18, 0.1), Color(0.7, 0.5, 0.32)])
	face.append([Vector3(0, 1.82, 0.25), Vector3(0.24, 0.07, 0.06), Color(0.15, 0.08, 0.06)])
	face.append([Vector3(0, 1.84, 0.27), Vector3(0.18, 0.03, 0.03), Color(1, 1, 1)])
	add_blobs(root, face)
	var lab := Label3D.new()
	lab.text = tr("지\n하\n여\n장\n군") if female else tr("천\n하\n대\n장\n군")
	lab.font = font
	lab.font_size = 48
	lab.modulate = Color(0.15, 0.08, 0.05)
	lab.outline_size = 0
	lab.position = Vector3(0, 1.0, 0.31)
	lab.pixel_size = 0.0045
	root.add_child(lab)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 2.8
	col.shape = shape
	col.position.y = 1.4
	root.add_child(col)

# ---------- 마을 소품 ----------

func make_jangdok(pos: Vector3, r: RandomNumberGenerator) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	add_child(root)
	add_mbox(root, stone_mat, Vector3(3.2, 0.36, 2.1), Vector3(0, 0.18, 0))
	var rim := []
	for i in 22:
		var a := i * TAU / 22.0
		var p := Vector3(cos(a) * 1.7, 0.2, sin(a) * 1.15)
		rim.append([p, Vector3(0.55, 0.42, 0.42), stone_color(r)])
	add_blobs(root, rim, stone_blob_mat)
	var jars := [[-1.0, -0.4, 1.0], [0.05, -0.45, 1.15], [1.05, -0.3, 0.95], [-0.55, 0.45, 0.75], [0.45, 0.5, 0.68], [1.15, 0.55, 0.5]]
	for j in jars:
		make_jar(root, Vector3(j[0], 0.36, j[1]), j[2], Color(0.36, 0.2, 0.12).lerp(Color(0.5, 0.3, 0.18), r.randf()))

func make_laundry(a: Vector3, b: Vector3) -> void:
	for p in [a, b]:
		add_mbox(self, dark_wood_mat, Vector3(0.13, 1.9, 0.13), p + Vector3(0, 0.95, 0))
	var d := b - a
	var root := Node3D.new()
	root.position = (a + b) / 2.0 + Vector3(0, 1.78, 0)
	root.rotation.y = atan2(-d.z, d.x)
	add_child(root)
	var length := d.length()
	# 살짝 처진 빨랫줄 (꼰 새끼줄)
	var st0 := MeshKit.begin()
	var sag := 0.06 * clampf(length / 3.0, 0.5, 2.0)
	for k in 12:
		var x0 := -length / 2.0 + length * k / 12.0
		var x1 := -length / 2.0 + length * (k + 1) / 12.0
		var y0 := -sag * (1.0 - pow(2.0 * x0 / length, 2.0))
		var y1 := -sag * (1.0 - pow(2.0 * x1 / length, 2.0))
		MeshKit.tube(st0, Vector3(x0, y0, 0), Vector3(x1, y1, 0), 0.014, 0.014, Color(0.74, 0.64, 0.45) if k % 2 == 0 else Color(0.66, 0.56, 0.38), 5)
	kit_instance(root, MeshKit.finish(st0))
	# 흰 보자기(줄에 걸쳐 앞뒤로 늘어짐), 옥색 저고리(어깨로 걸림, 소매 펼침), 분홍 치마(주름)
	var kinds := ["sheet", "jeogori", "chima"]
	var cols := [Color(0.97, 0.97, 0.94), Color(0.72, 0.86, 0.9), Color(0.98, 0.78, 0.8)]
	var xs := [-0.95, 0.0, 0.95]
	for k in 3:
		var cl := Node3D.new()
		var x: float = xs[k] * length / 3.0
		cl.position = Vector3(x, -sag * (1.0 - pow(2.0 * x / length, 2.0)), 0)
		root.add_child(cl)
		kit_instance(cl, laundry_mesh(kinds[k], cols[k], int(a.x * 7.0 + k)))
		sway_items.append([cl, cl.position, 1, xs[k] * 2.0 + a.x, 0.1])

# ---------- 천(빨래) 모양: 결이 진 얇은 천을 격자로 짓고 주름만큼 밀어내요 ----------
# o: 한쪽 모서리, du/dv: 두 변(길이 포함), nu/nv: 칸 수, foldf(u, v) -> 천 면에서 밀려나는 거리(u, v는 0~1)
# 접힌 골은 어둡게, 솟은 결은 밝게. 가장자리엔 박음질 단
func cloth_sheet(st: SurfaceTool, o: Vector3, du: Vector3, dv: Vector3, nu: int, nv: int, col: Color, foldf: Callable, hem: Color = Color(0, 0, 0, 0)) -> void:
	var nrm := du.cross(dv).normalized()
	var pts := []
	var cols := []
	for j in nv + 1:
		var row := []
		var crow := []
		for i in nu + 1:
			var u := float(i) / nu
			var v := float(j) / nv
			var f: float = foldf.call(u, v)
			row.append(o + du * u + dv * v + nrm * f)
			# 주름 음영: 옆 칸과의 높이 차로 골/결을 찾아요
			var fx: float = foldf.call(minf(u + 0.04, 1.0), v) - foldf.call(maxf(u - 0.04, 0.0), v)
			var c := col.darkened(clampf(fx * 9.0 + (0.08 if f < 0.0 else 0.0), -0.12, 0.32))
			if hem.a > 0.0 and (u < 0.035 or u > 0.965 or v > 0.965):
				c = hem
			crow.append(c)
		pts.append(row)
		cols.append(crow)
	for j in nv:
		for i in nu:
			MeshKit.quad(st, pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i], cols[j][i], cols[j][i + 1], cols[j + 1][i + 1], cols[j + 1][i])

# 빨랫줄에 걸린 빨래 (줄이 y=0, 아래로 늘어져요)
func laundry_mesh(kind: String, col: Color, seed_v: int) -> ArrayMesh:
	var key := "laundry_%s_%d" % [kind, seed_v % 3]
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var ph := float(seed_v % 3) * 1.7
	var st := MeshKit.begin()
	match kind:
		"sheet":
			# 줄에 반 접어 걸친 보자기: 앞자락 길고 뒷자락 짧게, 아래로 갈수록 물결
			var w := 0.74
			var front := func(u: float, v: float) -> float:
				return (0.035 * sin(u * 11.0 + ph) + 0.015 * sin(u * 23.0 + 1.0)) * pow(v, 1.2) + 0.012 * sin(v * 3.0)
			cloth_sheet(st, Vector3(-w / 2.0, 0, 0.012), Vector3(w, 0, 0), Vector3(0, -0.78, 0), 16, 10, col, front, col.darkened(0.08))
			var back := func(u: float, v: float) -> float:
				return -(0.03 * sin(u * 9.0 + ph + 2.0)) * v
			cloth_sheet(st, Vector3(-w / 2.0, 0, -0.012), Vector3(w, 0, 0), Vector3(0, -0.42, 0), 14, 6, col.darkened(0.05), back)
			# 줄 위로 둥글게 넘어가는 접힌 자리
			for k in 8:
				var x0 := -w / 2.0 + w * k / 8.0
				MeshKit.tube(st, Vector3(x0, 0.006, 0), Vector3(x0 + w / 8.0, 0.006, 0), 0.016, 0.016, col.lightened(0.05), 6)
			# 빨래집게 대신 묶은 끈
			for sx in [-0.3, 0.3]:
				MeshKit.tube(st, Vector3(sx, 0.03, 0), Vector3(sx, -0.05, 0.025), 0.008, 0.008, Color(0.6, 0.48, 0.3), 4)
		"jeogori":
			# 어깨를 줄에 걸친 저고리: 몸판, 양 소매(살짝 늘어짐), 흰 동정과 깃, 붉은 고름 두 가닥
			var body := func(u: float, v: float) -> float:
				return 0.02 * sin(u * 8.0 + ph) * v + 0.01 * sin(v * 9.0)
			cloth_sheet(st, Vector3(-0.22, -0.02, 0.012), Vector3(0.44, 0, 0), Vector3(0, -0.46, 0), 10, 10, col, body, col.darkened(0.12))
			cloth_sheet(st, Vector3(-0.22, -0.02, -0.01), Vector3(0.44, 0, 0), Vector3(0, -0.46, 0), 6, 6, col.darkened(0.1), func(u, v): return 0.0)
			for sx in [-1.0, 1.0]:
				# 소매: 어깨에서 밖으로, 끝으로 갈수록 처지고 소매 끝은 둥근 배래
				var sleeve := func(u: float, v: float) -> float:
					return 0.015 * sin(u * 7.0 + v * 3.0 + ph)
				var so := Vector3(sx * 0.2, -0.02, 0.008)
				var du := Vector3(sx * 0.36, -0.12, 0)
				var dv := Vector3(0, -0.24, 0)
				cloth_sheet(st, so, du, dv, 8, 5, col.lightened(0.04), sleeve, col.darkened(0.1))
				# 소매 끝동 (색 띠)
				cloth_sheet(st, so + du * 0.9 + Vector3(0, 0, 0.002), du * 0.1, dv, 2, 5, Color(0.55, 0.3, 0.45), func(u, v): return 0.0)
			# 깃과 흰 동정 (목 둘레에서 비스듬히 내려오는 띠)
			MeshKit.tube(st, Vector3(-0.08, -0.03, 0.028), Vector3(0.05, -0.2, 0.03), 0.018, 0.016, Color(0.98, 0.98, 0.95), 6)
			MeshKit.tube(st, Vector3(0.08, -0.03, 0.026), Vector3(0.0, -0.12, 0.028), 0.016, 0.014, Color(0.98, 0.98, 0.95), 6)
			# 고름: 매듭에서 늘어진 붉은 두 가닥
			var knot := Vector3(0.06, -0.22, 0.034)
			MeshKit.ball(st, knot, Vector3(0.018, 0.014, 0.01), Color(0.82, 0.18, 0.25), 6, 4)
			for g in 2:
				var a0 := knot
				for q in 4:
					var a1 := a0 + Vector3(0.01 + g * 0.012 + sin(q + ph) * 0.006, -0.05, 0.004)
					MeshKit.tube(st, a0, a1, 0.011, 0.011, Color(0.82, 0.18, 0.25), 4)
					a0 = a1
		"chima":
			# 허리말기를 줄에 걸친 치마: 아래로 넓어지고 세로 주름이 촘촘
			var top_w := 0.42
			var bot_w := 0.62
			var nu := 20
			var nv := 10
			var pts := []
			var cs := []
			for jv in nv + 1:
				var v := float(jv) / nv
				var row := []
				var crow := []
				var wv := lerpf(top_w, bot_w, v)
				for iu in nu + 1:
					var u := float(iu) / nu
					var pleat := sin(u * TAU * 7.0) * lerpf(0.012, 0.03, v) + sin(u * 5.0 + v * 2.0 + ph) * 0.02 * v
					row.append(Vector3((u - 0.5) * wv, -0.06 - v * 0.74, 0.012 + pleat))
					var c := col.darkened(clampf(-cos(u * TAU * 7.0) * 0.12, -0.06, 0.12))
					if v > 0.95:
						c = col.darkened(0.12)
					crow.append(c)
				pts.append(row)
				cs.append(crow)
			for jv in nv:
				for iu in nu:
					MeshKit.quad(st, pts[jv][iu], pts[jv][iu + 1], pts[jv + 1][iu + 1], pts[jv + 1][iu], cs[jv][iu], cs[jv][iu + 1], cs[jv + 1][iu + 1], cs[jv + 1][iu])
			# 흰 허리말기와 끈
			cloth_sheet(st, Vector3(-top_w / 2.0, 0.01, 0.016), Vector3(top_w, 0, 0), Vector3(0, -0.075, 0), 6, 2, Color(0.97, 0.96, 0.92), func(u, v): return 0.0)
			MeshKit.tube(st, Vector3(top_w / 2.0, -0.03, 0.02), Vector3(top_w / 2.0 + 0.05, -0.2, 0.03), 0.009, 0.008, Color(0.97, 0.96, 0.92), 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

# 땅에 흩어진 빨래 더미: 구겨져 겹친 천 몇 장 + 개켜진 저고리 + 붉은 고름 (가운데가 (0,0,0), 땅 위)
func laundry_pile_mesh(seed_v: int) -> ArrayMesh:
	var key := "laundry_pile_%d" % (seed_v % 3)
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var r := RandomNumberGenerator.new()
	r.seed = 300 + seed_v % 3
	var st := MeshKit.begin()
	var cloth := [Color(0.88, 0.88, 0.84), Color(0.68, 0.8, 0.9), Color(0.92, 0.74, 0.74), Color(0.86, 0.8, 0.62)]
	for i in 4:
		var a := r.randf() * TAU
		# du × dv 가 위(+y)를 보게 (주름이 땅 위로 솟게)
		var du := Vector3(-sin(a), 0, cos(a)) * r.randf_range(0.5, 0.65)
		var dv := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.7, 0.9)
		var o := Vector3(r.randf_range(-0.12, 0.12), 0.035 + i * 0.04, r.randf_range(-0.1, 0.1)) - (du + dv) / 2.0
		var p1 := r.randf() * TAU
		var p2 := r.randf() * TAU
		# 구겨진 천: 가운데가 불룩하고 이리저리 접힌 골, 가장자리는 땅에 처짐
		var crumple := func(u: float, v: float) -> float:
			var mid := sin(u * PI) * sin(v * PI)
			# 가장자리는 땅 쪽으로 처지되 땅 밑으로 꺼지지 않게
			var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			return mid * 0.1 + 0.03 * sin(u * 9.0 + p1) * sin(v * 7.0 + p2) * (0.4 + mid) + 0.015 * sin((u + v) * 13.0 + p1) - 0.03 * (1.0 - clampf(edge * 6.0, 0.0, 1.0)) + 0.01
		cloth_sheet(st, o, du, dv, 12, 10, cloth[i], crumple, cloth[i].darkened(0.1))
	# 비틀어 짠 빨래 뭉치 둘: 꼬인 주름이 진 굵은 천 타래
	for q in 2:
		var cc: Color = cloth[(q + 1) % 4]
		var a := r.randf() * TAU
		var dirv := Vector3(cos(a), 0, sin(a))
		var start := Vector3(r.randf_range(-0.15, 0.15), 0.2 + q * 0.03, r.randf_range(-0.12, 0.12)) - dirv * 0.22
		var rings := []
		for k in 11:
			var t := float(k) / 10.0
			var c := start + dirv * t * 0.44 + Vector3(0, sin(t * PI) * 0.05, 0) + dirv.cross(Vector3.UP) * sin(t * 4.0 + q) * 0.04
			var rad := 0.05 * (0.55 + 0.45 * sin(t * PI))
			rings.append([c, rad, rad * 0.8])
		var tw := float(q) * 1.3
		kit_loft(st, rings, dirv.cross(Vector3.UP).normalized(), Vector3.UP, 12, func(t: float, ang: float) -> Color:
			# 꼬인 결: 비스듬한 골이 진하게
			return cc.darkened(0.2) if sin(ang * 2.0 + t * 22.0 + tw) > 0.55 else cc.lightened(0.04 * sin(ang)))
	# 위에 반쯤 개켜진 저고리 (몸판, 접힌 소매, 흰 동정)
	var jo := Vector3(-0.18, 0.2, -0.14)
	var jcol := Color(0.66, 0.82, 0.8)
	cloth_sheet(st, jo, Vector3(0, 0.01, 0.32), Vector3(0.42, 0.02, 0), 6, 8, jcol, func(u, v): return 0.02 * sin(v * 6.0) * sin(u * PI), jcol.darkened(0.12))
	cloth_sheet(st, jo + Vector3(0.36, 0.03, 0.02), Vector3(-0.04, 0.01, 0.2), Vector3(0.28, -0.04, 0.1), 4, 6, jcol.lightened(0.02), func(u, v): return 0.015 * sin(u * PI))
	MeshKit.tube(st, jo + Vector3(0.08, 0.035, 0.02), jo + Vector3(0.2, 0.04, 0.25), 0.016, 0.014, Color(1, 1, 0.98), 6)
	# 붉은 고름 한 가닥 (구불구불)
	var g0 := jo + Vector3(0.24, 0.04, 0.22)
	for q in 5:
		var g1 := g0 + Vector3(0.06, -0.008, 0.03 * sin(q * 1.7))
		MeshKit.tube(st, g0, g1, 0.012, 0.012, Color(0.84, 0.2, 0.28), 4)
		g0 = g1
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

func make_basket(pos: Vector3, s: float, fill: Color) -> void:
	# 대오리 바구니에 감·오이·떡·물고기·나물을 소복이 (한 덩어리 입체)
	var kind := basket_kind(fill)
	var mi := kit_instance(self, fruit_basket_mesh(kind) if kind != "" else basket_mesh(), pos)
	mi.scale = Vector3.ONE * s * 1.08
	mi.rotation.y = fposmod(pos.x * 1.7 + pos.z * 0.9, TAU)

# 벽에 기대 둔 둥근 채반
func make_sieve(pos: Vector3, rot_y: float) -> void:
	var mi := add_mcyl(self, basket_mat, 0.55, 0.55, 0.06, pos + Vector3(0, 0.55, 0))
	mi.rotation = Vector3(deg_to_rad(72.0), rot_y, 0)

func make_bench(pos: Vector3, rot_y: float) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	add_mbox(root, plank_mat, Vector3(2.0, 0.12, 1.3), Vector3(0, 0.5, 0))
	add_mbox(root, dark_wood_mat, Vector3(2.08, 0.08, 0.1), Vector3(0, 0.46, 0.66))
	for sx in [-0.9, 0.9]:
		for sz in [-0.55, 0.55]:
			add_mbox(root, dark_wood_mat, Vector3(0.12, 0.46, 0.12), Vector3(sx, 0.22, sz))
	# 상 위에 소쿠리와 그릇
	# 감 바구니와 식혜 사발 (한 덩어리 입체)
	var bk := kit_instance(root, fruit_basket_mesh("gam"), Vector3(-0.45, 0.56, 0.1))
	bk.scale = Vector3.ONE * 0.8
	bk.rotation.y = 0.6
	kit_instance(root, bowl_mesh(), Vector3(0.5, 0.56, -0.2))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 0.56, 1.3)
	col.shape = shape
	col.position.y = 0.28
	root.add_child(col)

# 콩 넝쿨 지지대
func make_trellis(a: Vector3, b: Vector3, r: RandomNumberGenerator) -> void:
	var n := 4
	var leaves := []
	for i in n:
		var p := a.lerp(b, float(i) / (n - 1))
		add_beam(self, dark_wood_mat, p, p + Vector3(0, 1.7, 0), 0.06, 0.06)
		for k in 6:
			var y := r.randf_range(0.3, 1.6)
			leaves.append([p + Vector3(r.randf_range(-0.2, 0.2), y, r.randf_range(-0.12, 0.12)), Vector3(0.26, 0.2, 0.08), Color(0.32, 0.62, 0.26).lightened(r.randf() * 0.15)])
	add_beam(self, dark_wood_mat, a + Vector3(0, 1.55, 0), b + Vector3(0, 1.55, 0), 0.05, 0.05)
	add_beam(self, dark_wood_mat, a + Vector3(0, 0.8, 0), b + Vector3(0, 0.8, 0), 0.04, 0.04)
	add_blobs(self, leaves)

func make_well_visual(n: Node3D) -> void:
	var water := add_mcyl(n, water_material(1, Vector4(n.position.x, n.position.z, 0.66, 0.66), Color(0.08, 0.2, 0.28), Color(0.18, 0.34, 0.4), Vector2.ZERO, 0.3), 0.66, 0.66, 0.04, Vector3(0, 0.62, 0))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not place_prop(n, "prop_wellring", Vector3.ZERO):
		add_mcyl(n, stone_mat, 0.78, 0.85, 0.85, Vector3(0, 0.42, 0))
		var r := RandomNumberGenerator.new()
		r.seed = 77
		var rim := []
		for i in 14:
			var a := i * TAU / 14.0
			rim.append([Vector3(cos(a) * 0.74, 0.9, sin(a) * 0.74), Vector3(0.36, 0.2, 0.3), stone_color(r)])
		add_blobs(n, rim, stone_blob_mat)
	for sx in [-0.95, 0.95]:
		add_mbox(n, dark_wood_mat, Vector3(0.14, 2.1, 0.14), Vector3(sx, 1.05, 0))
	var bar := add_mcyl(n, wood_mat, 0.07, 0.07, 2.0, Vector3(0, 1.75, 0))
	bar.rotation.z = PI / 2.0
	for sz in [-1.0, 1.0]:
		var plank := add_mbox(n, plank_mat, Vector3(2.3, 0.06, 0.75), Vector3(0, 2.25, sz * 0.32))
		plank.rotation.x = sz * 0.5
	n.set_meta("rope", add_beam(n, make_color(Color(0.7, 0.6, 0.42)), Vector3(0.2, 1.75, 0), Vector3(0.2, 1.25, 0), 0.025, 0.025))
	# 나무쪽 두레박 (줄 끝에 손잡이가 걸려요)
	n.set_meta("bucket", kit_instance(n, durebak_mesh(), Vector3(0.2, 1.27, 0)))

func make_haystack_visual(n: Node3D) -> void:
	if place_prop(n, "prop_hay", Vector3.ZERO):
		haystack_extras(n, -1.2, 0.95)
		return
	add_blobs(n, [
		[Vector3(0, 0.45, 0), Vector3(1.8, 1.0, 1.4), Color(1.0, 0.92, 0.7)],
		[Vector3(0.1, 0.85, 0.05), Vector3(1.3, 0.8, 1.0), Color(1.0, 0.95, 0.75)],
		[Vector3(0, 1.15, 0), Vector3(0.6, 0.4, 0.5), Color(0.95, 0.85, 0.6)],
	], thatch_blob_mat)
	# 세워 둔 짚단과 만들다 만 짚신
	haystack_extras(n, -1.1, 0.9)

# 짚더미 옆: 세워 둔 볏짚 단 셋과 다 삼은 짚신 한 켤레 (한 덩어리 입체)
func haystack_extras(n: Node3D, sheaf_x: float, shoe_x: float) -> void:
	for i in 3:
		var sh := kit_instance(n, straw_sheaf_mesh(), Vector3(sheaf_x + i * 0.27, 0, 0.75))
		sh.rotation = Vector3(0, i * 1.3, (i - 1) * 0.12)
	for k in 2:
		var shoe := kit_instance(n, jipsin_mesh(), Vector3(shoe_x + k * 0.24, 0.0, 0.85 + k * 0.05))
		shoe.rotation.y = 0.15 - k * 0.3
		shoe.scale = Vector3.ONE * 1.05

func make_stump_visual(n: Node3D) -> void:
	if place_prop(n, "prop_stump", Vector3.ZERO, 1.0, Color(0.45, 0.27, 0.16), 0.4):
		# 그루터기에 비스듬히 꽂힌 도끼 (나무하기 할 때는 손에 들어요)
		var axe := Node3D.new()
		axe.position = Vector3(0.05, 0.72, 0.0)
		axe.rotation = Vector3(0, 0.4, -0.35)
		n.add_child(axe)
		add_mcyl(axe, wood_mat, 0.035, 0.03, 0.8, Vector3(0, 0.38, 0))
		add_mbox(axe, make_color(Color(0.5, 0.52, 0.56)), Vector3(0.05, 0.17, 0.26), Vector3(0, 0.06, 0.0))
		n.set_meta("axe", axe)
		return
	add_mcyl(n, dark_wood_mat, 0.48, 0.58, 0.7, Vector3(0, 0.35, 0))
	add_mcyl(n, make_color(Color(0.86, 0.7, 0.5)), 0.47, 0.47, 0.02, Vector3(0, 0.71, 0))
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.22
	tor.outer_radius = 0.26
	ring.mesh = tor
	ring.material_override = make_color(Color(0.7, 0.52, 0.34))
	ring.position.y = 0.715
	ring.scale.y = 0.2
	n.add_child(ring)
	# 꽂혀 있는 도끼
	var handle := add_mbox(n, wood_mat, Vector3(0.07, 0.75, 0.07), Vector3(0.1, 1.05, 0.05))
	handle.rotation.z = -0.35
	add_mbox(n, make_color(Color(0.55, 0.57, 0.6)), Vector3(0.3, 0.2, 0.05), Vector3(-0.02, 0.78, 0.05))
	for i in 3:
		var lg := add_mcyl(n, wood_mat, 0.12, 0.12, 0.7, Vector3(0.9, 0.12, -0.4 + i * 0.26))
		lg.rotation.x = PI / 2.0

func make_stall(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	# 좌판: 널빤지 여러 장을 이은 판, 판 아래 앞가림 널
	for k in 5:
		var pz := -0.48 + k * 0.24
		var pl := add_mbox(root, plank_mat, Vector3(4.0, 0.08, 0.22), Vector3(0, 0.92 + (k % 2) * 0.006, pz))
		pl.rotation.y = (k - 2) * 0.004
	add_mbox(root, dark_wood_mat, Vector3(3.9, 0.08, 0.08), Vector3(0, 0.84, 0.56))
	for k in 13:
		add_mbox(root, plank_mat, Vector3(0.28, 0.76, 0.05), Vector3(-1.8 + k * 0.3, 0.44, 0.52))
	add_mbox(root, dark_wood_mat, Vector3(3.9, 0.7, 0.9), Vector3(0, 0.42, -0.02))
	# 둥근 기둥 넷과 들보
	for sx in [-1.95, 1.95]:
		for sz in [-0.6, 1.6]:
			var h := 2.72 if sz < 0.0 else 2.38
			add_mcyl(root, dark_wood_mat, 0.065, 0.075, h, Vector3(sx, h / 2.0, sz))
	add_mcyl(root, dark_wood_mat, 0.055, 0.055, 4.1, Vector3(0, 2.7, -0.6)).rotation.z = PI / 2.0
	add_mcyl(root, dark_wood_mat, 0.055, 0.055, 4.1, Vector3(0, 2.36, 1.6)).rotation.z = PI / 2.0
	# 줄무늬 천 차양
	kit_instance(root, awning_mesh())
	# 바구니(엮은 결)와 과일, 옹기
	for i in 3:
		var bp := Vector3(-1.3 + i * 1.0, 0.96, 0.1)
		add_mcyl(root, basket_mat, 0.3, 0.22, 0.18, bp + Vector3(0, 0.09, 0))
		var rim := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.27
		tor.outer_radius = 0.33
		tor.rings = 24
		tor.ring_segments = 6
		rim.mesh = tor
		rim.material_override = basket_mat
		rim.position = bp + Vector3(0, 0.18, 0)
		root.add_child(rim)
	kit_instance(root, stall_goods_mesh())
	# 비단 두루마리 셋 (끝에 둥근 심)
	for i in 3:
		var col: Color = [Color(0.4, 0.6, 0.85), Color(0.95, 0.6, 0.7), Color(0.55, 0.8, 0.55)][i]
		var roll := add_mcyl(root, glossy_mat(col), 0.1, 0.1, 0.62, Vector3(1.55, 1.06, -0.25 + i * 0.22))
		roll.rotation.x = PI / 2.0
		var core := add_mcyl(root, dark_wood_mat, 0.035, 0.035, 0.72, Vector3(1.55, 1.06, -0.25 + i * 0.22))
		core.rotation.x = PI / 2.0

func make_rock(pos: Vector3, size: Vector3, r: RandomNumberGenerator) -> void:
	var items := [[pos, size * Vector3(1.15, 1.0, 1.15), stone_color(r).darkened(0.05)]]
	for i in 3:
		items.append([pos + Vector3(r.randf_range(-0.3, 0.3), -size.y * 0.2, r.randf_range(-0.3, 0.3)) * size, size * r.randf_range(0.6, 0.85), stone_color(r)])
	items.append([pos + Vector3(0, size.y * 0.42, 0), Vector3(size.x * 0.7, 0.12, size.z * 0.7), Color(0.45, 0.62, 0.32)])
	add_blobs(self, items, stone_blob_mat)

# ---------- 자연스러운 흙길과 개울 ----------

var path_lines: Array = []   # [[점들(Vector2)], 폭]

# 개울 한가운데 z (x 에 따라 살짝 굽이쳐요)
func creek_z(x: float) -> float:
	return -15.5 + sin(x * 0.21) * 0.16 + sin(x * 0.53 + 1.3) * 0.08

func creek_half(x: float) -> float:
	return 1.32 + sin(x * 0.37 + 0.7) * 0.12 + sin(x * 0.91) * 0.06

# 점들을 부드러운 곡선으로 이어요 (캣멀-롬)
func smooth_line(pts: Array, step: float) -> Array:
	var out := []
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(2, int(p1.distance_to(p2) / step))
		for k in n:
			var t := float(k) / n
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	return out

# 굽은 띠 모양 땅 (가장자리가 울퉁불퉁, 양 끝은 둥글게)
func build_ribbon(line: Array, width: float, y: float, seed_v: float, round_ends: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lefts := []
	var rights := []
	var dist := 0.0
	for i in line.size():
		var p: Vector2 = line[i]
		var a: Vector2 = line[maxi(i - 1, 0)]
		var b: Vector2 = line[mini(i + 1, line.size() - 1)]
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		if i > 0:
			dist += p.distance_to(line[i - 1])
		var wl := width * 0.5 * (1.0 + 0.16 * sin(dist * 0.9 + seed_v) + 0.08 * sin(dist * 2.3 + seed_v * 2.0))
		var wr := width * 0.5 * (1.0 + 0.16 * sin(dist * 0.8 + seed_v + 2.0) + 0.08 * sin(dist * 2.7 + seed_v))
		lefts.append(p + nrm * wl)
		rights.append(p - nrm * wr)
	for i in line.size() - 1:
		var l0: Vector2 = lefts[i]
		var l1: Vector2 = lefts[i + 1]
		var r0: Vector2 = rights[i]
		var r1: Vector2 = rights[i + 1]
		for v in [l0, r0, l1, r0, r1, l1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x, y, v.y))
	if round_ends:
		for e in [0, line.size() - 1]:
			var c: Vector2 = line[e]
			var other: Vector2 = line[1] if e == 0 else line[line.size() - 2]
			var back := (c - other).normalized()
			var rad := width * 0.5
			var prev := c + Vector2(-back.y, back.x) * rad
			for k in range(1, 9):
				var ang := PI * k / 8.0
				var nxt := c + (Vector2(-back.y, back.x) * cos(ang) + back * sin(ang)) * rad
				for v in [c, nxt, prev]:
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(v.x, y, v.y))
				prev = nxt
	return st.commit()

func add_ribbon(line: Array, width: float, y: float, mat: Material, seed_v: float, round_ends: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build_ribbon(line, width, y, seed_v, round_ends)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func make_dirt_path(pts: Array, width: float, seed_v: float) -> void:
	var line := smooth_line(pts, 0.5)
	path_lines.append([line, width])
	var worn := make_tex_material(Color(0.66, 0.72, 0.44), sand_mat.albedo_texture, 0.07)
	worn.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dirt := sand_mat.duplicate() as StandardMaterial3D
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 바깥: 풀이 닳은 자리, 안: 흙, 가운데: 발길에 다져진 자국
	# 흙길 자체는 땅 셰이더가 그려요 (apply_ground_splat). 여기서는 돌멩이만
	# 길 위 자갈과 길가 돌멩이
	var r := RandomNumberGenerator.new()
	r.seed = int(seed_v * 100.0)
	var stones := []
	for i in range(0, line.size(), 2):
		var p: Vector2 = line[i]
		if r.randf() < 0.55:
			var off := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * width * 0.42
			stones.append([Vector3(p.x + off.x, 0.04, p.y + off.y), Vector3(r.randf_range(0.08, 0.2), 0.06, r.randf_range(0.08, 0.16)), stone_color(r)])
		if r.randf() < 0.12:
			var a: Vector2 = line[mini(i + 1, line.size() - 1)] - p
			var side := Vector2(-a.y, a.x).normalized() * (width * 0.62) * (1.0 if r.randf() < 0.5 else -1.0)
			stones.append([Vector3(p.x + side.x, 0.08, p.y + side.y), Vector3(r.randf_range(0.3, 0.5), 0.2, r.randf_range(0.25, 0.4)), stone_color(r)])
	add_blobs(self, stones, stone_blob_mat, true)

func near_path(p: Vector2, extra: float) -> bool:
	for pl in path_lines:
		var line: Array = pl[0]
		var lim: float = pl[1] * 0.5 + extra
		for i in range(0, line.size(), 2):
			if p.distance_squared_to(line[i]) < lim * lim:
				return true
	return false

# ---------- 이어하기: 진행 저장 (모든 장이 하나의 세계로 이어져요) ----------
# save.cfg 안의 칸 (version 2, docs/world_plan.md 5장)
#   [world]  지금 있는 지역(chapter), 떠나온 지역(entry), 엽전(coins), version
#   [common] 모든 지역이 함께 쓰는 것: bag(가방), book(도감), endings(본 결말), tales_done(끝낸 이야기), roads_open(가 본 길)
#   [home]   집 마을 진행 / [ch1_state], [ch2_state] ...  장마다의 이야기 진행 (각 장 스크립트가 채워요)
#   예전(version 1) 칸 [world] has_*, [ch1], [ch3] 은 지우지 않고 남겨 두지만 더는 읽지 않아요
const SAVE_PATH := "user://save.cfg"
const SAVE_VERSION := 2
const TALE_IDS := ["ch1", "ch2", "ch3"]
const TALE_NAMES_KO := {"ch1": "흥부와 놀부", "ch2": "해와 달이 된 오누이", "ch3": "별주부전"}
var TALE_NAMES: Dictionary = trd(TALE_NAMES_KO)
const TALE_SHORT_KO := {"ch1": "흥부", "ch2": "해와 달", "ch3": "별주부"}
var TALE_SHORT: Dictionary = trd(TALE_SHORT_KO)
# 이야기마다의 결말: [id, 이름, 한 줄, 못 봤을 때 힌트]
const ENDINGS_KO := {
	"ch1": [
		["original", "권선징악", "놀부는 벌을 받고 흥부네 담장 밖을 오래 서성였어요.", "형님을 벌 받은 대로 두면 어떻게 될까?"],
		["awkward", "아직은 어색한 화해", "흥부는 형님을 모셨지만 마을 사람들은 아직 대문을 못 열었어요.", "형님과 함께 살자고 해 보렴. 마을 일은 조금 남겨 둔 채로."],
		["true", "함께 사는 집", "놀부가 마을 사람들에게 고개를 숙이고 함께 살게 되었어요.", "놀부를 도와주고, 마을 사람들 걱정을 모두 풀어 준 뒤에 함께 살자고 해 보렴."],
		["greed", "작은 놀부", "보물로 땅을 사던 흥부가 '작은 놀부'라고 불리게 되었어요.", "엽전을 아주 많이(80냥) 모은 채 마지막 한 줄을 쓰면 다른 길이 보인단다."],
	],
	"ch2": [
		["oppa_sun", "오빠는 해, 누이는 달", "오빠가 낮을, 누이가 밤길을 환하게 비추게 되었어요.", "하늘에 오를 때 누이의 물음에 오빠가 해가 되겠다고 해 보렴."],
		["nui_sun", "누이는 해, 오빠는 달", "밤이 무서운 누이가 해가 되어 눈부시게 빛나게 되었어요.", "하늘에 오를 때 밤을 무서워하는 누이에게 해를 양보해 보렴."],
		["mom_saved", "서낭당이 지킨 엄마", "서낭당 돌무더기 뒤에 숨었던 엄마가 살아 돌아와 해와 달이 된 오누이를 올려다봐요.", "고개마다 서낭당에 돌을 얹어 빌고, 셋째 고개에서 엄마와 함께 가겠다고 해 보렴."],
		["fight", "호랑이를 쫓아낸 밤", "솔방울과 횃불로 맞서 호랑이를 깊은 산으로 쫓아냈어요.", "솔방울로 호랑이를 막을 때 기회를 하나도 잃지 않으면, 다른 길이 열린단다."],
	],
	"ch3": [
		["ginseng", "산삼 한 뿌리", "자라에게 건넨 산삼으로 용왕님이 씻은 듯이 나으셨어요.", "토끼를 데려다주기 전에 뒷산 산삼을 캐 두었다가 자라에게 건네 보렴."],
		["plain", "꾀 많은 토끼", "토끼는 뒷산으로 달아나고 용왕님은 아직 앓아누워 계세요.", "산삼 없이 자라를 위로만 하고 끝내면 어떻게 될까?"],
		["late", "늦게 도착한 약", "늦게라도 구해 온 산삼으로 용왕님이 자리를 털고 일어나셨어요.", "위로만 하고 끝낸 뒤에, 뒷산 산삼을 다시 구해 자라에게 가져가 보렴."],
	],
}
var ENDINGS: Dictionary = {}
const CHAPTER_SCENES := {"ch1": "res://main.tscn", "ch2": "res://chapter2.tscn", "ch3": "res://chapter3.tscn", "home": "res://home.tscn"}
var resumed := false
var save_timer := 0.0
var leaving_scene := false

# 이 장의 이름 ("ch1", "ch2" ...)
func chapter_id() -> String:
	return ""

# 이 장의 진행을 사전으로 (각 장이 덮어써요)
func chapter_state() -> Dictionary:
	return {}

# 저장된 사전으로 이 장을 되살려요 (각 장이 덮어써요)
func restore_chapter_state(_d: Dictionary) -> void:
	pass

# 이 지역의 진행을 넣어 두는 저장 칸 이름 (집 마을은 [home])
func state_section() -> String:
	return chapter_id() + "_state"

# 다른 지역에서 걸어 들어왔을 때 설 자리 (from: 떠나온 지역). 각 지역이 덮어써요
func arrive_from(_from: String) -> void:
	pass

# 저장된 "떠나온 지역"을 한 번 꺼내고 지워요
func take_entry() -> String:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return ""
	var e: String = cf.get_value("world", "entry", "")
	if e != "":
		cf.set_value("world", "entry", "")
		cf.save(SAVE_PATH)
	return e

func load_world() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		load_requests(cf)
		load_nb(cf)
		return
	coins = cf.get_value("world", "coins", 0)
	shown_coins = coins
	var bag: Dictionary = cf.get_value("common", "bag", {})
	has_yeot = bool(bag.get("yeot", false))
	has_shoes = bool(bag.get("shoes", false))
	has_sickle = bool(bag.get("sickle", false))
	has_hanbok = bool(bag.get("hanbok", false))
	mats = cf.get_value("common", "mats", {})
	mat_spots = cf.get_value("common", "mat_spots", {})
	trips = int(cf.get_value("common", "trips", 0))
	load_book(cf)
	load_requests(cf)
	load_nb(cf)

# 도감(물고기, 약초, 이야기 조각)은 어느 지역에서든 같은 걸 보여요
# book: fish {id: 잡은 수}, herbs {id: 캔 수}, story {"ch1": [..]}, rewards {이름: true}
# (2026-11-25 이전 모양 ch1_fish/ch1_herbs/ch1_story 배열도 읽어요)
var book_rewards := {}

func load_book(cf: ConfigFile) -> void:
	var book: Dictionary = cf.get_value("common", "book", {})
	var fd: Dictionary = book.get("fish", {})
	if fd.is_empty():
		var got: Array = book.get("ch1_fish", [])
		for i in mini(got.size(), 6):
			fd[FISH[i]["id"]] = int(got[i])
	for i in FISH.size():
		fish_caught[i] = int(fd.get(FISH[i]["id"], 0))
	var hd: Dictionary = book.get("herbs", {})
	if hd.is_empty():
		var hg: Array = book.get("ch1_herbs", [])
		for i in mini(hg.size(), HERBS.size()):
			hd[HERBS[i]["id"]] = int(hg[i])
	for i in HERBS.size():
		herb_counts[i] = int(hd.get(HERBS[i]["id"], 0))
	var sd: Dictionary = book.get("story", {})
	var sr: Array = sd.get("ch1", book.get("ch1_story", []))
	for i in mini(sr.size(), story_read.size()):
		story_read[i] = bool(sr[i])
	for g in tale_read:
		var tr_arr: Array = sd.get(g, [])
		var flags: Array = tale_read[g]
		for i in mini(tr_arr.size(), flags.size()):
			flags[i] = bool(tr_arr[i])
	book_rewards = (book.get("rewards", {}) as Dictionary).duplicate()
	if bool(book.get("fish_reward", false)):
		book_rewards["fish_ch1_pond"] = true
	if bool(book.get("herb_reward", false)):
		book_rewards["herb_ch1"] = true
	fish_reward = book_rewards.has("fish_ch1_pond")
	herb_reward = book_rewards.has("herb_ch1")
	harvests = int(book.get("harvests", 0))

func save_book() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var book: Dictionary = cf.get_value("common", "book", {})
	var fd := {}
	for i in FISH.size():
		if int(fish_caught[i]) > 0:
			fd[FISH[i]["id"]] = int(fish_caught[i])
	var hd := {}
	for i in HERBS.size():
		if int(herb_counts[i]) > 0:
			hd[HERBS[i]["id"]] = int(herb_counts[i])
	var sd: Dictionary = book.get("story", {})
	sd["ch1"] = story_read.duplicate()
	for g in tale_read:
		sd[g] = (tale_read[g] as Array).duplicate()
	if fish_reward:
		book_rewards["fish_ch1_pond"] = true
	if herb_reward:
		book_rewards["herb_ch1"] = true
	book["fish"] = fd
	book["herbs"] = hd
	book["story"] = sd
	book["rewards"] = book_rewards
	book["fish_reward"] = fish_reward
	book["herb_reward"] = herb_reward
	book["harvests"] = harvests
	cf.set_value("common", "book", book)
	cf.save(SAVE_PATH)

# ---------- 결말 기록 (모든 이야기가 [common] endings 하나에) ----------

func ending_info(tale: String, id: String) -> Array:
	for e in ENDINGS.get(tale, []):
		if e[0] == id:
			return e
	return []

func endings_seen(tale: String) -> Array:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var all: Dictionary = cf.get_value("common", "endings", {})
	return (all.get(tale, []) as Array).duplicate()

func ending_total(tale: String) -> int:
	return (ENDINGS.get(tale, []) as Array).size()

# 결말을 기록하고, 그 이야기를 "끝낸 이야기"에 넣어요. 그 이야기에서 모은 결말 수를 돌려줘요
func record_ending(tale: String, id: String) -> int:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var all: Dictionary = cf.get_value("common", "endings", {})
	var got: Array = all.get(tale, [])
	if not got.has(id):
		got.append(id)
	all[tale] = got
	cf.set_value("common", "endings", all)
	var done: Array = cf.get_value("common", "tales_done", [])
	if not done.has(tale):
		done.append(tale)
	cf.set_value("common", "tales_done", done)
	cf.save(SAVE_PATH)
	refresh_roads()
	return got.size()

func tales_done_list() -> Array:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	return cf.get_value("common", "tales_done", [])

# 모든 이야기를 통틀어 [본 결말 수, 전체 결말 수]
func endings_progress() -> Array:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var all: Dictionary = cf.get_value("common", "endings", {})
	var seen := 0
	var total := 0
	for t in TALE_IDS:
		var got: Array = all.get(t, [])
		for e in ENDINGS.get(t, []):
			total += 1
			if got.has(e[0]):
				seen += 1
	return [seen, total]

# ---------- 예전 저장(version 1)을 새 모양(version 2)으로 한 번만 옮겨요 ----------
# 예전 칸은 지우지 않아요. 테스트(tools/tests/save_migrate.gd)도 이 함수를 불러요
static func migrate_config(cf: ConfigFile) -> bool:
	if int(cf.get_value("world", "version", 0)) >= 2:
		return false
	if cf.get_sections().is_empty():
		return false
	var bag := {}
	for k in ["yeot", "shoes", "sickle", "hanbok"]:
		if bool(cf.get_value("world", "has_" + k, false)):
			bag[k] = true
	var book := {
		"ch1_fish": cf.get_value("ch1", "fish", []),
		"ch1_herbs": cf.get_value("ch1", "herbs", []),
		"ch1_story": cf.get_value("ch1", "story", []),
		"fish_reward": cf.get_value("ch1", "fish_reward", false),
		"herb_reward": cf.get_value("ch1", "herb_reward", false),
		"harvests": cf.get_value("ch1", "harvests", 0),
	}
	var c1: Dictionary = cf.get_value("ch1_state", "data", {})
	var c2: Dictionary = cf.get_value("ch2_state", "data", {})
	var c3: Dictionary = cf.get_value("ch3_state", "data", {})
	var endings := {}
	var e1: Array = (cf.get_value("ch1", "endings", []) as Array).duplicate()
	var id1 := str(c1.get("ending_id", ""))
	if id1 != "" and not e1.has(id1):
		e1.append(id1)
	if not e1.is_empty():
		endings["ch1"] = e1
	var id2 := str(c2.get("ending", ""))
	if id2 != "" and int(c2.get("quest", 0)) >= 10:
		endings["ch2"] = [id2]
	var e3: Array = (cf.get_value("ch3", "endings", []) as Array).duplicate()
	var id3 := str(c3.get("ending", ""))
	if id3 != "" and not e3.has(id3):
		e3.append(id3)
	if not e3.is_empty():
		endings["ch3"] = e3
	var done := []
	if endings.has("ch1") or int(c1.get("quest", 0)) >= 13:
		done.append("ch1")
	if int(c2.get("quest", 0)) >= 10:
		done.append("ch2")
	if endings.has("ch3"):
		done.append("ch3")
	var roads := ["home", "ch1"]
	for t in ["ch2", "ch3"]:
		if done.has(t) or cf.has_section(t + "_state"):
			roads.append(t)
	cf.set_value("common", "bag", bag)
	cf.set_value("common", "book", book)
	cf.set_value("common", "endings", endings)
	cf.set_value("common", "tales_done", done)
	cf.set_value("common", "roads_open", roads)
	var region := str(cf.get_value("world", "chapter", ""))
	if region != "":
		cf.set_value("world", "region", region)
	cf.set_value("world", "version", 2)
	return true

func migrate_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	if migrate_config(cf):
		cf.save(SAVE_PATH)

func saved_chapter() -> String:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return ""
	return cf.get_value("world", "chapter", "")

func save_progress() -> void:
	if chapter_id() == "" or leaving_scene or hero_choice_open:
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("world", "version", SAVE_VERSION)
	cf.set_value("world", "chapter", chapter_id())
	cf.set_value("world", "region", chapter_id())
	cf.set_value("world", "coins", coins)
	var bag: Dictionary = cf.get_value("common", "bag", {})
	bag["yeot"] = has_yeot
	bag["shoes"] = has_shoes
	bag["sickle"] = has_sickle
	bag["hanbok"] = has_hanbok
	cf.set_value("common", "bag", bag)
	cf.set_value("common", "mats", mats)
	cf.set_value("common", "mat_spots", mat_spots)
	var roads: Array = cf.get_value("common", "roads_open", [])
	if not roads.has(chapter_id()):
		roads.append(chapter_id())
		cf.set_value("common", "roads_open", roads)
	var st := chapter_state()
	if player != null:
		st["pos"] = player.position
		st["yaw"] = cam_yaw_target
	cf.set_value(state_section(), "data", st)
	cf.save(SAVE_PATH)
	save_timer = 0.0

# 저장된 진행이 있으면 되살리고 true
func restore_progress() -> bool:
	if has_hanbok and player_body != null:
		recolor_outfit(player_body, Color(0.45, 0.78, 0.72))
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return false
	var st: Dictionary = cf.get_value(state_section(), "data", {})
	if st.is_empty():
		return false
	restore_chapter_state(st)
	var pos: Vector3 = st.get("pos", Vector3(0, -100, 0))
	if pos.y > -5.0:
		player.position = pos + Vector3(0, 0.3, 0)
		cam_yaw = st.get("yaw", 0.0)
		cam_yaw_target = cam_yaw
	return true

# ---------- 걸어서 오가기: 길 끝(나가는 곳)에 걸어 들어가면 다음 지역으로 ----------
# 지역마다 add_exit 로 길 끝을 정해요. 도착하자마자 다시 나가지지 않게, 한 번 길 끝에서 떨어져야 켜져요.
var exits: Array = []          # [{c: Vector2, r: float, to: String, mat: 재질}]
var exits_armed := false
var exit_msg_cool := 0.0
var exit_last_out := Vector3.ZERO
var roads_cache := {}          # 지역 id -> 열렸나

func add_exit(at: Vector3, r: float, to: String, label: String = "") -> void:
	# 길 끝: 기둥 대신 나뭇잎 사이로 비스듬히 내려오는 햇살 몇 줄기, 땅에 번진 따스한 빛, 떠오르는 빛 먼지
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var rr := RandomNumberGenerator.new()
	rr.seed = int(at.x * 13.0 + at.z * 7.0)
	var shaft := make_sun_shafts(root, rr, 4, r * 0.75, 7.0, Vector2(0.7, 1.5))
	var glow := make_ground_glow(root, r * 1.5)
	var motes := make_motes(root, r * 0.7)
	if label != "":
		add_tag(root, label, 2.6)
	exits.append({"c": Vector2(at.x, at.z), "r": r, "to": to, "shaft": shaft, "glow": glow, "motes": motes, "node": root, "level": 0.0})

# 햇살 줄기: 모두 같은 쪽(해 쪽)에서 비스듬히 내려와 땅에 닿아요. 위아래로 스르르 사라지고 천천히 일렁여요
var sun_shaft_shader: Shader
func make_sun_shafts(parent: Node3D, rr: RandomNumberGenerator, count: int, spread: float, height: float, width: Vector2) -> ShaderMaterial:
	if sun_shaft_shader == null:
		sun_shaft_shader = Shader.new()
		sun_shaft_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.62);
void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	across = across * across * (3.0 - 2.0 * across);
	float v = UV.y;
	float fade = smoothstep(0.0, 0.45, v) * (1.0 - smoothstep(0.9, 1.0, v));
	float bottom = mix(0.55, 1.0, v);
	float shimmer = 0.7 + 0.3 * sin(TIME * 0.9 + NODE_POSITION_WORLD.x * 0.6 + v * 5.0 + UV.x * 2.0);
	ALBEDO = tint;
	ALPHA = clamp(across * fade * bottom * shimmer * strength, 0.0, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sun_shaft_shader
	var tilt := Basis.from_euler(Vector3(0.32, 0.6, 0.0))
	for i in count:
		var h := height * rr.randf_range(0.8, 1.1)
		var foot := Vector3(rr.randf_range(-spread, spread), 0.0, rr.randf_range(-spread, spread))
		var top := foot - tilt * Vector3(0, -h, 0)
		var holder := Node3D.new()
		holder.position = top
		holder.basis = tilt * Basis(Vector3.UP, rr.randf_range(-0.3, 0.3))
		parent.add_child(holder)
		var w := rr.randf_range(width.x, width.y)
		for q in 2:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(w, h)
			qm.center_offset = Vector3(0, -h / 2.0, 0)
			mi.mesh = qm
			mi.material_override = mat
			mi.rotation.y = q * PI / 2.0 + 0.4
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
	return mat

# 땅에 번진 빛: 가장자리가 부드럽게 사라지는 둥근 빛 웅덩이 (고리 테두리 없이)
var ground_glow_shader: Shader
func make_ground_glow(parent: Node3D, radius: float) -> ShaderMaterial:
	if ground_glow_shader == null:
		ground_glow_shader = Shader.new()
		ground_glow_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.88, 0.55);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = pow(max(0.0, 1.0 - d), 2.0);
	float dapple = 0.8 + 0.2 * sin(p.x * 7.0 + TIME * 0.7) * sin(p.y * 6.0 - TIME * 0.5);
	ALBEDO = tint;
	ALPHA = clamp(a * dapple * strength, 0.0, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = ground_glow_shader
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm
	mi.material_override = mat
	mi.position.y = 0.07
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mat

# 햇살 속을 천천히 떠오르는 작은 빛 먼지
func make_motes(parent: Node3D, radius: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.9, 0.6, 0.8)
	m.albedo_texture = soft_dot_tex()
	qm.material = m
	p.mesh = qm
	p.amount = 14
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0, 1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.22
	p.gravity = Vector3(0, 0.02, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.position.y = 0.9
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p

var soft_dot_cache: Texture2D
func soft_dot_tex() -> Texture2D:
	if soft_dot_cache == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		soft_dot_cache = ImageTexture.create_from_image(img)
	return soft_dot_cache

# 이 길이 열렸나 (흥부네는 처음부터, 오누이는 흥부와 놀부를 끝내면, 바닷가는 오누이를 끝내면. 가 본 곳은 계속 열림)
func road_open(id: String) -> bool:
	if id == "home" or id == "ch1":
		return true
	if roads_cache.is_empty():
		refresh_roads()
	return bool(roads_cache.get(id, false))

func refresh_roads() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var done: Array = cf.get_value("common", "tales_done", [])
	var seen: Array = cf.get_value("common", "roads_open", [])
	roads_cache = {"home": true, "ch1": true,
		"ch2": done.has("ch1") or seen.has("ch2"),
		"ch3": done.has("ch2") or seen.has("ch3")}

func road_locked_text(id: String) -> String:
	match id:
		"ch2":
			return tr("오누이 고갯길로 가는 길은 아직 짙은 안개에 덮여 있어요.\n흥부와 놀부 이야기를 끝내면 길이 열려요.")
		"ch3":
			return tr("바닷가 마을로 가는 길은 아직 짙은 안개에 덮여 있어요.\n해와 달이 된 오누이 이야기를 끝내면 길이 열려요.")
	return tr("아직 이 길은 안개에 덮여 있어요. 언젠가 새 이야기가 열릴 곳이래요.")

# 지금은 떠날 수 없는 까닭 (빈 글이면 떠날 수 있어요). 각 지역이 덮어써요
func leave_blocked() -> String:
	return ""

# 지역 사이 길 이름 (전환 카드에 써요)
func road_card_text(to: String) -> String:
	var from := chapter_id()
	var pair := [from, to]
	pair.sort()
	match "%s-%s" % [pair[0], pair[1]]:
		"ch1-home":
			return tr("버드나무 길을 따라\n흥부네 마을로...") if to == "ch1" else tr("버드나무 길을 따라\n이야기골로...")
		"ch2-home":
			return tr("돌고개를 넘어\n오누이 고갯길로...") if to == "ch2" else tr("돌고개를 넘어\n이야기골로...")
		"ch3-home":
			return tr("갈대 나루에서 배를 타고\n바닷가 마을로...") if to == "ch3" else tr("갈대 나루로 배를 타고\n이야기골로...")
		"ch2-ch3":
			return tr("고갯마루 지름길로\n바닷가 마을로...") if to == "ch3" else tr("고갯마루 지름길로\n오누이 고갯길로...")
	return tr("책장을 넘기는 중...")

# 이정표 묻는 창에서 고른 길로 가요 (막힌 길이면 까닭을 말해요)
func try_go(id: String) -> void:
	if not road_open(id):
		say([["", road_locked_text(id)]], Callable())
		return
	go_to_chapter(id, road_card_text(id))

func update_exits(delta: float) -> void:
	if exits.is_empty() or leaving_scene:
		return
	exit_msg_cool = maxf(0.0, exit_msg_cool - delta)
	var p := Vector2(player.position.x, player.position.z)
	var inside := -1
	var near_any := false
	for i in exits.size():
		var e: Dictionary = exits[i]
		var d := p.distance_to(e["c"])
		var open := road_open(e["to"])
		var breathe := 0.85 + 0.15 * sin(anim_t * 0.8 + i * 1.7)
		# 해가 지면 햇살이 달빛처럼 푸르스름하고 옅어져요. 닫힌 길은 햇살 없이 옅은 안개빛만
		var night := 1.0 if is_night() else smoothstep(0.55, 0.9, time_of_day)
		var warm := Color(1.0, 0.88, 0.58).lerp(Color(0.7, 0.8, 1.0), night)
		var lv: float = (1.0 + float(e.get("boost", 0.0))) * (0.65 if weather == "rain" or weather == "fog" else 1.0)
		var sm: ShaderMaterial = e["shaft"]
		var gm: ShaderMaterial = e["glow"]
		sm.set_shader_parameter("tint", warm)
		gm.set_shader_parameter("tint", warm if open else Color(0.75, 0.8, 0.9))
		sm.set_shader_parameter("strength", (0.24 * breathe * lv * (1.0 - night * 0.4)) if open else 0.0)
		gm.set_shader_parameter("strength", (0.45 * breathe * lv) if open else 0.08)
		(e["motes"] as CPUParticles3D).emitting = open
		if d < float(e["r"]) + 1.0:
			near_any = true
		if d < float(e["r"]):
			inside = i
	if inside < 0:
		exit_last_out = player.position
	if not exits_armed:
		exits_armed = not near_any
		return
	if inside < 0 or is_busy():
		return
	var ex: Dictionary = exits[inside]
	var why := leave_blocked()
	if why == "" and not road_open(ex["to"]):
		why = road_locked_text(ex["to"])
	if why != "":
		# 길 끝에 들어오기 전 자리로 되돌리고 까닭을 말해요
		player.position = exit_last_out
		player.velocity = Vector3.ZERO
		if exit_msg_cool <= 0.0:
			exit_msg_cool = 3.0
			say([["", why]], Callable())
		return
	go_to_chapter(ex["to"], road_card_text(ex["to"]))

# 다른 장으로 옮겨 가요 (지금 장을 저장하고, 다음에 켜면 그 장에서 이어져요)
func go_to_chapter(id: String, card_text: String = "") -> void:
	if leaving_scene:
		return
	save_progress()
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("world", "chapter", id)
	cf.set_value("world", "entry", chapter_id())
	# 다른 마을로 떠날 때마다 하루가 지난 셈: 재료 자리가 다시 차요
	cf.set_value("common", "trips", trips + 1)
	cf.save(SAVE_PATH)
	leaving_scene = true
	# 다음 장을 짓는 동안 화면이 멈춰 보이지 않게, 두루마리를 먼저 펼쳐 둬요
	show_card(card_text if card_text != "" else tr("책장을 넘기는 중..."), 1.0, 30.0, Callable())
	await get_tree().create_timer(0.9).timeout
	get_tree().change_scene_to_file(CHAPTER_SCENES[id])

# 이야기 진행만 지우고 처음부터 (도감, 엔딩, 설정은 남겨요)
# 지금 장의 이야기만 처음으로 (엽전·물건·다른 장 진행은 그대로)
func reset_chapter() -> void:
	var id := chapter_id()
	if id == "":
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	if cf.has_section(state_section()):
		cf.erase_section(state_section())
	cf.save(SAVE_PATH)
	leaving_scene = true
	get_tree().change_scene_to_file(CHAPTER_SCENES[id])

func reset_progress() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	for sec in cf.get_sections():
		if sec == "world" or sec == "home" or sec.ends_with("_state"):
			cf.erase_section(sec)
	# 가방은 비우고, 도감·결말·끝낸 이야기·가 본 길은 남겨요
	if cf.has_section_key("common", "bag"):
		cf.set_value("common", "bag", {})
	# 집 고치기 재료도 처음부터 (집이 다시 허름한 초가가 되니까요)
	for k in ["mats", "mat_spots"]:
		if cf.has_section_key("common", k):
			cf.set_value("common", k, {})
	cf.set_value("world", "version", SAVE_VERSION)
	cf.save(SAVE_PATH)
	leaving_scene = true
	get_tree().change_scene_to_file(CHAPTER_SCENES["home"])

# 화면 돌리기·가까이 보기 안내 (한 번만)
func update_cam_hint(delta: float) -> void:
	if cam_hint_seen or chapter_id() == "":
		return
	if is_busy() or mg_active or in_card or (walk_hint != null and walk_hint.visible):
		cam_hint_timer = 0.0
		return
	cam_hint_timer += delta
	if cam_hint_timer > 4.0:
		cam_hint_seen = true
		save_controls()
		say([["", tr("두 손가락을 화면에 대고 비틀면 화면이 돌아가요.\n벌리면 가까이, 오므리면 멀리 보여요.\n아주 가까이 당기면 하늘도 올려다볼 수 있어요!") if is_touch_device() else tr("마우스 오른쪽 버튼을 누른 채 끌면 시야가 돌아가요.\n마우스 휠로 가까이, 멀리 볼 수 있어요.\n아주 가까이 당기면 하늘도 올려다볼 수 있어요!")]], Callable())

func update_autosave(delta: float) -> void:
	save_timer += delta
	if save_timer > 5.0 and not mg_active and not is_busy() and chapter_id() != "":
		save_progress()

func _notification(what: int) -> void:
	# 마우스가 게임 화면 밖으로 나가거나 창을 벗어나면, 누르고 있던 마우스 버튼을 모두 뗀 것으로 쳐요
	# (화면 밖에서 버튼을 떼면 게임이 그 신호를 못 받아서 계속 눌린 것처럼 되기 때문이에요)
	if what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		release_mouse_holds()
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if player != null and not mg_active:
			save_progress()

# ---------- 해와 하늘 (모든 장 공통) ----------

var sun_light: DirectionalLight3D
var sky_mat_ref: ProceduralSkyMaterial
var env_ref: Environment
var star_node: MeshInstance3D
var time_of_day := 0.0

func make_light_and_sky() -> void:
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-46, 36, 0)
	# 늦은 오후 같은 따뜻한 햇빛
	sun.light_color = Color(1.0, 0.9, 0.74)
	sun.light_energy = 0.82
	# 부드러운 그림자 (가까운 곳만 그려서 가볍게)
	sun.shadow_enabled = SHADOWS_ON
	sun.shadow_blur = 2.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.shadow_opacity = 0.85
	if light_mode:
		# 가까운 곳만 한 장으로 그림자 그리기
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 22.0
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 42.0
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat_ref = sky_mat
	# 위는 맑은 파랑, 지평선은 따뜻한 크림빛
	sky_mat.sky_top_color = Color(0.33, 0.58, 0.9)
	sky_mat.sky_horizon_color = Color(0.93, 0.9, 0.82)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color(0.8, 0.84, 0.72)
	sky_mat.ground_bottom_color = Color(0.5, 0.62, 0.45)
	sky_mat.sun_angle_max = 20.0
	sky.sky_material = sky_mat
	# 하늘빛이 바뀔 때 다시 그리는 반사 지도를 작게 해서 버벅이지 않게
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.sky = sky
	# 하늘빛으로 은은하게 밝혀서, 그늘은 살짝 푸르고 해 드는 곳은 따뜻해요
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.55
	e.ambient_light_color = Color(1.0, 0.95, 0.86)
	e.ambient_light_energy = 0.62
	# 멀리는 따뜻하게 뿌옇게 (공기감)
	e.fog_enabled = true
	e.fog_light_color = Color(0.86, 0.88, 0.86)
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.18
	e.fog_density = 0.0024
	e.fog_sky_affect = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.04
	e.tonemap_white = 5.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.1
	e.adjustment_contrast = 1.04
	env.environment = e
	env_ref = e
	add_child(env)

# 하루의 시간대: 0 = 한낮, 0.5 = 늦은 오후, 0.68 = 노을, 0.82 = 해 질 녘, 1 = 깊은 밤
const TOD_KEYS := [
	[0.0, -46.0, Color(1.0, 0.9, 0.74), 0.82, Color(0.33, 0.58, 0.9), Color(0.93, 0.9, 0.82), Color(0.86, 0.88, 0.86), 0.62, Color(1.0, 0.95, 0.86)],
	[0.5, -24.0, Color(1.0, 0.8, 0.58), 0.8, Color(0.36, 0.54, 0.84), Color(0.98, 0.84, 0.66), Color(0.92, 0.84, 0.74), 0.58, Color(1.0, 0.9, 0.78)],
	[0.68, -9.0, Color(1.0, 0.56, 0.32), 0.7, Color(0.34, 0.36, 0.62), Color(1.0, 0.58, 0.36), Color(0.92, 0.6, 0.46), 0.5, Color(1.0, 0.78, 0.66)],
	[0.82, -4.0, Color(0.8, 0.45, 0.4), 0.18, Color(0.12, 0.13, 0.3), Color(0.44, 0.3, 0.42), Color(0.36, 0.3, 0.42), 0.42, Color(0.7, 0.66, 0.86)],
	[1.0, -52.0, Color(0.58, 0.68, 1.0), 0.32, Color(0.03, 0.04, 0.12), Color(0.1, 0.12, 0.26), Color(0.1, 0.12, 0.22), 0.42, Color(0.55, 0.62, 0.95)],
]

var tod_applied := -1.0

func set_time_of_day(t: float) -> void:
	if sun_light == null:
		return
	t = clampf(t, 0.0, 1.0)
	time_of_day = t
	# 하늘을 다시 그리는 건 무거워서, 눈에 띌 만큼 바뀌었을 때만 바꿔요
	if tod_applied >= 0.0 and absf(t - tod_applied) < 0.012:
		return
	tod_applied = t
	var a: Array = TOD_KEYS[0]
	var b: Array = TOD_KEYS[TOD_KEYS.size() - 1]
	for i in TOD_KEYS.size() - 1:
		if t >= float(TOD_KEYS[i][0]) and t <= float(TOD_KEYS[i + 1][0]):
			a = TOD_KEYS[i]
			b = TOD_KEYS[i + 1]
			break
	var k := 0.0
	if float(b[0]) > float(a[0]):
		k = (t - float(a[0])) / (float(b[0]) - float(a[0]))
	sun_light.rotation_degrees.x = lerpf(a[1], b[1], k)
	sun_light.light_color = (a[2] as Color).lerp(b[2], k)
	sun_light.light_energy = lerpf(a[3], b[3], k)
	sky_mat_ref.sky_top_color = (a[4] as Color).lerp(b[4], k)
	sky_mat_ref.sky_horizon_color = (a[5] as Color).lerp(b[5], k)
	sky_mat_ref.ground_horizon_color = (a[5] as Color).lerp(b[5], k).darkened(0.1)
	sky_mat_ref.ground_bottom_color = Color(0.5, 0.62, 0.45).lerp(Color(0.05, 0.07, 0.12), smoothstep(0.6, 1.0, t))
	env_ref.fog_light_color = (a[6] as Color).lerp(b[6], k)
	env_ref.ambient_light_energy = lerpf(a[7], b[7], k)
	env_ref.ambient_light_color = (a[8] as Color).lerp(b[8], k)
	if star_node != null:
		var sa := smoothstep(0.78, 0.95, t)
		star_node.visible = sa > 0.01
		(star_node.material_override as StandardMaterial3D).albedo_color.a = sa
	wx_base = {"sun": sun_light.light_energy, "top": sky_mat_ref.sky_top_color, "hor": sky_mat_ref.sky_horizon_color,
		"ghor": sky_mat_ref.ground_horizon_color, "fogc": env_ref.fog_light_color, "amb": env_ref.ambient_light_energy}
	apply_weather_look()

# ---------- 날씨: 맑음, 구름, 비, 안개 ----------
# 지역에 들어올 때마다 날씨를 하나 골라요. 흥부네 마을과 이야기골에서는 몇 분마다 천천히 바뀌어요.
# 시간대(set_time_of_day)가 정한 빛과 하늘 위에 날씨를 덧입혀요.
const WEATHER_KINDS := {
	"clear": {"sun": 1.0, "gray": 0.0, "fog": 1.0, "rain": 0.0, "shadow": 0.85, "white": 0.0, "expo": 1.0},
	"cloudy": {"sun": 0.5, "gray": 0.6, "fog": 1.8, "rain": 0.0, "shadow": 0.45, "white": 0.0, "expo": 0.93},
	"rain": {"sun": 0.25, "gray": 0.9, "fog": 3.6, "rain": 1.0, "shadow": 0.25, "white": 0.0, "expo": 0.82},
	"mist": {"sun": 0.7, "gray": 0.35, "fog": 9.0, "rain": 0.0, "shadow": 0.55, "white": 0.7, "expo": 1.02},
}
const WEATHER_ODDS := [["clear", 0.45], ["cloudy", 0.25], ["rain", 0.2], ["mist", 0.1]]
const WEATHER_BLEND := 18.0      # 날씨가 바뀌는 데 걸리는 시간(초)
var weather := "clear"
var wx_from := {}
var wx_to := {}
var wx_k := 1.0
var wx_base := {}
var wx_fog0 := -1.0
var wx_timer := 0.0
var wx_apply_t := 0.0
var rain_fx: CPUParticles3D
var rain_player: AudioStreamPlayer

# 날씨가 저절로 바뀌어도 되는 지역인지 (바닷속처럼 빛을 따로 다루는 곳은 덮어써서 false)
func weather_can_change() -> bool:
	return true

# 지붕 아래·물속처럼 비를 맞지 않는 곳 (각 지역이 덮어써요)
func weather_sheltered() -> bool:
	return false

func roll_weather(avoid: String = "") -> String:
	var r := rng.randf()
	var acc := 0.0
	for wo in WEATHER_ODDS:
		acc += float(wo[1])
		if r <= acc:
			if wo[0] == avoid:
				return "clear" if avoid != "clear" else "cloudy"
			return wo[0]
	return "clear"

func start_weather() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	rng.seed = rng.seed ^ r.randi()
	weather = roll_weather()
	wx_to = WEATHER_KINDS[weather]
	wx_from = wx_to
	wx_k = 1.0
	wx_timer = rng.randf_range(240.0, 420.0)
	make_rain_fx()
	if tod_applied < 0.0:
		set_time_of_day(time_of_day)
	else:
		apply_weather_look()

func set_weather(kind: String, instant: bool = false) -> void:
	if not WEATHER_KINDS.has(kind):
		return
	wx_from = current_wx()
	weather = kind
	wx_to = WEATHER_KINDS[kind]
	wx_k = 1.0 if instant else 0.0
	apply_weather_look()

func current_wx() -> Dictionary:
	if wx_to.is_empty():
		return WEATHER_KINDS["clear"]
	var out := {}
	for key in wx_to:
		out[key] = lerpf(float(wx_from.get(key, 0.0)), float(wx_to[key]), smoothstep(0.0, 1.0, wx_k))
	return out

func apply_weather_look() -> void:
	if sun_light == null or wx_base.is_empty():
		return
	if wx_fog0 < 0.0:
		wx_fog0 = env_ref.fog_density
	var c := current_wx()
	var gray := float(c["gray"])
	var cloud := Color(0.58, 0.62, 0.68)
	sun_light.light_energy = float(wx_base["sun"]) * float(c["sun"])
	sun_light.shadow_opacity = float(c["shadow"])
	sky_mat_ref.sky_top_color = (wx_base["top"] as Color).lerp(cloud * (wx_base["top"] as Color).get_luminance() * 1.6, gray)
	sky_mat_ref.sky_horizon_color = (wx_base["hor"] as Color).lerp(Color(0.78, 0.8, 0.82) * clampf((wx_base["hor"] as Color).get_luminance() * 1.2, 0.0, 1.0), gray)
	sky_mat_ref.ground_horizon_color = (wx_base["ghor"] as Color).lerp(Color(0.66, 0.7, 0.72) * clampf((wx_base["ghor"] as Color).get_luminance() * 1.2, 0.0, 1.0), gray)
	env_ref.fog_density = wx_fog0 * float(c["fog"])
	env_ref.fog_light_color = (wx_base["fogc"] as Color).lerp(Color(0.9, 0.92, 0.94) * clampf((wx_base["fogc"] as Color).get_luminance() * 1.3, 0.0, 1.0), clampf(gray + float(c["white"]), 0.0, 1.0))
	env_ref.ambient_light_energy = float(wx_base["amb"]) * lerpf(1.0, 1.15, gray)
	env_ref.tonemap_exposure = 1.04 * float(c.get("expo", 1.0))
	env_ref.adjustment_saturation = 1.1 - gray * 0.25
	if star_node != null and star_node.visible:
		(star_node.material_override as StandardMaterial3D).albedo_color.a *= 1.0 - gray

func make_rain_fx() -> void:
	if rain_fx != null:
		return
	rain_fx = CPUParticles3D.new()
	rain_fx.amount = 420 if light_mode else 800
	rain_fx.lifetime = 0.9
	rain_fx.local_coords = false
	rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_fx.emission_box_extents = Vector3(11, 0.5, 11)
	rain_fx.direction = Vector3(0.08, -1, 0.05)
	rain_fx.spread = 2.0
	rain_fx.gravity = Vector3.ZERO
	rain_fx.initial_velocity_min = 13.0
	rain_fx.initial_velocity_max = 16.0
	var drop := BoxMesh.new()
	drop.size = Vector3(0.016, 0.6, 0.016)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.86, 0.91, 1.0, 0.42)
	drop.material = dm
	rain_fx.mesh = drop
	rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_fx.emitting = false
	add_child(rain_fx)
	# 빗소리: 코드로 만든 쏴아 소리 (낮게 거른 잡음을 이어 붙여 반복)
	rain_player = AudioStreamPlayer.new()
	rain_player.stream = make_rain_sound()
	rain_player.volume_db = -80.0
	add_child(rain_player)

func make_rain_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 2
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var white := r.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.22
		lp2 += (lp - lp2) * 0.5
		# 가끔 굵은 빗방울 똑
		var drip := 0.0
		if r.randf() < 0.0009:
			drip = r.randf_range(0.3, 0.6)
		var v := clampf((lp2 * 0.9 + drip * white) * 0.55, -1.0, 1.0)
		# 이음매가 안 들리게 앞뒤를 살짝 줄여요
		var edge := minf(1.0, minf(float(i), float(n - i)) / 600.0)
		data.encode_s16(i * 2, int(v * edge * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav

func update_weather(delta: float) -> void:
	if wx_to.is_empty() or player == null:
		return
	if weather_can_change():
		wx_timer -= delta
		if wx_timer <= 0.0:
			wx_timer = rng.randf_range(240.0, 420.0)
			var nxt := roll_weather(weather)
			if nxt != weather:
				set_weather(nxt)
				var msg: String = {"clear": tr("구름이 걷히고 해가 났어요"), "cloudy": tr("하늘에 구름이 잔뜩 꼈어요"), "rain": tr("후드득, 비가 내리기 시작했어요"), "mist": tr("뽀얀 안개가 피어올라요")}[nxt]
				if not mg_active and not in_card:
					float_text(msg, get_viewport().get_visible_rect().size * Vector2(0.5, 0.3), Color(0.9, 0.95, 1.0), 1.0)
	if wx_k < 1.0:
		wx_k = minf(1.0, wx_k + delta / WEATHER_BLEND)
		wx_apply_t -= delta
		# 하늘을 다시 그리는 건 무거워서 0.4초마다만
		if wx_apply_t <= 0.0 or wx_k >= 1.0:
			wx_apply_t = 0.4
			apply_weather_look()
	var rain := float(current_wx()["rain"])
	var wet := rain > 0.05 and not weather_sheltered()
	if rain_fx != null:
		rain_fx.emitting = wet
		rain_fx.global_position = player.global_position + Vector3(0, 9.0, 0) + Vector3(player.velocity.x, 0, player.velocity.z) * 0.5
	if rain_player != null:
		var vol := -80.0
		if rain > 0.05 and sfx_on:
			vol = linear_to_db(rain * (0.35 if weather_sheltered() else 0.7))
		rain_player.volume_db = move_toward(rain_player.volume_db, vol, delta * 30.0)
		if vol > -60.0 and not rain_player.playing:
			rain_player.play()
		elif rain_player.volume_db <= -79.0 and rain_player.playing:
			rain_player.stop()

# 밤하늘의 별 (멀리 둥근 천장에 작은 점들)
func make_stars() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in 420:
		var y := r.randf_range(0.12, 1.0)
		var ang := r.randf() * TAU
		var dir := Vector3(cos(ang) * sqrt(1.0 - y * y), y, sin(ang) * sqrt(1.0 - y * y))
		var c := dir * 260.0
		var s := r.randf_range(0.35, 1.0) * (1.6 if r.randf() < 0.08 else 1.0)
		var u := dir.cross(Vector3.UP).normalized() * s
		if u.length() < 0.01:
			u = Vector3(s, 0, 0)
		var v := dir.cross(u).normalized() * s
		var col := Color(1.0, 0.96, 0.85).lerp(Color(0.8, 0.88, 1.0), r.randf())
		for p in [c - u, c + v, c + u, c - u, c + u, c - v]:
			st.set_color(col)
			st.add_vertex(p)
	star_node = MeshInstance3D.new()
	star_node.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(1, 1, 1, 0)
	star_node.material_override = m
	star_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star_node.visible = false
	add_child(star_node)

# ---------- 땅과 물 셰이더 (그림 같은 풀밭, 땅에 스며든 흙길, 반짝이는 물) ----------

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D splat_tex : filter_linear, repeat_disable;
uniform vec4 world_rect = vec4(-50.0, -50.0, 100.0, 100.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	vec3 mac = texture(macro_tex, p * 0.012).rgb;
	vec3 mac2 = texture(macro_tex, p * 0.05 + 0.37).rgb;
	vec3 g1 = texture(grass_tex, p * 0.16).rgb;
	vec3 g2 = texture(grass_tex, p * 0.047 + 0.5).rgb;
	vec3 grass = mix(g1, g2, 0.35);
	grass *= mix(vec3(0.9, 1.0, 0.92), vec3(1.1, 1.05, 0.84), smoothstep(0.3, 0.75, mac.r));
	grass *= 0.8 + mac2.g * 0.22;
	grass = mix(grass, grass * vec3(0.82, 0.95, 0.9), smoothstep(0.55, 0.85, mac2.r) * 0.6);
	vec2 suv = (p - world_rect.xy) / world_rect.zw;
	vec4 s = texture(splat_tex, suv);
	float inside = step(0.0, suv.x) * step(suv.x, 1.0) * step(0.0, suv.y) * step(suv.y, 1.0);
	s *= inside;
	float tuft = dot(g1, vec3(0.33)) * 2.2 - 0.9;
	float jit = (mac2.b - 0.5) * 0.55 + (texture(macro_tex, p * 0.21).g - 0.5) * 0.5 + tuft * 0.35;
	float dirt_m = smoothstep(0.42, 0.6, s.r + jit);
	float worn = smoothstep(0.0, 0.45, s.r + jit) * (1.0 - dirt_m);
	float mud_m = smoothstep(0.36, 0.66, s.g + jit);
	vec3 dirt = texture(dirt_tex, p * 0.22).rgb * (0.86 + mac.g * 0.16);
	// 발길이 많이 닿는 가운데는 조금 더 진하고 매끈해요
	dirt *= mix(1.0, 0.86, smoothstep(0.8, 1.0, s.r) * (0.5 + 0.5 * mac2.g));
	vec3 mud = texture(dirt_tex, p * 0.3 + 0.2).rgb * vec3(0.6, 0.58, 0.52);
	vec3 col = mix(grass, grass * vec3(0.74, 0.84, 0.8), s.b);
	col = mix(col, col * vec3(1.06, 0.98, 0.76), worn * 0.75);
	col = mix(col, mud, mud_m);
	col = mix(col, dirt, dirt_m);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, mud_m * (1.0 - dirt_m));
	SPECULAR = 0.25;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
uniform sampler2D ripple : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.14, 0.42, 0.62);
uniform vec3 shallow = vec3(0.45, 0.74, 0.84);
uniform int shape = 0;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 flow = vec2(0.035, 0.0);
uniform float foam_amt = 0.7;
uniform float spec = 0.75;
uniform float rough = 0.07;
uniform float mud = 0.0;
uniform float edge_scale = 1.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float edge = 1.0;
	if (shape == 0) {
		edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	} else if (shape == 1) {
		edge = 1.0 - length((wp.xz - area.xy) / area.zw);
	} else {
		vec2 q = abs(wp.xz - area.xy) / area.zw;
		edge = 1.0 - max(q.x, q.y);
	}
	// 가장자리가 반듯한 선이 되지 않게 잔물결처럼 들쭉날쭉
	float wob = texture(ripple, wp.xz * 0.11).g - 0.5;
	edge = clamp(edge * edge_scale + wob * 0.09 - 0.045, 0.0, 1.0);
	vec3 n1 = texture(ripple, wp.xz * 0.16 + TIME * flow).rgb;
	vec3 n2 = texture(ripple, wp.xz * 0.29 + vec2(TIME * 0.013, -TIME * 0.019) - TIME * flow * 0.6).rgb;
	NORMAL_MAP = normalize((n1 + n2) * 0.5);
	NORMAL_MAP_DEPTH = 0.7;
	vec3 col = mix(mix(shallow, deep, 0.75), deep, smoothstep(0.2, 0.6, edge));
	// 물가: 얕은 물 아래 젖은 흙이 비치는 빛깔로 (하얀 테두리 대신)
	vec3 bank = mix(deep, vec3(0.13, 0.14, 0.08), 0.7);
	col = mix(bank, col, smoothstep(0.02, 0.28, edge));
	// 물결이 닿는 곳에만 끊어진 거품이 살짝
	float wave = 0.6 + 0.4 * sin(TIME * 1.6 + wp.x * 1.7 + wp.z * 1.3);
	float lap = smoothstep(0.03, 0.08, edge) * smoothstep(0.16, 0.08, edge);
	float broken = smoothstep(0.52, 0.7, texture(ripple, wp.xz * 0.35 + vec2(TIME * 0.02, 0.0)).b);
	float foam = lap * broken * wave * foam_amt * 0.2;
	col = mix(col, vec3(0.9, 0.95, 0.97), foam);
	// 논물: 흙이 비치는 얼룩
	float blot = texture(ripple, wp.xz * 0.05).r;
	col = mix(col, col * (0.8 + blot * 0.4), mud);
	ALBEDO = col;
	// 물가 얕은 곳은 하늘을 덜 비춰요 (밝은 테두리가 생기지 않게)
	ROUGHNESS = mix(0.95, rough, smoothstep(0.12, 0.5, edge));
	SPECULAR = spec * smoothstep(0.12, 0.5, edge);
	//SOFT ALPHA = smoothstep(0.0, 0.16, edge) * 0.9 + smoothstep(0.16, 0.6, edge) * 0.1;
}
"""

var ground_mat: ShaderMaterial
var ripple_tex: NoiseTexture2D

func make_ground_mat() -> void:
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = sh
	for k in ["grass", "dirt", "macro"]:
		var path := "res://textures/%s.png" % k
		if ResourceLoader.exists(path):
			ground_mat.set_shader_parameter(k + "_tex", load(path))

var water_shaders := {}

# soft: 물가로 갈수록 투명해져 땅과 스르르 섞여요 (넓은 바다 수면처럼 끝이 안 보여야 하는 곳은 false)
func water_material(shape: int, area: Vector4, deep: Color, shallow: Color, flow: Vector2 = Vector2(0.0, 0.0), foam: float = 0.7, soft: bool = true) -> ShaderMaterial:
	if ripple_tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.04
		n.fractal_octaves = 3
		ripple_tex = NoiseTexture2D.new()
		ripple_tex.width = 256
		ripple_tex.height = 256
		ripple_tex.seamless = true
		ripple_tex.as_normal_map = true
		ripple_tex.bump_strength = 6.0
		ripple_tex.noise = n
	if not water_shaders.has(soft):
		var sh := Shader.new()
		sh.code = WATER_SHADER.replace("//SOFT ", "") if soft else WATER_SHADER
		if soft:
			sh.code = sh.code.replace("cull_disabled;", "cull_disabled, depth_draw_opaque;")
		water_shaders[soft] = sh
	var m := ShaderMaterial.new()
	m.shader = water_shaders[soft]
	m.set_shader_parameter("ripple", ripple_tex)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("area", area)
	m.set_shader_parameter("deep", Vector3(deep.r, deep.g, deep.b))
	m.set_shader_parameter("shallow", Vector3(shallow.r, shallow.g, shallow.b))
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("foam_amt", foam)
	return m

# 흙길·진흙·숲 바닥 자리를 그림 한 장(512x512 = 100m)에 칠해서 땅 셰이더에 넘겨요
const SPLAT_N := 512
const SPLAT_SIZE := 100.0
# 흙길 그림이 덮는 땅 영역 (장마다 바꿀 수 있어요: x, z, 한 변 길이)
var splat_rect := Rect2(-50, -50, 100, 100)
var splat_r: PackedFloat32Array
var splat_g: PackedFloat32Array

func splat_stamp(ch: PackedFloat32Array, cx: float, cz: float, r_in: float, r_out: float, strength: float = 1.0) -> void:
	var k := SPLAT_N / splat_rect.size.x
	var px := (cx - splat_rect.position.x) * k
	var pz := (cz - splat_rect.position.y) * k
	var ro := r_out * k
	var x0 := maxi(1, int(px - ro))
	var x1 := mini(SPLAT_N - 2, int(px + ro) + 1)
	var z0 := maxi(1, int(pz - ro))
	var z1 := mini(SPLAT_N - 2, int(pz + ro) + 1)
	for z in range(z0, z1 + 1):
		var dz := (z + 0.5 - pz) / k
		for x in range(x0, x1 + 1):
			var dx := (x + 0.5 - px) / k
			var d := sqrt(dx * dx + dz * dz)
			if d >= r_out:
				continue
			var v := (1.0 - smoothstep(r_in, r_out, d)) * strength
			var i := z * SPLAT_N + x
			if v > ch[i]:
				ch[i] = v

func apply_ground_splat() -> void:
	splat_r = PackedFloat32Array()
	splat_r.resize(SPLAT_N * SPLAT_N)
	splat_g = PackedFloat32Array()
	splat_g.resize(SPLAT_N * SPLAT_N)
	paint_ground_splat()
	var bytes := PackedByteArray()
	bytes.resize(SPLAT_N * SPLAT_N * 4)
	for z in SPLAT_N:
		var wz := splat_rect.position.y + z * splat_rect.size.x / SPLAT_N
		for x in SPLAT_N:
			var forest := splat_forest(splat_rect.position.x + x * splat_rect.size.x / SPLAT_N, wz)
			var i := z * SPLAT_N + x
			bytes[i * 4] = int(splat_r[i] * 255.0)
			bytes[i * 4 + 1] = int(splat_g[i] * 255.0)
			bytes[i * 4 + 2] = int(forest * 255.0)
			bytes[i * 4 + 3] = 255
	var img := Image.create_from_data(SPLAT_N, SPLAT_N, false, Image.FORMAT_RGBA8, bytes)
	ground_mat.set_shader_parameter("splat_tex", ImageTexture.create_from_image(img))
	ground_mat.set_shader_parameter("world_rect", Vector4(splat_rect.position.x, splat_rect.position.y, splat_rect.size.x, splat_rect.size.x))

# ---------- 땅, 풀, 물 질감 ----------

func make_noise_tex(c1: Color, c2: Color, freq: float, seed_v: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 3
	n.seed = seed_v
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, c2)
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.color_ramp = g
	return t

func make_tex_material(tint: Color, tex: Texture2D, tile: float, shiny: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(tile, tile, tile)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	m.metallic_specular = shiny
	return m

func make_surface_materials() -> void:
	var tex := make_noise_tex(Color(0.8, 0.92, 0.7), Color(1.0, 1.0, 0.9), 0.012, 5)
	grass_mat = make_tex_material(Color(0.54, 0.76, 0.4), tex, 0.05)
	forest_mat = make_tex_material(Color(0.46, 0.66, 0.35), tex, 0.06)
	var sand_tex := make_noise_tex(Color(0.9, 0.85, 0.72), Color(1.0, 1.0, 0.95), 0.015, 9)
	sand_mat = make_tex_material(Color(0.78, 0.67, 0.45), sand_tex, 0.07)
	# 물: 일렁이는 무늬 + 반짝임 (_process에서 흘러가요)
	var wtex := make_noise_tex(Color(0.62, 0.8, 0.95), Color(0.95, 1.0, 1.0), 0.045, 3)
	water_mat = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.35, 0.6, 0.85)
	water_mat.albedo_texture = wtex
	water_mat.uv1_scale = Vector3(16, 1.6, 1)
	water_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	water_mat.roughness = 0.22
	water_mat.metallic_specular = 0.7
	make_village_materials()
	make_ground_mat()

# 바람에 살랑이는 풀 더미 (뾰족한 잎 세 개)
func make_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for blade in 6:
		var ang := blade * TAU / 6.0 + r.randf_range(-0.35, 0.35)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-dir.z, 0, dir.x)
		var h := r.randf_range(0.26, 0.52)
		var lean := r.randf_range(0.25, 0.6)
		var base := dir * r.randf_range(0.0, 0.05)
		var w := r.randf_range(0.03, 0.045)
		var pts := []
		for k in 3:
			var t := k / 2.0
			var center := base + dir * lean * h * t * t + Vector3(0, h * t, 0)
			var hw := w * (1.0 - t * 0.92)
			var c := Color(0.5, 0.6, 0.45).lerp(Color(1.0, 1.0, 0.9), t)
			pts.append([center - side * hw, center + side * hw, c])
		for k in 2:
			var p0: Array = pts[k]
			var p1: Array = pts[k + 1]
			for v in [[p0[0], p0[2]], [p0[1], p0[2]], [p1[1], p1[2]], [p0[0], p0[2]], [p1[1], p1[2]], [p1[0], p1[2]]]:
				st.set_normal(Vector3(dir.x * 0.3, 1.0, dir.z * 0.3).normalized())
				st.set_color(v[1])
				st.add_vertex(v[0])
	return st.commit()

var tuft_mat: ShaderMaterial = null

# 바람에 살랑이는 풀 포기 재질 (한 번만 만들어 같이 써요)
func grass_material() -> ShaderMaterial:
	if tuft_mat != null:
		return tuft_mat
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float h = max(VERTEX.y, 0.0);
	float ph = MODEL_MATRIX[3].x * 0.9 + MODEL_MATRIX[3].z * 0.6;
	VERTEX.x += sin(TIME * 1.7 + ph) * 0.09 * h;
	VERTEX.z += cos(TIME * 1.3 + ph) * 0.05 * h;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
	tuft_mat = ShaderMaterial.new()
	tuft_mat.shader = sh
	return tuft_mat

func make_grass(r: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = make_tuft_mesh()
	# 풀이 나면 안 되는 곳: 길, 개울, 다리, 텃밭, 연못
	var keep_out := [
		Rect2(-19.6, -5.8, 4.4, 3.0), Rect2(-10.2, 12.0, 3.4, 2.4),
		Rect2(30.0, -39.0, 7.0, 7.0), Rect2(9.0, -1.5, 10.0, 7.0), Rect2(-15.5, -4.2, 5.5, 4.8)] + house_rects
	var spots := []
	var tries := 0
	var clump := Vector2.ZERO
	var grass_n := GRASS_COUNT / 2 if light_mode else GRASS_COUNT
	while spots.size() < grass_n and tries < grass_n * 4:
		tries += 1
		# 풀은 포기끼리 무리 지어 자라요
		if tries % 5 == 1 or spots.is_empty():
			clump = Vector2(r.randf_range(-38, 38), r.randf_range(-38, 38))
		var p := clump + Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9))
		var ok := true
		# 경계가 반듯하지 않게 조금씩 들쭉날쭉
		var jag := r.randf_range(-0.7, 0.5)
		for k in keep_out:
			if k.grow(jag).has_point(p):
				ok = false
				break
		if ok and absf(p.y - creek_z(p.x)) < creek_half(p.x) + 0.35 + jag * 0.3:
			ok = false
		if ok and near_path(p, -0.1 + jag * 0.5):
			ok = false
		if ok:
			spots.append(p)
	mm.instance_count = spots.size()
	for i in spots.size():
		var p: Vector2 = spots[i]
		var sc := r.randf_range(0.6, 1.25)
		var basis := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.8, 1.3), sc))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(p.x, 0.0, p.y)))
		mm.set_instance_color(i, Color(0.42, 0.66, 0.32).lerp(Color(0.62, 0.82, 0.42), r.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = grass_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# 들꽃 (작은 알록달록 점)
	var wild := []
	var palette := [Color(1.0, 0.8, 0.85), Color(1.0, 0.97, 0.8), Color(0.85, 0.8, 1.0), Color(1.0, 0.9, 0.45), Color(1, 1, 1)]
	for i in 160:
		var p: Vector2 = spots[r.randi() % spots.size()]
		wild.append([Vector3(p.x, 0.13, p.y), Vector3(0.13, 0.1, 0.13), palette[r.randi() % palette.size()]])
	var wmi := add_blobs(self, wild)
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# 블렌더로 만든 나무 (models/trees.glb: 활엽수 2, 소나무 2). 없으면 코드로 그린 나무
var tree_meshes := {}
var tree_tried := false
var leaf_mat: ShaderMaterial
var bark_mat: StandardMaterial3D
var bark_red_mat: StandardMaterial3D

# 나무 모델의 잎 면 가운데 숨은 둥근 덩어리(그림 자리가 한 점이라 단색 공처럼 보임, 버드나무에 있었음)를 빼요.
# 잎 카드는 그림 자리가 넓으니 그대로 남아요.
func strip_leaf_blobs(mesh: Mesh) -> Mesh:
	var am := mesh as ArrayMesh
	if am == null:
		return mesh
	var out := ArrayMesh.new()
	var changed := false
	for i in am.get_surface_count():
		var mat := am.surface_get_material(i)
		var arr := am.surface_get_arrays(i)
		if mat != null and mat.resource_name == "Leaf" and arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_TEX_UV] != null:
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var a := uv[idx[t]]
				var b := uv[idx[t + 1]]
				var c := uv[idx[t + 2]]
				if a.distance_squared_to(b) < 1e-8 and a.distance_squared_to(c) < 1e-8:
					changed = true
					continue
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
			arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(i, mat)
	return out if changed else mesh

func load_trees() -> void:
	tree_tried = true
	if not ResourceLoader.exists("res://models/trees.glb"):
		return
	var root: Node = (load("res://models/trees.glb") as PackedScene).instantiate()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		tree_meshes[node.name] = strip_leaf_blobs((node as MeshInstance3D).mesh)
	root.free()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform float has_tex = 1.0;
void vertex() {
	float h = max(VERTEX.y - 1.6, 0.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = wp.x * 0.35 + wp.z * 0.27;
	VERTEX.x += sin(TIME * 1.3 + ph) * 0.05 * h;
	VERTEX.z += cos(TIME * 1.05 + ph * 1.3) * 0.035 * h;
	// 잎 하나하나도 살랑살랑
	VERTEX.y += sin(TIME * 3.1 + wp.x * 2.3 + wp.z * 1.7) * 0.025 * min(h, 1.0);
}
void fragment() {
	vec4 t = has_tex > 0.5 ? texture(leaf_tex, UV) : vec4(1.0);
	if (t.a < 0.45) {
		discard;
	}
	ALBEDO = t.rgb * COLOR.rgb * (has_tex > 0.5 ? 1.05 : 0.75);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
"""
	leaf_mat = ShaderMaterial.new()
	leaf_mat.shader = sh
	var lt: Texture2D = tex_or("leaves", null)
	leaf_mat.set_shader_parameter("leaf_tex", lt)
	leaf_mat.set_shader_parameter("has_tex", 1.0 if lt != null else 0.0)
	bark_mat = make_tex_material(Color(0.5, 0.35, 0.22), wood_mat.albedo_texture, 1.6)
	bark_red_mat = make_tex_material(Color(0.66, 0.38, 0.24), wood_mat.albedo_texture, 1.6)

func make_tree(pos: Vector3, kind: String = "") -> void:
	if not tree_tried:
		load_trees()
	var tree := StaticBody3D.new()
	tree.position = pos
	add_child(tree)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 2.0
	col.shape = shape
	col.position.y = 1.0
	tree.add_child(col)
	if tree_meshes.size() >= 4:
		var pine := rng.randf() < 0.4
		var key := ("Pine" if pine else "Broad") + str(rng.randi() % 2)
		if kind != "" and tree_meshes.has(kind):
			key = kind
		var mi := MeshInstance3D.new()
		mi.mesh = tree_meshes[key]
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var nm := m.resource_name if m != null else ""
			if nm == "Leaf" or nm == "Needle":
				mi.set_surface_override_material(i, leaf_mat)
			elif nm == "BarkRed":
				mi.set_surface_override_material(i, bark_red_mat)
			else:
				mi.set_surface_override_material(i, bark_mat)
		mi.rotation.y = rng.randf() * TAU
		var sc := rng.randf_range(0.78, 1.02)
		mi.scale = Vector3(sc, sc * rng.randf_range(0.95, 1.12), sc)
		tree.add_child(mi)
		return
	var pine := rng.randf() < 0.4  # 소나무
	var trunk_h := 3.4 if pine else 2.3
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.38
	cyl.height = trunk_h
	cyl.radial_segments = 8
	trunk.mesh = cyl
	var bark := Color(0.52, 0.33, 0.2) if pine else Color(0.45, 0.31, 0.19)
	trunk.material_override = make_color(bark)
	trunk.position.y = trunk_h / 2.0
	if pine:
		trunk.rotation_degrees = Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-6, 6))
	tree.add_child(trunk)
	var blobs := []
	var base_y := trunk_h + 0.2
	if pine:
		# 넓적하게 층층이 퍼진 소나무 잎
		var tone := rng.randf_range(0.0, 0.06)
		for i in 4:
			var w := 3.0 - i * 0.55
			blobs.append([Vector3(rng.randf_range(-0.25, 0.25), base_y - 0.3 + i * 0.62, rng.randf_range(-0.25, 0.25)), Vector3(w, 0.95, w * 0.92), Color(0.14 + tone + i * 0.02, 0.38 + i * 0.03, 0.24)])
		blobs.append([Vector3(0.4, base_y + 0.5, 0.2), Vector3(1.5, 0.8, 1.3), Color(0.2 + tone, 0.46, 0.27)])
	else:
		var hue := rng.randf_range(0.0, 0.08)
		var spread := rng.randf_range(0.8, 1.1)
		blobs.append([Vector3(0, base_y + 0.7, 0), Vector3(2.9, 2.5, 2.9), Color(0.2 + hue, 0.5 + hue, 0.22)])
		for i in 5:
			var a := i * TAU / 5.0 + rng.randf() * 0.5
			var up := rng.randf_range(0.2, 1.4)
			blobs.append([Vector3(cos(a) * spread, base_y + up, sin(a) * spread), Vector3(rng.randf_range(1.5, 2.0), rng.randf_range(1.3, 1.7), rng.randf_range(1.5, 2.0)), Color(0.24 + hue, 0.55 + hue * 0.8, 0.25)])
		blobs.append([Vector3(rng.randf_range(-0.3, 0.3), base_y + 1.9, rng.randf_range(-0.3, 0.3)), Vector3(1.7, 1.2, 1.7), Color(0.4 + hue, 0.7, 0.3)])
	var canopy := add_blobs(tree, blobs)
	sway_items.append([canopy, canopy.position, 0, pos.x * 0.7 + pos.z * 0.5, 0.6])

# ---------- 사람 만들기 (둥글둥글한 덩어리를 한 번에 그려요) ----------

# 종류(kind)마다 옷, 머리, 모자를 다르게 해요. 키는 2, 발이 -1, 정수리가 +1 쯤이에요
func person_parts(kind: String, c: Color) -> Dictionary:
	var items := []
	var outfit := []
	var skin := Color(0.99, 0.83, 0.69)
	var top := c
	var bottom := Color(0.82, 0.78, 0.66)
	var shoe := Color(0.35, 0.27, 0.2)
	var hair_c := Color(0.12, 0.09, 0.09)
	var hair := "short"
	var hat := ""
	var long_coat := false
	var skirt := false
	var mustache := false
	var beard := false
	match kind:
		"hero":
			top = Color(0.25, 0.42, 0.78)
			bottom = Color(0.3, 0.32, 0.42)
			shoe = Color(0.96, 0.96, 0.96)
		"heungbu":
			top = Color(0.84, 0.72, 0.5)
			bottom = Color(0.7, 0.62, 0.48)
			hair = "topknot"
			hat = "band"
		"nolbu":
			top = Color(0.78, 0.2, 0.22)
			long_coat = true
			hair = "topknot"
			hat = "gat"
			mustache = true
		"wife":
			top = Color(0.97, 0.82, 0.75)
			bottom = c
			skirt = true
			hair = "bun"
		"suni":
			top = Color(0.97, 0.95, 0.85)
			bottom = c
			skirt = true
			hair = "bun"
		"ong":
			top = Color(0.92, 0.9, 0.84)
			bottom = c
			skirt = true
			hair = "bun"
			hair_c = Color(0.84, 0.84, 0.88)
		"kim":
			hat = "gat"
			hair = "topknot"
		"park":
			hair = "topknot"
			hair_c = Color(0.86, 0.86, 0.9)
			beard = true
		"merchant", "woodman":
			hat = "band"
			hair = "topknot"
		"fisher":
			hat = "gat"
			hair = "topknot"
			hair_c = Color(0.86, 0.86, 0.9)
			beard = true
		"choi":
			hat = "band"
			hair = "topknot"
			hair_c = Color(0.8, 0.8, 0.84)
			mustache = true
			bottom = Color(0.86, 0.82, 0.7)
		"sansin":
			top = Color(0.96, 0.96, 1.0)
			long_coat = true
			hair = "topknot"
			hair_c = Color(0.95, 0.95, 0.97)
			beard = true
		"dokkaebi":
			skin = Color(0.35, 0.78, 0.72)
			top = skin
			bottom = Color(1.0, 0.72, 0.18)
			shoe = skin
			hair = "short"
			hair_c = Color(0.1, 0.1, 0.16)
	var limbs := []
	var eyes := []
	# 다리와 신발 (걸을 때 번갈아 움직여요)
	var leg_idx := {-1.0: [], 1.0: []}
	if not (long_coat or skirt):
		for sx in [-1.0, 1.0]:
			items.append([Vector3(sx * 0.17, -0.78, 0), Vector3(0.3, 0.46, 0.34), bottom])
			leg_idx[sx].append(items.size() - 1)
	for sx in [-1.0, 1.0]:
		items.append([Vector3(sx * 0.17, -0.93, 0.07), Vector3(0.32, 0.2, 0.46), shoe])
		leg_idx[sx].append(items.size() - 1)
		limbs.append({"idx": leg_idx[sx], "pivot": Vector3(sx * 0.17, -0.55, 0), "sx": sx, "arm": false})
	# 몸통
	if skirt:
		items.append([Vector3(0, -0.52, 0), Vector3(1.1, 0.9, 0.95), bottom])
		items.append([Vector3(0, -0.12, 0), Vector3(0.82, 0.56, 0.62), top])
	elif long_coat:
		var w := 1.0
		if kind == "nolbu":
			w = 1.15
		items.append([Vector3(0, -0.42, 0), Vector3(0.9 * w, 1.1, 0.8), top])
	else:
		items.append([Vector3(0, -0.28, 0), Vector3(0.86, 0.8, 0.62), top])
	outfit.append(items.size() - 1)
	# 팔과 손
	for sx in [-1.0, 1.0]:
		items.append([Vector3(sx * 0.5, -0.22, 0), Vector3(0.26, 0.58, 0.28), top, Vector3(0, 0, sx * 12.0)])
		outfit.append(items.size() - 1)
		var arm_i := items.size() - 1
		items.append([Vector3(sx * 0.57, -0.5, 0.03), Vector3(0.2, 0.2, 0.2), skin])
		limbs.append({"idx": [arm_i, items.size() - 1], "pivot": Vector3(sx * 0.5, 0.04, 0), "sx": sx, "arm": true})
	# 머리와 얼굴
	items.append([Vector3(0, 0.52, 0), Vector3(0.92, 0.88, 0.88), skin])
	for sx in [-1.0, 1.0]:
		# 크고 또랑또랑한 눈 + 반짝이는 하이라이트 + 눈썹 + 볼터치
		items.append([Vector3(sx * 0.2, 0.5, 0.395), Vector3(0.14, 0.2, 0.08), Color(0.1, 0.07, 0.07)])
		eyes.append(items.size() - 1)
		items.append([Vector3(sx * 0.2 + 0.03, 0.56, 0.43), Vector3(0.06, 0.07, 0.04), Color(1, 1, 1)])
		eyes.append(items.size() - 1)
		items.append([Vector3(sx * 0.2, 0.69, 0.365), Vector3(0.15, 0.04, 0.05), hair_c, Vector3(0, 0, -sx * 8.0)])
		items.append([Vector3(sx * 0.31, 0.37, 0.33), Vector3(0.17, 0.1, 0.06), Color(1.0, 0.6, 0.58)])
	items.append([Vector3(0, 0.3, 0.405), Vector3(0.13, 0.06, 0.05), Color(0.82, 0.3, 0.32)])
	# 머리카락
	items.append([Vector3(0, 0.62, -0.07), Vector3(0.98, 0.78, 0.92), hair_c])
	if hair == "short":
		for sx in [-1.0, 1.0]:
			items.append([Vector3(sx * 0.2, 0.8, 0.26), Vector3(0.36, 0.22, 0.28), hair_c])
	elif hair == "topknot":
		items.append([Vector3(0, 1.06, -0.02), Vector3(0.28, 0.3, 0.28), hair_c])
	elif hair == "bun":
		items.append([Vector3(0, 0.5, -0.5), Vector3(0.32, 0.32, 0.32), hair_c])
	# 모자와 수염
	if hat == "gat":
		items.append([Vector3(0, 0.98, 0), Vector3(1.35, 0.08, 1.35), Color(0.1, 0.08, 0.08)])
		items.append([Vector3(0, 1.14, 0), Vector3(0.5, 0.36, 0.5), Color(0.14, 0.11, 0.11)])
	elif hat == "band":
		for a in range(-4, 5):
			var ang := deg_to_rad(a * 20.0)
			items.append([Vector3(sin(ang) * 0.38, 0.78, cos(ang) * 0.37), Vector3(0.17, 0.1, 0.17), Color(0.94, 0.92, 0.86)])
	if mustache:
		items.append([Vector3(0, 0.4, 0.42), Vector3(0.4, 0.07, 0.06), Color(0.12, 0.09, 0.09)])
	if beard:
		items.append([Vector3(0, 0.2, 0.34), Vector3(0.4, 0.6, 0.2), hair_c])
	# 사람마다 다른 소품
	if kind == "hero":
		items.append([Vector3(0, -0.02, 0.26), Vector3(0.42, 0.2, 0.22), Color(0.97, 0.97, 0.97)])
		items.append([Vector3(-0.62, -0.45, -0.1), Vector3(0.3, 0.4, 0.36), Color(0.95, 0.8, 0.25)])
		items.append([Vector3(-0.62, -0.3, -0.1), Vector3(0.32, 0.16, 0.38), Color(0.85, 0.65, 0.15)])
	elif kind == "heungbu":
		items.append([Vector3(0.2, -0.18, 0.3), Vector3(0.2, 0.2, 0.08), Color(0.55, 0.65, 0.72)])
		items.append([Vector3(-0.22, -0.42, 0.28), Vector3(0.22, 0.22, 0.08), Color(0.78, 0.55, 0.4)])
	elif kind == "dokkaebi":
		for sx in [-1.0, 1.0]:
			items.append([Vector3(sx * 0.2, 1.0, 0.0), Vector3(0.14, 0.36, 0.14), Color(1.0, 0.9, 0.3), Vector3(0, 0, -sx * 20.0)])
			items.append([Vector3(sx * 0.08, 0.31, 0.4), Vector3(0.05, 0.1, 0.04), Color(1, 1, 1)])
		items.append([Vector3(0.72, -0.2, 0.15), Vector3(0.22, 0.9, 0.22), Color(0.5, 0.33, 0.2), Vector3(0, 0, -8.0)])
	return {"items": items, "outfit": outfit, "limbs": limbs, "eyes": eyes}

# 블렌더로 만든 인물 (models/characters.glb). 몸, 눈, 팔 둘, 다리 둘로 나뉘어 있어요
var char_lib := {}
var char_tried := false
const FIXED_LOOK := ["hero", "heungbu", "nolbu", "sansin", "dokkaebi"]

func load_chars() -> void:
	char_tried = true
	if not ResourceLoader.exists("res://models/characters.glb"):
		return
	var root: Node = (load("res://models/characters.glb") as PackedScene).instantiate()
	for holder in root.find_children("Char_*", "", true, false):
		var kind := String(holder.name).substr(5)
		var parts := {}
		for ch in holder.get_children():
			if ch is MeshInstance3D:
				var nm := String(ch.name)
				parts[nm.substr(nm.rfind("_") + 1)] = [(ch as MeshInstance3D).mesh, (ch as Node3D).transform]
		char_lib[kind] = parts
	root.free()

# 젤다처럼 빛과 그림자가 또렷하게 나뉘는 셀 셰이딩 + 가장자리 빛
var toon_cache := {}
const CHAR_TOON := false   # true 로 바꾸면 셀 셰이딩

func toon_of(m: Material) -> Material:
	if m == null or not CHAR_TOON:
		return m
	if toon_cache.has(m):
		return toon_cache[m]
	var t: StandardMaterial3D
	if m is StandardMaterial3D:
		t = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		t = StandardMaterial3D.new()
	t.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	t.specular_mode = BaseMaterial3D.SPECULAR_TOON
	t.metallic_specular = 0.25
	t.roughness = maxf(t.roughness, 0.6)
	t.rim_enabled = true
	t.rim = 0.22
	t.rim_tint = 0.5
	toon_cache[m] = t
	return t

# Meshy로 만든 주인공: 뼈대(Skeleton3D)를 돌려서 걷고 뛰어요
const RIG_BONES := ["hips", "spine", "head", "armL", "foreL", "handL", "armR", "foreR", "handR", "thighL", "shinL", "footL", "thighR", "shinR", "footR"]
# Meshy 가 넣어 준 뼈대(믹사모 이름)를 우리 이름에 맞춰요. 우리 L 은 모델의 -x 쪽 = 믹사모의 Right 예요
const MIXAMO_BONES := {
	"hips": "mixamorig_Hips", "spine": "mixamorig_Spine1", "head": "mixamorig_Head",
	"armL": "mixamorig_RightArm", "foreL": "mixamorig_RightForeArm", "handL": "mixamorig_RightHand",
	"armR": "mixamorig_LeftArm", "foreR": "mixamorig_LeftForeArm", "handR": "mixamorig_LeftHand",
	"thighL": "mixamorig_RightUpLeg", "shinL": "mixamorig_RightLeg", "footL": "mixamorig_RightFoot",
	"thighR": "mixamorig_LeftUpLeg", "shinR": "mixamorig_LeftLeg", "footR": "mixamorig_LeftFoot",
}

func make_rigged_model(parent: Node3D, file: String) -> Node3D:
	var path := "res://models/%s.glb" % file
	if not ResourceLoader.exists(path):
		return null
	var body := Node3D.new()
	body.position.y = 1.0
	parent.add_child(body)
	var inst := (load(path) as PackedScene).instantiate()
	body.add_child(inst)
	var found := inst.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		body.queue_free()
		return null
	var skel: Skeleton3D = found[0]
	var bones := {}
	var mixamo := skel.find_bone("mixamorig_Hips") >= 0
	for bn in RIG_BONES:
		var i := skel.find_bone(MIXAMO_BONES[bn] if mixamo else bn)
		if i >= 0:
			bones[bn] = [i, skel.get_bone_rest(i).basis.get_rotation_quaternion(), skel.get_bone_global_rest(i).basis.orthonormalized().inverse(), skel.get_bone_global_rest(i).basis.y.normalized()]
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.set_meta("skel", skel)
	body.set_meta("bones", bones)
	# Meshy 동작(걷기·뛰기)이 들어 있으면 틀 준비를 해요
	var players := inst.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var ap: AnimationPlayer = players[0]
		for an in ap.get_animation_list():
			var a := ap.get_animation(an)
			a.loop_mode = Animation.LOOP_LINEAR
		ap.playback_default_blend_time = 0.25
		body.set_meta("anim", ap)
		if file.begins_with("hero"):
			find_step_times(body)
	return body

# 가만히 서 있는 자세(코드로 만든 자세)를 동작 클립으로 만들어, 걷기와 부드럽게 섞이게 해요
func make_idle_clip(body: Node3D) -> void:
	if not body.has_meta("anim"):
		return
	var ap: AnimationPlayer = body.get_meta("anim")
	var skel: Skeleton3D = body.get_meta("skel")
	skel.reset_bone_poses()
	body.set_meta("gait", [0.0, 0.0, 0.0])
	pose_rig(body, 0.0, 0.0)
	var root: Node = ap.get_node(ap.root_node)
	var spath := str(root.get_path_to(skel))
	var a := Animation.new()
	a.length = 3.0
	a.loop_mode = Animation.LOOP_LINEAR
	var bones: Dictionary = body.get_meta("bones")
	for bi in skel.get_bone_count():
		var bname := skel.get_bone_name(bi)
		if bname.contains("Hand") and not bname.ends_with("Hand"):
			continue
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath(spath + ":" + bname))
		var q := skel.get_bone_pose_rotation(bi)
		a.rotation_track_insert_key(t, 0.0, q)
		# 숨 쉬듯 가슴과 팔이 살짝 오르내려요
		var breathe := Quaternion.IDENTITY
		if bones.has("spine") and bi == (bones["spine"] as Array)[0]:
			breathe = Quaternion(Vector3.RIGHT, -0.03)
		a.rotation_track_insert_key(t, 1.5, q * breathe)
		a.rotation_track_insert_key(t, 3.0, q)
	var hip_i: int = (bones["hips"] as Array)[0]
	var pt := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pt, NodePath(spath + ":" + skel.get_bone_name(hip_i)))
	a.position_track_insert_key(pt, 0.0, skel.get_bone_rest(hip_i).origin)
	var lib: AnimationLibrary
	if ap.has_animation_library(""):
		lib = ap.get_animation_library("")
	else:
		lib = AnimationLibrary.new()
		ap.add_animation_library("", lib)
	lib.add_animation("Idle", a)
	skel.reset_bone_poses()
	ap.play("Idle")

# 걷기·뛰기·서 있기를 동작 클립으로 틀어요. 동작 클립이 없거나 특별한 자세일 땐 false
func drive_anim(body: Node3D, moving: float, run: float, speed_ratio: float) -> bool:
	if not body.has_meta("anim"):
		return false
	var ap: AnimationPlayer = body.get_meta("anim")
	var want := "Idle"
	if moving > 0.35:
		want = "Running" if run > 0.5 and ap.has_animation("Running") else "Walking"
	if body == player_body and swimming and ap.has_animation("Swimming"):
		if ap.current_animation != "Swimming" or not ap.is_playing():
			ap.play("Swimming")
		ap.speed_scale = lerpf(0.45, 1.15, clampf(moving, 0.0, 1.0))
		body.set_meta("anim_on", true)
		return true
	if not ap.has_animation(want):
		return false
	if ap.current_animation != want or not ap.is_playing():
		ap.play(want)
	ap.speed_scale = 1.0 if want == "Idle" else clampf(speed_ratio, 0.6, 1.8)
	body.set_meta("anim_on", true)
	return true

# 걷기·뛰기 동작에서 발이 땅에 닿는 순간(0~1)을 미리 찾아 둬요. 발자국 소리를 그때 울려요
func find_step_times(body: Node3D) -> void:
	var ap: AnimationPlayer = body.get_meta("anim")
	var skel: Skeleton3D = body.get_meta("skel")
	var bones: Dictionary = body.get_meta("bones")
	if not bones.has("footL") or not bones.has("footR"):
		return
	var out := {}
	for clip in ["Walking", "Running"]:
		if not ap.has_animation(clip):
			continue
		var length := ap.get_animation(clip).length
		ap.play(clip)
		var n := 48
		var ys := {"footL": [], "footR": []}
		for i in n:
			ap.seek(length * i / n, true)
			for f in ys:
				var bi: int = (bones[f] as Array)[0]
				(ys[f] as Array).append(skel.get_bone_global_pose(bi).origin.y)
		var times := []
		for f in ys:
			var arr: Array = ys[f]
			# 발이 가장 낮아지기 시작하는 때 = 땅을 딛는 순간
			var lo: float = arr.min()
			var hi: float = arr.max()
			var th := lo + (hi - lo) * 0.12
			for i in n:
				var prev: float = arr[(i - 1 + n) % n]
				if arr[i] <= th and prev > th:
					times.append(float(i) / n)
		out[clip] = times
		ap.stop()
	skel.reset_bone_poses()
	body.set_meta("step_times", out)
	body.set_meta("step_last", 0.0)

func anim_footsteps(on_ground: bool) -> void:
	if not player_body.has_meta("step_times"):
		return
	var ap: AnimationPlayer = player_body.get_meta("anim")
	var st: Dictionary = player_body.get_meta("step_times")
	var clip := String(ap.current_animation)
	if not st.has(clip) or not on_ground:
		player_body.set_meta("step_last", -1.0)
		return
	var length := ap.current_animation_length
	var now := fposmod(ap.current_animation_position / maxf(length, 0.001), 1.0)
	var last: float = player_body.get_meta("step_last", -1.0)
	player_body.set_meta("step_last", now)
	if last < 0.0:
		return
	for t in st[clip]:
		var hit: bool = (last < now and t > last and t <= now) or (last > now and (t > last or t <= now))
		if hit:
			sfx("step", rng.randf_range(0.85, 1.15) * (1.08 if clip == "Running" else 1.0))

# 동작 클립을 멈추고 코드로 자세를 잡을 준비 (점프·미니게임)
func stop_anim(body: Node3D) -> void:
	if not body.has_meta("anim") or not body.get_meta("anim_on", false):
		return
	var ap: AnimationPlayer = body.get_meta("anim")
	ap.stop()
	(body.get_meta("skel") as Skeleton3D).reset_bone_poses()
	body.set_meta("anim_on", false)

# 뼈를 모델 기준 축으로 돌려요. turns = [[축, 각도], ...]
func turn_bone(skel: Skeleton3D, bones: Dictionary, bn: String, turns: Array) -> void:
	if not bones.has(bn):
		return
	var b: Array = bones[bn]
	var q: Quaternion = b[1]
	var inv: Basis = b[2]
	for tr in turns:
		var ang: float = tr[1]
		if absf(ang) > 0.0001:
			q = q * Quaternion((inv * (tr[0] as Vector3)).normalized(), ang)
	skel.set_bone_pose_rotation(b[0], q)

# ---------- 사람 걸음 자료로 만든 걷기·달리기 ----------
# 한 걸음 주기(0~1, 0 = 발뒤꿈치가 닿는 순간)마다 엉덩이·무릎·발목이 몇 도인지 (보행 분석 자료를 단순하게)
const GAIT_WALK := {
	"hip": [[0.0, 30.0], [0.1, 26.0], [0.2, 17.0], [0.3, 8.0], [0.4, 0.0], [0.5, -8.0], [0.55, -10.0], [0.62, -2.0], [0.7, 12.0], [0.8, 26.0], [0.88, 31.0], [1.0, 30.0]],
	"knee": [[0.0, 5.0], [0.08, 15.0], [0.15, 19.0], [0.25, 12.0], [0.4, 5.0], [0.5, 8.0], [0.58, 30.0], [0.65, 52.0], [0.72, 61.0], [0.8, 50.0], [0.88, 25.0], [0.95, 8.0], [1.0, 5.0]],
	"ankle": [[0.0, 0.0], [0.06, -6.0], [0.12, -3.0], [0.3, 6.0], [0.45, 10.0], [0.52, 6.0], [0.58, -8.0], [0.63, -18.0], [0.7, -8.0], [0.78, 0.0], [1.0, 0.0]],
}
const GAIT_RUN := {
	"hip": [[0.0, 32.0], [0.15, 18.0], [0.3, 0.0], [0.4, -10.0], [0.5, 0.0], [0.6, 22.0], [0.72, 42.0], [0.85, 40.0], [1.0, 32.0]],
	"knee": [[0.0, 22.0], [0.15, 40.0], [0.3, 25.0], [0.4, 15.0], [0.5, 45.0], [0.6, 85.0], [0.7, 100.0], [0.8, 75.0], [0.9, 35.0], [1.0, 22.0]],
	"ankle": [[0.0, 2.0], [0.15, 14.0], [0.3, 6.0], [0.4, -20.0], [0.5, -12.0], [0.65, 2.0], [0.85, 4.0], [1.0, 2.0]],
}

# 표에서 부드럽게 값을 읽어요 (캣멀-롬 곡선)
func gait_at(tab: Array, p: float) -> float:
	p = fposmod(p, 1.0)
	var n := tab.size()
	for i in n - 1:
		var a: Array = tab[i]
		var b: Array = tab[i + 1]
		if p >= a[0] and p <= b[0]:
			var t: float = (p - a[0]) / maxf(b[0] - a[0], 0.0001)
			var a0: float = (tab[i - 1] as Array)[1] if i > 0 else (tab[n - 2] as Array)[1]
			var b1: float = (tab[i + 2] as Array)[1] if i + 2 < n else (tab[1] as Array)[1]
			var y0: float = a[1]
			var y1: float = b[1]
			var t2 := t * t
			var t3 := t2 * t
			return 0.5 * ((2.0 * y0) + (-a0 + y1) * t + (2.0 * a0 - 5.0 * y0 + 4.0 * y1 - b1) * t2 + (-a0 + 3.0 * y0 - 3.0 * y1 + b1) * t3)
	return (tab[0] as Array)[1]

func gait_angle(key: String, p: float, run: float) -> float:
	return lerpf(gait_at(GAIT_WALK[key], p), gait_at(GAIT_RUN[key], p), run)

func pose_rig(body: Node3D, swing: float, arm_up: float) -> void:
	var skel: Skeleton3D = body.get_meta("skel")
	var bones: Dictionary = body.get_meta("bones")
	var a := arm_up
	# 걸음 정보: [주기 위치, 얼마나 걷는지 0~1, 달리기 정도 0~1]
	var gait: Array = body.get_meta("gait", [0.0, absf(swing), 0.0])
	var phase: float = gait[0]
	var amt: float = gait[1]
	var run: float = gait[2]
	var hips_deg := {}
	for side in ["R", "L"]:
		var p := phase + (0.0 if side == "R" else 0.5)
		hips_deg[side] = gait_angle("hip", p, run)
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var lead: bool = side == "L"
		var p := phase + (0.0 if side == "R" else 0.5)
		# 다리: 서 있을 땐 무릎을 살짝 굽힌 자세, 걸으면 자료대로
		var hip_r := deg_to_rad(hips_deg[side])
		var knee_r := deg_to_rad(gait_angle("knee", p, run))
		var ank_r := deg_to_rad(gait_angle("ankle", p, run))
		var thigh := lerpf(-0.14, -hip_r, amt)
		var knee := lerpf(0.26, knee_r, amt)
		var foot := lerpf(-(thigh + knee) * 0.9 - 0.02, -ank_r, amt)
		turn_bone(skel, bones, "thigh" + side, [[Vector3.RIGHT, lerpf(thigh, -0.5 if lead else -0.2, a)]])
		turn_bone(skel, bones, "shin" + side, [[Vector3.RIGHT, lerpf(knee, 0.85 if lead else 0.5, a)]])
		turn_bone(skel, bones, "foot" + side, [[Vector3.RIGHT, lerpf(foot, 0.3, a)]])
		# 팔: 반대쪽 다리와 함께 앞뒤로. 앞으로 갈 땐 위팔이 더 올라오고 팔꿈치가 굽어요. 달리면 팔꿈치를 직각으로
		var opp: float = hips_deg["L" if side == "R" else "R"]
		var fwd := clampf((opp - 10.0) / 20.0, -1.0, 1.0) * amt
		var amp := lerpf(0.42, 0.5, run)
		var arm_swing := -fwd * amp * lerpf(1.35, 1.1, run) * (1.0 if fwd > 0.0 else 0.6) - 0.06 - run * 0.08 * amt
		var arm_down: float = body.get_meta("arm_down", 0.44)
		var arm_adj: float = body.get_meta("arm_adj", 0.0)
		var down := -sx * (lerpf(lerpf(arm_down, arm_down + 0.08, run * amt), 0.25, a) - arm_adj)
		var twist: Vector3 = (bones["arm" + side] as Array)[3] if bones.has("arm" + side) else Vector3.UP
		turn_bone(skel, bones, "arm" + side, [[Vector3.RIGHT, lerpf(arm_swing, -0.35, a)], [Vector3.BACK, down], [twist, sx * 0.9]])
		var elbow := lerpf(-0.3 - maxf(fwd, 0.0) * 0.5, -1.35 + maxf(fwd, 0.0) * 0.2, run * amt)
		turn_bone(skel, bones, "fore" + side, [[Vector3.RIGHT, lerpf(elbow, -0.9, a)]])
	# 골반은 앞으로 나간 다리 쪽으로 살짝 돌고, 어깨(가슴)는 반대로 비틀어요. 달리면 몸을 앞으로 기울여요
	var yaw: float = (hips_deg["R"] - hips_deg["L"]) / 40.0 * lerpf(0.07, 0.11, run) * amt
	turn_bone(skel, bones, "hips", [[Vector3.UP, yaw]])
	turn_bone(skel, bones, "spine", [[Vector3.UP, -yaw * 1.8], [Vector3.RIGHT, a * 0.06 + run * amt * 0.14]])
	turn_bone(skel, bones, "head", [[Vector3.UP, yaw * 0.8], [Vector3.RIGHT, -a * 0.1 - run * amt * 0.08]])

# 몸이 위아래로 오르내리는 높이 (걷기: 한 발로 설 때 높고, 달리기: 공중에 뜰 때 높아요)
func gait_bob(phase: float, run: float) -> float:
	var walk_b := -cos(phase * TAU * 2.0) * 0.022
	var run_b := cos((phase - 0.45) * TAU * 2.0) * 0.05
	return lerpf(walk_b, run_b, run)

# 뼈대를 넣은 Meshy 인물 모델: 모델 크기, 팔을 얼마나 내리는지(A자 자세가 모델마다 달라요)
const RIGGED_PEOPLE := {
	"hero": {"scale": 1.27, "offset": -1.0, "arm_down": 0.44, "arm_adj": 0.31, "idle_clip": true},
	"hero_girl": {"scale": 1.12, "offset": -1.0, "arm_down": 0.44, "arm_adj": 0.31, "idle_clip": true},
	"heungbu": {"scale": 1.25, "arm_down": 0.3},
	"nolbu": {"scale": 1.0, "arm_down": 0.22},
	"wife": {"scale": 1.2, "arm_down": 0.04},
	"dokkaebi": {"scale": 1.0, "arm_down": 0.08},
	"sansin": {"scale": 1.1, "arm_down": 0.0},
	"mom": {"scale": 1.25, "arm_down": 0.18},
	"oppa": {"scale": 1.25, "arm_down": 0.2},
	"nui": {"scale": 1.25, "arm_down": 0.2},
	"tiger": {"scale": 1.45, "arm_down": 0.05},
	"tigermom": {"scale": 1.45, "arm_down": 0.08},
	"jara": {"scale": 1.2, "arm_down": 0.15},
	"rabbit": {"scale": 1.1, "arm_down": 0.16},
	"yongwang": {"scale": 1.5, "arm_down": 0.0},
	"octopus": {"scale": 1.45, "arm_down": 0.04},
	"crab": {"scale": 1.15, "arm_down": 0.04},
	"flatfish": {"scale": 1.35, "arm_down": 0.0},
	"haenyeo": {"scale": 1.2, "arm_down": 0.25},
	"storyteller": {"scale": 1.1, "arm_down": 0.2},
	"tailor": {"scale": 1.2, "arm_down": 0.2},
	"herbalist": {"scale": 1.2, "arm_down": 0.2},
	"seafisher": {"scale": 1.25, "arm_down": 0.2},
}

# 마을 사람: 기본 체형 5개(Meshy)를 옷 색, 모자, 수염만 바꿔 여러 사람으로 써요
# hat_y: 머리카락 꼭대기 높이, chin/front: 턱 높이와 얼굴 앞쪽 (모델 키 2, 발 -1 기준)
const VIL_BASE := {
	"vil_man": {"arm_down": 0.2, "hat_y": 0.83, "head_r": 0.31, "chin": 0.3, "front": 0.26},
	"vil_woman": {"arm_down": 0.2, "hat_y": 0.98, "head_r": 0.37, "chin": 0.28, "front": 0.3},
	"vil_grandpa": {"arm_down": 0.16, "hat_y": 0.86, "head_r": 0.35, "chin": 0.22, "front": 0.3},
	"vil_grandma": {"arm_down": 0.2, "hat_y": 0.98, "head_r": 0.38, "chin": 0.3, "front": 0.33},
	"vil_child": {"arm_down": 0.2, "hat_y": 0.98, "head_r": 0.4, "chin": 0.28, "front": 0.31},
}
const VILLAGERS_KO := {
	"suni": {"base": "vil_woman", "scale": 1.2, "bottom": Color(0.6, 0.7, 0.9)},
	"ong": {"base": "vil_grandma", "scale": 1.15, "bottom": Color(0.66, 0.56, 0.62)},
	"kim": {"base": "vil_man", "scale": 1.2, "bottom": Color(0.72, 0.64, 0.48), "hat": "straw"},
	"merchant": {"base": "vil_man", "scale": 1.2, "top": Color(0.45, 0.68, 0.5), "hat": "pae"},
	"woodman": {"base": "vil_man", "scale": 1.32, "top": Color(0.78, 0.62, 0.45), "bottom": Color(0.6, 0.5, 0.4), "hat": "band"},
	"park": {"base": "vil_grandpa", "scale": 1.2, "top": Color(0.6, 0.72, 0.9), "hat": "gat", "beard": 0.8},
	"fisher": {"base": "vil_grandpa", "scale": 1.2, "top": Color(0.62, 0.74, 0.62), "hat": "sat", "beard": 1.0},
	"choi": {"base": "vil_grandpa", "scale": 1.22, "top": Color(0.42, 0.7, 0.64), "hat": "tang", "beard": 1.4},
	"kid1": {"base": "vil_child", "scale": 1.25, "bottom": Color(0.8, 0.7, 0.55)},
	"kid2": {"base": "vil_child", "scale": 1.25, "top": Color(1.0, 0.72, 0.8), "bottom": Color(0.98, 0.88, 0.6)},
	"dori": {"base": "vil_child", "scale": 1.25, "top": Color(0.62, 0.78, 1.0)},
	"kid": {"base": "vil_child", "scale": 1.25, "top": Color(1.0, 0.9, 0.6)},
	# 이야기골: 흥부네 박에서 나와 집을 지어 준 목수 영감 (2026-12-02, 내 집 고치기)
	"moksu": {"base": "vil_grandpa", "scale": 1.2, "top": Color(0.74, 0.6, 0.42), "bottom": Color(0.52, 0.44, 0.36), "hat": "band", "beard": 0.7},
	# 2장: 잔칫집 사람들
	"host": {"base": "vil_grandpa", "scale": 1.22, "top": Color(0.82, 0.72, 0.95), "hat": "gat", "beard": 1.0},
	"cook": {"base": "vil_grandma", "scale": 1.15, "bottom": Color(0.72, 0.52, 0.42)},
	"guest1": {"base": "vil_man", "scale": 1.2, "top": Color(0.66, 0.78, 0.95), "hat": "gat"},
	"guest2": {"base": "vil_woman", "scale": 1.2, "top": Color(1.0, 0.82, 0.45), "bottom": Color(0.5, 0.6, 0.88)},
	"guest3": {"base": "vil_grandpa", "scale": 1.2, "top": Color(0.85, 0.85, 0.8), "hat": "tang", "beard": 1.2},
}
var VILLAGERS: Dictionary = trd(VILLAGERS_KO)
const CLOTH_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 top_c : source_color = vec3(1.0);
uniform vec3 bot_c : source_color = vec3(1.0);
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	vec3 g = sqrt(c);
	float skin = smoothstep(0.09, 0.15, g.r - g.g);
	float l = min(dot(c, vec3(0.3, 0.5, 0.2)) / 0.8, 1.0);
	vec3 o = mix(c, top_c * l, COLOR.r * (1.0 - skin));
	ALBEDO = mix(o, bot_c * l, COLOR.g * (1.0 - skin));
	ROUGHNESS = 0.78;
}
"""
var cloth_shader: Shader

func make_villager(parent: Node3D, kind: String) -> Node3D:
	var v: Dictionary = VILLAGERS[kind]
	var base: String = v["base"]
	var bd: Dictionary = VIL_BASE[base]
	var rb := make_rigged_model(parent, base)
	if rb == null:
		return null
	var sc: float = v["scale"]
	(rb.get_child(0) as Node3D).scale = Vector3.ONE * sc
	(rb.get_child(0) as Node3D).position.y = sc - 1.0
	rb.set_meta("arm_down", bd["arm_down"])
	rb.set_meta("arm_adj", 0.0)
	rb.set_meta("gait", [0.0, 0.0, 0.0])
	# 옷 색 (흰 옷 자리에만 물을 들여요. 얼굴·손은 그대로)
	if v.has("top") or v.has("bottom"):
		if cloth_shader == null:
			cloth_shader = Shader.new()
			cloth_shader.code = CLOTH_SHADER
		for mi in rb.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mi as MeshInstance3D).mesh
			var old := mesh.surface_get_material(0) as BaseMaterial3D
			if old == null:
				continue
			var sm := ShaderMaterial.new()
			sm.shader = cloth_shader
			sm.set_shader_parameter("tex", old.albedo_texture)
			sm.set_shader_parameter("top_c", v.get("top", Color.WHITE))
			sm.set_shader_parameter("bot_c", v.get("bottom", Color.WHITE))
			(mi as MeshInstance3D).set_surface_override_material(0, sm)
	# 모자와 수염은 머리뼈에 붙여요 (고개를 돌리면 같이 돌아요)
	if v.has("hat") or v.has("beard"):
		var skel: Skeleton3D = rb.get_meta("skel")
		var hi := skel.find_bone("head")
		if hi >= 0:
			var att := BoneAttachment3D.new()
			att.bone_name = "head"
			skel.add_child(att)
			var holder := Node3D.new()
			att.add_child(holder)
			holder.transform = skel.get_bone_global_rest(hi).affine_inverse()
			if v.has("hat"):
				add_villager_hat(holder, v["hat"], bd)
			if v.has("beard"):
				var bl: float = v["beard"]
				var bm := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.08
				sp.height = 0.16
				bm.mesh = sp
				bm.material_override = make_color(Color(0.95, 0.95, 0.93))
				bm.scale = Vector3(0.8, 1.5 * bl, 0.55)
				bm.position = Vector3(0, float(bd["chin"]) - 0.04 - 0.07 * bl, float(bd["front"]) - 0.03)
				holder.add_child(bm)
	return rb

func add_villager_hat(holder: Node3D, hat: String, bd: Dictionary) -> void:
	var y: float = bd["hat_y"]
	var r: float = bd["head_r"]
	var parts := []   # [메시, 위치, 색]
	match hat:
		"gat":
			parts.append([cyl(r + 0.26, r + 0.26, 0.02), y - 0.04, Color(0.08, 0.07, 0.07)])
			parts.append([cyl(0.15, 0.18, 0.3), y + 0.1, Color(0.1, 0.08, 0.08)])
		"tang":
			parts.append([cyl(0.17, 0.22, 0.2), y + 0.03, Color(0.12, 0.1, 0.1)])
		"straw":
			parts.append([cyl(r + 0.3, r + 0.3, 0.03), y - 0.08, Color(0.9, 0.78, 0.48)])
			parts.append([cyl(r - 0.02, r + 0.02, 0.2), y + 0.0, Color(0.88, 0.75, 0.45)])
			parts.append([cyl(r + 0.025, r + 0.025, 0.05), y - 0.05, Color(0.55, 0.25, 0.2)])
		"pae":
			parts.append([cyl(r + 0.17, r + 0.17, 0.03), y - 0.06, Color(0.82, 0.7, 0.46)])
			parts.append([cyl(0.12, r, 0.24), y + 0.04, Color(0.8, 0.67, 0.42)])
		"sat":
			parts.append([cyl(0.02, r + 0.32, 0.34), y + 0.02, Color(0.78, 0.66, 0.42)])
		"band":
			var t := TorusMesh.new()
			t.inner_radius = r - 0.03
			t.outer_radius = r + 0.03
			parts.append([t, y - 0.12, Color(0.96, 0.95, 0.9)])
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.position = Vector3(0, p[1], 0)
		mi.material_override = make_color(p[2])
		holder.add_child(mi)

func cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 20
	m.rings = 1
	return m

func make_person_model(parent: Node3D, kind: String, c: Color) -> Node3D:
	if VILLAGERS.has(kind):
		var vb := make_villager(parent, kind)
		if vb != null:
			return vb
	if RIGGED_PEOPLE.has(kind):
		var rp: Dictionary = RIGGED_PEOPLE[kind]
		var rb := make_rigged_model(parent, kind)
		if rb != null:
			(rb.get_child(0) as Node3D).scale = Vector3.ONE * float(rp["scale"])
			(rb.get_child(0) as Node3D).position.y = float(rp.get("offset", float(rp["scale"]) - 1.0))
			rb.set_meta("arm_down", rp["arm_down"])
			rb.set_meta("arm_adj", rp.get("arm_adj", 0.0))
			# 서 있는 사람: 걸음 없이 숨만 쉬어요
			rb.set_meta("gait", [0.0, 0.0, 0.0])
			if rp.get("idle_clip", false):
				make_idle_clip(rb)
			return rb
	if kind == "hero":
		var rigged := make_rigged_model(parent, "hero")
		if rigged != null:
			(rigged.get_child(0) as Node3D).scale = Vector3.ONE * 1.1
			(rigged.get_child(0) as Node3D).position.y = 0.1
			return rigged
	if not char_tried:
		load_chars()
	var key := kind
	if not char_lib.has(key):
		key = "kid" if (kind.begins_with("kid") or kind == "dori") else "villager"
	if not char_lib.has(key):
		return null
	var body := Node3D.new()
	body.position.y = 1.0
	parent.add_child(body)
	var nodes := {}
	var outfit: Material = toon_of(make_color(c)) if not FIXED_LOOK.has(kind) else null
	for part in char_lib[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = char_lib[key][part][0]
		mi.transform = char_lib[key][part][1]
		body.add_child(mi)
		nodes[part] = mi
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if outfit != null and m != null and m.resource_name == "Outfit":
				mi.set_surface_override_material(i, outfit)
			else:
				mi.set_surface_override_material(i, toon_of(m))
	# 아래팔은 위팔에, 정강이는 허벅지에 매달아요 (팔꿈치와 무릎이 접혀요)
	for pair in [["ForeL", "ArmL"], ["ForeR", "ArmR"], ["ShinL", "LegL"], ["ShinR", "LegR"]]:
		if nodes.has(pair[0]) and nodes.has(pair[1]):
			var child: Node3D = nodes[pair[0]]
			var holder: Node3D = nodes[pair[1]]
			var t := holder.transform.affine_inverse() * child.transform
			body.remove_child(child)
			holder.add_child(child)
			child.transform = t
	body.set_meta("model_parts", nodes)
	return body

func make_person(parent: Node3D, kind: String, c: Color, solid: bool) -> Node3D:
	var model := make_person_model(parent, kind, c)
	if model != null:
		model.set_meta("blink_at", rng.randf_range(1.0, 4.0))
		model.set_meta("blink_on", false)
		people.append(model)
		if solid:
			var mcol := CollisionShape3D.new()
			mcol.shape = CapsuleShape3D.new()
			mcol.position.y = 1.0
			parent.add_child(mcol)
		return model
	var data := person_parts(kind, c)
	var body := Node3D.new()
	body.position.y = 1.0
	parent.add_child(body)
	var mmi := add_blobs(body, data["items"])
	body.set_meta("mmi", mmi)
	body.set_meta("outfit", data["outfit"])
	var base := []
	for i in data["items"].size():
		base.append(mmi.multimesh.get_instance_transform(i))
	body.set_meta("base", base)
	body.set_meta("limbs", data["limbs"])
	body.set_meta("eyes", data["eyes"])
	body.set_meta("blink_at", rng.randf_range(1.0, 4.0))
	body.set_meta("blink_on", false)
	people.append(body)
	if solid:
		var col := CollisionShape3D.new()
		col.shape = CapsuleShape3D.new()
		col.position.y = 1.0
		parent.add_child(col)
	return body

# 팔다리 흔들기. swing: -1~1 (걷는 박자), arm_up: 0~1 (팔 번쩍)
func pose_person(body: Node3D, swing: float, arm_up: float) -> void:
	if body.has_meta("skel"):
		pose_rig(body, swing, arm_up)
		return
	if body.has_meta("model_parts"):
		var nodes: Dictionary = body.get_meta("model_parts")
		for side in ["L", "R"]:
			var sx := -1.0 if side == "L" else 1.0
			var leg := swing * 0.65 * sx
			if nodes.has("Leg" + side):
				(nodes["Leg" + side] as Node3D).rotation.x = lerpf(leg, -0.55, arm_up)
			if nodes.has("Shin" + side):
				# 다리가 뒤로 갈 때 무릎이 접혀요. 점프하면 웅크려요
				var knee := clampf(leg * 1.3, 0.0, 1.1) + absf(swing) * 0.15
				(nodes["Shin" + side] as Node3D).rotation.x = lerpf(knee, 1.0, arm_up)
			if nodes.has("Arm" + side):
				(nodes["Arm" + side] as Node3D).rotation.x = lerpf(-swing * 0.6 * sx, -2.5, arm_up)
			if nodes.has("Fore" + side):
				# 걸을 때 팔꿈치가 살짝 굽어요
				var elbow := -0.18 - absf(swing) * 0.45 - maxf(0.0, -swing * sx) * 0.3
				(nodes["Fore" + side] as Node3D).rotation.x = lerpf(elbow, -0.2, arm_up)
		return
	var mmi: MultiMeshInstance3D = body.get_meta("mmi")
	var base: Array = body.get_meta("base")
	for l in body.get_meta("limbs"):
		var sx: float = l["sx"]
		var ang := swing * 0.75 * sx
		if l["arm"]:
			ang = -swing * 0.6 * sx
			ang = lerpf(ang, -2.5, arm_up)
		var pv: Vector3 = l["pivot"]
		var rot := Transform3D(Basis(Vector3.RIGHT, ang), pv) * Transform3D(Basis.IDENTITY, -pv)
		for i in l["idx"]:
			mmi.multimesh.set_instance_transform(i, rot * base[i])

# 눈 깜빡이기
func blink_person(body: Node3D, closed: bool) -> void:
	if body.has_meta("skel"):
		return
	if body.has_meta("model_parts"):
		var nodes: Dictionary = body.get_meta("model_parts")
		if nodes.has("Eyes"):
			(nodes["Eyes"] as Node3D).scale.y = 0.12 if closed else 1.0
		return
	if body.get_meta("blink_on") == closed:
		return
	body.set_meta("blink_on", closed)
	var mmi: MultiMeshInstance3D = body.get_meta("mmi")
	var base: Array = body.get_meta("base")
	for i in body.get_meta("eyes"):
		var t: Transform3D = base[i]
		if closed:
			t = Transform3D(Basis.from_scale(Vector3(1, 0.12, 1)) * t.basis, t.origin)
		mmi.multimesh.set_instance_transform(i, t)

# 옷 색 바꾸기 (한복을 사 입을 때)
func recolor_outfit(body: Node3D, c: Color) -> void:
	if body.has_meta("skel"):
		return
	if body.has_meta("model_parts"):
		var mat := toon_of(make_color(c))
		for mi in (body.get_meta("model_parts") as Dictionary).values():
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var m: Material = (mi as MeshInstance3D).mesh.surface_get_material(i)
				if m != null and m.resource_name == "Outfit":
					(mi as MeshInstance3D).set_surface_override_material(i, mat)
		return
	var mmi: MultiMeshInstance3D = body.get_meta("mmi")
	for i in body.get_meta("outfit"):
		mmi.multimesh.set_instance_color(i, c)

func make_npc(id: String, label: String, c: Color, pos: Vector3, size: float, solid: bool) -> Node3D:
	var n: Node3D
	if solid:
		n = StaticBody3D.new()
	else:
		n = Node3D.new()
	n.position = pos
	add_child(n)
	var body := make_person(n, id, c, solid)
	npc_bodies.append([body, body.position.y, pos.x * 0.9 + pos.z * 1.3])
	if label != "":
		add_tag(n, label, 2.6)
	n.scale = Vector3(size, size, size)
	npcs[id] = n
	add_thing(n, "npc", id)
	return n

# ---------- 세상 만들기 ----------

# ---------- 약초 도감 (6종, 종류마다 3번, 캐면 3분 뒤 다시 자라요) ----------

var HERBS := [
	{"id": "ssuk", "place": "ch1", "name": tr("쑥"), "hint": tr("마을 길가"), "reward": 5, "spots": [Vector3(-5.6, 0, 16.5), Vector3(8.5, 0, 24.5)]},
	{"id": "naengi", "place": "ch1", "name": tr("냉이"), "hint": tr("논 근처"), "reward": 5, "spots": [Vector3(16.5, 0, 35.8), Vector3(31.2, 0, 36.2)]},
	{"id": "dallae", "place": "ch1", "name": tr("달래"), "hint": tr("개울가"), "reward": 6, "spots": [Vector3(-27.0, 0, -13.1), Vector3(12.0, 0, -13.2)]},
	{"id": "doraji", "place": "ch1", "name": tr("도라지"), "hint": tr("개울 건너 숲"), "reward": 8, "spots": [Vector3(-14.0, 0, -27.0), Vector3(10.0, 0, -26.0)]},
	{"id": "deodeok", "place": "ch1", "name": tr("더덕"), "hint": tr("깊은 숲 속"), "reward": 10, "spots": [Vector3(-33.0, 0, -31.0), Vector3(3.0, 0, -37.0)]},
	{"id": "sansam", "place": "ch1", "name": tr("산삼"), "hint": tr("아무도 안 가는 숲 구석"), "reward": 25, "spots": [Vector3(-36.5, 0, -36.5), Vector3(37.0, 0, -31.5)]},
	# 오누이 고갯길 (약초꾼 할아버지)
	{"id": "gosari", "place": "ch2", "name": tr("고사리"), "hint": tr("고갯길 길가"), "reward": 4, "spots": [Vector3(-12.5, 0, -3.5), Vector3(5.5, 0, -11.0), Vector3(-4.5, 0, 20.0)]},
	{"id": "chwi", "place": "ch2", "name": tr("취나물"), "hint": tr("수수밭 둑"), "reward": 6, "spots": [Vector3(15.0, 0, -59.0), Vector3(20.5, 0, -59.5)]},
	{"id": "omija", "place": "ch2", "name": tr("오미자"), "hint": tr("셋째 고개 덤불"), "reward": 8, "spots": [Vector3(-9.5, 0, -45.0), Vector3(-1.5, 0, -51.0)]},
	{"id": "chik", "place": "ch2", "name": tr("칡뿌리"), "hint": tr("첫째 고개 너머 언덕"), "reward": 10, "spots": [Vector3(-19.5, 0, -8.0), Vector3(12.5, 0, -15.5)]},
	{"id": "yeongji", "place": "ch2", "name": tr("영지버섯"), "hint": tr("비·안개 날 그루터기"), "only": ["rain", "mist"], "reward": 16, "spots": [Vector3(-22.0, 0, -5.0), Vector3(9.0, 0, -55.0)]},
	# 바닷가 마을 (해녀와 함께)
	{"id": "tot", "place": "ch3", "name": tr("톳"), "hint": tr("갯바위 아래 물가"), "reward": 4, "spots": [Vector3(-16.5, 0, -6.6), Vector3(-24.0, 0, -6.4), Vector3(12.0, 0, -6.2)]},
	{"id": "miyeok", "place": "ch3", "name": tr("미역"), "hint": tr("얕은 바닷속"), "reward": 6, "spots": [Vector3(-3.0, 0, -13.0), Vector3(6.0, 0, -15.5)]},
	{"id": "hamcho", "place": "ch3", "name": tr("함초"), "hint": tr("동쪽 갯벌"), "reward": 7, "spots": [Vector3(27.0, 0, -4.5), Vector3(31.5, 0, -2.5)]},
	{"id": "bangpung", "place": "ch3", "name": tr("갯방풍"), "hint": tr("모래 언덕"), "reward": 9, "spots": [Vector3(-8.0, 0, 6.0), Vector3(20.0, 0, 9.0)]},
	{"id": "haedang", "place": "ch3", "name": tr("해당화 열매"), "hint": tr("뒷산 길 · 맑은 날"), "only": ["clear"], "reward": 15, "spots": [Vector3(-20.0, 0, 20.0), Vector3(-30.0, 0, 40.0)]},
	# 이야기골
	{"id": "mindeulle", "place": "home", "name": tr("민들레"), "hint": tr("마을 길가"), "reward": 3, "spots": [Vector3(-6.0, 0, -12.0), Vector3(8.0, 0, -15.0), Vector3(-12.0, 0, 4.0)]},
	{"id": "jilgyeong", "place": "home", "name": tr("질경이"), "hint": tr("정자나무 아래"), "reward": 4, "spots": [Vector3(-5.0, 0, -6.5), Vector3(3.0, 0, -7.0)]},
	{"id": "jebikkot", "place": "home", "name": tr("제비꽃"), "hint": tr("할머니 집 울타리"), "reward": 6, "spots": [Vector3(13.5, 0, 5.5), Vector3(21.0, 0, 5.0)]},
	{"id": "nepip", "place": "home", "name": tr("네잎클로버"), "hint": tr("어딘가 풀밭 (아주 드묾)"), "reward": 20, "spots": [Vector3(-24.0, 0, 16.0), Vector3(26.0, 0, 20.0)]},
]
const HERB_NEED := 3
const HERB_REGROW := 180.0
var herb_counts: Array = zeros(HERBS.size())
var herb_reward := false
var wild_spots: Array = []   # [노드, 종류, 다시 자랄 때까지 남은 시간]

# ---------- 도감 책 ----------

var book_button: Button
var book_overlay: ColorRect
var book_canvas: Control
var book_title: Label
var book_footer: Label
var book_tab := "fish"
var book_open := false
var book_tabs := {}
var story_box: VBoxContainer
var story_buttons: Array = []
var story_reader: Panel
var story_reader_label: Label
const VILLAGES := ["ch1", "ch2", "ch3", "home"]
const VILLAGE_SHORT_KO := {"ch1": "흥부네", "ch2": "고갯길", "ch3": "바닷가", "home": "이야기골"}
var VILLAGE_SHORT: Dictionary = trd(VILLAGE_SHORT_KO)
var book_village := "ch1"
var village_row: Control
var village_buttons := {}

func herbs_in(v: String) -> Array:
	var out := []
	for i in HERBS.size():
		if HERBS[i]["place"] == v:
			out.append(i)
	return out

func make_book_ui() -> void:
	book_button = Button.new()
	book_button.text = tr("도감")
	skin_button(book_button, make_paper(font_size * 0.4), INK, 0.8)
	book_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(book_button)
	place(book_button, 0.78, 0.075, 0.97, 0.135)
	book_overlay = make_overlay(0.55)
	book_overlay.visible = false
	var page := Panel.new()
	page.add_theme_stylebox_override("panel", make_paper(font_size * 0.6))
	book_overlay.add_child(page)
	place(page, 0.04, 0.08, 0.96, 0.93)
	book_title = add_label(page, "", 1.0, 0.05, 0.015, 0.95, 0.08)
	book_title.add_theme_color_override("font_color", INK)
	book_title.add_theme_constant_override("outline_size", 0)
	book_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tx := 0.03
	for tab in [["fish", tr("물고기")], ["herb", tr("약초")], ["story", tr("이야기")], ["ending", tr("엔딩")], ["request", tr("부탁")]]:
		var b := Button.new()
		b.text = tab[1]
		b.clip_text = true
		page.add_child(b)
		place(b, tx, 0.09, tx + 0.178, 0.15)
		b.pressed.connect(func(): show_book(tab[0]))
		book_tabs[tab[0]] = b
		tx += 0.1885
	make_ending_page(page)
	make_request_page(page)
	# 물고기·약초 쪽: 마을 칸
	village_row = Control.new()
	page.add_child(village_row)
	place(village_row, 0.04, 0.165, 0.96, 0.215)
	var vx := 0.0
	for v in VILLAGES:
		var vb := Button.new()
		vb.clip_text = true
		village_row.add_child(vb)
		place(vb, vx, 0.0, vx + 0.235, 1.0)
		vb.pressed.connect(func():
			sfx("tap")
			book_village = v
			show_book(book_tab))
		village_buttons[v] = vb
		vx += 0.255
	# 이야기 탭: 조각 목록과 읽기 화면
	story_box = VBoxContainer.new()
	story_box.add_theme_constant_override("separation", 8)
	page.add_child(story_box)
	place(story_box, 0.05, 0.225, 0.95, 0.81)
	for i in STORY.size():
		var sb := Button.new()
		sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sb.clip_text = true
		sb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		story_box.add_child(sb)
		sb.pressed.connect(func(): read_story(i))
		story_buttons.append(sb)
	story_reader = Panel.new()
	story_reader.add_theme_stylebox_override("panel", make_round(Color(1.0, 0.97, 0.88), font_size * 0.4))
	page.add_child(story_reader)
	place(story_reader, 0.04, 0.17, 0.96, 0.81)
	story_reader_label = add_label(story_reader, "", 0.85, 0.06, 0.04, 0.94, 0.82)
	story_reader_label.add_theme_color_override("font_color", INK)
	story_reader_label.add_theme_constant_override("outline_size", 0)
	story_reader_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_reader_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var back := Button.new()
	back.text = tr("목록으로")
	skin_button(back, make_round(Color(0.9, 0.84, 0.7), font_size * 0.35), INK, 0.8)
	story_reader.add_child(back)
	place(back, 0.3, 0.85, 0.7, 0.96)
	back.pressed.connect(func():
		sfx("tap")
		story_reader.visible = false
		story_box.visible = true)
	book_canvas = Control.new()
	book_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(book_canvas)
	place(book_canvas, 0.03, 0.225, 0.97, 0.82)
	book_canvas.draw.connect(draw_book)
	book_footer = add_label(page, "", 0.72, 0.05, 0.82, 0.95, 0.9)
	book_footer.add_theme_color_override("font_color", INK)
	book_footer.add_theme_constant_override("outline_size", 0)
	book_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	book_footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	book_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := Button.new()
	close.text = tr("닫기")
	skin_button(close, make_round(Color(0.75, 0.45, 0.25), font_size * 0.4), Color(1, 1, 1), 0.85)
	page.add_child(close)
	place(close, 0.3, 0.905, 0.7, 0.975)
	close.pressed.connect(close_book)

func open_book(tab: String = "") -> void:
	if is_busy():
		return
	sfx("tap")
	book_open = true
	move_input = Vector2.ZERO
	book_overlay.visible = true
	if VILLAGES.has(chapter_id()):
		book_village = chapter_id()
	show_book(tab if tab != "" else book_tab)
	pop(book_overlay.get_child(0) as Control, 1.05)

func close_book() -> void:
	sfx("tap")
	book_open = false
	book_overlay.visible = false

func show_book(tab: String) -> void:
	book_tab = tab
	story_box.visible = tab == "story"
	story_reader.visible = false
	book_canvas.visible = tab != "story" and tab != "ending" and tab != "request"
	ending_page.visible = tab == "ending"
	request_page.visible = tab == "request"
	for key in book_tabs:
		var b: Button = book_tabs[key]
		var on: bool = key == tab
		skin_button(b, make_round(Color(0.95, 0.72, 0.3) if on else Color(0.9, 0.84, 0.7), font_size * 0.35), INK, 0.85)
	if tab == "request":
		book_title.text = tr("마을 사람 부탁 %d/%d") % [requests_done(), REQUESTS.size()]
		show_request_page()
		book_footer.text = tr("모은 물고기와 약초를 다른 마을 사람에게 가져다줘요.\n부탁한 사람에게 말을 걸면 드릴 수 있어요.")
	elif tab == "ending":
		var pr := endings_progress()
		book_title.text = tr("엔딩 모음 %d/%d (%d%%)") % [pr[0], pr[1], int(round(100.0 * pr[0] / maxf(1.0, pr[1])))]
		show_ending_tale(ending_tale)
		book_footer.text = tr("못 본 결말은 이야기골 할머니가 힌트를 들려줘요.")
	elif tab == "fish":
		var all_found := 0
		for i in FISH.size():
			if int(fish_caught[i]) > 0:
				all_found += 1
		book_title.text = tr("물고기 도감 %d/%d") % [all_found, FISH.size()]
		var here := fish_in(book_village)
		if here.is_empty():
			book_footer.text = tr("이 마을 물고기는 준비 중이에요.")
		elif fish_found_in(book_village) >= here.size():
			book_footer.text = tr("이 마을 물고기를 다 모았어요!")
		elif book_village == "ch1":
			book_footer.text = tr("남쪽 연못 나루터와 개울 여울에서 낚시해요.\n한 곳을 다 모으면 엽전 상!")
		else:
			book_footer.text = tr("카드 아래에 어디서, 언제 나오는지 적혀 있어요.")
	elif tab == "story":
		var all := tales_all_count()
		book_title.text = tr("이야기 조각 %d/%d") % [all[0], all[1]]
		var g := book_village
		var list := tale_list(g)
		var flags := tale_flags(g)
		for i in story_buttons.size():
			var sb: Button = story_buttons[i]
			sb.visible = i < list.size()
			if i >= list.size():
				continue
			if flags[i]:
				sb.text = "  %d. %s" % [i + 1, list[i]["title"]]
				skin_button(sb, make_round(Color(1.0, 0.95, 0.8), font_size * 0.3), INK, 0.8)
			else:
				sb.text = "  %d. ???   (%s)" % [i + 1, list[i]["hint"]]
				skin_button(sb, make_round(Color(0.88, 0.84, 0.76), font_size * 0.3), Color(0.5, 0.45, 0.4), 0.72)
		if list.is_empty():
			book_footer.text = tr("이 마을 이야기 조각은 준비 중이에요.")
		elif g == "ch1" and tale_count(g) >= list.size():
			book_footer.text = tr("일곱 조각이 하나로 이어졌어요. 놀부는 어떤 형이었을까요?")
		elif g == "ch1":
			book_footer.text = tr("찾은 조각을 누르면 다시 읽을 수 있어요.\n산신령에게서 받는 조각도 있어요.")
		elif tale_count(g) >= list.size():
			book_footer.text = tr("조각을 다 모았어요! 찾은 조각을 누르면 다시 읽어요.")
		else:
			book_footer.text = tr("빛나는 두루마리를 찾거나 부탁을 들어주면 모여요.\n다 모으면 숨은 이야기와 엽전 30냥!")
	else:
		book_title.text = tr("약초 도감 %d/%d") % [herb_kinds_done(), HERBS.size()]
		if herbs_in(book_village).is_empty():
			book_footer.text = tr("이 마을 약초는 준비 중이에요.")
		elif herb_done_in(book_village) >= herbs_in(book_village).size():
			book_footer.text = tr("이 마을 약초를 다 모았어요!")
		elif book_village == "ch2" or book_village == "ch3" or book_village == "home":
			book_footer.text = tr("종류마다 3번씩 캐면 도감에 올라가요.\n이 마을 것을 다 모으면 엽전 30냥!")
		else:
			book_footer.text = tr("종류마다 3번씩 캐면 도감에 올라가요.\n캔 자리는 3분 뒤 다시 자라요. 다 모으면 40냥!")
	village_row.visible = tab == "fish" or tab == "herb" or tab == "story"
	if village_row.visible:
		for v in VILLAGES:
			var vb: Button = village_buttons[v]
			var got := 0
			var tot := 0
			if tab == "story":
				tot = tale_list(v).size()
				got = tale_count(v)
				vb.text = "%s %d/%d" % [STORY_SHORT[v], got, tot] if tot > 0 else STORY_SHORT[v]
				skin_button(vb, make_round(Color(0.95, 0.72, 0.3) if v == book_village else Color(0.9, 0.84, 0.7), font_size * 0.3), INK, 0.55)
				continue
			if tab == "fish":
				tot = fish_in(v).size()
				got = fish_found_in(v)
			else:
				for i in herbs_in(v):
					tot += 1
					if int(herb_counts[i]) >= HERB_NEED:
						got += 1
			vb.text = "%s %d/%d" % [VILLAGE_SHORT[v], got, tot] if tot > 0 else VILLAGE_SHORT[v]
			skin_button(vb, make_round(Color(0.95, 0.72, 0.3) if v == book_village else Color(0.9, 0.84, 0.7), font_size * 0.3), INK, 0.55)
	book_canvas.queue_redraw()

# ---------- 약초 캐기 (모든 마을이 함께 써요: 자리 만들기, 모양, 캐기, 다시 자라기) ----------
func make_wild_spots(place: String) -> void:
	for k in HERBS.size():
		if HERBS[k]["place"] != place:
			continue
		for p in HERBS[k]["spots"]:
			var pos: Vector3 = p
			pos.y = cam_ground(pos.x, pos.z) if place != "ch1" and place != "home" else pos.y
			var n := make_spot(pos, "wild", str(k), "", true)
			add_tag(n, HERBS[k]["name"], 1.25)
			make_wild_visual(n, k)
			wild_spots.append([n, k, 0.0])

# 정해 둔 날씨에만 돋는 약초인가 (영지버섯: 비 오거나 안개 낀 날)
func herb_in_season(k: int) -> bool:
	var only: Array = HERBS[k].get("only", [])
	return only.is_empty() or only.has(weather)

func herb_done_in(place: String) -> int:
	var n := 0
	for i in herbs_in(place):
		if int(herb_counts[i]) >= HERB_NEED:
			n += 1
	return n

func make_wild_visual(n: Node3D, kind: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = herb_mesh(kind)
	mi.material_override = kit_material()
	mi.rotation.y = fposmod(n.position.x * 1.7 + n.position.z * 0.9, TAU)
	mi.scale = Vector3.ONE * 1.3
	n.add_child(mi)
	add_blobs(n, [[Vector3(0, 0.02, 0), Vector3(0.55, 0.1, 0.55), Color(0.45, 0.33, 0.22)]], null, true)

func update_wild(delta: float) -> void:
	for ws in wild_spots:
		var node: Node3D = ws[0]
		if not herb_in_season(int(ws[1])):
			node.visible = false
			continue
		if node.visible:
			continue
		ws[2] = float(ws[2]) - delta
		if float(ws[2]) <= 0.0:
			if node.has_meta("anchor"):
				node.position = random_near(node.get_meta("anchor"), SCATTER_HERB)
			node.visible = true
			pop3d(node, true)

func pick_wild(t: Dictionary) -> void:
	var node: Node3D = t["node"]
	var k := int(t["id"])
	node.visible = false
	for ws in wild_spots:
		if ws[0] == node:
			ws[2] = HERB_REGROW
	sfx("pop")
	burst3d(node.position + Vector3(0, 0.6, 0), Color(0.6, 0.9, 0.5))
	herb_counts[k] = int(herb_counts[k]) + 1
	var nm: String = HERBS[k]["name"]
	var lines := []
	var cnt := int(herb_counts[k])
	if cnt < HERB_NEED:
		lines.append(["", tr("%s을(를) 캤다! (%d/%d) 3분 뒤에 다시 자라요.") % [nm, cnt, HERB_NEED]])
	elif cnt == HERB_NEED:
		var rw: int = HERBS[k]["reward"]
		earn(rw)
		var place: String = HERBS[k]["place"]
		var here := herbs_in(place).size()
		lines.append(["", tr("%s을(를) %d번 모아 약초 도감에 올렸다! 장터에 팔아 엽전 %d냥. (약초 도감 %d/%d)") % [nm, HERB_NEED, rw, herb_done_in(place), here]])
		if place == "ch1" and herb_done_in(place) >= here and not herb_reward:
			herb_reward = true
			earn(40)
			lines.append(["", tr("약초 도감을 모두 채웠다! 마을 사람들이 고맙다며 엽전 40냥을 모아 주었다.")])
		elif place != "ch1" and herb_done_in(place) >= here and not book_rewards.has("herb_" + place):
			book_rewards["herb_" + place] = true
			earn(30)
			lines.append(["", herb_complete_line(place)])
	else:
		earn(1)
		lines.append(["", tr("%s을(를) 캐서 장터에 팔았다. 엽전 1냥.") % nm])
	save_book()
	say(lines, Callable())


func herb_complete_line(place: String) -> String:
	if place == "ch2":
		return tr("고갯길 약초 다섯 가지를 다 모았다! 약초꾼 할아버지가 엽전 30냥을 쥐여 주었다.")
	if place == "ch3":
		return tr("바닷가 약초 다섯 가지를 다 모았다! 해녀 아주머니가 엽전 30냥을 건네주었다.")
	if place == "home":
		return tr("이야기골 약초 네 가지를 다 모았다! 할머니가 엽전 30냥을 꺼내 주셨다.")
	return tr("이 마을 약초를 다 모았다! 엽전 30냥.")

func make_fish_world_parts() -> void:
	var shadow := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	shadow.mesh = sm
	var shm := StandardMaterial3D.new()
	shm.albedo_color = Color(0.05, 0.12, 0.18, 0.55)
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = shm
	shadow.scale = Vector3(0.7, 0.05, 0.28)
	shadow.visible = false
	world_node(shadow)
	w["shadow"] = shadow
	var lab := Label3D.new()
	lab.text = "!"
	lab.font = font
	lab.font_size = 140
	lab.modulate = Color(1, 0.3, 0.2)
	lab.outline_size = 18
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.visible = false
	world_node(lab)
	w["bang"] = lab
	line_mesh = ImmediateMesh.new()
	line_node = MeshInstance3D.new()
	line_node.mesh = line_mesh
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1, 1, 1, 0.9)
	line_node.material_override = lm
	line_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_node(line_node)
	w["jerk"] = 0.0
	w["last_step"] = 0
	w["splash_t"] = 0.0

func fish_world_hooked() -> void:
	if not mg_world:
		return
	w["jerk"] = 1.0
	cam_kick = 0.3
	hit_stop(0.05)
	splash3d(w["bob_at"], true)

func fish_weight(i: int) -> float:
	var f: Dictionary = FISH[i]
	var wx: Dictionary = f.get("wx", {})
	if bool(f.get("night_only", false)) and not is_night():
		return 0.0
	return float(f["w"]) * float(wx.get(weather, 1.0))

# 지금이 밤인가 (이야기골은 잠자리에서 밤까지 쉬면 밤이 돼요)
func is_night() -> bool:
	return false

# 뜰채 놀이 (이야기골이 덮어써요)
func update_net(_delta: float) -> void:
	pass

func pick_fish() -> int:
	var list := fish_in(fish_place)
	var total := 0.0
	for i in list:
		total += fish_weight(i)
	var roll := rng.randf() * total
	for i in list:
		roll -= fish_weight(i)
		if roll <= 0.0:
			return i
	return list[0]

func fish_done(ok: bool, _good: bool) -> void:
	if not ok:
		say([["", tr("물고기가 모두 달아났다. 다시 해 보자.")]], Callable())
		return
	var f: Dictionary = FISH[fish_kind]
	var first := int(fish_caught[fish_kind]) == 0
	fish_caught[fish_kind] = int(fish_caught[fish_kind]) + 1
	var pay: int = f["pay"]
	earn(pay)
	var lines := []
	var here := fish_in(fish_place).size()
	if first:
		lines.append(["", tr("%s를 낚았다! 처음 보는 물고기다. (%s %d/%d)") % [f["name"], FISH_PLACES[fish_place], fish_kinds_found(), here]])
	else:
		lines.append(["", tr("%s를 낚았다! (%d마리째)") % [f["name"], fish_caught[fish_kind]]])
	lines.append(["", tr("장터에 팔아 엽전 %d냥을 받았다.") % pay])
	if fish_place == "ch1_pond" and fish_kinds_found() >= here and not fish_reward:
		fish_reward = true
		earn(50)
		lines.append([tr("강태공"), tr("허허! 여섯 가지 물고기를 다 낚았구나. 상으로 엽전 50냥을 주마!")])
	if fish_place == "home_pond" and fish_kinds_found() >= here and not book_rewards.has("fish_home_pond"):
		book_rewards["fish_home_pond"] = true
		earn(30)
		lines.append([tr("이야기꾼 할머니"), tr("어머나, 연못 식구를 다 떠 보았구나! 옛날 우리 오라버니도 못 한 일이란다. 30냥 받으렴.")])
	if fish_place == "ch3_rock" and fish_kinds_found() >= here and not book_rewards.has("fish_ch3_rock"):
		book_rewards["fish_ch3_rock"] = true
		earn(30)
		lines.append([tr("갯바위 어부"), tr("허허, 갯바위 물고기를 다 낚았구먼! 바다 사나이 다 됐네. 30냥 받게.")])
	if fish_place == "ch2_pool" and fish_kinds_found() >= here and not book_rewards.has("fish_ch2_pool"):
		book_rewards["fish_ch2_pool"] = true
		earn(30)
		lines.append([tr("약초꾼 할아버지"), tr("허허, 웅덩이 식구를 다 만나 봤구나! 내 약초 판 돈에서 30냥 떼어 주마.")])
	if fish_place == "ch1_creek" and fish_kinds_found() >= here and not book_rewards.has("fish_ch1_creek"):
		book_rewards["fish_ch1_creek"] = true
		earn(30)
		lines.append(["", tr("개울 여울 물고기 네 가지를 다 낚았다! 소문을 들은 강태공 할아버지가 엽전 30냥을 보내왔다.")])
	save_book()
	say(lines, Callable())

func ripple3d(pos: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.9
	tor.outer_radius = 1.0
	tor.rings = 24
	mi.mesh = tor
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.1, pos.z)
	mi.scale = Vector3(0.15, 0.04, 0.15)
	add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(size, 0.04, size), 0.7).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(mi.queue_free)

func draw_bobber(ci: CanvasItem, c: Vector2, s: float) -> void:
	d_line(ci, c + Vector2(0, -s * 1.3), c, Color(0.95, 0.4, 0.3), 4)
	d_ell(ci, c, s * 0.42, s * 0.55, Color(0.92, 0.25, 0.22), 0.0, 3.0)
	d_ell(ci, c + Vector2(0, s * 0.3), s * 0.42, s * 0.28, Color(1, 1, 0.97), 0.0, 2.0)

# ---------- 입체 물고기 (종류마다 몸 모양·무늬·지느러미가 달라요, meshkit.gd) ----------
const MeshKit = preload("res://meshkit.gd")
var fish_mesh_cache := {}
var kit_mat: StandardMaterial3D

func kit_material() -> StandardMaterial3D:
	if kit_mat == null:
		kit_mat = StandardMaterial3D.new()
		kit_mat.vertex_color_use_as_albedo = true
		kit_mat.roughness = 0.45
		kit_mat.metallic_specular = 0.55
		kit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return kit_mat

func fish_node(k: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = fish_mesh(k)
	mi.material_override = kit_material()
	if FISH[k]["id"] == "moon_ingeo":
		var glow := kit_material().duplicate() as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = Color(0.55, 0.65, 0.95)
		glow.emission_energy_multiplier = 0.8
		mi.material_override = glow
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func fish_hash(a: int, b: int) -> float:
	var v := sin(a * 12.9898 + b * 78.233) * 43758.5453
	return v - floorf(v)

func fish_mesh(k: int) -> ArrayMesh:
	if fish_mesh_cache.has(k):
		return fish_mesh_cache[k]
	var f: Dictionary = FISH[k]
	var st := MeshKit.begin()
	if f["id"] == "gajae":
		build_crayfish(st, f)
		var cm := MeshKit.finish(st)
		fish_mesh_cache[k] = cm
		return cm
	var id: String = f["id"]
	var col: Color = f["col"]
	var L: float = 0.5 * float(f["len"])
	var H: float = L * float(f["thin"]) * 0.95
	var roundish := id in ["megi", "mikkuraji", "dongjagae", "mangdungeo", "ureok"]
	var W: float = H * (0.75 if roundish else 0.45)
	var xs := -0.4 * L
	var B := 0.8 * L
	var back := col.darkened(0.35)
	var belly := col.lightened(0.5)
	var fin_col: Color = f.get("fin", col.darkened(0.12))
	var n := 12
	var m := 10
	var rings := []
	for i in n + 1:
		var t := float(i) / n
		var hp := pow(sin(PI * clampf(0.12 + 0.88 * t, 0.0, 0.97)), 0.65)
		var x := xs + t * B
		var yc := H * 0.06 * sin(PI * t)
		var ring := []
		for j in m:
			var a := TAU * j / m
			var sa := sin(a)
			var y := yc + 0.5 * H * hp * sa * (1.0 if sa > 0.0 else 0.85)
			var z := 0.5 * W * hp * cos(a)
			var c := belly.lerp(back, (sa + 1.0) * 0.5)
			if f.has("stripe") and absf(sa) < 0.3 and t > 0.12 and t < 0.88:
				c = f["stripe"]
			if f.has("bars") and t > 0.12 and t < 0.86 and fposmod(t * 4.5, 1.0) < 0.32 and sa > -0.7:
				c = f["bars"]
			if f.has("spots") and sa > -0.35 and fish_hash(i, j) < 0.22 and t > 0.1 and t < 0.85:
				c = f["spots"]
			ring.append([Vector3(x, y, z), c])
		rings.append(ring)
	for i in n:
		for j in m:
			var a0: Array = rings[i][j]
			var a1: Array = rings[i][(j + 1) % m]
			var b0: Array = rings[i + 1][j]
			var b1: Array = rings[i + 1][(j + 1) % m]
			MeshKit.quad(st, a0[0], b0[0], b1[0], a1[0], a0[1], b0[1], b1[1], a1[1])
	# 주둥이 끝
	var tip := Vector3(xs + B + 0.015 * L, H * 0.02, 0)
	for j in m:
		var r0: Array = rings[n][j]
		var r1: Array = rings[n][(j + 1) % m]
		MeshKit.tri(st, r0[0], tip, r1[0], r0[1], col, r1[1])
	# 꼬리지느러미 (갈라진 꼬리 / 둥근 꼬리)
	var tc := Vector3(xs + 0.02 * L, 0, 0)
	var tail_pts := []
	var round_tail := id in ["megi", "mikkuraji", "dongjagae", "mangdungeo", "sancheoneo", "yeolmogeo", "ureok"]
	for q in 9:
		var u := float(q) / 8.0
		var ang := lerpf(-1.0, 1.0, u)
		var reach := 0.24 * L
		if not round_tail:
			reach *= 0.62 + 0.55 * absf(ang)
		tail_pts.append(Vector3(xs - reach * (0.75 + 0.25 * cos(ang * 1.4)), ang * 0.42 * H + 0.0, 0))
	MeshKit.fan(st, tc, tail_pts, fin_col, fin_col.lightened(0.25))
	# 등지느러미
	var dorsal := []
	for q in 7:
		var u2 := float(q) / 6.0
		var t2 := lerpf(0.32, 0.72, u2)
		var hp2 := pow(sin(PI * (0.12 + 0.88 * t2)), 0.65)
		var top := 0.5 * H * hp2 + H * 0.06 * sin(PI * t2)
		dorsal.append(Vector3(xs + t2 * B, top + H * 0.32 * sin(PI * u2) * (1.0 - u2 * 0.4), 0))
	MeshKit.fan(st, Vector3(xs + 0.52 * B, 0.35 * H, 0), dorsal, fin_col, fin_col.lightened(0.2))
	# 가슴지느러미 (양옆)
	for sz in [-1.0, 1.0]:
		var pc := Vector3(xs + 0.72 * B, -0.12 * H, sz * W * 0.42)
		MeshKit.fan(st, pc, [pc + Vector3(-0.02 * L, 0.04 * H, 0), pc + Vector3(-0.13 * L, -0.08 * H, sz * W * 0.35), pc + Vector3(-0.08 * L, -0.2 * H, sz * W * 0.2)], fin_col, fin_col.lightened(0.2))
	# 눈 (흰자 + 검은 눈동자)
	var ex := xs + 0.86 * B
	var hpe := pow(sin(PI * (0.12 + 0.88 * 0.86)), 0.65)
	for sz in [-1.0, 1.0]:
		var ec := Vector3(ex, 0.12 * H, sz * W * 0.5 * hpe * 0.82)
		MeshKit.ball(st, ec, Vector3.ONE * H * 0.1, Color(0.97, 0.96, 0.92), 8, 5)
		MeshKit.ball(st, ec + Vector3(0.01 * L, 0.005 * H, sz * H * 0.05), Vector3.ONE * H * 0.065, Color(0.05, 0.05, 0.06), 6, 4)
	# 메기·동자개 수염
	if id in ["megi", "dongjagae"]:
		for sz in [-1.0, 1.0]:
			for q in 2:
				var a3 := tip + Vector3(-0.02 * L, -0.05 * H - q * 0.06 * H, sz * W * 0.2)
				MeshKit.tube(st, a3, a3 + Vector3(-0.05 * L, -0.12 * H, sz * (0.22 + q * 0.08) * L), 0.006, 0.003, back, 4)
	var mesh := MeshKit.finish(st)
	fish_mesh_cache[k] = mesh
	return mesh

func build_crayfish(st: SurfaceTool, f: Dictionary) -> void:
	var col: Color = f["col"]
	var dark := col.darkened(0.3)
	# 머리가슴 + 꼬리 마디 + 부채 꼬리
	MeshKit.ball(st, Vector3(0.05, 0.04, 0), Vector3(0.09, 0.05, 0.06), col, 10, 6)
	for q in 5:
		MeshKit.ball(st, Vector3(-0.06 - q * 0.04, 0.035 - q * 0.004, 0), Vector3(0.028, 0.035 - q * 0.003, 0.045 - q * 0.004), col.lightened(0.05 * (q % 2)), 8, 5)
	MeshKit.fan(st, Vector3(-0.25, 0.02, 0), [Vector3(-0.31, 0.02, -0.05), Vector3(-0.33, 0.02, 0.0), Vector3(-0.31, 0.02, 0.05)], dark, col)
	# 집게 다리 두 개
	for sz in [-1.0, 1.0]:
		var sh := Vector3(0.12, 0.03, sz * 0.04)
		var el := Vector3(0.19, 0.03, sz * 0.09)
		MeshKit.tube(st, sh, el, 0.012, 0.012, col, 5)
		MeshKit.ball(st, el + Vector3(0.05, 0.0, sz * 0.015), Vector3(0.05, 0.022, 0.028), col.darkened(0.1), 8, 5)
		MeshKit.ball(st, el + Vector3(0.1, 0.0, sz * 0.03), Vector3(0.025, 0.012, 0.012), dark, 6, 4)
		MeshKit.ball(st, el + Vector3(0.095, 0.0, sz * 0.005), Vector3(0.022, 0.01, 0.01), dark, 6, 4)
		# 걷는 다리 넷
		for q in 4:
			var lb := Vector3(0.06 - q * 0.035, 0.02, sz * 0.045)
			MeshKit.tube(st, lb, lb + Vector3(-0.01, -0.03, sz * 0.05), 0.005, 0.004, dark, 4)
		# 더듬이
		MeshKit.tube(st, Vector3(0.13, 0.05, sz * 0.02), Vector3(0.3, 0.07, sz * 0.12), 0.004, 0.002, dark, 4)
		# 눈
		MeshKit.ball(st, Vector3(0.13, 0.065, sz * 0.025), Vector3.ONE * 0.01, Color(0.05, 0.05, 0.05), 5, 4)

# ---------- 참새, 허수아비, 장터 물건 (meshkit.gd 로 짓는 입체 모양, 정점 색 하나의 재질) ----------
var prop_mesh_cache := {}

func kit_instance(parent: Node3D, mesh: Mesh, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = kit_material()
	mi.position = pos
	parent.add_child(mi)
	return mi

# 고리(단면) 여러 개를 이어 한 덩어리 몸을 지어요. rings: [[가운데, 가로 반지름, 세로 반지름], ...]
# u, v: 단면을 펼치는 두 방향, colf(t, a) -> 색 (t: 0~1 고리 순서, a: 단면 각도), radf(t, a) -> 반지름 배율
func kit_loft(st: SurfaceTool, rings: Array, u: Vector3, v: Vector3, seg: int, colf: Callable, radf: Callable = Callable(), cap: bool = true) -> void:
	var pts := []
	var cols := []
	var n := rings.size()
	for i in n:
		var rg: Array = rings[i]
		var t := float(i) / float(n - 1)
		var row := []
		var crow := []
		for k in seg + 1:
			var a := TAU * k / seg
			var m := 1.0
			if radf.is_valid():
				m = float(radf.call(t, a))
			row.append((rg[0] as Vector3) + u * cos(a) * float(rg[1]) * m + v * sin(a) * float(rg[2]) * m)
			crow.append(colf.call(t, a))
		pts.append(row)
		cols.append(crow)
	for i in n - 1:
		for k in seg:
			MeshKit.quad(st, pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], pts[i][k + 1], cols[i][k], cols[i + 1][k], cols[i + 1][k + 1], cols[i][k + 1])
	if cap:
		for e in [0, n - 1]:
			var c: Vector3 = (rings[e] as Array)[0]
			for k in seg:
				var col: Color = cols[e][k]
				if e == 0:
					MeshKit.tri(st, c, pts[e][k + 1], pts[e][k], col, col, col)
				else:
					MeshKit.tri(st, c, pts[e][k], pts[e][k + 1], col, col, col)

# 매끈한 몸 단면 표 [z(또는 y), 가운데 높이, 가로, 세로] 를 촘촘한 고리로 (캣멀-롬)
func smooth_rings(ctrl: Array, per: int, axis_z: bool) -> Array:
	var out := []
	for i in ctrl.size() - 1:
		var p0: Array = ctrl[maxi(i - 1, 0)]
		var p1: Array = ctrl[i]
		var p2: Array = ctrl[i + 1]
		var p3: Array = ctrl[mini(i + 2, ctrl.size() - 1)]
		for k in per:
			var t := float(k) / per
			var vals := []
			for j in 4:
				var a := float(p0[j])
				var b := float(p1[j])
				var c := float(p2[j])
				var d := float(p3[j])
				vals.append(0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (-a + 3.0 * b - 3.0 * c + d) * t * t * t))
			var ctr := Vector3(0, vals[1], vals[0]) if axis_z else Vector3(0, vals[0], vals[1])
			out.append([ctr, vals[2], vals[3]])
	var last: Array = ctrl[ctrl.size() - 1]
	out.append([Vector3(0, last[1], last[0]) if axis_z else Vector3(0, last[0], last[1]), last[2], last[3]])
	return out

# 쓰러진 통나무: 울퉁불퉁 껍질 결이 진 줄기(x 방향, 길이 4.2), 잘린 면의 나이테, 부러진 가지 그루터기 몇 개, 이끼
func fallen_log_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("fallen_log"):
		return prop_mesh_cache["fallen_log"]
	var st := MeshKit.begin()
	var bark := Color(0.36, 0.25, 0.16)
	var bark_dk := Color(0.2, 0.14, 0.09)
	var moss := Color(0.36, 0.5, 0.24)
	var rings := []
	var n := 16
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(-2.1, 2.1, t)
		var r := lerpf(0.25, 0.19, t) * (1.0 + 0.05 * sin(t * 17.0))
		rings.append([Vector3(x, r * 0.95 + 0.01 * sin(t * 9.0), 0.03 * sin(t * 5.0)), r, r * 0.95])
	var colf := func(t: float, a: float) -> Color:
		var up := sin(a)
		# 세로로 갈라진 껍질 결
		var c := bark_dk if sin(a * 11.0 + sin(t * 30.0) * 0.8) > 0.55 else bark.lerp(bark.lightened(0.12), clampf(up, 0.0, 1.0))
		if up > 0.8 and sin(t * 13.0) > 0.6:
			c = c.lerp(moss, 0.45)   # 위쪽에 이끼 조금
		return c
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(0, 1, 0), 16, colf, Callable(), false)
	# 잘린 면: 나이테
	for e in [0, n]:
		var rg: Array = rings[e]
		var c: Vector3 = rg[0]
		var rr: float = rg[1]
		var sgn := -1.0 if e == 0 else 1.0
		for ring in 4:
			var r0 := rr * ring / 4.0
			var r1 := rr * (ring + 1) / 4.0
			var col := Color(0.82, 0.66, 0.44) if ring % 2 == 0 else Color(0.72, 0.56, 0.36)
			if ring == 3:
				col = bark_dk
			for k in 16:
				var a0 := TAU * k / 16.0
				var a1 := TAU * (k + 1) / 16.0
				var p00 := c + Vector3(0, sin(a0) * r0 * 0.95, cos(a0) * r0)
				var p01 := c + Vector3(0, sin(a1) * r0 * 0.95, cos(a1) * r0)
				var p10 := c + Vector3(0, sin(a0) * r1 * 0.95, cos(a0) * r1)
				var p11 := c + Vector3(0, sin(a1) * r1 * 0.95, cos(a1) * r1)
				if sgn < 0.0:
					MeshKit.quad(st, p00, p10, p11, p01, col, col, col, col)
				else:
					MeshKit.quad(st, p00, p01, p11, p10, col, col, col, col)
	# 부러진 가지 그루터기
	for b in [[-1.1, 0.7, 0.4], [0.4, 1.9, -0.5], [1.4, 0.9, 0.6]]:
		var x := float(b[0])
		var a := float(b[1])
		var base := Vector3(x, 0.22, 0) + Vector3(0, sin(a), cos(a)) * 0.2
		var tip := base + Vector3(float(b[2]) * 0.2, sin(a), cos(a)) * 0.32
		MeshKit.tube(st, base, tip, 0.07, 0.045, bark, 8)
		MeshKit.ball(st, tip, Vector3(0.045, 0.045, 0.045), Color(0.78, 0.62, 0.4), 6, 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache["fallen_log"] = m
	return m

# 짚신: 발 모양 바닥(씨줄로 촘촘히 엮은 결, 날줄 네 가닥), 앞코 매듭, 양옆 고리(총) 넷씩과 그 사이를 꿴 총갱기,
# 둥글게 세운 뒤축. 앞(+z)이 발끝, 길이 0.4, 가운데가 (0,0,0)
func jipsin_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("jipsin"):
		return prop_mesh_cache["jipsin"]
	var st := MeshKit.begin()
	var straw := Color(0.88, 0.74, 0.45)
	var straw_dk := Color(0.66, 0.52, 0.3)
	var straw_lt := Color(0.95, 0.85, 0.58)
	# 발바닥 윤곽 [z, 가운데 높이, 반폭, 두께]
	var ctrl := [
		[-0.2, 0.012, 0.03, 0.012],
		[-0.185, 0.012, 0.062, 0.016],
		[-0.14, 0.012, 0.07, 0.017],
		[-0.06, 0.012, 0.064, 0.017],
		[0.02, 0.012, 0.078, 0.017],
		[0.1, 0.012, 0.086, 0.017],
		[0.16, 0.012, 0.072, 0.016],
		[0.19, 0.013, 0.045, 0.014],
		[0.205, 0.014, 0.012, 0.01],
	]
	var rings := smooth_rings(ctrl, 4, true)
	var colf := func(t: float, a: float) -> Color:
		var z := lerpf(-0.2, 0.205, t)
		var x := cos(a)
		# 날줄 네 가닥이 지나는 자리
		for wx in [-0.62, -0.2, 0.2, 0.62]:
			if absf(x - wx) < 0.07:
				return straw_dk
		# 씨줄: 가로로 촘촘히 엮인 짚, 한 줄씩 엇갈린 결
		var row := sin(z * 230.0)
		var off := sin(x * 18.0 + (PI if row > 0.0 else 0.0))
		var c: Color = straw_lt if off > 0.3 else straw
		if absf(row) < 0.25:
			c = straw_dk.lerp(straw, 0.4)
		return c
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 1, 0), 18, colf)
	# 앞코: 날줄을 모아 묶은 작은 매듭과 발등으로 올라가는 앞총 끈
	MeshKit.ball(st, Vector3(0, 0.03, 0.19), Vector3(0.022, 0.018, 0.02), straw_dk, 8, 5)
	# 양옆 고리(총): 바닥 가장자리에서 솟은 작은 짚 고리 넷씩
	var rope_pts := {-1.0: [], 1.0: []}
	for sx in [-1.0, 1.0]:
		for k in 4:
			var z := lerpf(0.11, -0.1, k / 3.0)
			var half := 0.0
			for rg in rings:
				if absf((rg[0] as Vector3).z - z) < 0.012:
					half = float(rg[1])
			var base := Vector3(sx * (half - 0.004), 0.02, z)
			var top := base + Vector3(sx * -0.012, 0.045, 0)
			# 고리 = 짧은 두 기둥과 위쪽 반원
			var prev := base + Vector3(0, 0, 0.014)
			for q in 7:
				var a := PI * (q + 1) / 7.0
				var pt := base + Vector3(sx * -0.012 * sin(a), 0.045 * sin(a), 0.014 * cos(a))
				MeshKit.tube(st, prev, pt, 0.0045, 0.0045, straw_dk.lerp(straw, 0.5), 4)
				prev = pt
			rope_pts[sx].append(top)
	# 총갱기: 고리 끝을 꿰어 발등을 두르는 새끼줄 (앞코에서 시작해 양옆 고리, 뒤축까지)
	for sx in [-1.0, 1.0]:
		var pts: Array = [Vector3(0, 0.035, 0.18)] + rope_pts[sx] + [Vector3(sx * 0.045, 0.06, -0.17)]
		for k in pts.size() - 1:
			var a0: Vector3 = pts[k]
			var a1: Vector3 = pts[k + 1]
			var mid := (a0 + a1) / 2.0 + Vector3(sx * 0.004, 0.006, 0)
			MeshKit.tube(st, a0, mid, 0.0055, 0.0055, straw, 5)
			MeshKit.tube(st, mid, a1, 0.0055, 0.0055, straw.darkened(0.05), 5)
	# 뒤축: 발뒤꿈치를 감싸는 둥근 짚 둑 (여러 겹)
	for layer in 3:
		var y := 0.024 + layer * 0.014
		var prev2 := Vector3.ZERO
		for q in 11:
			var a := lerpf(-1.25, 1.25, q / 10.0)
			var pt := Vector3(sin(a) * 0.06, y, -0.17 - cos(a) * 0.022)
			if q > 0:
				MeshKit.tube(st, prev2, pt, 0.008, 0.008, straw if layer % 2 == 0 else straw_lt, 5)
			prev2 = pt
	# 삐져나온 짚 끝 몇 가닥
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for k in 7:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var z := r.randf_range(-0.16, 0.16)
		var b := Vector3(sx * 0.06, 0.015, z)
		MeshKit.tube(st, b, b + Vector3(sx * r.randf_range(0.015, 0.035), r.randf_range(-0.004, 0.01), r.randf_range(-0.015, 0.015)), 0.0025, 0.001, straw_lt, 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["jipsin"] = m
	return m

# 새끼줄: 두 가닥 짚을 꼬아 만든 줄 (z 방향, 0 에서 -length 까지)
# 세워 둔 볏짚 단: 가는 짚 수십 가닥을 모아 허리를 새끼로 묶고, 아래는 벌어지고 위는 이삭 끝이 늘어져요 (높이 0.9)
func straw_sheaf_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("straw_sheaf"):
		return prop_mesh_cache["straw_sheaf"]
	var st := MeshKit.begin()
	var r := RandomNumberGenerator.new()
	r.seed = 41
	var tie_y := 0.5
	for i in 46:
		var a := r.randf() * TAU
		var rr := sqrt(r.randf())
		var col := Color(0.88, 0.74, 0.45).lerp(Color(0.7, 0.56, 0.32), r.randf()).lightened(r.randf() * 0.1)
		var bot := Vector3(cos(a) * rr * 0.2, 0.0, sin(a) * rr * 0.2)
		var mid := Vector3(cos(a) * rr * 0.075, tie_y, sin(a) * rr * 0.075)
		var top := Vector3(cos(a) * rr * 0.13, 0.86 + r.randf_range(-0.05, 0.05), sin(a) * rr * 0.13)
		MeshKit.tube(st, bot, mid, 0.009, 0.008, col, 3)
		MeshKit.tube(st, mid, top, 0.008, 0.006, col, 3)
		# 이삭 끝: 바깥으로 살짝 늘어져요
		if i % 3 == 0:
			var droop := top + Vector3(cos(a) * 0.08, -0.06, sin(a) * 0.08)
			MeshKit.tube(st, top, droop, 0.006, 0.003, col.darkened(0.1), 3)
	# 허리를 묶은 새끼줄 (두 번 감음)
	for k in 2:
		var y := tie_y - 0.03 + k * 0.05
		for q in 14:
			var a0 := TAU * q / 14.0
			var a1 := TAU * (q + 1) / 14.0
			MeshKit.tube(st, Vector3(cos(a0) * 0.085, y, sin(a0) * 0.085), Vector3(cos(a1) * 0.085, y, sin(a1) * 0.085), 0.014, 0.014, Color(0.62, 0.48, 0.28), 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache["straw_sheaf"] = m
	return m

# 짚신 삼는 신틀: 낮은 나무 받침(다리 넷) 위에 엮은 짚 깔개, 앞쪽에 날을 거는 나무 기둥 넷 (위 판 높이 0.32)
func sintle_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("sintle"):
		return prop_mesh_cache["sintle"]
	var st := MeshKit.begin()
	var wood := Color(0.5, 0.34, 0.2)
	var wood_dk := Color(0.36, 0.24, 0.14)
	# 나무 판: 모서리가 둥근 납작한 판 (고리를 이어서)
	var hw := 0.38
	var hd := 0.28
	var top_y := 0.3
	var plank_rings := [[Vector3(0, top_y - 0.05, 0), hw * 0.96, hd * 0.96], [Vector3(0, top_y - 0.03, 0), hw, hd], [Vector3(0, top_y, 0), hw, hd], [Vector3(0, top_y + 0.006, 0), hw * 0.97, hd * 0.97]]
	var colw := func(t: float, a: float) -> Color:
		return wood.lerp(wood_dk, 0.25 + 0.25 * sin(a * 11.0))
	var radw := func(t: float, a: float) -> float:
		# 둥근 모서리 네모: 각도마다 반지름을 네모에 가깝게
		var c := absf(cos(a))
		var sn := absf(sin(a))
		return 1.0 / pow(pow(c, 6.0) + pow(sn, 6.0), 1.0 / 6.0)
	kit_loft(st, plank_rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 32, colw, radw)
	# 다리 넷 (살짝 벌어진 둥근 다리)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.tube(st, Vector3(sx * 0.28, top_y - 0.04, sz * 0.18), Vector3(sx * 0.32, 0.0, sz * 0.21), 0.03, 0.026, wood_dk, 6)
	# 엮은 짚 깔개: 가로세로 엮은 결이 번갈아 보여요, 가장자리는 짚을 말아 둘렀어요
	var mw := 0.33
	var md := 0.23
	var nx := 16
	var nz := 11
	var y0 := top_y + 0.012
	for i in nx:
		for j in nz:
			var x0 := -mw + 2.0 * mw * i / nx
			var x1 := -mw + 2.0 * mw * (i + 1) / nx
			var z0 := -md + 2.0 * md * j / nz
			var z1 := -md + 2.0 * md * (j + 1) / nz
			var over := (i + j) % 2 == 0
			var col := Color(0.86, 0.72, 0.44) if over else Color(0.74, 0.6, 0.35)
			var bump := 0.006 if over else 0.0
			MeshKit.quad(st, Vector3(x0, y0, z0), Vector3(x0, y0 + bump, z1), Vector3(x1, y0 + bump, z1), Vector3(x1, y0, z0), col.darkened(0.06), col, col.lightened(0.06), col)
	var edge := Color(0.7, 0.56, 0.32)
	var corners := [Vector3(-mw, y0, -md), Vector3(mw, y0, -md), Vector3(mw, y0, md), Vector3(-mw, y0, md)]
	for k in 4:
		MeshKit.tube(st, corners[k], corners[(k + 1) % 4], 0.014, 0.014, edge, 6)
	# 날을 거는 기둥 넷 (앞쪽 +x 가장자리)
	for k in 4:
		var z := -0.15 + k * 0.1
		MeshKit.tube(st, Vector3(hw - 0.05, top_y, z), Vector3(hw - 0.04, top_y + 0.13, z), 0.016, 0.013, wood_dk, 6)
		MeshKit.ball(st, Vector3(hw - 0.04, top_y + 0.13, z), Vector3(0.016, 0.01, 0.016), wood_dk, 6, 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["sintle"] = m
	return m

# 나무 말뚝: 껍질 벗긴 둥근 통나무, 아래는 뾰족하게 깎이고 위는 톱으로 자른 면(나이테)에 망치 자국.
# 가운데 (0,0,0), 아래 끝 y=-0.33, 위 y=0.47
func stake_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("stake"):
		return prop_mesh_cache["stake"]
	var st := MeshKit.begin()
	var wood := Color(0.68, 0.5, 0.3)
	var bark := Color(0.4, 0.27, 0.16)
	var cut := Color(0.86, 0.7, 0.48)
	var ctrl := [
		[-0.33, 0.0, 0.004, 0.004],
		[-0.2, 0.0, 0.035, 0.035],
		[-0.1, 0.0, 0.068, 0.068],
		[0.1, 0.0, 0.072, 0.072],
		[0.3, 0.0, 0.07, 0.07],
		[0.44, 0.0, 0.074, 0.074],
		[0.47, 0.0, 0.08, 0.08],
	]
	var rings := smooth_rings(ctrl, 4, false)
	var colf := func(t: float, a: float) -> Color:
		if t < 0.3:
			# 깎아 낸 뾰족한 끝: 칼자국마다 밝기가 달라요
			return cut.darkened(0.08 + 0.12 * absf(sin(a * 3.0)))
		# 군데군데 남은 나무껍질과 세로 결
		var grain := 0.08 * sin(a * 17.0 + t * 3.0)
		var patch := clampf(sin(a * 2.0 + t * 11.0) * sin(a * 3.0 - t * 5.0) - 0.35, 0.0, 1.0)
		return wood.lightened(grain).lerp(bark, patch * 1.6)
	var radf := func(t: float, a: float) -> float:
		if t < 0.3:
			# 깎은 면 여섯 개가 보이게 조금 각지게
			return 1.0 - 0.1 * absf(sin(a * 3.0))
		return 1.0 + 0.04 * sin(a * 5.0 + t * 7.0)
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 24, colf, radf, false)
	# 위의 자른 면: 나이테와 망치에 눌린 가장자리
	var top := 0.47
	for k in 5:
		var r0 := 0.08 * k / 5.0
		var r1 := 0.08 * (k + 1) / 5.0
		for q in 24:
			var a0 := TAU * q / 24.0
			var a1 := TAU * (q + 1) / 24.0
			var c0 := cut.darkened(0.12) if k % 2 == 1 else cut
			MeshKit.quad(st, Vector3(cos(a0) * r0, top, sin(a0) * r0), Vector3(cos(a0) * r1, top, sin(a0) * r1), Vector3(cos(a1) * r1, top, sin(a1) * r1), Vector3(cos(a1) * r0, top, sin(a1) * r0), c0, c0, c0, c0)
	for q in 7:
		var a := TAU * q / 7.0 + 0.4
		MeshKit.tube(st, Vector3(cos(a) * 0.075, top - 0.03, sin(a) * 0.075), Vector3(cos(a) * 0.095, top - 0.005, sin(a) * 0.095), 0.012, 0.006, cut.darkened(0.2), 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache["stake"] = m
	return m

func straw_rope_mesh(length: float) -> ArrayMesh:
	var key := "rope_%d" % int(length * 100.0)
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var n := int(length / 0.012)
	for strand in 2:
		var ph := PI * strand
		var col := Color(0.86, 0.72, 0.44) if strand == 0 else Color(0.78, 0.62, 0.36)
		var prev := Vector3.ZERO
		for k in n + 1:
			var z := -length * k / n
			var a := z * 70.0 + ph
			var pt := Vector3(cos(a) * 0.012, sin(a) * 0.012, z)
			if k > 0:
				MeshKit.tube(st, prev, pt, 0.011, 0.011, col.lightened(0.08 * sin(a)), 6)
			prev = pt
	# 끝에 풀린 짚 몇 가닥
	for k in 5:
		var a := k * TAU / 5.0
		MeshKit.tube(st, Vector3(0, 0, 0.0), Vector3(cos(a) * 0.02, sin(a) * 0.02, 0.03), 0.003, 0.0015, Color(0.92, 0.8, 0.5), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

# 제비: 매끈한 유선형 몸(남색 등, 흰 배, 붉은 이마와 멱), 긴 제비 꼬리(갈라진 두 가닥). 앞(+z), 가운데 (0,0,0)
func swallow_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("swallow"):
		return prop_mesh_cache["swallow"]
	var st := MeshKit.begin()
	var ctrl := [
		[-0.16, 0.02, 0.01, 0.008],
		[-0.12, 0.012, 0.03, 0.026],
		[-0.05, 0.004, 0.052, 0.05],
		[0.03, 0.006, 0.058, 0.056],
		[0.09, 0.022, 0.046, 0.046],
		[0.12, 0.038, 0.04, 0.04],
		[0.155, 0.048, 0.042, 0.04],
		[0.19, 0.05, 0.032, 0.03],
		[0.21, 0.048, 0.012, 0.012],
	]
	var rings := smooth_rings(ctrl, 4, true)
	var navy := Color(0.14, 0.17, 0.36)
	var navy_hi := Color(0.24, 0.3, 0.55)
	var white := Color(0.97, 0.95, 0.9)
	var red := Color(0.78, 0.3, 0.2)
	var colf := func(t: float, a: float) -> Color:
		var z := lerpf(-0.16, 0.21, t)
		var up := sin(a)
		if z > 0.12:
			# 머리: 붉은 이마·멱, 위는 남색
			if up < -0.2 or (z > 0.18 and up < 0.5):
				return red
			return navy.lerp(navy_hi, clampf(up, 0.0, 1.0) * 0.6)
		if z > 0.09 and up < -0.35:
			return navy   # 가슴의 남색 띠
		if up < -0.15:
			return white
		return navy.lerp(navy_hi, clampf(up, 0.0, 1.0) * 0.5)
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 1, 0), 20, colf)
	for sx in [-1.0, 1.0]:
		var ep := Vector3(sx * 0.034, 0.062, 0.17)
		MeshKit.ball(st, ep, Vector3(0.009, 0.01, 0.009), Color(0.04, 0.04, 0.05), 8, 6)
		MeshKit.ball(st, ep + Vector3(sx * 0.006, 0.004, 0.004), Vector3(0.003, 0.003, 0.003), Color(1, 1, 1), 4, 3)
		# 길게 갈라진 꼬리깃 (수평으로 V자)
		MeshKit.leaf(st, Vector3(sx * 0.008, 0.02, -0.14), Vector3(sx * 0.3, 0.05, -1.0), Vector3(1, 0, 0), 0.24, 0.035, navy, 0.0, "long")
		# 다리
		MeshKit.tube(st, Vector3(sx * 0.02, -0.04, 0.03), Vector3(sx * 0.024, -0.07, 0.045), 0.006, 0.005, Color(0.3, 0.2, 0.18), 4)
	# 작은 부리
	MeshKit.tube(st, Vector3(0, 0.044, 0.205), Vector3(0, 0.042, 0.232), 0.011, 0.002, Color(0.12, 0.1, 0.1), 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["swallow"] = m
	return m

# 제비 날개 한 짝: 어깨에서 뒤로 뻗은 길고 뾰족한 칼깃 날개 (side: +1 오른쪽, -1 왼쪽)
func swallow_wing_mesh(side: float) -> ArrayMesh:
	var key := "swallow_wing_%d" % int(side)
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var navy := Color(0.16, 0.19, 0.38)
	# 몸 옆에 접어 붙인 날개: 수평 깃 몇 장이 뒤로 길게 (끝이 꼬리 쪽으로 뾰족)
	for k in 4:
		MeshKit.leaf(st, Vector3(0, k * 0.004, 0.04 - k * 0.018), Vector3(side * 0.12, -0.02, -1.0), Vector3(1, 0, 0), 0.26 - k * 0.03, 0.06 - k * 0.008, navy.lightened(k * 0.05), 0.04, "long")
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

# ---------- 흥부네 1 (2026-11-30): 박, 호박, 제비 둥지, 연못 풀과 연꽃, 낚시찌를 한 덩어리 입체로 ----------
# 공을 여러 개 붙이던 것을 단면 고리를 이어 짓는 방식(kit_loft)으로 다시 지었어요

# 땅에 깔린 넓은 잎 한 장 + 잎자루 (박, 호박 덩굴)
func kit_ground_leaf(st: SurfaceTool, at: Vector3, ang: float, size: float, col: Color, shape: String = "heart") -> void:
	var dir := Vector3(cos(ang), 0.18, sin(ang))
	var side := Vector3(-sin(ang), 0, cos(ang))
	MeshKit.tube(st, at + Vector3(0, -0.02, 0), at - dir * size * 0.25 + Vector3(0, -0.06, 0), 0.012 * size / 0.5, 0.014 * size / 0.5, col.darkened(0.2), 4)
	MeshKit.leaf(st, at, dir, side, size, size * 0.95, col, 0.12, shape)
	# 가운데 잎맥이 보이게 조금 밝은 잎 한 장을 살짝 위에 겹쳐요 (좁고 길게)
	MeshKit.leaf(st, at + Vector3(0, 0.006, 0), dir, side, size * 0.92, size * 0.08, col.lightened(0.22), 0.12, "long")

# 땅 위를 기어가는 덩굴: 점들을 따라 가는 줄기, 군데군데 잎과 꽃, 끝은 꼬불꼬불 덩굴손
func kit_vine(st: SurfaceTool, start: Vector3, steps: int, step_len: float, r: RandomNumberGenerator, leaf_col: Color, leaf_size: float, flower_col: Color, flower_every: int) -> void:
	var p := start
	var ang := atan2(start.z, start.x)
	var vine := Color(0.3, 0.48, 0.2)
	for k in steps:
		ang += r.randf_range(-0.6, 0.6)
		var nxt := p + Vector3(cos(ang), 0, sin(ang)) * step_len
		nxt.y = 0.05 + r.randf_range(0.0, 0.03)
		MeshKit.tube(st, p, nxt, 0.028, 0.025, vine, 5)
		if k % 2 == 0:
			var la := ang + (1.3 if k % 4 == 0 else -1.3)
			kit_ground_leaf(st, nxt + Vector3(cos(la), 0, sin(la)) * leaf_size * 0.3 + Vector3(0, 0.04, 0), la, leaf_size * r.randf_range(0.85, 1.1), leaf_col.lerp(leaf_col.lightened(0.15), r.randf()))
		if flower_every > 0 and k % flower_every == flower_every - 1:
			var fp := nxt + Vector3(0, 0.16, 0)
			MeshKit.tube(st, nxt, fp, 0.012, 0.01, vine, 4)
			MeshKit.flower(st, fp, 5, 0.14, 0.13, flower_col, Color(0.95, 0.85, 0.4), 0.55)
		p = nxt
	# 덩굴손: 끝에서 작게 말려 올라가요
	for q in 10:
		var a0 := q * 0.9
		var a1 := (q + 1) * 0.9
		var rr := 0.06 * (1.0 - q / 12.0)
		MeshKit.tube(st, p + Vector3(cos(a0) * rr, 0.06 + q * 0.012, sin(a0) * rr), p + Vector3(cos(a1) * rr, 0.06 + (q + 1) * 0.012, sin(a1) * rr), 0.006, 0.005, vine, 3)

# 흥부네 박: 키 1.8, 반지름 1 (노드 scale 로 크기를 맞춰요). 둥근 몸에 얕은 골 열두 줄, 위는 뽀얗고 아래는
# 풋빛, 꼭지와 꽃받침, 땅에 깔린 덩굴과 하트 모양 잎, 하얀 박꽃
func gourd_mesh(c: Color) -> ArrayMesh:
	var key := "gourd_%s" % c.to_html()
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var ctrl := [
		[0.0, 0.0, 0.3, 0.3],
		[0.06, 0.0, 0.6, 0.6],
		[0.3, 0.0, 0.88, 0.88],
		[0.7, 0.0, 1.0, 1.0],
		[1.1, 0.0, 0.97, 0.97],
		[1.45, 0.0, 0.78, 0.78],
		[1.68, 0.0, 0.42, 0.42],
		[1.79, 0.0, 0.08, 0.08],
	]
	var rings := smooth_rings(ctrl, 5, false)
	var light := c.lightened(0.2)
	var low := c.darkened(0.22).lerp(Color(0.36, 0.48, 0.2), 0.35)
	var colf := func(t: float, a: float) -> Color:
		var s := sin(a * 6.0)
		var g := exp(-(s * s) / 0.05)
		var k := c.lerp(light, clampf((t - 0.45) * 1.8, 0.0, 1.0))
		k = k.lerp(low, clampf((0.32 - t) * 3.0, 0.0, 1.0))
		# 햇빛에 바랜 얼룩 몇 군데
		k = k.lerp(light, clampf(sin(a * 3.0 + t * 9.0) * sin(a * 2.0 - t * 4.0) - 0.6, 0.0, 1.0))
		return k.darkened(g * 0.2)
	var radf := func(t: float, a: float) -> float:
		var s := sin(a * 6.0)
		var g := exp(-(s * s) / 0.05)
		var fade := sin(PI * clampf(t, 0.0, 1.0))
		return 1.0 - g * 0.045 * fade + 0.014 * sin(a * 3.0 + t * 5.0) * fade
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 48, colf, radf)
	# 박이 앉은 자리: 눌린 흙과 마른 짚 몇 가닥 (떠 보이지 않게)
	MeshKit.ball(st, Vector3(0, 0.0, 0), Vector3(0.95, 0.04, 0.95), Color(0.4, 0.34, 0.22), 16, 3)
	var rs := RandomNumberGenerator.new()
	rs.seed = 5
	for i in 9:
		var a := rs.randf() * TAU
		var p0 := Vector3(cos(a) * 0.7, 0.03, sin(a) * 0.7)
		var d := Vector3(cos(a + 1.4), 0, sin(a + 1.4)) * rs.randf_range(0.2, 0.35)
		MeshKit.tube(st, p0, p0 + d, 0.012, 0.01, Color(0.85, 0.74, 0.45), 3)
	# 꽃받침 (다섯 장, 꼭지 둘레에 납작하게) 과 휘어진 꼭지
	var top := Vector3(0, 1.77, 0)
	for i in 5:
		var a := i * TAU / 5.0 + 0.3
		var out := Vector3(cos(a), -0.25, sin(a))
		MeshKit.leaf(st, top + Vector3(0, 0.01, 0), out, Vector3(-sin(a), 0, cos(a)), 0.16, 0.08, Color(0.32, 0.42, 0.18), 0.05, "oval")
	var stem := Color(0.42, 0.4, 0.2)
	var s1 := top + Vector3(0.03, 0.14, 0.01)
	var s2 := s1 + Vector3(0.1, 0.08, 0.03)
	var s3 := s2 + Vector3(0.12, -0.01, 0.04)
	MeshKit.tube(st, top + Vector3(0, -0.02, 0), s1, 0.055, 0.045, stem, 6)
	MeshKit.tube(st, s1, s2, 0.045, 0.036, stem, 6)
	MeshKit.tube(st, s2, s3, 0.036, 0.03, stem.darkened(0.15), 6)
	# 덩굴 둘 (밑동에서 양쪽으로), 잎과 박꽃
	var r := RandomNumberGenerator.new()
	r.seed = 77
	kit_vine(st, Vector3(0.72, 0.05, 0.3), 7, 0.32, r, Color(0.3, 0.55, 0.24), 0.42, Color(1.0, 1.0, 0.97), 3)
	kit_vine(st, Vector3(-0.66, 0.05, -0.42), 6, 0.3, r, Color(0.28, 0.52, 0.22), 0.38, Color(1.0, 1.0, 0.97), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

# 김 서방네 늙은 호박: 지름 약 1 (s=1). 납작하고 골 깊은 열 쪽, 쑥 들어간 꼭대기에 굵고 각진 꼭지,
# 골마다 짙은 줄, 바닥 잎 넷과 덩굴손
func pumpkin_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("pumpkin"):
		return prop_mesh_cache["pumpkin"]
	var st := MeshKit.begin()
	var ctrl := [
		[0.0, 0.0, 0.1, 0.1],
		[0.05, 0.0, 0.36, 0.36],
		[0.17, 0.0, 0.5, 0.5],
		[0.34, 0.0, 0.53, 0.53],
		[0.5, 0.0, 0.47, 0.47],
		[0.6, 0.0, 0.32, 0.32],
		[0.63, 0.0, 0.14, 0.14],
		[0.6, 0.0, 0.04, 0.04],
	]
	var rings := smooth_rings(ctrl, 5, false)
	var c := Color(0.9, 0.44, 0.07)
	var hi := Color(0.98, 0.66, 0.2)
	var colf := func(t: float, a: float) -> Color:
		var s := sin(a * 5.0)
		var g := exp(-(s * s) / 0.06)
		var k := c.lerp(hi, clampf(1.0 - g * 3.0, 0.0, 1.0) * 0.35 * sin(PI * clampf(t * 1.2, 0.0, 1.0)))
		k = k.lerp(Color(0.62, 0.5, 0.2), clampf((t - 0.82) * 5.0, 0.0, 1.0) * 0.5)
		return k.darkened(g * 0.38)
	var radf := func(t: float, a: float) -> float:
		var s := sin(a * 5.0)
		var g := exp(-(s * s) / 0.06)
		var fade := sin(PI * clampf(t * 1.05, 0.0, 1.0))
		return 1.0 - g * 0.14 * fade
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 60, colf, radf)
	# 굵고 각진 꼭지 (다섯 모, 위로 갈수록 가늘고 끝이 휘어요)
	var stem := Color(0.4, 0.42, 0.2)
	var b := Vector3(0, 0.58, 0)
	var p1 := b + Vector3(0.01, 0.1, 0.0)
	var p2 := p1 + Vector3(0.04, 0.07, 0.02)
	var p3 := p2 + Vector3(0.07, 0.02, 0.03)
	MeshKit.tube(st, b, p1, 0.075, 0.06, stem, 5)
	MeshKit.tube(st, p1, p2, 0.06, 0.05, stem, 5)
	MeshKit.tube(st, p2, p3, 0.05, 0.04, stem.darkened(0.2), 5)
	MeshKit.ball(st, p3, Vector3(0.042, 0.04, 0.042), Color(0.55, 0.5, 0.35), 6, 4)
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for i in 4:
		var a := i * TAU / 4.0 + r.randf_range(-0.3, 0.3)
		var at := Vector3(cos(a) * 0.45, 0.05, sin(a) * 0.45)
		kit_ground_leaf(st, at, a, r.randf_range(0.42, 0.55), Color(0.28, 0.5, 0.22).lerp(Color(0.38, 0.58, 0.26), r.randf()), "heart")
	kit_vine(st, Vector3(0.4, 0.05, -0.3), 3, 0.28, r, Color(0.3, 0.52, 0.22), 0.36, Color(1.0, 0.82, 0.2), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["pumpkin"] = m
	return m

# 처마 밑 제비 둥지: 진흙 덩이를 쌓아 올린 사발(바깥은 울퉁불퉁, 안쪽은 어둡게), 삐져나온 지푸라기,
# 입을 쩍 벌린 아기 제비 셋 (남색 머리, 흰 멱, 노란 입가, 붉은 입속)
func nest_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("nest"):
		return prop_mesh_cache["nest"]
	var st := MeshKit.begin()
	var ctrl := [
		[-0.19, 0.0, 0.05, 0.04],
		[-0.15, 0.0, 0.19, 0.14],
		[-0.07, 0.0, 0.27, 0.2],
		[0.02, 0.0, 0.3, 0.22],
		[0.075, 0.0, 0.29, 0.21],
		[0.09, 0.0, 0.26, 0.18],
		[0.07, 0.0, 0.22, 0.15],
		[-0.06, 0.0, 0.18, 0.12],
		[-0.1, 0.0, 0.05, 0.04],
	]
	var rings := smooth_rings(ctrl, 4, false)
	var mud := Color(0.5, 0.38, 0.25)
	var mud_lt := Color(0.66, 0.53, 0.36)
	var colf := func(t: float, a: float) -> Color:
		if t > 0.7:
			return Color(0.2, 0.14, 0.09)   # 안쪽 그늘
		# 진흙 덩이마다 마른 정도가 달라요 (층층이, 덩이 가장자리는 짙게)
		var band := floori(t * 9.0)
		var lump := sin(a * 7.0 + band * 1.7)
		var k := mud.lerp(mud_lt, clampf(lump * 0.5 + 0.5, 0.0, 1.0) * 0.7)
		var edge := absf(sin(a * 7.0 + band * 1.7 + 1.2))
		return k.darkened((1.0 - edge) * 0.2 if edge < 0.3 else 0.0)
	var radf := func(t: float, a: float) -> float:
		var band := floori(t * 9.0)
		var lump := maxf(0.0, sin(a * 7.0 + band * 1.7)) + 0.4 * maxf(0.0, sin(a * 13.0 - band * 2.3))
		return 1.0 + 0.09 * lump * sin(PI * clampf(t * 1.4, 0.0, 1.0))
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 42, colf, radf)
	# 삐져나온 지푸라기
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 11:
		var a := r.randf() * TAU
		var y := r.randf_range(-0.1, 0.08)
		var rad := 0.29 if y > -0.05 else 0.22
		var p := Vector3(cos(a) * rad * 0.9, y, sin(a) * rad * 0.68)
		var out := Vector3(cos(a), r.randf_range(-0.6, 0.4), sin(a)).normalized().rotated(Vector3.UP, r.randf_range(-0.8, 0.8))
		MeshKit.tube(st, p - out * 0.05, p + out * r.randf_range(0.07, 0.14), 0.006, 0.004, Color(0.88, 0.76, 0.45).darkened(r.randf() * 0.2), 3)
	# 아기 제비 셋: 둥지 위로 고개를 내밀고 입을 벌려 짹짹
	var navy := Color(0.15, 0.17, 0.3)
	for i in 3:
		var x := (i - 1) * 0.13
		var lean := (i - 1) * 0.18
		var hc := Vector3(x, 0.12 + (0.015 if i == 1 else 0.0), 0.02)
		# 목과 머리: 아래가 굵고 위로 둥근 한 덩어리
		var neck := [
			[0.0, 0.0, 0.055, 0.05],
			[0.04, 0.0, 0.06, 0.055],
			[0.08, 0.0, 0.055, 0.052],
			[0.11, 0.0, 0.035, 0.034],
			[0.125, 0.0, 0.008, 0.008],
		]
		var nr := smooth_rings(neck, 3, false)
		var basis := Basis(Vector3(0, 0, 1), -lean) * Basis(Vector3(1, 0, 0), 0.2)
		var base_p := Vector3(x, 0.06, 0.0)
		var moved := []
		for rg in nr:
			var rga: Array = rg
			moved.append([base_p + basis * (rga[0] as Vector3), rga[1], rga[2]])
		var colh := func(t: float, a: float) -> Color:
			# 앞쪽(+z) 아래는 흰 멱, 나머지는 남색, 정수리에 솜털
			if t < 0.55 and cos(a) > 0.35:
				return Color(0.93, 0.9, 0.84)
			if t > 0.85:
				return Color(0.5, 0.48, 0.5)
			return navy.lerp(navy.lightened(0.3), clampf(t, 0.0, 1.0) * 0.4)
		kit_loft(st, moved, basis * Vector3(0, 0, 1), basis * Vector3(1, 0, 0), 14, colh)
		# 입: 앞으로 쩍 벌린 노란 부리 (위·아래 두 장) 와 붉은 입속
		var up := basis * Vector3(0, 1, 0)
		var fw := basis * Vector3(0, 0, 1)
		var sd := basis * Vector3(1, 0, 0)
		# 하늘을 보고 짹짹: 입이 위로 쩍 벌어져요
		var m0 := base_p + basis * Vector3(0, 0.1, 0.03)
		var cl := m0 - sd * 0.034
		var cr := m0 + sd * 0.034
		var tip_u := m0 + up * 0.055 - fw * 0.025
		var tip_d := m0 + fw * 0.055 + up * 0.03
		var yel := Color(1.0, 0.9, 0.35)
		var red := Color(0.95, 0.35, 0.18)
		MeshKit.tri(st, cl, cr, tip_u, yel, yel, yel.lightened(0.2))
		MeshKit.tri(st, cl, cr, tip_d, yel, yel, yel.lightened(0.2))
		MeshKit.tri(st, cl + fw * 0.004, tip_u + fw * 0.004 - up * 0.004, tip_d - up * 0.003, red, red, red)
		MeshKit.tri(st, cr + fw * 0.004, tip_d - up * 0.003, tip_u + fw * 0.004 - up * 0.004, red, red, red)
		for sx in [-1.0, 1.0]:
			MeshKit.ball(st, m0 + sd * (sx * 0.036), Vector3(0.012, 0.01, 0.012), yel, 6, 4)
			# 꼭 감은 눈
			MeshKit.tube(st, m0 + sd * (sx * 0.03) + up * 0.03 - fw * 0.012, m0 + sd * (sx * 0.042) + up * 0.026 - fw * 0.022, 0.004, 0.004, Color(0.03, 0.03, 0.05), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["nest"] = m
	return m

# 낚시찌: 물 위로 빨강·노랑 띠 찌톱, 물에 반쯤 잠긴 방추형 몸통 (원점이 물 높이 근처)
func bobber_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("bobber"):
		return prop_mesh_cache["bobber"]
	var st := MeshKit.begin()
	var ctrl := [
		[-0.14, 0.0, 0.004, 0.004],
		[-0.11, 0.0, 0.016, 0.016],
		[-0.06, 0.0, 0.034, 0.034],
		[-0.01, 0.0, 0.038, 0.038],
		[0.03, 0.0, 0.024, 0.024],
		[0.05, 0.0, 0.012, 0.012],
	]
	var rings := smooth_rings(ctrl, 4, false)
	var colf := func(t: float, a: float) -> Color:
		if t > 0.62:
			return Color(0.95, 0.35, 0.12)
		if t > 0.56:
			return Color(0.98, 0.95, 0.88)
		return Color(0.22, 0.16, 0.12).lerp(Color(0.42, 0.28, 0.16), t)
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 12, colf)
	var bands := [Color(0.98, 0.25, 0.15), Color(1.0, 0.88, 0.2), Color(0.98, 0.25, 0.15), Color(0.12, 0.1, 0.1), Color(1.0, 0.88, 0.2), Color(0.98, 0.25, 0.15)]
	var y := 0.045
	for i in bands.size():
		var y1 := y + 0.034
		MeshKit.tube(st, Vector3(0, y, 0), Vector3(0, y1, 0), 0.015, 0.014, bands[i], 8)
		y = y1
	MeshKit.ball(st, Vector3(0, y, 0), Vector3(0.015, 0.012, 0.015), Color(0.98, 0.25, 0.15), 8, 4)
	MeshKit.tube(st, Vector3(0, -0.2, 0), Vector3(0, -0.13, 0), 0.004, 0.004, Color(0.3, 0.25, 0.2), 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache["bobber"] = m
	return m

func add_bobber(parent: Node3D) -> MeshInstance3D:
	var mi := kit_instance(parent, bobber_mesh())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# 연잎: 가운데가 살짝 오목하고 가장자리가 물결치며 들린 둥근 잎, 잎자루 자리까지 V자로 갈라진 틈, 방사형 잎맥
func kit_lotus_pad(st: SurfaceTool, c: Vector3, rad: float, rot: float, col: Color) -> void:
	var seg := 22
	var notch := 0.22
	var rings := 4
	var light := col.lightened(0.25)
	var pts := []
	for j in rings + 1:
		var rr := rad * float(j) / rings
		var row := []
		for i in seg + 1:
			var a := rot + notch + (TAU - notch * 2.0) * float(i) / seg
			var lift := 0.015 * pow(float(j) / rings, 2.0) + 0.006 * sin(a * 5.0) * float(j) / rings
			row.append(c + Vector3(cos(a) * rr, 0.012 + lift, sin(a) * rr))
		pts.append(row)
	for j in rings:
		for i in seg:
			var vein := 0.6 if i % 2 == 0 else 0.0
			var k0 := light.lerp(col, float(j) / rings).lerp(light, vein * 0.25)
			var k1 := light.lerp(col, float(j + 1) / rings).lerp(col.darkened(0.15), 0.3 if j == rings - 1 else 0.0)
			MeshKit.quad(st, pts[j][i], pts[j + 1][i], pts[j + 1][i + 1], pts[j][i + 1], k0, k1, k1, k0)

# 연꽃: 바깥 꽃잎 여덟 장, 안 꽃잎 여섯 장이 사발처럼 오므리고, 가운데 노란 연밥
func kit_lotus_flower(st: SurfaceTool, c: Vector3, s: float) -> void:
	MeshKit.tube(st, c + Vector3(0, -0.1, 0), c, 0.014 * s, 0.014 * s, Color(0.36, 0.55, 0.28), 5)
	var layers := [[8, 0.2, 0.09, 0.9, Color(0.98, 0.62, 0.76), 0.0], [6, 0.16, 0.08, 1.9, Color(1.0, 0.78, 0.86), 0.4]]
	for L in layers:
		var n: int = L[0]
		for i in n:
			var a := TAU * i / n + float(L[5])
			var out := Vector3(cos(a), 0, sin(a))
			var dir := (out + Vector3.UP * float(L[3])).normalized()
			var side := Vector3(-sin(a), 0, cos(a))
			MeshKit.leaf(st, c + out * 0.015 * s, dir, side, float(L[1]) * s, float(L[2]) * s, L[4], -0.18, "oval")
	MeshKit.tube(st, c, c + Vector3(0, 0.05 * s, 0), 0.03 * s, 0.042 * s, Color(0.85, 0.82, 0.35), 8)
	MeshKit.ball(st, c + Vector3(0, 0.05 * s, 0), Vector3(0.042, 0.008, 0.042) * s, Color(0.75, 0.8, 0.3), 8, 3)
	for i in 10:
		var a := TAU * i / 10.0
		MeshKit.tube(st, c + Vector3(cos(a) * 0.04, 0.04, sin(a) * 0.04) * s, c + Vector3(cos(a) * 0.06, 0.075, sin(a) * 0.06) * s, 0.004 * s, 0.003 * s, Color(1.0, 0.88, 0.35), 3)

# 갈대 한 포기: 가는 잎 서너 장이 휘어지고, 가는 대 끝에 엷은 갈색 이삭
func kit_reed(st: SurfaceTool, p: Vector3, hgt: float, r: RandomNumberGenerator) -> void:
	var green := Color(0.42, 0.6, 0.28).lerp(Color(0.55, 0.62, 0.3), r.randf())
	for k in 4:
		var a := r.randf() * TAU
		var dir := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35)
		MeshKit.leaf(st, p, dir, Vector3(-sin(a), 0, cos(a)), hgt * r.randf_range(0.55, 0.8), 0.045, green, 0.35, "long")
	var lean := Vector3(r.randf_range(-0.12, 0.12), 1.0, r.randf_range(-0.12, 0.12)).normalized()
	var top := p + lean * hgt
	MeshKit.tube(st, p, top, 0.012, 0.007, green.darkened(0.1), 4)
	var plume := Color(0.78, 0.66, 0.5)
	for k in 6:
		var a := TAU * k / 6.0 + r.randf() * 0.5
		var dir := (lean * 0.3 + Vector3(cos(a), -0.35, sin(a))).normalized()
		MeshKit.leaf(st, top - lean * 0.02 * k, dir, Vector3(-sin(a), 0, cos(a)), 0.2, 0.05, plume.lightened(r.randf() * 0.15), 0.4, "long")

# 부들 한 포기: 길고 납작한 띠 잎, 곧은 대 끝에 고동색 소시지 같은 이삭과 가는 꽁지
func kit_cattail(st: SurfaceTool, p: Vector3, hgt: float, r: RandomNumberGenerator) -> void:
	var green := Color(0.38, 0.56, 0.26).lerp(Color(0.48, 0.62, 0.3), r.randf())
	for k in 3:
		var a := r.randf() * TAU
		MeshKit.leaf(st, p, Vector3(cos(a) * 0.2, 1.0, sin(a) * 0.2), Vector3(-sin(a), 0, cos(a)), hgt * r.randf_range(0.8, 1.05), 0.06, green, 0.22, "long")
	var lean := Vector3(r.randf_range(-0.08, 0.08), 1.0, r.randf_range(-0.08, 0.08)).normalized()
	var h0 := p + lean * hgt * 0.72
	var h1 := p + lean * hgt * 0.92
	MeshKit.tube(st, p, h0, 0.012, 0.011, green.darkened(0.1), 4)
	var brown := Color(0.45, 0.26, 0.13)
	MeshKit.tube(st, h0, h1, 0.042, 0.042, brown, 8, brown.lightened(0.08))
	MeshKit.ball(st, h0, Vector3(0.042, 0.02, 0.042), brown.darkened(0.1), 8, 3)
	MeshKit.ball(st, h1, Vector3(0.042, 0.02, 0.042), brown, 8, 3)
	MeshKit.tube(st, h1, p + lean * hgt * 1.06, 0.007, 0.003, Color(0.6, 0.5, 0.3), 3)

# 구렁이: 등뼈 점들을 따라 단면 고리를 이어 한 덩어리 몸으로. 납작하고 넓적한 머리, 가는 목, 통통한 몸통,
# 끝으로 가늘어지는 꼬리. 등은 누런 올리브색에 검은 가로띠, 배는 크림빛 비늘판. 눈과 날름거리는 혀
const SNAKE_RINGS := 30
const SNAKE_LEN := 1.25
const SNAKE_R := 1.45   # 굵기 배율
func snake_radius(t: float) -> float:
	# t: 0 주둥이 끝 → 1 꼬리 끝
	if t < 0.025:
		return lerpf(0.006, 0.03, sqrt(t / 0.025))
	if t < 0.07:
		return lerpf(0.03, 0.046, (t - 0.02) / 0.05)    # 넓적한 머리
	if t < 0.1:
		return lerpf(0.046, 0.032, (t - 0.07) / 0.03)    # 목
	if t < 0.35:
		return lerpf(0.032, 0.05, (t - 0.1) / 0.25)
	if t < 0.6:
		return 0.05
	return lerpf(0.05, 0.004, pow((t - 0.6) / 0.4, 1.3))

func snake_mesh(spine: Array, sd: float) -> ArrayMesh:
	var st := MeshKit.begin()
	var n := spine.size()
	var olive := Color(0.5, 0.46, 0.24)
	var olive_lt := Color(0.66, 0.6, 0.32)
	var band := Color(0.16, 0.14, 0.08)
	var belly := Color(0.9, 0.84, 0.6)
	var head_c := Color(0.42, 0.38, 0.2)
	var rings := []
	var us := []
	var vs := []
	var prev_side := Vector3(1, 0, 0)
	for i in n:
		var p: Vector3 = spine[i]
		var fwd: Vector3 = ((spine[maxi(i - 1, 0)] as Vector3) - (spine[mini(i + 1, n - 1)] as Vector3))
		fwd = fwd.normalized() if fwd.length() > 0.0001 else Vector3(0, 0, 1)
		var side := fwd.cross(Vector3.UP)
		if side.length() < 0.2:
			side = prev_side   # 기둥을 오를 때(위를 볼 때)
		side = side.normalized()
		if side.dot(prev_side) < 0.0 and i > 0:
			side = -side
		prev_side = side
		var up := side.cross(fwd).normalized()
		if up.y < 0.0 and absf(fwd.y) < 0.7:
			up = -up
			side = -side
		var t := float(i) / float(n - 1)
		var r := snake_radius(t) * SNAKE_R
		var flat := 0.72 if t < 0.08 else 0.86   # 머리는 더 납작, 몸도 배가 조금 납작
		rings.append([p, r, r * flat])
		us.append(side)
		vs.append(up)
	# 고리마다 방향이 달라서 kit_loft 대신 여기서 직접 이어요
	var seg := 12
	var pts := []
	var cols := []
	for i in n:
		var t := float(i) / float(n - 1)
		var d := t * SNAKE_LEN
		var row := []
		var crow := []
		for k in seg + 1:
			var a := TAU * k / seg
			var c: Vector3 = rings[i][0]
			var off: Vector3 = (us[i] as Vector3) * cos(a) * float(rings[i][1]) + (vs[i] as Vector3) * sin(a) * float(rings[i][2])
			# 배는 납작하게
			if sin(a) < -0.3:
				off -= (vs[i] as Vector3) * (sin(a) + 0.3) * float(rings[i][2]) * 0.35
			row.append(c + off)
			var upv := sin(a)
			var col: Color
			if upv < -0.5:
				# 배 비늘판: 가로로 한 칸씩 살짝 진하게
				col = belly if (i % 2 == 0) else belly.darkened(0.08)
			elif t < 0.09:
				# 머리: 위는 짙고 입술 쪽은 밝게
				col = head_c if upv > -0.1 else olive_lt.lerp(belly, 0.5)
				if t > 0.055 and upv > 0.2:
					col = head_c.darkened(0.25)   # 뒤통수 무늬
			else:
				var bandv := sin(d * 34.0 + sd)
				var dorsal := olive.lerp(olive_lt, clampf(-upv * 1.2 + 0.2, 0.0, 1.0))
				col = band if (bandv > 0.62 and upv > -0.35) else dorsal
				# 비늘 결: 촘촘한 마름모 음영
				if sin(d * 160.0 + a * 6.0) > 0.7:
					col = col.darkened(0.12)
			crow.append(col)
		pts.append(row)
		cols.append(crow)
	for i in n - 1:
		for k in seg:
			MeshKit.quad(st, pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], pts[i][k + 1], cols[i][k], cols[i + 1][k], cols[i + 1][k + 1], cols[i][k + 1])
	# 주둥이 끝 막기
	for k in seg:
		MeshKit.tri(st, rings[0][0], pts[0][k + 1], pts[0][k], cols[0][k], cols[0][k], cols[0][k])
	# 눈: 머리 양옆 위쪽, 노란 눈에 세로 동공
	var hi := 2
	var hc: Vector3 = rings[hi][0]
	var hu: Vector3 = us[hi]
	var hv: Vector3 = vs[hi]
	var hf: Vector3 = ((spine[0] as Vector3) - (spine[4] as Vector3)).normalized()
	for sx in [-1.0, 1.0]:
		var ep: Vector3 = hc + hu * sx * float(rings[hi][1]) * 0.82 + hv * float(rings[hi][2]) * 0.45
		var eb := Basis(hu, hv, hf)
		MeshKit.ball(st, ep, Vector3(0.0135, 0.0135, 0.0135), Color(0.85, 0.7, 0.2), 8, 6, eb)
		MeshKit.ball(st, ep + hu * sx * 0.011, Vector3(0.006, 0.013, 0.006), Color(0.05, 0.04, 0.03), 6, 4, eb)
		MeshKit.ball(st, ep + hu * sx * 0.014 + hv * 0.006, Vector3(0.003, 0.003, 0.003), Color(1, 1, 1), 4, 3)
	# 날름거리는 갈라진 혀
	var flick := sin(anim_t * 14.0 + sd)
	if flick > 0.2:
		var tip0: Vector3 = (spine[0] as Vector3) - hv * 0.006
		var tl := 0.07 * (flick - 0.2) / 0.8
		var mid: Vector3 = tip0 + hf * tl
		var tongue := Color(0.75, 0.12, 0.15)
		MeshKit.tube(st, tip0, mid, 0.003, 0.0025, tongue, 4)
		for sx in [-1.0, 1.0]:
			MeshKit.tube(st, mid, mid + hf * 0.018 + hu * sx * 0.01, 0.0025, 0.001, tongue, 4)
	return MeshKit.finish(st)

# 밥풀: 찰기 있는 쌀알 여러 톨이 서로 붙은 작은 덩이. 쌀알 하나하나가 길쭉한 낟알 모양(한쪽에 씨눈 자국)
# 반들반들 반투명한 흰빛. variant 마다 붙은 모양이 달라요
func rice_clump_mesh(variant: int) -> ArrayMesh:
	var key := "rice_clump%d" % variant
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var r := RandomNumberGenerator.new()
	r.seed = 77 + variant * 13
	# 낟알들이 비슷한 방향으로 나란히 기대어 붙은 작은 덩이 (두 층)
	var main_dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.4, 0.4), r.randf_range(-1, 1)).normalized()
	var across := main_dir.cross(Vector3.UP).normalized()
	var count := 5 + variant % 3
	for g in count:
		var row := g % 3
		var layer := g / 3
		var c := across * (float(row) - 1.0) * 0.027 + Vector3.UP * float(layer) * 0.022 \
			+ main_dir * r.randf_range(-0.02, 0.02) + across * float(layer) * 0.013
		var dir := main_dir.rotated(Vector3.UP, r.randf_range(-0.6, 0.6)).rotated(across, r.randf_range(-0.35, 0.35)).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir).normalized()
		# 낟알마다 길이 축으로 조금씩 돌려서 납작한 면이 제각각
		var roll := r.randf_range(-0.8, 0.8)
		var side2 := side.rotated(dir, roll)
		var up2 := up.rotated(dir, roll)
		rice_grain(st, c, dir, side2, up2, r.randf_range(0.92, 1.08), r.randf())
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

func rice_grain(st: SurfaceTool, c: Vector3, dir: Vector3, side: Vector3, up: Vector3, size: float, shade: float) -> void:
	var L := 0.064 * size      # 낟알 길이 (짧고 통통한 멥쌀 밥알)
	var W := 0.027 * size
	var H := 0.022 * size
	var white := Color(0.93, 0.92, 0.88).lerp(Color(0.88, 0.87, 0.8), shade * 0.6)
	var glow := Color(1.0, 1.0, 0.98)
	var rings := []
	var nr := 15
	for i in nr:
		var t := float(i) / float(nr - 1)
		# 끝은 둥글고 가운데가 통통한 낟알
		# 끝이 뭉툭하게 둥근 통통한 낟알 (초타원 단면 윤곽)
		var e := absf(2.0 * t - 1.0)
		var prof := pow(maxf(1.0 - pow(e, 2.6), 0.0), 0.42)
		prof = maxf(prof, 0.12)
		# 살짝 휜 낟알
		rings.append([c + dir * (t - 0.5) * L + up * sin(PI * t) * L * 0.06, W * 0.5 * prof, H * 0.5 * prof])
	var colf := func(t: float, a: float) -> Color:
		# 가장자리는 살짝 어둡고 투명한 듯, 등은 반들반들 밝게
		var col := white.lerp(glow, clampf(sin(a) * 0.7, 0.0, 1.0)).darkened(0.16 * (1.0 - absf(sin(a))))
		# 끝은 조금 더 투명한 회백색
		if t < 0.1 or t > 0.9:
			col = col.lerp(Color(0.84, 0.85, 0.82), 0.4)
		# 씨눈 자국: 한쪽 끝 옆에 살짝 오목한 크림색
		if t > 0.1 and t < 0.24 and cos(a) > 0.55:
			col = Color(0.9, 0.87, 0.76)
		# 길이 방향 옅은 골
		if absf(cos(a)) < 0.12:
			col = col.darkened(0.05)
		return col
	var radf := func(t: float, a: float) -> float:
		var m := 1.0
		if t > 0.1 and t < 0.24 and cos(a) > 0.55:
			m = 0.86   # 씨눈 자리 오목
		return m
	kit_loft(st, rings, side, up, 14, colf, radf)

# 밥주걱: 넓적한 타원 머리가 살짝 오목하고 손잡이로 가늘어지는 나무 주걱 (나뭇결 무늬, 밥풀 몇 톨 묻음)
func paddle_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("paddle"):
		return prop_mesh_cache["paddle"]
	var st := MeshKit.begin()
	# [y, 가운데 z, 가로 반지름, 두께 반지름]
	var ctrl := [
		[0.2, 0.0, 0.01, 0.006],
		[0.18, 0.004, 0.085, 0.012],
		[0.12, 0.008, 0.11, 0.014],
		[0.04, 0.006, 0.105, 0.015],
		[-0.03, 0.002, 0.07, 0.015],
		[-0.07, 0.0, 0.035, 0.016],
		[-0.12, 0.0, 0.026, 0.017],
		[-0.38, 0.0, 0.024, 0.018],
		[-0.41, 0.0, 0.02, 0.016],
		[-0.42, 0.0, 0.004, 0.004],
	]
	var rings := smooth_rings(ctrl, 4, false)
	var wood := Color(0.82, 0.63, 0.38)
	var grain := Color(0.66, 0.46, 0.25)
	var colf := func(t: float, a: float) -> Color:
		var y := lerpf(0.2, -0.42, t)
		var gx := cos(a)
		var col := wood.lerp(wood.lightened(0.12), clampf(sin(a), 0.0, 1.0))
		if sin(y * 70.0 + gx * 9.0 + sin(y * 15.0) * 2.0) > 0.75:
			col = grain
		if y < -0.36:
			col = col.darkened(0.15)   # 손때 묻은 손잡이 끝
		return col
	# 앞면이 살짝 오목하게 (가운데를 조금 들여요)
	var radf := func(t: float, a: float) -> float:
		if t < 0.45 and sin(a) > 0.5:
			return 0.55
		return 1.0
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 16, colf, radf)
	# 머리에 붙은 밥풀 몇 톨
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for g in 4:
		var c := Vector3(r.randf_range(-0.06, 0.06), r.randf_range(0.03, 0.15), 0.014)
		var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), 0.2).normalized()
		var side := dir.cross(Vector3(0, 0, 1)).normalized()
		rice_grain(st, c, dir, side, side.cross(dir).normalized(), 0.8, r.randf())
	var m := MeshKit.finish(st)
	prop_mesh_cache["paddle"] = m
	return m

# 참새(멧참새): 머리와 몸이 한 덩어리로 이어진 통통한 몸. 밤색 정수리, 흰 뺨의 검은 점, 검은 턱,
# 줄무늬 진 갈색 등, 잿빛 흰 배. 앞(+z)을 봐요. 몸 한가운데가 (0,0,0)
func sparrow_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("sparrow"):
		return prop_mesh_cache["sparrow"]
	var st := MeshKit.begin()
	# [z, 가운데 높이, 가로 반지름, 세로 반지름]
	var ctrl := [
		[-0.125, 0.025, 0.012, 0.01],
		[-0.1, 0.018, 0.045, 0.04],
		[-0.05, 0.004, 0.08, 0.078],
		[0.01, -0.004, 0.094, 0.094],
		[0.06, 0.008, 0.086, 0.09],
		[0.095, 0.035, 0.066, 0.07],
		[0.125, 0.06, 0.062, 0.064],
		[0.16, 0.066, 0.055, 0.055],
		[0.185, 0.066, 0.036, 0.038],
		[0.2, 0.064, 0.012, 0.014],
	]
	var rings := smooth_rings(ctrl, 4, true)
	var crown := Color(0.55, 0.3, 0.17)
	var back := Color(0.56, 0.39, 0.25)
	var streak := Color(0.26, 0.17, 0.11)
	var belly := Color(0.86, 0.83, 0.77)
	var white := Color(0.97, 0.96, 0.93)
	var black := Color(0.1, 0.08, 0.07)
	var colf := func(t: float, a: float) -> Color:
		var z := lerpf(-0.125, 0.2, t)
		var up := sin(a)
		var side := absf(cos(a))
		if z > 0.105:
			# 머리
			if up > 0.25:
				return crown
			if z > 0.165 and up < 0.05:
				return black
			if up < -0.45:
				return black if z > 0.12 else belly
			if side > 0.55:
				if absf(z - 0.137) < 0.016 and up < 0.02 and up > -0.32:
					return black
				return white
			return crown.lerp(white, 0.5)
		if z > 0.085 and up < -0.3:
			return black
		# 날개: 몸 옆에 접힌 깃 (짙은 줄, 흰 띠)
		if side > 0.5 and up > -0.3 and up < 0.62 and z < 0.075 and z > -0.105:
			if absf(z - 0.035) < 0.009 and up < 0.4:
				return Color(0.95, 0.92, 0.85)
			if z < -0.02 and sin(up * 30.0) > 0.2:
				return streak
			return Color(0.5, 0.33, 0.2) if sin(z * 160.0 + up * 6.0) < 0.6 else streak.lightened(0.1)
		if up > 0.15:
			var s := sin(z * 140.0 + cos(a) * 9.0)
			return streak if s > 0.55 else back.lerp(back.lightened(0.15), (up - 0.15))
		if up > -0.35:
			return back.lerp(belly, (0.15 - up) / 0.5)
		return belly
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 1, 0), 20, colf)
	# 눈: 머리 옆 표면에 박힌 까만 눈 + 작은 반짝임
	for sx in [-1.0, 1.0]:
		var ep: Vector3 = Vector3(sx * 0.049, 0.079, 0.162)
		MeshKit.ball(st, ep, Vector3(0.011, 0.012, 0.012), black, 8, 6)
		MeshKit.ball(st, ep + Vector3(sx * 0.008, 0.005, 0.004), Vector3(0.0035, 0.0035, 0.0035), Color(1, 1, 1), 4, 3)
		# 날개 끝 칼깃: 꽁지 쪽으로 몸에 붙어 짧게
		for k in 3:
			MeshKit.leaf(st, Vector3(sx * (0.066 - k * 0.006), 0.012 + k * 0.008, -0.06 - k * 0.006), Vector3(sx * 0.06, 0.06, -1.0), Vector3(0, 1, 0), 0.085, 0.022, streak, 0.02, "long")
		# 다리와 발가락
		MeshKit.tube(st, Vector3(sx * 0.03, -0.075, 0.02), Vector3(sx * 0.032, -0.15, 0.03), 0.008, 0.007, Color(0.62, 0.46, 0.36), 4)
		for t in [-0.4, 0.0, 0.4]:
			MeshKit.tube(st, Vector3(sx * 0.032, -0.15, 0.03), Vector3(sx * 0.032 + sin(t) * 0.03, -0.152, 0.03 + cos(t) * 0.03), 0.005, 0.004, Color(0.62, 0.46, 0.36), 3)
	# 짧고 단단한 부리 (윗부리, 아랫부리)
	MeshKit.tube(st, Vector3(0, 0.068, 0.19), Vector3(0, 0.062, 0.232), 0.017, 0.002, Color(0.25, 0.22, 0.2), 8)
	MeshKit.tube(st, Vector3(0, 0.056, 0.188), Vector3(0, 0.055, 0.222), 0.012, 0.002, Color(0.35, 0.3, 0.26), 6)
	# 꽁지깃
	MeshKit.leaf(st, Vector3(0, 0.025, -0.115), Vector3(0, 0.1, -1.0), Vector3(1, 0, 0), 0.13, 0.06, Color(0.36, 0.24, 0.15), 0.0, "long")
	MeshKit.leaf(st, Vector3(0, 0.03, -0.112), Vector3(0, 0.12, -1.0), Vector3(1, 0, 0), 0.11, 0.035, streak, 0.0, "long")
	var m := MeshKit.finish(st)
	prop_mesh_cache["sparrow"] = m
	return m

# 허수아비 머리: 자루를 목에서 새끼줄로 동여맨 모양 (아래는 주름져 퍼지고, 울퉁불퉁, 앞은 살짝 납작)
const SACK_CTRL := [
	[1.52, 0.0, 0.2, 0.17],
	[1.58, 0.0, 0.15, 0.13],
	[1.63, 0.0, 0.085, 0.08],
	[1.67, 0.0, 0.1, 0.095],
	[1.74, 0.0, 0.19, 0.17],
	[1.84, 0.0, 0.235, 0.205],
	[1.94, 0.0, 0.225, 0.2],
	[2.02, 0.0, 0.17, 0.155],
	[2.07, 0.0, 0.06, 0.06],
]

func sack_rad(t: float, a: float) -> float:
	var y := lerpf(1.52, 2.07, t)
	var m := 1.0 + 0.035 * sin(a * 3.0 + 1.0) * sin(y * 20.0) + 0.02 * sin(a * 5.0 + y * 9.0)
	# 동여맨 목 위아래로 잡힌 주름
	var near := clampf(1.0 - absf(y - 1.645) / 0.12, 0.0, 1.0)
	m *= 1.0 + 0.16 * near * sin(a * 9.0)
	# 아래 자락은 어깨 위로 펄럭
	if y < 1.6:
		m *= 1.0 + 0.08 * sin(a * 6.0 + 0.7)
	return m

func sack_point(y: float, a: float) -> Vector3:
	var rings := smooth_rings(SACK_CTRL, 1, false)
	var best: Array = rings[0]
	var best2: Array = rings[1]
	for i in rings.size() - 1:
		if float((rings[i][0] as Vector3).y) <= y and float((rings[i + 1][0] as Vector3).y) >= y:
			best = rings[i]
			best2 = rings[i + 1]
	var y0 := (best[0] as Vector3).y
	var y1 := (best2[0] as Vector3).y
	var t := clampf((y - y0) / maxf(0.0001, y1 - y0), 0.0, 1.0)
	var rx := lerpf(float(best[1]), float(best2[1]), t)
	var rz := lerpf(float(best[2]), float(best2[2]), t)
	var m := sack_rad((y - 1.52) / 0.55, a)
	return Vector3(cos(a) * rx * m, y, sin(a) * rz * m)

# 자루 겉에 붙인 납작한 그림(눈, 볼, 천 조각): 겉면 방향으로 눕혀요
func sack_decal(st: SurfaceTool, y: float, a: float, size: Vector2, col: Color, lift: float = 0.003) -> void:
	var p := sack_point(y, a)
	var nrm := Vector3(p.x, 0, p.z).normalized()
	var b := Basis.looking_at(-nrm, Vector3.UP)
	MeshKit.ball(st, p + nrm * lift, Vector3(size.x, size.y, 0.004), col, 12, 6, b)

# 허수아비: 둥근 장대와 가로대, 어깨가 납작한 삼베 저고리(흰 동정, 붉은 옷고름, 기운 천),
# 소매와 밑단에 삐져나온 짚, 목을 동여맨 자루 머리에 숯으로 그린 얼굴, 고깔 밀짚모자. 바닥이 (0,0,0), 앞(+z)
func scarecrow_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("scarecrow"):
		return prop_mesh_cache["scarecrow"]
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var st := MeshKit.begin()
	var wood := Color(0.5, 0.36, 0.22)
	MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0, 1.7, 0), 0.07, 0.058, wood, 8, wood.lightened(0.1))
	MeshKit.tube(st, Vector3(-0.98, 1.45, 0), Vector3(0.98, 1.45, 0), 0.05, 0.045, wood.darkened(0.05), 8)
	# 저고리: 단면이 납작한 몸통 (밑단 → 어깨)
	var cloth := Color(0.8, 0.72, 0.56)
	var body_ctrl := [[0.86, 0.0, 0.36, 0.27], [1.05, 0.0, 0.34, 0.25], [1.3, 0.0, 0.31, 0.225], [1.48, 0.0, 0.29, 0.2], [1.56, 0.0, 0.2, 0.15], [1.6, 0.0, 0.08, 0.07]]
	var body_col := func(t: float, a: float) -> Color:
		var c := cloth.darkened(0.06 * (1.0 - t))
		if sin(a * 2.0 + t * 6.0) > 0.92:
			c = c.darkened(0.07)
		return c
	kit_loft(st, smooth_rings(body_ctrl, 3, false), Vector3(1, 0, 0), Vector3(0, 0, 1), 18, body_col)
	for sx in [-1.0, 1.0]:
		MeshKit.tube(st, Vector3(sx * 0.2, 1.46, 0), Vector3(sx * 0.78, 1.45, 0), 0.14, 0.125, cloth.darkened(0.04), 12)
		MeshKit.tube(st, Vector3(sx * 0.7, 1.45, 0), Vector3(sx * 0.79, 1.45, 0), 0.135, 0.135, cloth.darkened(0.12), 12)
		for k in 12:
			var a := r.randf() * TAU
			var d := Vector3(sx, r.randf_range(-0.45, 0.45), r.randf_range(-0.45, 0.45)).normalized()
			MeshKit.leaf(st, Vector3(sx * 0.76, 1.45 + sin(a) * 0.06, cos(a) * 0.06), d, Vector3(0, cos(a), sin(a)) + Vector3(0.01, 0, 0), r.randf_range(0.16, 0.3), 0.03, Color(0.92, 0.8, 0.45).lerp(Color(0.8, 0.66, 0.32), r.randf()), 0.25, "long")
	# 밑단 짚
	for k in 28:
		var a := k * TAU / 28.0 + r.randf_range(-0.1, 0.1)
		var out := Vector3(cos(a) * 0.34, 0, sin(a) * 0.25)
		MeshKit.leaf(st, out + Vector3(0, 0.9, 0), (out.normalized() * 0.35 + Vector3(0, -1, 0)).normalized(), Vector3(-sin(a), 0, cos(a)), r.randf_range(0.22, 0.36), 0.035, Color(0.92, 0.8, 0.45).lerp(Color(0.78, 0.64, 0.3), r.randf()), -0.15, "long")
	# 흰 동정 깃, 붉은 옷고름, 기운 파란 천과 바늘땀
	# 깃: 오른쪽 어깨에서 내려오는 긴 섶과 왼쪽에서 만나는 짧은 깃 (V자)
	MeshKit.tube(st, Vector3(0.1, 1.55, 0.13), Vector3(0.04, 1.31, 0.228), 0.024, 0.022, Color(0.97, 0.96, 0.92), 6)
	MeshKit.tube(st, Vector3(-0.1, 1.55, 0.13), Vector3(0.04, 1.31, 0.228), 0.024, 0.022, Color(0.97, 0.96, 0.92), 6)
	MeshKit.tube(st, Vector3(0.04, 1.31, 0.228), Vector3(0.1, 0.92, 0.27), 0.012, 0.012, Color(0.68, 0.6, 0.45), 4)
	MeshKit.leaf(st, Vector3(0.05, 1.3, 0.235), Vector3(0.25, -1, 0.2), Vector3(1, 0.2, -0.3), 0.26, 0.06, Color(0.82, 0.22, 0.2), -0.05, "long")
	MeshKit.leaf(st, Vector3(0.05, 1.3, 0.235), Vector3(0.05, -1, 0.25), Vector3(1, 0, -0.1), 0.2, 0.05, Color(0.78, 0.2, 0.18), -0.05, "long")
	MeshKit.ball(st, Vector3(-0.17, 1.08, 0.205), Vector3(0.09, 0.08, 0.012), Color(0.42, 0.52, 0.72), 10, 5, Basis(Vector3.UP, -0.55))
	for k in 6:
		var y := 1.02 + k * 0.024
		MeshKit.tube(st, Vector3(-0.255, y, 0.17), Vector3(-0.24, y, 0.19), 0.005, 0.005, Color(0.3, 0.22, 0.15), 3)
	# 자루 머리: 삼베 결(밝고 어두운 올), 옆 솔기
	var sack := Color(0.84, 0.74, 0.52)
	var sack_col := func(t: float, a: float) -> Color:
		var c := sack
		var y := lerpf(1.52, 2.07, t)
		if int(floor(a * 18.0 / TAU) + floor(y * 60.0)) % 2 == 0:
			c = c.darkened(0.04)
		if absf(cos(a)) > 0.985:
			c = c.darkened(0.25)
		if y < 1.6:
			c = c.darkened(0.05)
		return c
	kit_loft(st, smooth_rings(SACK_CTRL, 3, false), Vector3(1, 0, 0), Vector3(0, 0, 1), 28, sack_col, sack_rad)
	# 목 새끼줄 (꼬인 두 가닥)
	for k in 24:
		var a0 := k * TAU / 24.0
		var a1 := (k + 1) * TAU / 24.0
		for q in 2:
			var off := q * PI
			var p0 := Vector3(cos(a0) * 0.098, 1.645 + sin(a0 * 4.0 + off) * 0.008, sin(a0) * 0.092)
			var p1 := Vector3(cos(a1) * 0.098, 1.645 + sin(a1 * 4.0 + off) * 0.008, sin(a1) * 0.092)
			MeshKit.tube(st, p0, p1, 0.012, 0.012, Color(0.72, 0.58, 0.34).darkened(0.1 * q), 5)
	MeshKit.tube(st, Vector3(0.07, 1.64, 0.07), Vector3(0.11, 1.56, 0.12), 0.01, 0.008, Color(0.72, 0.58, 0.34), 4)
	MeshKit.tube(st, Vector3(0.07, 1.64, 0.07), Vector3(0.14, 1.58, 0.06), 0.01, 0.008, Color(0.66, 0.52, 0.3), 4)
	# 숯으로 그린 얼굴: 눈썹, 동그란 눈(흰 반짝임), 볼, 코, 바늘땀 입
	var front := PI / 2.0
	for sx in [-1.0, 1.0]:
		var ea: float = front - sx * 0.36
		sack_decal(st, 1.885, ea, Vector2(0.03, 0.036), Color(0.1, 0.08, 0.07))
		sack_decal(st, 1.895, ea + sx * 0.06, Vector2(0.009, 0.009), Color(0.98, 0.97, 0.94), 0.006)
		sack_decal(st, 1.8, front - sx * 0.62, Vector2(0.045, 0.028), Color(0.95, 0.55, 0.5))
		var prev_b: Vector3 = sack_point(1.945, front - sx * 0.22)
		for k in 5:
			var t := float(k + 1) / 5.0
			var pb: Vector3 = sack_point(1.945 + sin(t * PI) * 0.016 - t * 0.01, front - sx * (0.22 + t * 0.3))
			var nb := Vector3(pb.x, 0, pb.z).normalized()
			MeshKit.tube(st, prev_b + nb * 0.003, pb + nb * 0.003, 0.008, 0.008, Color(0.15, 0.12, 0.1), 4)
			prev_b = pb
	sack_decal(st, 1.84, front, Vector2(0.022, 0.016), Color(0.5, 0.32, 0.22))
	var prev := sack_point(1.775, front + 0.42)
	for k in 9:
		var t := float(k + 1) / 9.0
		var p := sack_point(1.775 - sin(t * PI) * 0.03, front + 0.42 - t * 0.84)
		var nrm := Vector3(p.x, 0, p.z).normalized()
		MeshKit.tube(st, prev + nrm * 0.004, p + nrm * 0.004, 0.008, 0.008, Color(0.42, 0.16, 0.12), 4)
		# 입을 가로지르는 바늘땀
		var mid := (prev + p) * 0.5 + nrm * 0.005
		MeshKit.tube(st, mid + Vector3(0, 0.016, 0), mid - Vector3(0, 0.016, 0), 0.004, 0.004, Color(0.3, 0.22, 0.16), 3)
		prev = p
	# 머리 옆에 덧댄 천 조각과 바늘땀
	sack_decal(st, 1.9, front + 1.15, Vector2(0.065, 0.055), Color(0.62, 0.48, 0.38), 0.005)
	# 고깔 밀짚모자: 넓은 챙(엮은 결), 둥근 꼭대기, 붉은 띠
	var straw := Color(0.82, 0.66, 0.36)
	var hat_col := func(t: float, a: float) -> Color:
		return straw.darkened(0.08) if int(floor(a * 40.0 / TAU) + floor(t * 6.0)) % 2 == 0 else straw.lightened(0.04)
	kit_loft(st, [[Vector3(0, 1.99, 0), 0.58, 0.58], [Vector3(0, 2.05, 0), 0.45, 0.45], [Vector3(0, 2.12, 0), 0.3, 0.3], [Vector3(0, 2.18, 0), 0.19, 0.19]], Vector3(1, 0, 0), Vector3(0, 0, 1), 32, hat_col, Callable(), false)
	kit_loft(st, [[Vector3(0, 2.17, 0), 0.19, 0.19], [Vector3(0, 2.3, 0), 0.16, 0.16], [Vector3(0, 2.36, 0), 0.11, 0.11], [Vector3(0, 2.385, 0), 0.03, 0.03]], Vector3(1, 0, 0), Vector3(0, 0, 1), 24, hat_col, Callable(), false)
	MeshKit.tube(st, Vector3(0, 2.18, 0), Vector3(0, 2.23, 0), 0.192, 0.185, Color(0.75, 0.2, 0.18), 20)
	MeshKit.tube(st, Vector3(0, 1.985, 0), Vector3(0, 1.995, 0), 0.585, 0.58, straw.darkened(0.25), 32)
	var m := MeshKit.finish(st)
	prop_mesh_cache["scarecrow"] = m
	return m

# 장터 차양: 줄무늬 천이 가운데가 살짝 처지고 앞자락이 물결 모양으로 늘어져요
func awning_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("awning"):
		return prop_mesh_cache["awning"]
	var st := MeshKit.begin()
	var x0 := -2.1
	var x1 := 2.1
	var z0 := -0.85
	var z1 := 1.85
	var stripes := 8
	var per := 4
	var nz := 6
	var red := Color(0.84, 0.24, 0.22)
	var cream := Color(0.98, 0.94, 0.84)
	var fn := func(x: float, z: float) -> Vector3:
		var tz := (z - z0) / (z1 - z0)
		var y := 2.78 - tz * 0.42 - sin((x - x0) / (x1 - x0) * PI * stripes / 2.0) * 0.0 - sin(tz * PI) * 0.05 * (1.0 - absf((x - (x0 + x1) * 0.5) / (x1 - x0)) * 1.6)
		return Vector3(x, y, z)
	for s in stripes:
		var col := red if s % 2 == 0 else cream
		for q in per:
			var xa := x0 + (x1 - x0) * (s * per + q) / float(stripes * per)
			var xb := x0 + (x1 - x0) * (s * per + q + 1) / float(stripes * per)
			for k in nz:
				var za := z0 + (z1 - z0) * k / float(nz)
				var zb := z0 + (z1 - z0) * (k + 1) / float(nz)
				var shade := col.darkened(0.08 * k / float(nz))
				MeshKit.quad(st, fn.call(xa, za), fn.call(xb, za), fn.call(xb, zb), fn.call(xa, zb), shade, shade, shade, shade)
		# 앞자락: 줄마다 둥글게 늘어진 반달
		var xs := x0 + (x1 - x0) * s / float(stripes)
		var xe := x0 + (x1 - x0) * (s + 1) / float(stripes)
		var top_a: Vector3 = fn.call(xs, z1)
		var top_b: Vector3 = fn.call(xe, z1)
		var n := 8
		for k in n:
			var ta := float(k) / n
			var tb := float(k + 1) / n
			var pa := top_a.lerp(top_b, ta)
			var pb := top_a.lerp(top_b, tb)
			var da := pa + Vector3(0, -0.2 - sin(ta * PI) * 0.12, 0.02)
			var db := pb + Vector3(0, -0.2 - sin(tb * PI) * 0.12, 0.02)
			MeshKit.quad(st, pa, pb, db, da, col, col, col.darkened(0.12), col.darkened(0.12))
	var m := MeshKit.finish(st)
	prop_mesh_cache["awning"] = m
	return m

# 장터 물건: 감·사과·배가 담긴 바구니 속 과일, 옹기 항아리 두 개 (바구니와 좌판은 따로)
func stall_goods_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("goods"):
		return prop_mesh_cache["goods"]
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var st := MeshKit.begin()
	for i in 3:
		var bp := Vector3(-1.3 + i * 1.0, 1.12, 0.1)
		var pts := []
		for k in 6:
			var a := k * TAU / 6.0 + 0.3
			pts.append(bp + Vector3(cos(a) * 0.15, 0.04, sin(a) * 0.15))
		pts.append(bp + Vector3(0.0, 0.14, 0.0))
		pts.append(bp + Vector3(0.06, 0.12, -0.08))
		for p in pts:
			match i:
				0:  # 감: 납작 둥근 주황, 네 갈래 꼭지
					MeshKit.ball(st, p, Vector3(0.085, 0.07, 0.085), Color(0.98, 0.5, 0.12).lerp(Color(0.95, 0.42, 0.1), r.randf()), 10, 6)
					for q in 4:
						var a2 := q * TAU / 4.0 + 0.4
						MeshKit.leaf(st, p + Vector3(0, 0.065, 0), Vector3(cos(a2), 0.25, sin(a2)), Vector3(-sin(a2), 0, cos(a2)), 0.05, 0.035, Color(0.35, 0.45, 0.2), 0.05)
				1:  # 사과: 빨갛고 위가 살짝 오목, 꼭지
					MeshKit.ball(st, p, Vector3(0.08, 0.075, 0.08), Color(0.82, 0.16, 0.16).lerp(Color(0.9, 0.35, 0.2), r.randf() * 0.5), 10, 6)
					MeshKit.tube(st, p + Vector3(0, 0.06, 0), p + Vector3(0.01, 0.1, 0), 0.007, 0.005, Color(0.35, 0.25, 0.15), 4)
				_:  # 배: 누렇고 둥글넓적, 점무늬
					MeshKit.ball(st, p, Vector3(0.088, 0.08, 0.088), Color(0.9, 0.78, 0.4).lerp(Color(0.85, 0.7, 0.35), r.randf()), 10, 6)
					MeshKit.tube(st, p + Vector3(0, 0.07, 0), p + Vector3(0, 0.1, 0.01), 0.006, 0.005, Color(0.35, 0.25, 0.15), 4)
		if i == 1:
			MeshKit.leaf(st, bp + Vector3(0.05, 0.2, 0.0), Vector3(1, 0.3, 0.2), Vector3(0, 0, 1), 0.08, 0.045, Color(0.3, 0.55, 0.25), 0.1)
	# 옹기 항아리 (좌판 옆 땅바닥): 배가 불룩한 몸, 좁은 목, 두툼한 입술
	for j in 2:
		var c := Vector3(-2.45 + j * 0.05, 0.0, 0.55 + j * 0.6)
		var s := 1.0 - j * 0.25
		var glaze := Color(0.42, 0.26, 0.16).lerp(Color(0.5, 0.32, 0.2), j)
		var prof := [[0.0, 0.14], [0.08, 0.2], [0.25, 0.27], [0.42, 0.26], [0.55, 0.19], [0.62, 0.13], [0.66, 0.15], [0.7, 0.14]]
		for k in prof.size() - 1:
			var a: Array = prof[k]
			var b: Array = prof[k + 1]
			MeshKit.tube(st, c + Vector3(0, float(a[0]) * s, 0), c + Vector3(0, float(b[0]) * s, 0), float(a[1]) * s, float(b[1]) * s, glaze.darkened(0.05 * (1.0 - float(a[0]))), 16, glaze.lightened(0.04))
		MeshKit.ball(st, c + Vector3(0, 0.6 * s, 0), Vector3(0.13, 0.015, 0.13) * s, Color(0.15, 0.1, 0.08), 12, 3)
		# 어깨에 손으로 그은 물결 무늬
		for k in 12:
			var a := k * TAU / 12.0
			var a2 := (k + 1) * TAU / 12.0
			var ra := 0.255 * s
			MeshKit.tube(st, c + Vector3(cos(a) * ra, (0.46 + sin(k * 1.7) * 0.015) * s, sin(a) * ra), c + Vector3(cos(a2) * ra, (0.46 + sin((k + 1) * 1.7) * 0.015) * s, sin(a2) * ra), 0.006, 0.006, Color(0.75, 0.62, 0.45), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["goods"] = m
	return m

# ---------- 벼 포기 (흥부네 최 영감네 논, 모내기): 0 어린 모, 1 푸른 벼, 2 누런 벼 ----------
var rice_mesh_cache := {}

func rice_mesh(stage: int, variant: int) -> ArrayMesh:
	var key := stage * 10 + variant
	if rice_mesh_cache.has(key):
		return rice_mesh_cache[key]
	var r := RandomNumberGenerator.new()
	r.seed = 700 + key * 31
	var st := MeshKit.begin()
	match stage:
		0:  # 어린 모: 가늘고 여린 잎 여섯 일곱 장이 부채처럼, 밑동은 흙 묻은 연두
			var n := 6 + variant % 2
			for i in n:
				var a := i * TAU / n + r.randf_range(-0.3, 0.3)
				var lean := r.randf_range(0.18, 0.5)
				var d := Vector3(cos(a) * lean, 1.0, sin(a) * lean).normalized()
				MeshKit.leaf(st, Vector3(cos(a) * 0.01, 0.0, sin(a) * 0.01), d, Vector3(-sin(a), 0, cos(a)), r.randf_range(0.26, 0.4), 0.028, Color(0.5, 0.76, 0.32).lerp(Color(0.66, 0.86, 0.4), r.randf()), 0.35, "long")
			MeshKit.tube(st, Vector3(0, -0.02, 0), Vector3(0, 0.06, 0), 0.022, 0.016, Color(0.62, 0.72, 0.42), 6)
		1:  # 푸른 벼: 곧게 솟은 줄기와 길게 휘어 늘어진 잎이 수북
			for i in 7:
				var a := r.randf() * TAU
				var top := Vector3(cos(a) * r.randf_range(0.03, 0.08), r.randf_range(0.45, 0.62), sin(a) * r.randf_range(0.03, 0.08))
				MeshKit.tube(st, Vector3(cos(a) * 0.015, 0, sin(a) * 0.015), top, 0.011, 0.007, Color(0.4, 0.62, 0.28), 4)
			for i in 16:
				var a := i * TAU / 16.0 + r.randf_range(-0.25, 0.25)
				var lean := r.randf_range(0.12, 0.5)
				var d := Vector3(cos(a) * lean, 1.0, sin(a) * lean).normalized()
				MeshKit.leaf(st, Vector3(cos(a) * 0.02, r.randf_range(0.0, 0.18), sin(a) * 0.02), d, Vector3(-sin(a), 0, cos(a)), r.randf_range(0.5, 0.85), 0.052, Color(0.24, 0.5, 0.16).lerp(Color(0.4, 0.64, 0.22), r.randf()), 0.4, "long")
		_:  # 누런 벼: 이삭이 무거워 고개를 숙인 줄기, 잎은 노랗게
			for i in 8:
				var a := i * TAU / 8.0 + r.randf_range(-0.3, 0.3)
				var lean := r.randf_range(0.2, 0.5)
				var d := Vector3(cos(a) * lean, 1.0, sin(a) * lean).normalized()
				MeshKit.leaf(st, Vector3(cos(a) * 0.02, r.randf_range(0.0, 0.15), sin(a) * 0.02), d, Vector3(-sin(a), 0, cos(a)), r.randf_range(0.4, 0.65), 0.035, Color(0.78, 0.66, 0.3).lerp(Color(0.66, 0.62, 0.3), r.randf()), 0.45, "long")
			for i in 5:
				var a := i * TAU / 5.0 + r.randf_range(-0.3, 0.3)
				var out := Vector3(cos(a), 0, sin(a))
				var top := out * r.randf_range(0.06, 0.12) + Vector3(0, r.randf_range(0.62, 0.74), 0)
				MeshKit.tube(st, out * 0.015, top, 0.01, 0.007, Color(0.72, 0.62, 0.3), 4)
				# 이삭: 줄기 끝에서 바깥으로 둥글게 휘어 내려가는 낟알 줄
				var prev := top
				for q in 7:
					var t := float(q + 1) / 7.0
					var p := top + out * (sin(t * 1.4) * 0.2) + Vector3(0, -t * t * 0.26 + t * 0.04, 0)
					MeshKit.tube(st, prev, p, 0.006, 0.005, Color(0.8, 0.68, 0.3), 3)
					var side := out.cross(Vector3.UP) * (0.014 if q % 2 == 0 else -0.014)
					MeshKit.ball(st, p + side, Vector3(0.016, 0.026, 0.016), Color(0.96, 0.8, 0.32).lerp(Color(0.9, 0.7, 0.26), r.randf()), 5, 3)
					prev = p
	var m := MeshKit.finish(st)
	rice_mesh_cache[key] = m
	return m

# ---------- 입체 약초 (잎·줄기·꽃·열매를 진짜 모양으로, meshkit.gd) ----------
var herb_mesh_cache := {}

func herb_mesh(k: int) -> ArrayMesh:
	if herb_mesh_cache.has(k):
		return herb_mesh_cache[k]
	var r := RandomNumberGenerator.new()
	r.seed = 900 + k * 17
	var st := MeshKit.begin()
	var G := Color(0.32, 0.56, 0.26)
	var id: String = HERBS[k]["id"]
	match id:
		"ssuk":  # 쑥: 갈라진 은빛 잎이 위로 수북
			for i in 11:
				var a := i * TAU / 11.0 + r.randf() * 0.3
				var d := Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45).normalized()
				MeshKit.leaf(st, Vector3(cos(a) * 0.04, 0.02, sin(a) * 0.04), d, Vector3(-sin(a), 0, cos(a)), r.randf_range(0.3, 0.45), 0.11, Color(0.55, 0.68, 0.5).lerp(Color(0.72, 0.8, 0.7), r.randf()), 0.3, "tooth")
		"naengi":  # 냉이: 땅에 붙은 깃꼴 잎 방석과 하얀 꽃대
			for i in 9:
				var a := i * TAU / 9.0
				MeshKit.leaf(st, Vector3(0, 0.02, 0), Vector3(cos(a), 0.12, sin(a)), Vector3(-sin(a), 0, cos(a)), 0.28, 0.08, G, 0.05, "tooth")
			for i in 3:
				var top := Vector3(r.randf_range(-0.08, 0.08), r.randf_range(0.42, 0.55), r.randf_range(-0.08, 0.08))
				MeshKit.tube(st, Vector3(0, 0.02, 0), top, 0.012, 0.008, Color(0.42, 0.6, 0.3), 5)
				for q in 6:
					MeshKit.ball(st, top + Vector3(r.randf_range(-0.04, 0.04), r.randf_range(-0.08, 0.02), r.randf_range(-0.04, 0.04)), Vector3.ONE * 0.022, Color(1, 1, 0.97), 6, 4)
		"dallae":  # 달래: 가늘고 긴 잎과 하얀 알뿌리
			for i in 10:
				var a := r.randf() * TAU
				MeshKit.leaf(st, Vector3(cos(a) * 0.03, 0.03, sin(a) * 0.03), Vector3(cos(a) * 0.25, 1.0, sin(a) * 0.25), Vector3(-sin(a), 0, cos(a)), r.randf_range(0.4, 0.58), 0.035, Color(0.38, 0.64, 0.3), 0.55, "long")
			MeshKit.ball(st, Vector3(0.06, 0.05, 0.03), Vector3(0.05, 0.045, 0.05), Color(0.98, 0.96, 0.9), 8, 6)
			MeshKit.ball(st, Vector3(-0.05, 0.045, 0.05), Vector3(0.04, 0.04, 0.04), Color(0.98, 0.94, 0.88), 8, 6)
		"doraji":  # 도라지: 줄기마다 마주난 잎, 끝에 보라·하얀 별꽃
			for i in 3:
				var a := i * TAU / 3.0
				var top := Vector3(cos(a) * 0.15, r.randf_range(0.55, 0.72), sin(a) * 0.15)
				MeshKit.tube(st, Vector3(0, 0.02, 0), top, 0.014, 0.01, Color(0.34, 0.52, 0.26), 5)
				for q in 3:
					var at := top * (0.3 + q * 0.2)
					MeshKit.leaf(st, at, Vector3(cos(a + 1.5), 0.3, sin(a + 1.5)), Vector3(0, 1, 0), 0.13, 0.06, G, 0.1)
					MeshKit.leaf(st, at, Vector3(cos(a - 1.5), 0.3, sin(a - 1.5)), Vector3(0, 1, 0), 0.13, 0.06, G, 0.1)
				MeshKit.flower(st, top, 5, 0.09, 0.07, Color(0.6, 0.45, 0.92) if i != 1 else Color(0.97, 0.97, 1.0), Color(0.95, 0.9, 0.6), 0.6)
		"deodeok":  # 더덕: 막대를 감아 오르는 덩굴, 종 모양 꽃
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0, 0.95, 0), 0.025, 0.02, Color(0.45, 0.32, 0.2), 6)
			var prev := Vector3(0.04, 0.05, 0)
			for i in 14:
				var a := i * 0.9
				var p := Vector3(cos(a) * 0.045, 0.05 + i * 0.062, sin(a) * 0.045)
				MeshKit.tube(st, prev, p, 0.008, 0.008, Color(0.35, 0.5, 0.25), 4)
				if i % 2 == 0:
					MeshKit.leaf(st, p, Vector3(cos(a), 0.1, sin(a)), Vector3(0, 1, 0), 0.12, 0.06, G, 0.15)
				prev = p
			for y in [0.5, 0.78]:
				MeshKit.tube(st, Vector3(0.1, y, 0), Vector3(0.1, y - 0.1, 0), 0.012, 0.045, Color(0.66, 0.72, 0.52), 8, Color(0.55, 0.3, 0.42))
		"sansam":  # 산삼: 손바닥 잎 다섯 장씩 세 갈래, 빨간 열매
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0, 0.5, 0), 0.016, 0.012, Color(0.36, 0.5, 0.26), 5)
			for i in 3:
				var a := i * TAU / 3.0
				var base := Vector3(cos(a) * 0.13, 0.44, sin(a) * 0.13)
				MeshKit.tube(st, Vector3(0, 0.45, 0), base, 0.008, 0.008, Color(0.36, 0.5, 0.26), 4)
				for q in 5:
					var b := a + (q - 2) * 0.42
					MeshKit.leaf(st, base, Vector3(cos(b), 0.05, sin(b)), Vector3(0, 1, 0), 0.15, 0.07, Color(0.28, 0.55, 0.26), 0.12)
			for i in 9:
				MeshKit.ball(st, Vector3(r.randf_range(-0.035, 0.035), 0.58 + r.randf_range(0, 0.05), r.randf_range(-0.035, 0.035)), Vector3.ONE * 0.028, Color(0.88, 0.1, 0.1), 6, 4)
		"gosari":  # 고사리: 돌돌 말린 순과 깃털 잎
			for i in 5:
				var a := i * TAU / 5.0 + r.randf() * 0.4
				var top := Vector3(cos(a) * 0.16, r.randf_range(0.4, 0.55), sin(a) * 0.16)
				MeshKit.tube(st, Vector3(0, 0, 0), top, 0.012, 0.008, Color(0.45, 0.48, 0.24), 4)
				MeshKit.ball(st, top + Vector3(0, 0.03, 0), Vector3(0.04, 0.04, 0.025), Color(0.5, 0.56, 0.28), 8, 5)
				for q in 6:
					var at := top * (0.35 + q * 0.1)
					var side := Vector3(-sin(a), 0, cos(a))
					MeshKit.leaf(st, at, side + Vector3(0, 0.15, 0), Vector3(0, 1, 0), 0.1 - q * 0.01, 0.035, Color(0.36, 0.58, 0.26), 0.1, "long")
					MeshKit.leaf(st, at, -side + Vector3(0, 0.15, 0), Vector3(0, 1, 0), 0.1 - q * 0.01, 0.035, Color(0.36, 0.58, 0.26), 0.1, "long")
		"chwi":  # 취나물: 큰 하트 잎 무더기
			for i in 8:
				var a := i * TAU / 8.0
				var hgt := r.randf_range(0.12, 0.28)
				var at := Vector3(cos(a) * 0.05, hgt, sin(a) * 0.05)
				MeshKit.tube(st, Vector3(0, 0, 0), at, 0.008, 0.008, Color(0.36, 0.5, 0.26), 4)
				MeshKit.leaf(st, at, Vector3(cos(a), 0.2, sin(a)), Vector3(0, 1, 0), 0.22, 0.2, Color(0.3, 0.55, 0.26).lerp(Color(0.42, 0.64, 0.32), r.randf()), 0.2, "heart")
		"omija":  # 오미자: 덩굴 잎과 늘어진 빨간 열매 송이
			for i in 7:
				var a := i * TAU / 7.0
				MeshKit.leaf(st, Vector3(cos(a) * 0.1, 0.32 + r.randf_range(-0.08, 0.1), sin(a) * 0.1), Vector3(cos(a), 0.1, sin(a)), Vector3(0, 1, 0), 0.18, 0.11, Color(0.3, 0.52, 0.24), 0.2)
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0, 0.42, 0), 0.014, 0.01, Color(0.4, 0.3, 0.2), 5)
			for c in 3:
				var bc := Vector3(r.randf_range(-0.14, 0.14), 0.34, r.randf_range(-0.14, 0.14))
				for q in 8:
					MeshKit.ball(st, bc + Vector3(r.randf_range(-0.025, 0.025), -q * 0.025, r.randf_range(-0.025, 0.025)), Vector3.ONE * 0.025, Color(0.86, 0.1, 0.15), 6, 4)
		"chik":  # 칡: 땅 위 굵은 뿌리와 세 갈래 큰 잎
			MeshKit.tube(st, Vector3(-0.32, 0.04, 0.1), Vector3(0.0, 0.07, 0.0), 0.06, 0.07, Color(0.5, 0.37, 0.25), 7)
			MeshKit.tube(st, Vector3(0.0, 0.07, 0.0), Vector3(0.3, 0.05, -0.08), 0.07, 0.05, Color(0.52, 0.38, 0.25), 7)
			for i in 4:
				var a := i * TAU / 4.0 + 0.3
				var base := Vector3(cos(a) * 0.12, 0.3, sin(a) * 0.12)
				MeshKit.tube(st, Vector3(0, 0.06, 0), base, 0.01, 0.008, Color(0.4, 0.5, 0.26), 4)
				for q in 3:
					var b := a + (q - 1) * 0.9
					MeshKit.leaf(st, base, Vector3(cos(b), 0.15, sin(b)), Vector3(0, 1, 0), 0.17, 0.13, Color(0.34, 0.56, 0.28), 0.15)
		"yeongji":  # 영지버섯: 그루터기에 붙은 반질한 콩팥 모양 갓
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0, 0.42, 0), 0.3, 0.27, Color(0.42, 0.3, 0.2), 10)
			MeshKit.ball(st, Vector3(0, 0.42, 0), Vector3(0.27, 0.02, 0.27), Color(0.62, 0.5, 0.34), 10, 3)
			for i in 3:
				var a := i * TAU / 3.0 + 0.3
				var p := Vector3(cos(a) * 0.3, 0.16 + i * 0.08, sin(a) * 0.3)
				MeshKit.ball(st, p, Vector3(0.2, 0.035, 0.15), Color(0.55, 0.16, 0.1), 10, 4, Basis(Vector3.UP, -a))
				MeshKit.ball(st, p + Vector3(cos(a) * 0.09, 0.016, sin(a) * 0.09), Vector3(0.11, 0.02, 0.09), Color(0.78, 0.45, 0.2), 8, 3, Basis(Vector3.UP, -a))
		"tot":  # 톳: 바위에 붙은 통통한 갈색 가지
			MeshKit.ball(st, Vector3(0, 0.08, 0), Vector3(0.26, 0.1, 0.2), Color(0.32, 0.32, 0.34), 10, 6)
			for i in 9:
				var a := i * TAU / 9.0
				var b := Vector3(cos(a) * 0.12, 0.14, sin(a) * 0.12)
				var t := b + Vector3(cos(a) * 0.05, 0.25, sin(a) * 0.05)
				MeshKit.tube(st, b, t, 0.01, 0.008, Color(0.38, 0.28, 0.12), 4)
				for q in 4:
					MeshKit.ball(st, b.lerp(t, 0.25 + q * 0.22) + Vector3(0.02, 0, 0), Vector3(0.018, 0.03, 0.018), Color(0.45, 0.32, 0.12), 6, 4)
		"miyeok":  # 미역: 넘실대는 넓은 띠
			for i in 6:
				var a := i * TAU / 6.0
				MeshKit.leaf(st, Vector3(cos(a) * 0.05, 0.02, sin(a) * 0.05), Vector3(cos(a) * 0.25, 1.0, sin(a) * 0.25), Vector3(-sin(a), 0, cos(a)), r.randf_range(0.8, 1.1), 0.16, Color(0.24, 0.36, 0.16), 0.1, "ribbon")
		"hamcho":  # 함초: 마디진 통통한 줄기 (끝이 붉어요)
			for i in 7:
				var a := i * TAU / 7.0
				var p := Vector3(cos(a) * 0.1, 0, sin(a) * 0.1)
				for q in 5:
					var c := Color(0.42, 0.6, 0.3).lerp(Color(0.72, 0.28, 0.28), q / 5.0)
					MeshKit.ball(st, p + Vector3(0, 0.05 + q * 0.075, 0), Vector3(0.028, 0.045, 0.028), c, 6, 4)
		"bangpung":  # 갯방풍: 모래 위 반질한 잎, 하얀 꽃우산
			for i in 6:
				var a := i * TAU / 6.0
				MeshKit.leaf(st, Vector3(0, 0.02, 0), Vector3(cos(a), 0.15, sin(a)), Vector3(0, 1, 0), 0.22, 0.12, Color(0.26, 0.46, 0.3), 0.05, "round")
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0, 0.34, 0), 0.016, 0.012, Color(0.58, 0.46, 0.42), 5)
			for q in 10:
				var b := q * TAU / 10.0
				var e := Vector3(cos(b) * 0.09, 0.4, sin(b) * 0.09)
				MeshKit.tube(st, Vector3(0, 0.34, 0), e, 0.004, 0.004, Color(0.6, 0.5, 0.45), 3)
				MeshKit.ball(st, e, Vector3.ONE * 0.022, Color(1, 1, 0.95), 5, 4)
		"haedang":  # 해당화: 덤불 잎, 분홍 꽃, 주황빛 둥근 열매
			for i in 12:
				var a := r.randf() * TAU
				MeshKit.leaf(st, Vector3(cos(a) * 0.08, r.randf_range(0.12, 0.42), sin(a) * 0.08), Vector3(cos(a), 0.2, sin(a)), Vector3(0, 1, 0), 0.14, 0.08, Color(0.26, 0.48, 0.24), 0.2)
			for i in 3:
				MeshKit.flower(st, Vector3(r.randf_range(-0.18, 0.18), 0.5, r.randf_range(-0.18, 0.18)), 5, 0.08, 0.08, Color(0.95, 0.45, 0.65), Color(1.0, 0.85, 0.3), 0.3)
			for i in 5:
				MeshKit.ball(st, Vector3(r.randf_range(-0.2, 0.2), r.randf_range(0.28, 0.45), r.randf_range(-0.2, 0.2)), Vector3.ONE * 0.04, Color(0.95, 0.4, 0.12), 8, 5)
		"mindeulle":  # 민들레: 톱니 잎 방석, 노란 꽃, 하얀 솜털 공
			for i in 8:
				var a := i * TAU / 8.0
				MeshKit.leaf(st, Vector3(0, 0.02, 0), Vector3(cos(a), 0.08, sin(a)), Vector3(0, 1, 0), 0.24, 0.07, G, 0.02, "tooth")
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(0.05, 0.3, 0), 0.01, 0.008, Color(0.45, 0.6, 0.3), 4)
			MeshKit.flower(st, Vector3(0.05, 0.3, 0), 12, 0.06, 0.02, Color(1.0, 0.82, 0.12), Color(1.0, 0.7, 0.1), 0.35)
			MeshKit.tube(st, Vector3(0, 0, 0), Vector3(-0.06, 0.38, 0.04), 0.008, 0.007, Color(0.45, 0.6, 0.3), 4)
			MeshKit.ball(st, Vector3(-0.06, 0.41, 0.04), Vector3.ONE * 0.05, Color(0.97, 0.97, 0.95), 8, 6)
		"jilgyeong":  # 질경이: 넓은 타원 잎 방석, 가는 꽃대
			for i in 7:
				var a := i * TAU / 7.0
				MeshKit.leaf(st, Vector3(0, 0.02, 0), Vector3(cos(a), 0.25, sin(a)), Vector3(0, 1, 0), 0.22, 0.12, Color(0.3, 0.52, 0.26), 0.12)
			for i in 3:
				var top := Vector3(r.randf_range(-0.06, 0.06), 0.42, r.randf_range(-0.06, 0.06))
				MeshKit.tube(st, Vector3(0, 0, 0), top, 0.008, 0.006, Color(0.42, 0.55, 0.3), 4)
				MeshKit.tube(st, top, top + Vector3(0, 0.12, 0), 0.016, 0.01, Color(0.6, 0.55, 0.36), 5)
		"jebikkot":  # 제비꽃: 하트 잎과 보라 꽃
			for i in 6:
				var a := i * TAU / 6.0
				MeshKit.leaf(st, Vector3(0, 0.02, 0), Vector3(cos(a), 0.45, sin(a)), Vector3(0, 1, 0), 0.12, 0.1, Color(0.3, 0.55, 0.28), 0.1, "heart")
			for i in 4:
				var fc := Vector3(r.randf_range(-0.1, 0.1), 0.2, r.randf_range(-0.1, 0.1))
				MeshKit.tube(st, Vector3(0, 0, 0), fc, 0.006, 0.006, Color(0.4, 0.58, 0.3), 3)
				MeshKit.flower(st, fc, 5, 0.045, 0.035, Color(0.52, 0.3, 0.82), Color(1.0, 0.95, 0.85), 0.1, Vector3(0.3, 0.6, 0.6))
		"nepip":  # 네잎클로버: 세잎 사이에 숨은 네 잎
			for i in 10:
				var c := Vector3(r.randf_range(-0.24, 0.24), 0.0, r.randf_range(-0.24, 0.24))
				var nl := 4 if i == 0 else 3
				var top := c + Vector3(0, 0.07 if i != 0 else 0.11, 0)
				MeshKit.tube(st, c, top, 0.005, 0.005, Color(0.36, 0.55, 0.3), 3)
				for q in nl:
					var b := q * TAU / nl + r.randf() * 0.5
					MeshKit.leaf(st, top, Vector3(cos(b), 0.05, sin(b)), Vector3(0, 1, 0), 0.05, 0.05, Color(0.3, 0.62, 0.3) if i != 0 else Color(0.4, 0.8, 0.38), 0.0, "heart")
	var mesh := MeshKit.finish(st)
	herb_mesh_cache[k] = mesh
	return mesh

# ---------- 도감 "엔딩" 쪽: 이야기마다 본 결말과 못 본 결말(??? + 힌트) ----------
var ending_page: Control
var ending_tale := "ch1"
var ending_tale_buttons := {}
var ending_rows: Array = []   # [바탕 Panel, 글 Label]

func make_ending_page(page: Control) -> void:
	ending_page = Control.new()
	ending_page.visible = false
	page.add_child(ending_page)
	place(ending_page, 0.04, 0.165, 0.96, 0.82)
	var tx := 0.0
	for t in TALE_IDS:
		var b := Button.new()
		b.clip_text = true
		ending_page.add_child(b)
		place(b, tx, 0.0, tx + 0.32, 0.1)
		b.pressed.connect(func():
			sfx("tap")
			show_ending_tale(t))
		ending_tale_buttons[t] = b
		tx += 0.34
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	ending_page.add_child(box)
	place(box, 0.0, 0.12, 1.0, 1.0)
	for i in 4:
		var pnl := PanelContainer.new()
		pnl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(pnl)
		var lb := Label.new()
		style(lb, 0.62)
		lb.add_theme_color_override("font_color", INK)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pnl.add_child(lb)
		ending_rows.append([pnl, lb])

var request_page: ScrollContainer
var request_rows_ui: Array = []

func make_request_page(page: Control) -> void:
	request_page = ScrollContainer.new()
	request_page.visible = false
	request_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(request_page)
	place(request_page, 0.04, 0.165, 0.96, 0.82)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	request_page.add_child(box)
	for i in REQUESTS_KO.size() + NEIGHBORS.size():
		var pnl := PanelContainer.new()
		pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(pnl)
		var lb := Label.new()
		style(lb, 0.52)
		lb.add_theme_color_override("font_color", INK)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.custom_minimum_size = Vector2(0, font_size * 1.5)
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pnl.add_child(lb)
		request_rows_ui.append([pnl, lb])

func show_request_page() -> void:
	var rows := nb_rows() + request_rows()
	for i in request_rows_ui.size():
		var pnl: PanelContainer = request_rows_ui[i][0]
		var lb: Label = request_rows_ui[i][1]
		pnl.visible = i < rows.size()
		if i >= rows.size():
			continue
		var done: bool = rows[i][0]
		var asked: bool = not done and not String(rows[i][1]).begins_with("???")
		var box := make_round(Color(1.0, 0.95, 0.8) if done else (Color(1.0, 0.9, 0.7) if asked else Color(0.88, 0.84, 0.76)), font_size * 0.3)
		box.set_content_margin_all(font_size * 0.3)
		pnl.add_theme_stylebox_override("panel", box)
		lb.text = rows[i][1]
		lb.add_theme_color_override("font_color", INK if done or asked else Color(0.45, 0.4, 0.35))
	request_page.scroll_vertical = 0

func show_ending_tale(t: String) -> void:
	ending_tale = t
	var done := tales_done_list().has(t)
	var seen := endings_seen(t)
	for k in ending_tale_buttons:
		var b: Button = ending_tale_buttons[k]
		var n := endings_seen(k).size()
		b.text = "%s %d/%d" % [TALE_SHORT[k], n, ending_total(k)]
		var on: bool = k == t
		skin_button(b, make_round(Color(0.95, 0.72, 0.3) if on else Color(0.9, 0.84, 0.7), font_size * 0.3), INK, 0.58)
	var list: Array = ENDINGS.get(t, [])
	for i in ending_rows.size():
		var pnl: PanelContainer = ending_rows[i][0]
		var lb: Label = ending_rows[i][1]
		pnl.visible = i < list.size()
		if i >= list.size():
			continue
		var e: Array = list[i]
		var got := seen.has(e[0])
		var box := make_round(Color(1.0, 0.95, 0.8) if got else Color(0.88, 0.84, 0.76), font_size * 0.3)
		box.set_content_margin_all(font_size * 0.35)
		pnl.add_theme_stylebox_override("panel", box)
		if got:
			lb.text = "★ %s\n%s" % [e[1], e[2]]
			lb.add_theme_color_override("font_color", INK)
		elif done:
			lb.text = "??? \n" + tr("힌트: %s") % e[3]
			lb.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
		else:
			lb.text = "??? \n" + tr("이야기를 끝내면 힌트가 보여요.")
			lb.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))

func draw_herb2d(ci: CanvasItem, c: Vector2, s: float, kind: int, dark: bool) -> void:
	var leaf := Color(0.38, 0.62, 0.3)
	var shade := Color(0.25, 0.22, 0.2, 0.35)
	var ol := 0.0 if dark else 3.0
	var L := shade if dark else leaf
	ci.draw_colored_polygon(ell_pts(c + Vector2(0, s * 0.9), s * 0.6, s * 0.12), Color(0.45, 0.33, 0.22, 0.25 if dark else 0.6))
	match kind:
		0:
			for i in 7:
				var a := -1.2 + i * 0.4
				d_ell(ci, c + Vector2(0, s * 0.35) + Vector2(0, -s * 0.45).rotated(a), s * 0.14, s * 0.42, shade if dark else Color(0.55, 0.68, 0.5), a, ol)
		1:
			for i in 6:
				var a := -1.4 + i * 0.56
				d_ell(ci, c + Vector2(0, s * 0.82) + Vector2(0, -s * 0.3).rotated(a), s * 0.1, s * 0.32, L, a, ol)
			for x in [-0.15, 0.1, 0.3]:
				d_line(ci, c + Vector2(0, s * 0.8), c + Vector2(x * s, -s * 0.5), L, 3)
				for k in 3:
					ci.draw_circle(c + Vector2(x * s + (k - 1) * s * 0.07, -s * 0.5 - (k % 2) * s * 0.06), s * 0.06, shade if dark else Color(1, 1, 0.97))
		2:
			for i in 7:
				var a := -0.5 + i * 0.16
				d_line(ci, c + Vector2(0, s * 0.75), c + Vector2(0, s * 0.75) + Vector2(0, -s * 1.3).rotated(a), L, 4)
			d_ell(ci, c + Vector2(0, s * 0.8), s * 0.18, s * 0.14, shade if dark else Color(0.98, 0.96, 0.9), 0.0, ol)
		3:
			for x in [-0.35, 0.0, 0.35]:
				var top := c + Vector2(x * s, -s * 0.45 + absf(x) * s * 0.4)
				d_line(ci, c + Vector2(0, s * 0.85), top, L, 4)
				d_ell(ci, c + Vector2(x * s * 0.5, s * 0.3), s * 0.16, s * 0.07, L, 0.5 * signf(x + 0.01), ol)
				for k in 5:
					var b := k * TAU / 5.0 - PI / 2.0
					d_ell(ci, top + Vector2(cos(b), sin(b)) * s * 0.13, s * 0.11, s * 0.07, shade if dark else Color(0.62, 0.48, 0.92), b, 0.0 if dark else 2.0)
				ci.draw_circle(top, s * 0.05, shade if dark else Color(1.0, 0.95, 0.6))
		4:
			d_line(ci, c + Vector2(0, s * 0.9), c + Vector2(0, -s * 0.8), shade if dark else Color(0.45, 0.32, 0.2), 5)
			for i in 6:
				var y := s * 0.75 - i * s * 0.27
				var sx := -1.0 if i % 2 == 0 else 1.0
				d_ell(ci, c + Vector2(sx * s * 0.18, y), s * 0.17, s * 0.09, L, sx * 0.4, ol)
			for y in [-0.15, -0.6]:
				var bell := PackedVector2Array([c + Vector2(s * 0.18, y * s - s * 0.1), c + Vector2(s * 0.32, y * s + s * 0.15), c + Vector2(s * 0.04, y * s + s * 0.15)])
				d_poly(ci, bell, shade if dark else Color(0.68, 0.74, 0.52), ol)
		5:
			d_line(ci, c + Vector2(0, s * 0.85), c + Vector2(0, -s * 0.2), L, 4)
			for a in [-0.9, 0.0, 0.9]:
				var base := c + Vector2(0, -s * 0.15) + Vector2(0, -s * 0.15).rotated(a)
				for k in 5:
					var b: float = a + (k - 2) * 0.38 - PI / 2.0
					d_ell(ci, base + Vector2(cos(b), sin(b)) * s * 0.26, s * 0.2, s * 0.08, L, b, 0.0 if dark else 2.0)
			for k in 6:
				ci.draw_circle(c + Vector2((k % 3 - 1) * s * 0.07, -s * 0.48 - (k / 3) * s * 0.08), s * 0.06, shade if dark else Color(0.9, 0.12, 0.12))
		6:
			for x in [-0.3, 0.0, 0.3]:
				d_line(ci, c + Vector2(0, s * 0.85), c + Vector2(x * s, -s * 0.3), L, 3)
				ci.draw_arc(c + Vector2(x * s + s * 0.08, -s * 0.38), s * 0.1, 0.0, TAU * 0.8, 12, shade if dark else Color(0.5, 0.58, 0.3), 4.0)
		7:
			for i in 5:
				var a := -1.2 + i * 0.6
				d_ell(ci, c + Vector2(0, s * 0.4) + Vector2(0, -s * 0.4).rotated(a), s * 0.22, s * 0.3, L, a, ol)
		8:
			for i in 3:
				d_ell(ci, c + Vector2((i - 1) * s * 0.35, -s * 0.35), s * 0.2, s * 0.1, L, (i - 1) * 0.5, ol)
			for k in 7:
				ci.draw_circle(c + Vector2((k % 2) * s * 0.1 - s * 0.05, -s * 0.15 + k * s * 0.1), s * 0.08, shade if dark else Color(0.85, 0.1, 0.15))
		9:
			d_line(ci, c + Vector2(-s * 0.6, s * 0.7), c + Vector2(s * 0.6, s * 0.55), shade if dark else Color(0.5, 0.38, 0.26), 9)
			for i in 3:
				var a := -0.9 + i * 0.9
				d_ell(ci, c + Vector2(0, -s * 0.1) + Vector2(0, -s * 0.35).rotated(a), s * 0.2, s * 0.3, L, a, ol)
		10:
			d_box(ci, c + Vector2(0, s * 0.5), Vector2(s * 0.9, s * 0.6), 0.0, shade if dark else Color(0.45, 0.32, 0.2), ol)
			for i in 3:
				d_ell(ci, c + Vector2((i - 1) * s * 0.3, s * 0.15 - i * s * 0.15), s * 0.28, s * 0.12, shade if dark else Color(0.55, 0.18, 0.1), 0.0, ol)
		11:
			d_ell(ci, c + Vector2(0, s * 0.7), s * 0.45, s * 0.18, shade if dark else Color(0.35, 0.35, 0.38), 0.0, ol)
			for x in [-0.25, 0.0, 0.25]:
				for k in 4:
					ci.draw_circle(c + Vector2(x * s, s * 0.45 - k * s * 0.22), s * 0.08, shade if dark else Color(0.42, 0.3, 0.12))
		12:
			for x in [-0.25, 0.0, 0.25]:
				var pts := PackedVector2Array()
				for k in 7:
					pts.append(c + Vector2(x * s + sin(k * 1.1 + x * 9.0) * s * 0.1, s * 0.8 - k * s * 0.25))
				ci.draw_polyline(pts, shade if dark else Color(0.22, 0.4, 0.18), s * 0.14)
		13:
			for x in [-0.3, -0.1, 0.1, 0.3]:
				for k in 4:
					ci.draw_circle(c + Vector2(x * s, s * 0.6 - k * s * 0.28), s * 0.08, shade if dark else Color(0.45, 0.6, 0.3).lerp(Color(0.75, 0.3, 0.3), k / 4.0))
		14:
			for i in 4:
				d_ell(ci, c + Vector2((i - 1.5) * s * 0.3, s * 0.55), s * 0.2, s * 0.1, L, 0.0, ol)
			d_line(ci, c + Vector2(0, s * 0.5), c + Vector2(0, -s * 0.3), shade if dark else Color(0.55, 0.45, 0.4), 4)
			for k in 7:
				ci.draw_circle(c + Vector2(cos(k * 0.9) * s * 0.25, -s * 0.35 + sin(k * 0.9) * s * 0.08), s * 0.07, shade if dark else Color(1, 1, 0.95))
		15:
			for i in 5:
				d_ell(ci, c + Vector2((i - 2) * s * 0.22, s * 0.3 - (i % 2) * s * 0.2), s * 0.18, s * 0.1, L, (i - 2) * 0.3, ol)
			for k in 4:
				ci.draw_circle(c + Vector2((k - 1.5) * s * 0.25, -s * 0.15 + (k % 2) * s * 0.12), s * 0.1, shade if dark else Color(0.95, 0.45, 0.15))
		16:
			for i in 5:
				d_ell(ci, c + Vector2((i - 2) * s * 0.2, s * 0.7), s * 0.18, s * 0.06, L, (i - 2) * 0.3, ol)
			d_line(ci, c + Vector2(0, s * 0.7), c + Vector2(0, -s * 0.2), L, 3)
			ci.draw_circle(c + Vector2(0, -s * 0.3), s * 0.2, shade if dark else Color(1.0, 0.85, 0.15))
		17:
			for i in 5:
				d_ell(ci, c + Vector2((i - 2) * s * 0.2, s * 0.6), s * 0.15, s * 0.28, L, (i - 2) * 0.4, ol)
			for x in [-0.15, 0.15]:
				d_line(ci, c + Vector2(x * s, s * 0.5), c + Vector2(x * s, -s * 0.6), shade if dark else Color(0.6, 0.55, 0.35), 4)
		18:
			for i in 3:
				d_ell(ci, c + Vector2((i - 1) * s * 0.3, s * 0.55), s * 0.16, s * 0.14, L, 0.0, ol)
			for k in 5:
				var b := k * TAU / 5.0
				d_ell(ci, c + Vector2(cos(b), sin(b)) * s * 0.18 + Vector2(0, -s * 0.2), s * 0.13, s * 0.08, shade if dark else Color(0.52, 0.3, 0.8), b, 0.0 if dark else 2.0)
		19:
			for k in 4:
				var b := k * TAU / 4.0 + PI / 4.0
				d_ell(ci, c + Vector2(cos(b), sin(b)) * s * 0.25, s * 0.22, s * 0.16, shade if dark else Color(0.35, 0.72, 0.35), b, ol)
			d_line(ci, c, c + Vector2(s * 0.2, s * 0.7), L, 3)

func draw_book() -> void:
	var ci: CanvasItem = book_canvas
	var sz := book_canvas.size
	var list: Array = fish_in(book_village) if book_tab == "fish" else herbs_in(book_village)
	if list.is_empty():
		ci.draw_string(font, Vector2(0, sz.y * 0.45), tr("준비 중이에요. 곧 이 마을에도 생겨요!"), HORIZONTAL_ALIGNMENT_CENTER, sz.x, int(font_size * 0.7), Color(0.45, 0.35, 0.25))
		return
	var n := list.size()
	# 여섯 개까지는 큰 카드(그림 위, 글 아래), 그보다 많으면 가로 카드(그림 왼쪽, 글 오른쪽) 두 줄
	var wide := n > 6
	var cols := 2
	var rows := maxi(3, ceili(float(n) / cols))
	var cw := sz.x / cols
	var ch := sz.y / rows
	var fs := int(font_size * (0.6 if wide else 0.72))
	var small := int(font_size * (0.46 if wide else 0.55))
	var rarity := [tr("흔함"), tr("보통"), tr("드묾"), tr("아주 드묾")]
	for k in n:
		var i: int = list[k]
		var cc := Vector2(cw * (k % cols) + cw / 2.0, ch * (k / cols) + ch / 2.0)
		var got := false
		var name_t := "???"
		var sub := ""
		var hint := ""
		if book_tab == "fish":
			var f: Dictionary = FISH[i]
			got = int(fish_caught[i]) > 0
			hint = f["hint"]
			if got:
				name_t = f["name"]
				sub = tr("바닷속에서 보았어요") if f["place"] == "ch3_sea" else tr("%d마리 낚음 | %d냥") % [fish_caught[i], f["pay"]]
			else:
				sub = rarity[int(f["rare"])]
		else:
			got = int(herb_counts[i]) >= HERB_NEED
			if int(herb_counts[i]) > 0:
				name_t = HERBS[i]["name"]
			sub = "%d/%d  %s" % [mini(int(herb_counts[i]), HERB_NEED), HERB_NEED, HERBS[i]["hint"] if not got else tr("완성!")]
		var card_col := Color(1.0, 0.97, 0.88) if got else Color(0.9, 0.86, 0.78)
		d_box(ci, cc, Vector2(cw - 12, ch - 10), 0.0, card_col, 3.0)
		if wide:
			var pc := cc + Vector2(-cw * 0.27, 0)
			if book_tab == "fish":
				var fl: float = FISH[i]["len"]
				draw_fish2d(ci, pc, minf(cw * 0.15 / maxf(1.0, fl), ch * 0.3), i, 0.0, not got)
			else:
				draw_herb2d(ci, pc, ch * 0.3, i, int(herb_counts[i]) == 0)
			if got:
				ci.draw_circle(cc + Vector2(cw * 0.42, -ch * 0.3), 8, Color(0.95, 0.4, 0.3))
			var tx := cc.x - cw * 0.14
			var tw := cw * 0.6
			var ty := cc.y - ch * 0.5 + (ch - (fs + small * 2.3)) * 0.5 + fs * 0.85
			ci.draw_string(font, Vector2(tx, ty), name_t, HORIZONTAL_ALIGNMENT_LEFT, tw, fs, INK)
			ci.draw_string(font, Vector2(tx, ty + small * 1.2), sub, HORIZONTAL_ALIGNMENT_LEFT, tw, small, Color(0.45, 0.35, 0.25))
			if hint != "":
				ci.draw_string(font, Vector2(tx, ty + small * 2.35), hint, HORIZONTAL_ALIGNMENT_LEFT, tw, small, Color(0.3, 0.45, 0.55))
			continue
		var big := true
		var pic := cc + Vector2(0, -ch * (0.12 if hint != "" else 0.1))
		if book_tab == "fish":
			draw_fish2d(ci, pic, minf(cw * 0.22, ch * 0.3), i, 0.0, not got)
		else:
			draw_herb2d(ci, pic, ch * 0.22, i, int(herb_counts[i]) == 0)
		if got:
			ci.draw_circle(cc + Vector2(cw * 0.36, -ch * 0.34), 12 if big else 9, Color(0.95, 0.4, 0.3))
		var y0 := cc.y + ch * (0.18 if hint != "" else 0.26)
		ci.draw_string(font, Vector2(cc.x - cw / 2.0, y0), name_t, HORIZONTAL_ALIGNMENT_CENTER, cw, fs, INK)
		ci.draw_string(font, Vector2(cc.x - cw / 2.0 + 6, y0 + fs * 1.05), sub, HORIZONTAL_ALIGNMENT_CENTER, cw - 12, small, Color(0.45, 0.35, 0.25))
		if hint != "":
			ci.draw_string(font, Vector2(cc.x - cw / 2.0 + 6, y0 + fs * 1.05 + small * 1.15), hint, HORIZONTAL_ALIGNMENT_CENTER, cw - 12, small, Color(0.3, 0.45, 0.55))

# ---------- 랜덤 위치 (원래 자리 근처에서 매번 조금씩 다른 곳에 나타나요) ----------

const SCATTER_PIECE := 6.0
const SCATTER_HERB := 4.0

func ground_ok(p: Vector3) -> bool:
	if absf(p.x) > 37.0 or absf(p.z) > 37.0:
		return false
	for rc in house_rects:
		if (rc as Rect2).grow(0.6).has_point(Vector2(p.x, p.z)):
			return false
	if absf(p.z - creek_z(p.x)) < creek_half(p.x) + 1.0:
		return false
	var q := (p - POND_C) / Vector3(6.8, 1, 5.2)
	if Vector2(q.x, q.z).length() < 1.0:
		return false
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.75
	var prm := PhysicsShapeQueryParameters3D.new()
	prm.shape = shape
	prm.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
	if player != null:
		prm.exclude = [player.get_rid()]
	return space.intersect_shape(prm, 1).is_empty()

func random_near(anchor: Vector3, radius: float) -> Vector3:
	if radius <= 0.0:
		return anchor
	for i in 40:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * radius
		var p := anchor + Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = 0.0
		if ground_ok(p):
			return p
	return anchor

# 빨래는 개울 양쪽 물가를 따라 세 구간에 하나씩 흩어져요
var laundry_seg := 0
# 돌리기 버튼: 동그랗게 도는 화살표
func draw_turn_icon(ci: Control) -> void:
	var c := ci.size / 2.0
	var r := minf(ci.size.x, ci.size.y) * 0.3
	var col := INK
	var a0 := -PI * 0.15
	var a1 := PI * 1.45
	ci.draw_arc(c, r, a0, a1, 32, col, r * 0.28, true)
	var end := c + Vector2(cos(a1), sin(a1)) * r
	var tangent := Vector2(-sin(a1), cos(a1))
	var normal := Vector2(cos(a1), sin(a1))
	var h := r * 0.55
	ci.draw_colored_polygon(PackedVector2Array([end + tangent * h, end + normal * h * 0.75 - tangent * h * 0.15, end - normal * h * 0.75 - tangent * h * 0.15]), col)

# ---------- 설정 (왼손잡이/오른손잡이), 처음 한 번 걷기 안내 ----------

var settings_button: Button
var settings_overlay: ColorRect
var settings_open := false
var hand_buttons := {}
var left_handed := false
var walk_hint: Control
var walk_hint_on := false
var walk_hint_seen := false
var walk_hint_time := 0.0

func load_controls() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") != OK:
		return
	left_handed = cf.get_value("ui", "left_handed", false)
	walk_hint_seen = cf.get_value("ui", "walk_hint_seen", false)
	cam_hint_seen = cf.get_value("ui", "cam_hint_seen", false)
	auto_cam = cf.get_value("ui", "auto_cam", true)
	# 주인공 (2026-12-02): 처음 켤 때 한 번 고르고, 그 뒤엔 설정에서 바꿔요.
	# 고른 적이 없는데 저장 파일이 이미 있으면(예전부터 놀던 사람) 묻지 않고 남자 주인공으로 이어 가요
	var hk: String = cf.get_value("ui", "hero", "")
	if hk == "hero" or hk == "hero_girl":
		hero_kind = hk
		hero_chosen = true
	else:
		# 저장 파일이 이미 있으면 처음 켠 게 아니에요 (예전 저장)
		hero_kind = "hero"
		hero_chosen = true
		cf.set_value("ui", "hero", "hero")
		cf.save("user://save.cfg")

func save_controls() -> void:
	var cf := ConfigFile.new()
	cf.load("user://save.cfg")
	cf.set_value("ui", "left_handed", left_handed)
	cf.set_value("ui", "walk_hint_seen", walk_hint_seen)
	cf.set_value("ui", "cam_hint_seen", cam_hint_seen)
	cf.set_value("ui", "auto_cam", auto_cam)
	cf.set_value("ui", "music_on", music_on)
	cf.set_value("ui", "sfx_on", sfx_on)
	if hero_chosen:
		cf.set_value("ui", "hero", hero_kind)
	cf.save("user://save.cfg")

func apply_hand() -> void:
	if left_handed:
		place(jump_button, 0.03, 0.83, 0.25, 0.92)
	else:
		place(jump_button, 0.75, 0.83, 0.97, 0.92)

func make_settings_ui() -> void:
	settings_button = Button.new()
	settings_button.text = tr("설정")
	skin_button(settings_button, make_paper(font_size * 0.4), INK, 0.8)
	settings_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(settings_button)
	ui_layer.move_child(settings_button, book_button.get_index())
	place(settings_button, 0.57, 0.075, 0.76, 0.135)
	settings_overlay = make_overlay(0.55)
	var page := Panel.new()
	page.add_theme_stylebox_override("panel", make_paper(font_size * 0.6))
	settings_overlay.add_child(page)
	place(page, 0.06, 0.12, 0.94, 0.88)
	var title := add_label(page, tr("설정"), 1.0, 0.05, 0.01, 0.95, 0.1)
	title.add_theme_color_override("font_color", INK)
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := add_label(page, tr("점프 버튼 위치"), 0.8, 0.05, 0.1, 0.95, 0.16)
	sub.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
	sub.add_theme_constant_override("outline_size", 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var opts := [[false, tr("오른손잡이\n(점프 오른쪽)")], [true, tr("왼손잡이\n(점프 왼쪽)")]]
	var x := 0.06
	for o in opts:
		var b := Button.new()
		b.text = o[1]
		page.add_child(b)
		place(b, x, 0.165, x + 0.42, 0.295)
		var val: bool = o[0]
		b.pressed.connect(func(): set_hand(val))
		hand_buttons[val] = b
		x += 0.46
	var again := Button.new()
	again.text = tr("걷기 안내 보기")
	skin_button(again, make_round(Color(0.9, 0.84, 0.7), font_size * 0.35), INK, 0.78)
	page.add_child(again)
	place(again, 0.06, 0.64, 0.48, 0.715)
	cam_btn = Button.new()
	page.add_child(cam_btn)
	place(cam_btn, 0.52, 0.64, 0.94, 0.715)
	cam_btn.pressed.connect(func():
		auto_cam = not auto_cam
		save_controls()
		refresh_hand_buttons()
		sfx("tap"))
	var restart := Button.new()
	restart.text = tr("처음부터 다시 하기...")
	skin_button(restart, make_round(Color(0.93, 0.78, 0.72), font_size * 0.35), Color(0.55, 0.18, 0.12), 0.75)
	page.add_child(restart)
	place(restart, 0.06, 0.73, 0.48, 0.805)
	# 언어 바꾸기: 어느 언어 상태에서도 찾을 수 있게 영어와 한국어를 같이 써요
	var lang_btn := Button.new()
	lang_btn.text = "Language: 한국어" if lang() == "ko" else "Language: English"
	skin_button(lang_btn, make_round(Color(0.72, 0.8, 0.95), font_size * 0.35), INK, 0.75)
	page.add_child(lang_btn)
	place(lang_btn, 0.52, 0.73, 0.94, 0.805)
	lang_btn.pressed.connect(func():
		sfx("tap")
		set_lang("en" if lang() == "ko" else "ko"))
	restart.pressed.connect(func():
		close_settings()
		ask("", tr("어디부터 다시 할까요?\n- 이 이야기만: 지금 있는 마을의 이야기만 처음으로 (엽전, 물건, 다른 마을은 그대로)\n- 모두: 처음부터 새로 (도감, 엔딩 기록, 설정은 남아요)"), [tr("이 이야기만 처음부터"), tr("모두 처음부터"), tr("그만둘래요")], func(i: int):
			if i == 0:
				reset_chapter()
			elif i == 1:
				reset_progress()))
	var snd := add_label(page, tr("소리"), 0.8, 0.05, 0.305, 0.95, 0.36)
	snd.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
	snd.add_theme_constant_override("outline_size", 0)
	snd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	music_btn = Button.new()
	page.add_child(music_btn)
	place(music_btn, 0.06, 0.365, 0.48, 0.455)
	music_btn.pressed.connect(func():
		music_on = not music_on
		apply_audio_toggles()
		save_controls()
		refresh_hand_buttons())
	sfx_btn = Button.new()
	page.add_child(sfx_btn)
	place(sfx_btn, 0.52, 0.365, 0.94, 0.455)
	# 주인공 바꾸기 (처음 켤 때 고른 주인공)
	var who := add_label(page, tr("주인공"), 0.8, 0.05, 0.465, 0.95, 0.52)
	who.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
	who.add_theme_constant_override("outline_size", 0)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hx := 0.06
	for hk in ["hero", "hero_girl"]:
		var hb := Button.new()
		hb.text = tr("남자") if hk == "hero" else tr("여자")
		page.add_child(hb)
		place(hb, hx, 0.525, hx + 0.42, 0.615)
		var kind: String = hk
		hb.pressed.connect(func():
			sfx("tap")
			set_hero(kind)
			hero_chosen = true
			save_controls()
			refresh_hand_buttons())
		hero_buttons[hk] = hb
		hx += 0.46
	sfx_btn.pressed.connect(func():
		sfx_on = not sfx_on
		apply_audio_toggles()
		save_controls()
		refresh_hand_buttons()
		sfx("tap"))
	again.pressed.connect(func():
		close_settings()
		show_walk_hint())
	var close := Button.new()
	close.text = tr("닫기")
	skin_button(close, make_round(Color(0.75, 0.45, 0.25), font_size * 0.4), Color(1, 1, 1), 0.85)
	page.add_child(close)
	place(close, 0.3, 0.84, 0.7, 0.95)
	close.pressed.connect(close_settings)
	refresh_hand_buttons()

var music_btn: Button
var sfx_btn: Button
var hero_buttons := {}

# ---------- 주인공 고르기 (2026-12-02): 처음 켤 때 한 번, 그 뒤엔 설정에서 ----------
var hero_kind := "hero"          # "hero" 남자아이, "hero_girl" 여자아이
var hero_chosen := false
var hero_choice_open := false
var hero_choice_overlay: Control
var hero_choice_btns := {}
var hero_choice_done := Callable()
var hero_choice_cam: Camera3D

func make_hero_choice_ui() -> void:
	hero_choice_overlay = Control.new()
	hero_choice_overlay.visible = false
	ui_layer.add_child(hero_choice_overlay)
	place(hero_choice_overlay, 0, 0, 1, 1)
	var page := Panel.new()
	page.add_theme_stylebox_override("panel", make_paper(font_size * 0.6))
	hero_choice_overlay.add_child(page)
	place(page, 0.05, 0.64, 0.95, 0.96)
	var title := add_label(page, tr("누구와 함께 옛이야기 속으로 떠날까요?"), 0.9, 0.04, 0.04, 0.96, 0.22)
	title.add_theme_color_override("font_color", INK)
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var x := 0.06
	for hk in ["hero", "hero_girl"]:
		var b := Button.new()
		b.text = tr("남자") if hk == "hero" else tr("여자")
		page.add_child(b)
		place(b, x, 0.26, x + 0.42, 0.5)
		var kind: String = hk
		b.pressed.connect(func():
			sfx("tap")
			set_hero(kind)
			refresh_hero_choice())
		hero_choice_btns[hk] = b
		x += 0.46
	var go := Button.new()
	go.text = tr("이 아이와 시작해요")
	skin_button(go, make_round(Color(0.75, 0.45, 0.25), font_size * 0.4), Color(1, 1, 1), 0.9)
	page.add_child(go)
	place(go, 0.18, 0.56, 0.82, 0.78)
	go.pressed.connect(close_hero_choice)
	var hint := add_label(page, tr("나중에 설정에서 바꿀 수 있어요."), 0.7, 0.04, 0.8, 0.96, 0.96)
	hint.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
	hint.add_theme_constant_override("outline_size", 0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func refresh_hero_choice() -> void:
	for key in hero_choice_btns:
		var on: bool = key == hero_kind
		skin_button(hero_choice_btns[key], make_round(Color(0.95, 0.72, 0.3) if on else Color(0.9, 0.84, 0.7), font_size * 0.35), INK, 1.0)

func open_hero_choice(done: Callable) -> void:
	hero_choice_done = done
	hero_choice_open = true
	move_input = Vector2.ZERO
	hero_choice_overlay.visible = true
	# 고르는 동안은 주인공을 앞에서 비추는 카메라 (아래 고르기 판에 가리지 않게 화면 위쪽에 온몸이 보여요)
	if player != null and player_body != null:
		hero_choice_cam = Camera3D.new()
		hero_choice_cam.fov = 50.0
		add_child(hero_choice_cam)
		var ry := player_body.global_rotation.y
		var fwd := Vector3(sin(ry), 0, cos(ry))
		var p := player.global_position
		hero_choice_cam.global_position = p + fwd * 5.5 + Vector3(0, 1.5, 0)
		hero_choice_cam.look_at(p + Vector3(0, 0.5, 0))
		hero_choice_cam.make_current()
	refresh_hero_choice()
	pop(hero_choice_overlay.get_child(0) as Control, 1.05)

func close_hero_choice() -> void:
	sfx("good")
	hero_chosen = true
	save_controls()
	hero_choice_open = false
	hero_choice_overlay.visible = false
	if hero_choice_cam != null:
		hero_choice_cam.queue_free()
		hero_choice_cam = null
		if cam != null:
			cam.make_current()
	refresh_hand_buttons()
	var cb := hero_choice_done
	hero_choice_done = Callable()
	if cb.is_valid():
		cb.call()

# 주인공 몸을 바꿔 끼워요 (자리·방향·충돌은 그대로)
func set_hero(kind: String) -> void:
	if kind == hero_kind and player_body != null:
		return
	hero_kind = kind
	if player == null or player_body == null or not is_instance_valid(player_body):
		return
	var rot := player_body.rotation
	people.erase(player_body)
	player.remove_child(player_body)
	player_body.queue_free()
	player_body = make_person(player, hero_kind, Color(0.25, 0.42, 0.78), false)
	player_body.rotation = rot
	player_body.scale = Vector3.ONE * 0.8
	player_body.create_tween().tween_property(player_body, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
var cam_btn: Button

func refresh_hand_buttons() -> void:
	if music_btn != null:
		music_btn.text = tr("배경음 켜짐") if music_on else tr("배경음 꺼짐")
		skin_button(music_btn, make_round(Color(0.95, 0.72, 0.3) if music_on else Color(0.85, 0.8, 0.72), font_size * 0.35), INK, 0.78)
		sfx_btn.text = tr("효과음 켜짐") if sfx_on else tr("효과음 꺼짐")
		skin_button(sfx_btn, make_round(Color(0.95, 0.72, 0.3) if sfx_on else Color(0.85, 0.8, 0.72), font_size * 0.35), INK, 0.78)
	if cam_btn != null:
		cam_btn.text = tr("카메라 따라오기 켜짐") if auto_cam else tr("카메라 따라오기 꺼짐")
		skin_button(cam_btn, make_round(Color(0.95, 0.72, 0.3) if auto_cam else Color(0.85, 0.8, 0.72), font_size * 0.35), INK, 0.7)
	for key in hand_buttons:
		var on: bool = key == left_handed
		skin_button(hand_buttons[key], make_round(Color(0.95, 0.72, 0.3) if on else Color(0.9, 0.84, 0.7), font_size * 0.35), INK, 0.8)
	for key in hero_buttons:
		var on2: bool = key == hero_kind
		skin_button(hero_buttons[key], make_round(Color(0.95, 0.72, 0.3) if on2 else Color(0.9, 0.84, 0.7), font_size * 0.35), INK, 0.8)

func set_hand(v: bool) -> void:
	sfx("tap")
	left_handed = v
	apply_hand()
	refresh_hand_buttons()
	save_controls()

func open_settings() -> void:
	if is_busy():
		return
	sfx("tap")
	settings_open = true
	move_input = Vector2.ZERO
	settings_overlay.visible = true
	refresh_hand_buttons()
	pop(settings_overlay.get_child(0) as Control, 1.05)

func close_settings() -> void:
	sfx("tap")
	settings_open = false
	settings_overlay.visible = false

# 화면 가운데에 손가락이 밀어 보이는 그림으로 걷는 법을 알려 줘요
func make_walk_hint() -> void:
	walk_hint = Control.new()
	walk_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	walk_hint.visible = false
	ui_layer.add_child(walk_hint)
	place(walk_hint, 0, 0, 1, 1)
	walk_hint.draw.connect(draw_walk_hint)

func show_walk_hint() -> void:
	walk_hint_on = true
	walk_hint_time = 0.0
	walk_hint.visible = true
	walk_hint.modulate.a = 1.0

func hide_walk_hint() -> void:
	walk_hint_on = false
	walk_hint_seen = true
	save_controls()
	var tw := walk_hint.create_tween()
	tw.tween_property(walk_hint, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): walk_hint.visible = false)

func update_walk_hint(delta: float) -> void:
	if not walk_hint_on:
		return
	walk_hint.queue_redraw()
	if move_input.length() > 0.3 and not is_busy():
		walk_hint_time += delta
		if walk_hint_time > 1.2:
			hide_walk_hint()

# 검지로 화면을 누르는 손 (손끝이 tip 자리). 손등이 보이는 오른손을 부드러운 곡선 한 줄로 그려요
const HAND_OUTLINE := [
	Vector2(0, -2), Vector2(6, -0.5), Vector2(10, 4), Vector2(11, 12), Vector2(11, 30), Vector2(11.5, 46),
	Vector2(14, 50), Vector2(20, 49), Vector2(25, 52), Vector2(28, 56), Vector2(32, 57), Vector2(36, 61), Vector2(37, 67),
	Vector2(39, 71), Vector2(39, 78), Vector2(36, 84), Vector2(33, 92), Vector2(28, 100), Vector2(24, 106),
	Vector2(-14, 106), Vector2(-18, 98), Vector2(-21, 88), Vector2(-26, 80), Vector2(-34, 72), Vector2(-40, 64),
	Vector2(-41, 58), Vector2(-37, 55), Vector2(-30, 57), Vector2(-22, 62), Vector2(-15, 64), Vector2(-12, 56),
	Vector2(-11, 30), Vector2(-11, 12), Vector2(-10, 4), Vector2(-6, -0.5), Vector2(0, -2),
]

func hand_pts(tip: Vector2, k: float, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in smooth_line(pts, 2.0):
		out.append(tip + (p as Vector2) * k)
	return out

func draw_finger_hand(ci: CanvasItem, tip: Vector2, r: float) -> void:
	var k := r / 105.0
	var skin := Color(1.0, 0.85, 0.72)
	var shade := Color(0.93, 0.72, 0.6)
	var line := Color(0.5, 0.3, 0.2)
	# 소매 (주인공 파란 옷)
	var cuff := PackedVector2Array([tip + Vector2(-20, 100) * k, tip + Vector2(30, 100) * k, tip + Vector2(33, 132) * k, tip + Vector2(-23, 132) * k])
	ci.draw_colored_polygon(cuff, Color(0.33, 0.5, 0.82))
	ci.draw_polyline(cuff + PackedVector2Array([cuff[0]]), line, 3.0, true)
	ci.draw_line(tip + Vector2(-21, 106) * k, tip + Vector2(31, 106) * k, Color(0.9, 0.93, 1.0), 4.0, true)
	# 그림자 (살짝 아래 오른쪽)
	var outline := hand_pts(tip, k, HAND_OUTLINE)
	var sh := PackedVector2Array()
	for p in outline:
		sh.append(p + Vector2(4, 5) * k)
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.22))
	# 손 바탕
	ci.draw_colored_polygon(outline, skin)
	# 손등 오른쪽은 살짝 그늘
	var dark := hand_pts(tip, k, [Vector2(14, 58), Vector2(26, 60), Vector2(35, 68), Vector2(36, 80), Vector2(30, 96), Vector2(22, 104), Vector2(16, 100), Vector2(20, 84), Vector2(18, 68), Vector2(14, 58)])
	ci.draw_colored_polygon(dark, shade)
	# 손등 밝은 부분
	d_ell(ci, tip + Vector2(-2, 80) * k, 10 * k, 13 * k, Color(1.0, 0.92, 0.84), -0.2, 0.0)
	ci.draw_polyline(outline, line, 3.5, true)
	# 검지 손톱과 마디 주름
	var nail := hand_pts(tip, k, [Vector2(-6, 3), Vector2(0, 1), Vector2(6, 3), Vector2(6.5, 11), Vector2(0, 13), Vector2(-6.5, 11), Vector2(-6, 3)])
	ci.draw_colored_polygon(nail, Color(1.0, 0.93, 0.9))
	ci.draw_polyline(nail, Color(0.82, 0.6, 0.52), 2.0, true)
	for cy in [24.0, 40.0]:
		ci.draw_polyline(hand_pts(tip, k, [Vector2(-6, cy), Vector2(0, cy + 1.5), Vector2(6, cy)]), Color(0.78, 0.55, 0.45), 2.0, true)
	# 접힌 손가락 사이 선과 마디
	ci.draw_polyline(hand_pts(tip, k, [Vector2(13, 52), Vector2(15, 58), Vector2(16, 64)]), line, 2.5, true)
	ci.draw_polyline(hand_pts(tip, k, [Vector2(27, 57), Vector2(27, 63), Vector2(26, 68)]), line, 2.5, true)
	ci.draw_polyline(hand_pts(tip, k, [Vector2(36, 66), Vector2(33, 72), Vector2(30, 75)]), line, 2.5, true)
	# 엄지 경계
	ci.draw_polyline(hand_pts(tip, k, [Vector2(-15, 64), Vector2(-14, 74), Vector2(-16, 84)]), Color(0.78, 0.55, 0.45), 2.5, true)
	# 엄지 손톱
	d_ell(ci, tip + Vector2(-35, 60) * k, 4.5 * k, 3.5 * k, Color(1.0, 0.93, 0.9), -0.5, 1.5)

func draw_walk_hint() -> void:
	var ci: CanvasItem = walk_hint
	var sz := walk_hint.size
	var c := Vector2(sz.x * 0.5, sz.y * 0.6)
	var r := short_side * 0.16
	ci.draw_colored_polygon(ell_pts(c, r * 1.9, r * 1.55), Color(0, 0, 0, 0.18))
	ci.draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.85), 6, true)
	for k in 4:
		var a := k * PI / 2.0
		var tip := c + Vector2(cos(a), sin(a)) * (r + 26)
		var side := Vector2(cos(a), sin(a)).orthogonal() * 14
		var back := c + Vector2(cos(a), sin(a)) * (r + 8)
		ci.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(1, 1, 1, 0.85))
	# 손가락이 위쪽, 오른쪽으로 밀었다 돌아와요
	var t := fmod(anim_t * 0.6, 2.0)
	var dir := Vector2(0, -1) if t < 1.0 else Vector2(1, 0)
	var push := sin(fmod(t, 1.0) * PI)
	var knob := c + dir * r * 0.7 * push
	# 누른 자리에 퍼지는 물결
	ci.draw_arc(knob, r * (0.18 + 0.12 * push), 0, TAU, 32, Color(1, 1, 1, 0.5 + 0.4 * push), 4, true)
	draw_finger_hand(ci, knob, r)
	var msg := tr("화면 아무 곳이나 누른 채\n밀면 그쪽으로 걸어요") if is_touch_device() else tr("WASD나 방향키로 걷고, 스페이스로 점프해요\nE나 엔터로 말을 걸어요")
	var fs := int(font_size * 0.95)
	var y := c.y + r * 1.25
	for line in msg.split("\n"):
		ci.draw_string_outline(font, Vector2(0, y + fs), line, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, 10, Color(0.25, 0.15, 0.08))
		ci.draw_string(font, Vector2(0, y + fs), line, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, Color(1, 1, 1))
		y += fs * 1.3

# ---------- 이야기 조각 7개: 놀부는 왜 놀부가 되었을까 ----------

var STORY := [
	{"title": tr("담벼락의 키 재기"), "hint": tr("놀부네 담장 근처"), "text": tr("놀부네 담장 뒤편에는 희미한 금이 두 줄 그어져 있어요.\n어린 형제가 해마다 키를 재며 새긴 자국이에요.\n놀부의 금은 언제나 흥부보다 손가락 한 마디 높았어요.\n“형은 동생보다 커야 해. 그래야 지켜 줄 수 있으니까.”")},
	{"title": tr("첫 박씨"), "hint": tr("서쪽 개울가"), "text": tr("어느 봄, 아버지는 형제에게 박씨를 하나씩 주었어요.\n놀부의 박은 장맛비에 썩고, 흥부의 박만 주렁주렁 열렸어요.\n아버지가 흥부의 머리를 쓰다듬던 날 밤,\n놀부는 처음으로 몰래 이불을 덮고 울었어요.")},
	{"title": tr("흉년의 겨울"), "hint": tr("개울 건너 깊은 숲"), "text": tr("큰 흉년이 든 겨울, 아버지가 세상을 떠났어요.\n굶어서 우는 동생들을 보며 열다섯 살 놀부는 맹세했어요.\n“다시는 우리 집에 배고픈 사람이 없게 할 테야.”\n그날부터 놀부는 곳간 열쇠를 꼭 쥐고 잠들었어요.")},
	{"title": tr("높아진 대문"), "hint": tr("마을 남서쪽 집들 근처"), "text": tr("놀부가 부자가 되자 사람들이 줄지어 찾아왔어요.\n빌려 간 쌀은 돌아오지 않았고, 고맙다는 말도 없었어요.\n놀부는 대문을 한 자, 또 한 자 높이 쌓았어요.\n“베풀면 바보가 되는 거야.” 놀부는 그렇게 믿기로 했어요.")},
	{"title": tr("대문 밖의 쌀자루"), "hint": tr("남동쪽 논 근처"), "text": tr("흥부네가 쫓겨나던 날, 아무도 모르게\n놀부네 대문 밖에 쌀자루 하나가 놓여 있었어요.\n흥부는 이웃이 두고 간 줄 알았지요.\n자루를 묶은 매듭은, 놀부만 묶을 줄 아는 매듭이었어요.")},
	{"title": tr("제비가 본 것"), "hint": tr("점프해야 닿는 큰 바위 위"), "text": tr("강남으로 떠나기 전, 제비는 이 바위에서 쉬어 갔어요.\n그리고 보았어요. 밤마다 놀부가 담장에 기대어\n흥부네 초가 굴뚝 연기를 오래 바라보다\n한숨을 쉬고 돌아서는 것을요.")},
	{"title": tr("산신령의 말"), "hint": tr("숲속 연못의 산신령"), "text": tr("“욕심은 두려움에서 자라느니라.\n놀부가 움켜쥔 것은 재물이 아니라\n다시는 굶지 않겠다던 어린 날의 약속이란다.\n그 마음을 알아주는 이가 있다면, 높은 대문도 열리느니라.”")},
]
var story_read := [false, false, false, false, false, false, false]

# 이야기 조각: 빛나는 두루마리가 둥실둥실 돌아요
func make_piece_visual(p: Node3D) -> void:
	var f := Node3D.new()
	f.position.y = 0.6
	p.add_child(f)
	var paper := make_color(Color(1.0, 0.95, 0.78))
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.85, 0.45)
	paper.emission_energy_multiplier = 0.45
	add_mbox(f, paper, Vector3(0.5, 0.34, 0.02), Vector3.ZERO)
	var ink := make_color(Color(0.35, 0.25, 0.2))
	for i in 4:
		add_mbox(f, ink, Vector3(0.025, 0.24, 0.025), Vector3(-0.14 + i * 0.09, 0, 0.012))
	var roll := make_color(Color(0.75, 0.22, 0.2))
	for sx in [-1.0, 1.0]:
		add_mcyl(f, roll, 0.045, 0.045, 0.44, Vector3(sx * 0.27, 0, 0))
		add_mcyl(f, glossy_mat(Color(0.95, 0.75, 0.25)), 0.03, 0.03, 0.54, Vector3(sx * 0.27, 0, 0))
	var halo := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.42
	tor.outer_radius = 0.46
	halo.mesh = tor
	var hm := make_color(Color(1.0, 0.9, 0.5))
	hm.emission_enabled = true
	hm.emission = Color(1.0, 0.85, 0.4)
	hm.emission_energy_multiplier = 1.0
	halo.material_override = hm
	halo.rotation.x = PI / 2.0
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(halo)


# ---------- 다른 이야기의 이야기 조각 (오누이 고갯길, 바닷가 마을) ----------
# 저장: [common] book story {"ch2": [5칸], "ch3": [5칸], "home": [5칸]}. 이야기 조각 자리 이름표는 "ch2:0" 처럼 묶음:번호
const TALE_GROUPS := ["ch1", "ch2", "ch3", "home"]
const STORY_SHORT_KO := {"ch1": "흥부", "ch2": "해와 달", "ch3": "별주부", "home": "이야기골"}
var STORY_SHORT: Dictionary = trd(STORY_SHORT_KO)
var TALES := {
	"ch2": [
		{"title": tr("엄마의 떡 광주리"), "hint": tr("잔칫집 떡집 아궁이 뒤"), "text": tr("엄마는 잔칫집 일을 마치면 늘 떡 광주리를 이고 고개를 넘었어요.\n광주리 맨 밑에는 오누이 몫으로 떡 두 개를 꼭 숨겨 두었지요.\n고개마다 떡을 하나씩 내주면서도 그 두 개만은 끝까지 지켰어요.\n“우리 애들 먹을 건 내 손으로 지킬 거야.”")},
		{"title": tr("오빠의 첫 나무 오르기"), "hint": tr("오두막 우물가 나무 뒤"), "text": tr("오빠가 처음 우물가 나무에 오른 건 일곱 살 때였어요.\n가지 끝에서 내려오지 못해 그만 엉엉 울었지요.\n그때 누이가 나무 밑에서 노래를 불러 주었어요.\n오빠는 그날부터 누이 앞에서는 울지 않기로 했어요.")},
		{"title": tr("누이가 무서워한 밤"), "hint": tr("오두막 앞 (반딧불을 다 모으면)"), "text": tr("누이는 어둠이 무서워 밤마다 엄마 치맛자락을 붙잡고 잤어요.\n엄마가 늦는 날이면 오빠가 반딧불을 잡아 박 속에 넣어 주었지요.\n“이건 달님 조각이야. 달님이 지켜 준대.”\n누이가 밤 대신 해를 맡고 싶어 한 건 그 밤들 때문이었어요.")},
		{"title": tr("서낭당에 빈 소원"), "hint": tr("세 고개 서낭당에 돌을 모두 얹으면"), "text": tr("고개를 넘는 사람들은 서낭당 돌무더기에 돌을 얹고 빌었어요.\n엄마도 고개를 넘을 때마다 늘 같은 소원을 빌었지요.\n“제 걱정일랑 말고, 우리 애들만 무사하게 해 주세요.”\n돌무더기는 그 많은 소원을 하나도 잊지 않고 품고 있었어요.")},
		{"title": tr("하늘에서 내려다본 고갯길"), "hint": tr("약초꾼 할아버지의 부탁"), "text": tr("해님이 된 누이는 날마다 하늘에서 고갯길을 내려다보았어요.\n떡을 이고 고개를 넘는 사람이 보이면 햇볕을 더 따뜻하게 비추었지요.\n밤이 되면 달님이 된 오빠가 그 길을 환하게 밝혔어요.\n그래서 이 고갯길에선 길 잃는 사람이 없대요.")},
	],
	"ch3": [
		{"title": tr("자라가 처음 뭍에 오른 날"), "hint": tr("서쪽 갯바위 낚시터 근처"), "text": tr("어린 자라가 처음 뭍에 올라온 곳은 이 갯바위였어요.\n햇볕이 너무 뜨거워 등껍질 속에 머리를 쏙 넣고 하루를 버텼지요.\n그날부터 자라는 뭍 짐승 얼굴을 그려 두는 버릇이 생겼어요.\n토끼를 한눈에 알아본 건 그 그림 덕분이었답니다.")},
		{"title": tr("토끼의 뒷산 굴"), "hint": tr("뒷산 숲 산삼 자리 근처"), "text": tr("토끼의 굴은 뒷산 바위틈에 있어요. 입구가 셋이나 되지요.\n하나는 여우를 피하는 문, 하나는 매를 피하는 문,\n마지막 하나는 친구들이 놀러 올 때 쓰는 문이에요.\n토끼는 겁이 많아서 꾀가 늘었대요.")},
		{"title": tr("용왕님의 젊은 시절"), "hint": tr("용궁 전각 옆"), "text": tr("젊은 용왕은 바다에서 가장 빠른 헤엄꾼이었어요.\n태풍이 오면 앞장서서 물고기 떼를 깊은 곳으로 이끌었지요.\n그렇게 바다를 지키다 얻은 병이 오래 낫지 않았던 거예요.\n신하들이 뭍까지 약을 찾아 나선 건 그런 용왕을 아꼈기 때문이에요.")},
		{"title": tr("넙치 형제의 숨바꼭질"), "hint": tr("용궁 문 넙치 문지기"), "text": tr("넙치 형제는 열두 마리, 모두 두 눈이 한쪽에 몰려 있어요.\n어릴 적 숨바꼭질하다 모래 속에 너무 오래 숨은 탓이래요.\n맏형이 문지기가 된 건 술래를 한 번도 진 적이 없어서예요.\n그래서 넙치 앞에서는 아무도 몰래 지나가지 못한대요.")},
		{"title": tr("문어 장군의 먹물"), "hint": tr("해녀의 부탁"), "text": tr("문어 장군은 무섭게 생겼지만 사실 수줍음이 많아요.\n놀라거나 부끄러우면 저도 모르게 먹물을 뿜어 버리지요.\n해녀가 처음 인사했을 때도 먹물을 뿜고 바위 뒤로 숨었대요.\n그 뒤로 둘은 먹물 없이 인사를 나누는 사이가 되었답니다.")},
	],
	"home": [
		{"title": tr("할머니가 책을 얻은 날"), "hint": tr("할머니 집 장독대 옆"), "text": tr("할머니가 그 책을 얻은 건 큰비가 그친 이튿날이었어요.\n장독대 옆 진흙 속에 겉장이 다 젖은 책 한 권이 묻혀 있었지요.\n할머니는 한 장 한 장 말리며 지워진 글자를 기억으로 메웠어요.\n그래서 그 책의 절반은 할머니 손글씨래요.")},
		{"title": tr("정자나무가 심어진 해"), "hint": tr("정자나무 뒤 (등불이 하나라도 켜지면)"), "text": tr("정자나무는 마을에 처음 아이가 태어난 해에 심었대요.\n아이가 자라 어른이 될 때마다 가지에 등불을 하나씩 걸었지요.\n사람들이 하나둘 떠나자 등불도 하나둘 꺼졌어요.\n나무는 그 등불들이 다시 켜지기를 지금도 기다린대요.")},
		{"title": tr("빈 집터의 옛 주인"), "hint": tr("서쪽 빈 집터 안"), "text": tr("이 집터에는 옛날 짚신 삼는 할아버지가 살았어요.\n마을을 떠나는 사람마다 새 짚신을 한 켤레씩 쥐여 주었지요.\n“먼 길 가다 지치면 이 신 신고 돌아오게.”\n돌 기단 밑에는 아직 짚신 한 켤레가 묻혀 있대요.")},
		{"title": tr("마을 이름 이야기골"), "hint": tr("이야기꾼 할머니의 부탁"), "text": tr("옛날 이 골짜기엔 이름이 없었어요.\n밤마다 사람들이 정자나무 아래 모여 옛이야기를 나누었는데,\n지나가던 나그네가 그 소리를 듣고 “여기는 이야기가 사는 골짜기로구나” 했대요.\n그날부터 이 마을은 이야기골이 되었답니다.")},
		{"title": tr("내 집의 지난 주인"), "hint": tr("내 집 방 안 (마을 도감을 다 채우면)"), "text": tr("내 집에 마지막으로 살던 사람은 떠돌이 이야기꾼이었어요.\n마을을 떠나며 궤짝 옆 벽 틈에 쪽지 하나를 끼워 두었지요.\n“이 집에 올 다음 사람에게. 이야기를 다 찾으면 꼭 들려주렴.”\n쪽지 끝에는 할머니가 아는 그 소년의 이름이 적혀 있었어요.")},
	],
}
var TALE_DONE := {
	"ch2": tr("고갯길 사람들은 지금도 해 질 녘이면 하늘을 올려다봐요.\n해님과 달님이 잠깐 함께 떠 있는 그 짧은 시간에\n오누이가 엄마에게 손을 흔든다고 믿거든요."),
	"ch3": tr("자라는 지금도 가끔 갯바위에 올라 뒷산을 바라봐요.\n토끼가 굴 앞에 앉아 귀를 쫑긋 세우면\n둘은 멀리서 모르는 척 고개를 한 번 끄덕인대요."),
	"home": tr("할머니는 쪽지를 오래오래 들여다보다 웃었어요.\n“그 아이가 결국 이 마을로 돌아왔었구나.”\n그날 밤 정자나무 아래에서 할머니는 처음으로 자기 이야기를 들려주었어요."),
}
const TALE_REWARD := 30
var tale_read := {"ch2": [false, false, false, false, false], "ch3": [false, false, false, false, false], "home": [false, false, false, false, false]}
var story_group := "ch1"

func tale_list(g: String) -> Array:
	if g == "ch1":
		return STORY
	return TALES.get(g, [])

func tale_flags(g: String) -> Array:
	if g == "ch1":
		return story_read
	return tale_read.get(g, [])

func tale_count(g: String) -> int:
	var n := 0
	for r in tale_flags(g):
		if r:
			n += 1
	return n

func tales_all_count() -> Array:
	var got := 0
	var tot := 0
	for g in TALE_GROUPS:
		got += tale_count(g)
		tot += tale_list(g).size()
	return [got, tot]

# 장마다 조각 자리가 나타나는 조건 (장 스크립트가 바꿔요)
func tale_spot_ready(_g: String, _i: int) -> bool:
	return true

func make_tale_spot(pos: Vector3, g: String, i: int) -> Node3D:
	var p := make_spot(pos, "tale", "%s:%d" % [g, i], "", true)
	make_piece_visual(p)
	return p

func tale_key(t: Dictionary) -> Array:
	var parts: PackedStringArray = String(t["id"]).split(":")
	return [parts[0], int(parts[1])]

# 조각 하나를 얻고, 보여 줄 대사 줄을 돌려줘요 (묶음을 다 모으면 엽전과 숨은 이야기도)
func tale_lines(g: String, i: int, extra: String = "") -> Array:
	var flags := tale_flags(g)
	var lines := []
	if i < 0 or i >= flags.size():
		return lines
	if extra != "":
		lines.append(["", extra])
	var st: Dictionary = tale_list(g)[i]
	var first: bool = not flags[i]
	flags[i] = true
	lines.append([tr("이야기 조각 “%s”") % st["title"], st["text"]])
	if first:
		lines.append(["", tr("새 이야기 조각을 찾았어요! 도감의 '이야기' %s 칸에서 다시 읽을 수 있어요. (%d/%d)") % [STORY_SHORT[g], tale_count(g), flags.size()]])
	var rk := "tale_" + g
	if g != "ch1" and tale_count(g) >= flags.size() and not book_rewards.has(rk):
		book_rewards[rk] = true
		lines.append([tr("숨은 이야기"), TALE_DONE.get(g, "")])
		lines.append(["", tr("%s 이야기 조각을 모두 모았어요! 엽전 %d냥을 받았어요.") % [STORY_SHORT[g], TALE_REWARD]])
		earn(TALE_REWARD)
	save_book()
	return lines

func get_tale(g: String, i: int, extra: String = "") -> void:
	var lines := tale_lines(g, i, extra)
	if lines.is_empty():
		return
	sfx("good")
	say(lines, func():
		update_quest_text()
		save_progress())


# ---------- 마을 안에서 하는 3D 미니게임 (우물, 나무하기, 낚시) ----------
var mg_world := false
var mg_back: Control
var mg_world_ui: Control
var mg_nodes: Array = []        # 게임 동안만 있는 3D 물체
var world_cam: Transform3D
var hud_hidden: Array = []
var tool_node: MeshInstance3D   # 손에 든 도구 (도끼, 낚싯대)
var tool_kind := ""
var w := {}                     # 게임마다 쓰는 상태
var cam_kick := 0.0             # 내려찍을 때 카메라가 움찔
var line_mesh: ImmediateMesh
var line_node: MeshInstance3D

var world_hidden: Array = []

# ---------- 나무하기: 타이밍 맞춰 도끼로 쩍! ----------

# ---------- 우물: 두레박을 당겨 물 길어 올리기 ----------

const WELL_TOP := 1.12
const WELL_WATER := 0.72

# ---------- 낚시 (3D): 연못 위 찌, 물고기 그림자, 튀어 오르는 물고기 ----------

# ---------- 화면 위 안내 (3D 게임은 배경 없이 막대·안내만) ----------

func draw_world_ui(ci: CanvasItem) -> void:
	var w2 := mg_overlay.size.x
	var h := mg_overlay.size.y
	if mg_type == "wood3d":
		var y := h * 0.8
		var bw := w2 * 0.8
		var x0 := w2 * 0.1
		d_box(ci, Vector2(w2 * 0.5, y), Vector2(bw + 16, 46), 0.0, Color(0.55, 0.38, 0.22), 4)
		d_box(ci, Vector2(w2 * 0.5, y), Vector2(bw, 30), 0.0, Color(0.95, 0.88, 0.7), 0)
		var zw := wood_zone() * bw
		d_box(ci, Vector2(w2 * 0.5, y), Vector2(zw, 30), 0.0, Color(0.45, 0.85, 0.4), 0)
		var mx := x0 + (wood_marker() * 0.5 + 0.5) * bw
		var inz := absf(wood_marker()) < wood_zone()
		d_box(ci, Vector2(mx, y), Vector2(14, 64), 0.0, Color(0.95, 0.35, 0.25) if not inz else Color(1, 0.95, 0.4), 3)
		ci.draw_string(font, Vector2(0, y - 46), tr("지금!") if inz else "", HORIZONTAL_ALIGNMENT_CENTER, w2, int(font_size * 0.9), Color(1, 1, 0.85))
	elif mg_type == "well3d":
		if w.get("state", "") == "pull":
			# 위로 쓸어 올리라는 화살표
			var x := w2 * 0.85
			var k := fmod(anim_t * 1.2, 1.0)
			for i in 3:
				var yy := h * (0.72 - 0.12 * i) - k * 30.0
				var a := 0.35 + 0.2 * i
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x, yy - 30), Vector2(x - 26, yy), Vector2(x + 26, yy)]), Color(1, 1, 1, a))
			var sway: float = w.get("sway", 0.0)
			var y2 := h * 0.8
			d_box(ci, Vector2(w2 * 0.35, y2), Vector2(w2 * 0.5, 22), 0.0, Color(0.3, 0.3, 0.3, 0.5), 0)
			d_box(ci, Vector2(w2 * 0.1 + w2 * 0.25 * minf(sway, 1.6) / 1.6, y2), Vector2(w2 * 0.5 * minf(sway, 1.6) / 1.6, 22), 0.0, Color(0.95, 0.4, 0.3) if sway > 0.5 else Color(0.5, 0.85, 0.5), 0)
			ci.draw_string(font, Vector2(w2 * 0.1, y2 - 18), tr("흔들림"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.6), Color(1, 1, 1))
	elif mg_type == "fish" and mg_step >= 2:
		draw_reel_meter(ci)
	elif mg_type == "circle":
		# 여기를 빙글빙글 돌려요
		var c := Vector2(w2 * 0.5, h * 0.6)
		var r := mg_r
		var n := 36
		for i in n:
			if i % 2 == 0:
				var a0 := TAU * i / n + anim_t * 0.6
				var a1 := TAU * (i + 1) / n + anim_t * 0.6
				ci.draw_line(c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r, Color(1, 1, 1, 0.55), 5, true)
		var ah := anim_t * 1.8
		var tipp := c + Vector2(cos(ah), sin(ah)) * r
		var tang := Vector2(-sin(ah), cos(ah))
		ci.draw_colored_polygon(PackedVector2Array([tipp + tang * 22, tipp - tang * 6 + (tipp - c).normalized() * 14, tipp - tang * 6 - (tipp - c).normalized() * 14]), Color(1, 0.95, 0.6, 0.8))
		if mg_warn_time > 0.0:
			ci.draw_arc(c, r, 0, TAU, 48, Color(1, 0.4, 0.3, 0.7), 8, true)
	elif mg_type == "follow":
		var ty := h * 0.78
		d_box(ci, Vector2(w2 * 0.5, ty), Vector2(w2 * 0.82, 18), 0.0, Color(0.68, 0.5, 0.3), 3)
		var in_sync := is_instance_valid(mg_b) and mg_b.modulate.r < 0.9
		if is_instance_valid(mg_a):
			var gx := node_center(mg_a).x
			d_box(ci, Vector2(gx, ty), Vector2(30, 66), 0.0, Color(0.55, 0.35, 0.18), 4)
			ci.draw_string(font, Vector2(gx - 26, ty - 44), tr("흥부") if w.get("scene", "") == "saw" else tr("첨지"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.5), Color(1, 1, 1))
		if mg_touch:
			d_box(ci, Vector2(mg_pos.x, ty), Vector2(30, 66), 0.0, Color(0.6, 0.95, 0.6) if in_sync else Color(0.98, 0.95, 0.85), 4)

# ---------- 나머지 미니게임도 마을 안 3D 장면으로 ----------
# 놀이 규칙(원 그리기, 박자 맞추기, 받기, 누르기, 모내기)은 그대로 두고, 보이는 것만 3D로 바꿔요.
# 누르기 게임은 보이지 않는 버튼이 3D 물체를 따라다녀서 물체를 누르면 돼요.
var ong_cracks: Array = []
var world_moved: Array = []    # [노드, 원래 위치, 원래 회전]

func world_move(n: Node3D, pos: Vector3, face: Vector3) -> void:
	world_moved.append([n, n.position, n.rotation])
	n.position = pos
	n.rotation.y = atan2(face.x - pos.x, face.z - pos.z)

func world_restore() -> void:
	for it in world_moved:
		var n: Node3D = it[0]
		if is_instance_valid(n):
			n.position = it[1]
			n.rotation = it[2]
			release_pose(body_of(n))
	world_moved = []

func fwd_of(from: Vector3, to: Vector3) -> Vector3:
	var d := to - from
	d.y = 0
	return d.normalized()

func blob_node(items: Array, mat: Material = null) -> Node3D:
	var n := Node3D.new()
	world_node(n)
	add_blobs(n, items, mat)
	return n

func cam_depth_of(target: Vector3, cam_pos: Vector3) -> float:
	return target.distance_to(cam_pos)

# 3D 물체를 화면 위치로 바꿔 보이지 않는 버튼을 거기 놓아요
func pin_button(b: Control, at: Vector3) -> void:
	var sp := cam.unproject_position(at)
	b.position = sp - b.size / 2.0

func scene_spawn_target() -> Vector3:
	match w["scene"]:
		"snake":
			var a := rng.randf_range(-1.0, 0.45)
			return Vector3(-15.08, 0.05, 0.6) + Vector3(sin(a) * 2.6, 0, cos(a) * 2.2)
		"kim":
			var pumps: Array = w["pumps"]
			return (pumps[rng.randi() % 3] as Vector3) + Vector3(rng.randf_range(-0.2, 0.2), 0.85, rng.randf_range(-0.15, 0.15))
		"sparrow":
			return FARM_C + Vector3(rng.randf_range(-3.6, 3.6), 0.6, rng.randf_range(-2.6, 2.6))
	return Vector3.ZERO

func scene_make_target(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	world_node(n)
	match w["scene"]:
		"snake":
			# 한 줄로 이어진 매끈한 몸 (매 프레임 등뼈를 따라 다시 지어요)
			var body := MeshInstance3D.new()
			body.material_override = kit_material()
			n.add_child(body)
			n.set_meta("body", body)
			n.set_meta("from", at)
			n.set_meta("seed", rng.randf() * TAU)
		"kim":
			# 둥근 나무 말뚝 (뾰족한 끝이 호박에 박혀 있어요)
			var stake := kit_instance(n, stake_mesh(), Vector3(0, 0.0, 0))
			stake.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15))
			n.set_meta("from", at)
		"sparrow":
			kit_instance(n, sparrow_mesh(), Vector3(0, 0.08, 0))
			n.rotation.y = rng.randf() * TAU
			n.scale = Vector3(1.6, 1.6, 1.6)
			n.set_meta("from", at)
	add_target_marker(n)
	pop3d(n, true)
	return n

# 눌러야 할 목표 표시: 바닥의 줄어드는 노란 고리(남은 시간)와 위에서 콕콕 가리키는 화살표
func add_target_marker(n: Node3D) -> void:
	if n.has_meta("ring"):
		for k in ["ring", "arrow"]:
			(n.get_meta(k) as Node3D).visible = true
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.31
	tm.rings = 32
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.85, 0.15)
	rmat.no_depth_test = true
	rmat.render_priority = 5
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	n.add_child(ring)
	var arrow := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.0
	cm.height = 0.36
	arrow.mesh = cm
	arrow.material_override = rmat
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow.top_level = true
	n.add_child(arrow)
	n.set_meta("ring", ring)
	n.set_meta("arrow", arrow)

func update_target_marker(n: Node3D, tip: Vector3, t: float) -> void:
	if not n.has_meta("ring"):
		return
	var ring: MeshInstance3D = n.get_meta("ring")
	var arrow: MeshInstance3D = n.get_meta("arrow")
	var ground := Vector3(tip.x, maxf(0.06, tip.y - 0.25), tip.z)
	ring.global_position = ground
	ring.scale = Vector3.ONE * lerpf(1.25, 0.45, t)
	(ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.15).lerp(Color(1.0, 0.35, 0.25), t)
	arrow.global_position = tip + Vector3(0, 0.55 + absf(sin(anim_t * 7.0)) * 0.18, 0)

func hide_target_marker(n: Node3D) -> void:
	for k in ["ring", "arrow"]:
		if n.has_meta(k):
			(n.get_meta(k) as Node3D).visible = false

func scene_target_update(n: Node3D, age: float, life: float) -> Vector3:
	var tip0 := scene_target_tip(n, age, life)
	update_target_marker(n, tip0, clampf(age / life, 0.0, 1.0))
	return tip0

func scene_target_tip(n: Node3D, age: float, life: float) -> Vector3:
	var t := clampf(age / life, 0.0, 1.0)
	var from: Vector3 = n.get_meta("from")
	match w["scene"]:
		"snake":
			# 기둥 밑까지 기어와서 둥지로 올라가요
			var base := Vector3(-15.05, 0.05, 0.45)
			var head: Vector3
			if t < 0.65:
				head = from.lerp(base, t / 0.65)
			else:
				head = base.lerp(Vector3(-15.05, 1.85, 0.35), (t - 0.65) / 0.35)
			var ground_back := (from - base) * Vector3(1, 0, 1)
			ground_back = ground_back.normalized() if ground_back.length() > 0.01 else Vector3(0, 0, 1)
			var climbed := maxf(head.y - base.y, 0.0)
			var gside := ground_back.cross(Vector3.UP).normalized()
			var sd: float = n.get_meta("seed", 0.0)
			# 등뼈: 주둥이 끝에서 꼬리 끝까지 0.9m. 땅에선 S자로 꿈틀, 기둥을 오를 땐 위는 기둥을 따라 곧게
			var spine := []
			for i in SNAKE_RINGS:
				var d := SNAKE_LEN * float(i) / float(SNAKE_RINGS - 1)
				var p: Vector3
				var wig := sin(anim_t * 9.0 + sd - d * 9.0) * 0.09 * clampf(d / 0.2, 0.0, 1.0)
				if d < climbed:
					p = Vector3(head.x, head.y - d, head.z) + Vector3(1, 0, 0) * wig * 0.35
				else:
					var g := d - climbed
					var start := head if climbed <= 0.0 else base
					p = start + ground_back * g + gside * wig
				spine.append(p - n.global_position + Vector3(0, 0.06, 0))
			n.get_meta("body").mesh = snake_mesh(spine, sd)
			return head + Vector3(0, 0.1, 0)
		"kim":
			n.position = from + Vector3(0, -t * 0.35, 0)
			return n.position + Vector3(0, 0.25, 0)
		"sparrow":
			n.position = from + Vector3(0, absf(sin(anim_t * 9.0 + from.x)) * 0.08, 0)
			n.rotation.x = -0.6 * maxf(0.0, sin(anim_t * (8.0 + t * 10.0) + from.z))
			return n.position + Vector3(0, 0.15, 0)
	return n.position

func scene_target_hit(n: Node3D) -> void:
	var at := n.global_position
	hide_target_marker(n)
	shake(7)
	hit_stop(0.04)
	cam_kick = 0.15
	w["swing"] = 1.0
	match w["scene"]:
		"snake":
			sfx("crack", 1.4)
			burst3d(at + Vector3(0, 0.2, 0), Color(0.6, 0.75, 0.35), 12)
			float_text(tr("퍽!"), cam.unproject_position(at), Color(1, 0.95, 0.7), 1.3)
		"kim":
			sfx("pop", 0.8)
			chips3d(at)
			float_text(tr("쏙!"), cam.unproject_position(at), Color(1, 0.95, 0.7), 1.3)
		"sparrow":
			sfx("chirp", rng.randf_range(0.9, 1.2))
			burst3d(at + Vector3(0, 0.2, 0), Color(0.75, 0.55, 0.35), 10)
			float_text(tr("훠이!"), cam.unproject_position(at), Color(1, 0.95, 0.7), 1.2)
	# 날아가 버리기
	var away := Vector3(rng.randf_range(-1.5, 1.5), 2.5, rng.randf_range(-1.5, 1.5))
	var tw := n.create_tween()
	tw.tween_property(n, "position", n.position + away, 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(n, "rotation", n.rotation + Vector3(rng.randf_range(-6, 6), 6.0, 0), 0.45)
	tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.15)
	tw.tween_callback(n.queue_free)

func scene_target_miss(n: Node3D) -> void:
	var at := n.global_position
	hide_target_marker(n)
	match w["scene"]:
		"snake":
			burst3d(Vector3(-15.08, 2.0, 0.3), Color(0.3, 0.3, 0.4), 10)
			float_text(tr("둥지가 위험해요!"), cam.unproject_position(at), Color(1, 0.55, 0.45), 1.0)
		"kim":
			float_text(tr("말뚝이 깊이 박혔어요!"), cam.unproject_position(at), Color(1, 0.55, 0.45), 1.0)
		"sparrow":
			float_text(tr("벼를 쪼아 먹었어요!"), cam.unproject_position(at), Color(1, 0.55, 0.45), 1.0)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
	tw.tween_callback(n.queue_free)

func scene_update(delta: float) -> void:
	if not w.has("scene"):
		return
	var scene: String = w["scene"]
	w["swing"] = maxf(0.0, float(w.get("swing", 0.0)) - delta * 4.0)
	if is_tap_scene(scene):
		tap_scene_update()
		return
	if is_catch_scene(scene):
		catch_scene_update()
		return
	match scene:
		"heal":
			var bird: Node3D = w["bird"]
			var threads: Array = w["threads"]
			var want := int(overall_progress() * 9.0)
			while threads.size() < want:
				var k := threads.size()
				var tor := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.02
				tm.outer_radius = 0.034
				tor.mesh = tm
				tor.material_override = make_color(Color(1, 1, 0.97))
				tor.position = Vector3(0.07, 0.035, 0.0).lerp(Vector3(0.13, 0.0, 0.11), k / 8.0)
				tor.rotation = Vector3(0.6, 0.5, 0)
				bird.add_child(tor)
				threads.append(tor)
				sfx("tick", 1.0 + k * 0.05)
			var ouch := mg_warn_time > 0.0
			bird.position.y = (w["bird"] as Node3D).position.y
			bird.rotation.z = sin(anim_t * 40.0) * 0.08 if ouch else 0.0
			var flap := sin(anim_t * (30.0 if ouch else 3.0)) * (0.5 if ouch else 0.05)
			(w["wings"][0] as Node3D).rotation.z = flap
			(w["wings"][1] as Node3D).rotation.z = -flap
		"straw":
			var sole: Node3D = w["sole"]
			sole.scale = Vector3(1, 1, maxf(0.05, mg_progress))
			sole.position.z = -0.2 * (1.0 - mg_progress)
			(w["twist"] as Node3D).rotation.z = mg_last_angle * 2.0
		"ong":
			var patch: Node3D = w["patch"]
			var s := 0.05 + mg_progress * 0.95
			patch.scale = Vector3(s, s, 1)
			for c in w["crack_on"]:
				(c as Node3D).visible = mg_progress < 0.85
			var tr: Node3D = w["trowel"]
			var jc: Vector3 = w["jar_c"]
			tr.global_position = jc + Vector3(cos(mg_last_angle) * 0.2, -sin(mg_last_angle) * 0.2, 0.06)
			# 흙손은 날을 독 겉면에 납작하게 댄 채 둘레를 따라 미끄러지고, 문지르듯 살짝만 기울어요 (빙글빙글 돌지 않게)
			tr.rotation = Vector3(PI / 2.0 - 0.15, 0.0, 0.3 * sin(mg_last_angle * 2.0))
			if mg_warn_time > 0.0:
				tr.position += Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02), 0)
		"saw", "ditch":
			var wsz := mg_overlay.size.x
			var guide := 0.0
			if is_instance_valid(mg_a):
				guide = ((mg_a.position.x + mg_a.size.x / 2.0) - wsz * 0.5) / (wsz * 0.33)
			w["guide"] = guide
			var in_sync := is_instance_valid(mg_b) and mg_b.modulate.r < 0.9
			var dir_now := signf(cos(mg_phase))
			if dir_now != float(w.get("dir_last", 1.0)):
				w["dir_last"] = dir_now
				if in_sync:
					w["swing"] = 1.0
					if scene == "saw":
						var gp: Vector3 = w["gp"]
						burst3d(gp + Vector3(0, float(w["rad"]) * 2.0 - mg_progress * float(w["rad"]) * 0.7, 0.3), Color(0.95, 0.92, 0.8), 10)
						cam_kick = 0.08
					else:
						var dig: Vector3 = w["dig"]
						burst3d(dig + Vector3(0, 0.1, 0), Color(0.45, 0.33, 0.22), 10)
						cam_kick = 0.1
						if has_method("ditch_toss"):
							call("ditch_toss")
			if scene == "saw":
				var gp: Vector3 = w["gp"]
				var rad: float = w["rad"]
				(w["saw"] as Node3D).position = gp + Vector3(guide * 0.45, rad * 2.0 + 0.1 - mg_progress * rad * 0.45, 0)
				var cut: MeshInstance3D = w["cut"]
				cut.position = gp + Vector3(0, rad * 2.0 - mg_progress * rad * 0.35, 0)
				cut.scale = Vector3(rad * 0.9, maxf(0.02, mg_progress * rad * 0.7), 1)
				if npcs.has("heungbu"):
					# 흥부: 두 손으로 톱 손잡이를 잡고 밀고 당겨요 (톱이 내 쪽으로 오면 팔을 뻗고, 흥부 쪽으로 오면 팔꿈치를 굽혀 끌어당기며 몸을 뒤로)
					var hb: Node3D = npcs["heungbu"]
					var hbody := body_of(hb)
					if hbody != null:
						var reach := clampf(guide, -1.0, 1.0)
						var lift := clampf((rad * 2.0 + 0.1 - 1.2) * 0.6, -0.3, 1.0)
						var arm := Vector3(-1.15 - lift - 0.25 * reach, 0.32, -0.75 + 0.5 * reach)
						pose_other(hbody, arm + Vector3(0.05, 0, 0), arm, 0.12 + 0.12 * reach, [-0.35 - 0.15 * reach, 0.5, -0.15 + 0.1 * reach, 0.35])
					else:
						for ch in hb.get_children():
							if ch is Node3D and (ch as Node3D).has_meta("blink_at"):
								pose_person(ch, guide, 0.0)
			else:
				var pile: Node3D = w["pile"]
				var s2 := 0.2 + mg_progress * 0.9
				pile.scale = Vector3(s2, s2, s2)
				# 도랑이 점점 깊게 파이고, 막아 둔 흙이 낮아지고, 끝 무렵 물이 흘러 들어와요
				if w.has("trench_mi") and absf(mg_progress - float(w["trench_d"])) > 0.04:
					w["trench_d"] = mg_progress
					(w["trench_mi"] as MeshInstance3D).mesh = call("ditch_trench_mesh", mg_progress)
				if w.has("plug"):
					(w["plug"] as Node3D).scale = Vector3(1, maxf(0.04, 1.0 - mg_progress * 1.15), 1)

				if npcs.has("park"):
					var pk: Node3D = npcs["park"]
					for c2 in pk.get_children():
						if c2 is Node3D and (c2 as Node3D).has_meta("blink_at"):
							pose_person(c2, -guide, 0.0)
		"plant":
			var marks: Array = w["marks"]
			var row := mini(mg_count / 4, 2)
			for k in 4:
				(marks[k] as Node3D).global_position = plant_world_pos(row, k) + Vector3(0, 0.05, 0)
				(marks[k] as Node3D).scale = Vector3.ONE * (1.6 if k == mg_count % 4 and mg_count < 12 else 1.0)
			var rope: Node3D = w["rope"]
			rope.global_position = plant_world_pos(row, 1) .lerp(plant_world_pos(row, 2), 0.5) + Vector3(0, 0.05, 0)
			var planted: Array = w["planted"]
			while planted.size() < mg_items.size():
				var it: Array = mg_items[planted.size()]
				# 손이 있던 자리 그대로 심어요: 화면 칸 어긋남(픽셀)을 못줄 간격 비율로 바꿔요 (큰 화면에서도 같은 자리)
				var sc_i := 1.0 - int(it[0]) * 0.12
				var du := float(it[2]) / maxf(1.0, mg_overlay.size.x * 0.2 * sc_i)
				var p := plant_world_pos(it[0], it[1]).lerp(plant_world_pos(it[0], int(it[1]) + 1), du) + Vector3(0, 0.02, 0)
				var sd := MeshInstance3D.new()
				sd.mesh = rice_mesh(0, planted.size() % 3)
				sd.material_override = kit_material()
				sd.rotation.y = planted.size() * 1.7
				world_node(sd)
				sd.global_position = p
				pop3d(sd, true)
				splash3d(p)
				planted.append(sd)
			if mg_count < 12:
				var wsz := mg_overlay.size.x
				var sc := 1.0 - row * 0.12
				var u := (plant_cursor_x() - wsz * 0.5) / (wsz * 0.2 * sc) + 1.5
				var bundle: Node3D = w["bundle"]
				var a0 := plant_world_pos(row, 0)
				var a1 := plant_world_pos(row, 3)
				bundle.global_position = a0.lerp(a1, u / 3.0) + Vector3(0, 0.45, 0)
				var target := plant_slot(row, mg_count % 4)
				var near := absf(plant_cursor_x() - target.x) < wsz * 0.05
				bundle.scale = Vector3.ONE * (1.25 if near else 1.0)
				var ring: MeshInstance3D = w["ring"]
				ring.visible = true
				ring.global_position = plant_world_pos(row, mg_count % 4) + Vector3(0, 0.06, 0)
				var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.1
				ring.scale = Vector3.ONE * (1.35 if near else pulse)
				(ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.95, 0.4) if near else Color(1.0, 0.8, 0.1)
			elif w.has("ring"):
				(w["ring"] as Node3D).visible = false

# 눌러서 쫓는 미니게임(구렁이, 말뚝, 참새 ...): 화면의 버튼마다 3D 목표를 하나씩 붙여요
func is_tap_scene(scene: String) -> bool:
	return scene in ["snake", "kim", "sparrow"]

func tap_scene_update() -> void:
	var scene: String = w["scene"]
	var life: float = mg_cfg.get("life", 1.5)
	var seen: Dictionary = w["seen"]
	var alive := {}
	for it in mg_items:
		var b: Control = it[0]
		if not is_instance_valid(b):
			continue
		var key := b.get_instance_id()
		alive[key] = true
		if not seen.has(key):
			seen[key] = scene_make_target(scene_spawn_target())
		var tip := scene_target_update(seen[key], float(it[1]), life)
		pin_button(b, tip)
	for key in seen.keys():
		if not alive.has(key):
			var n: Node3D = seen[key]
			if is_instance_valid(n):
				if mg_count > int(w["count0"]):
					scene_target_hit(n)
				else:
					scene_target_miss(n)
			seen.erase(key)
	w["count0"] = mg_count

# 받는 미니게임(밥풀 ...): 떨어지는 것들을 3D로 보여 주고 주인공이 손가락을 따라가요
func is_catch_scene(scene: String) -> bool:
	return scene == "rice"

# 떨어지는 물건 모양 (장마다 바꿀 수 있어요)
func catch_item_node(bad: bool) -> Node3D:
	var n := Node3D.new()
	world_node(n)
	if bad:
		kit_instance(n, paddle_mesh(), Vector3(0, 0.08, 0)).scale = Vector3.ONE * 1.25
	else:
		var mi := kit_instance(n, rice_clump_mesh(rng.randi() % 4))
		mi.scale = Vector3.ONE * 2.3
		mi.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
	return n

func catch_scene_update() -> void:
	var h := mg_overlay.size.y
	var depth: float = w["depth"]
	var items: Dictionary = w["items"]
	var alive := {}
	for it in mg_items:
		var node: Control = it[0]
		if not is_instance_valid(node):
			continue
		var key := node.get_instance_id()
		alive[key] = true
		if not items.has(key):
			items[key] = catch_item_node(it[1])
		var sp := node.position + node.size / 2.0
		var n2: Node3D = items[key]
		n2.global_position = cam.project_position(sp, depth)
		n2.rotation.z += 0.08 if it[1] else 0.02
	for key in items.keys():
		if not alive.has(key):
			var n3: Node3D = items[key]
			if is_instance_valid(n3):
				var p3 := n3.global_position
				if absf(cam.unproject_position(p3).y - h * 0.78) < h * 0.08:
					burst3d(p3, Color(1, 1, 0.95) if mg_lives == int(w["lives0"]) else Color(1, 0.5, 0.4), 8)
					if mg_lives < int(w["lives0"]):
						cam_kick = 0.25
						hit_stop(0.05)
				n3.queue_free()
			items.erase(key)
	w["lives0"] = mg_lives
	var bowl: Node3D = w["bowl"]
	# 손가락 아래 땅으로 주인공이 옮겨 가고, 바가지는 머리 위에
	var feet_y := cam.unproject_position(player.position).y
	var ro := cam.project_ray_origin(Vector2(mg_pos.x, feet_y))
	var rd := cam.project_ray_normal(Vector2(mg_pos.x, feet_y))
	if absf(rd.y) > 0.01:
		var gy: float = w.get("ground_y", 0.0)
		var gpt := ro + rd * ((gy - ro.y) / rd.y)
		var lim: Vector3 = w["center"]
		gpt.x = clampf(gpt.x, lim.x - 2.4, lim.x + 2.4)
		player.position = player.position.lerp(Vector3(gpt.x, player.position.y, lim.z), 0.35)
	bowl.global_position = player.position + Vector3(0, 2.2, 0.15)
	mg_cfg["basket_px"] = cam.unproject_position(bowl.global_position).y
	mg_cfg["spawn_px"] = maxf(h * 0.12, float(mg_cfg["basket_px"]) - h * 0.38)

func scene_pose() -> bool:
	if not w.has("scene"):
		return false
	var sw: float = w.get("swing", 0.0)
	match w["scene"]:
		"heal", "straw":
			var mov := sin(mg_last_angle) * 0.15
			pose_custom(Vector3(-0.95 + mov, 0.35, -1.0), Vector3(-0.95 - mov, 0.35, -1.0), 0.35, 0.55)
		"lift":
			# 용두레 손잡이를 두 손으로 잡고 눌렀다 당겼다
			var lk: float = w.get("lift_k", 0.0)
			var arm := Vector3(lerpf(-1.0, -1.35, lk), 0.32, lerpf(-0.35, -0.6, lk))
			pose_custom(arm, arm, lerpf(0.12, 0.38, lk), lerpf(0.12, 0.3, lk))
		"ong":
			pose_custom(Vector3(-0.4, 0.45, -0.3), Vector3(-1.25 + sin(mg_last_angle) * 0.25, 0.35 + cos(mg_last_angle) * 0.2, -0.6), 0.18, 0.25)
		"saw":
			var g: float = w.get("guide", 0.0)
			var arm := Vector3(-1.15 - g * 0.35, 0.3, -0.7 + g * 0.3)
			pose_custom(arm, arm, 0.18 + g * 0.08, 0.2)
		"ditch":
			var g2: float = w.get("guide", 0.0)
			var arm2 := Vector3(-0.8 - g2 * 0.5, 0.25, -0.6)
			pose_custom(arm2, arm2, 0.3 + absf(g2) * 0.15, 0.3)
			var fwd := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
			place_tool((fwd * 0.6 + Vector3(0, -0.8 + g2 * 0.4, 0)).normalized())
		"snake", "kim", "sparrow", "gam":
			var arm3 := Vector3(lerpf(-2.4, -0.9, sw), 0.25, lerpf(-0.6, -0.1, sw))
			pose_custom(Vector3(-0.3, 0.45, -0.3), arm3, lerpf(-0.05, 0.2, sw), 0.15)
			if tool_node != null:
				var sh := bone_world("armR")
				place_tool((bone_world("handR") - sh).normalized())
		"rice":
			pose_custom(Vector3(-2.7, 0.15, -0.5), Vector3(-2.7, 0.15, -0.5), -0.05, 0.1)
		"plant":
			pose_custom(Vector3(-0.9, 0.3, -0.5), Vector3(-1.3, 0.25, -0.4), 0.6, 0.45)
		_:
			return false
	return true

# ---------- 남쪽 들판: 연못 낚시터와 최 영감네 논 ----------

# 물고기 표 (docs/collect_plan.md). 순서는 바꾸지 말고 끝에 이어 붙여요(저장은 id 로 해요).
# place: 잡는 곳, rare: 0 흔함 1 보통 2 드묾 3 아주 드묾, wx: 날씨에 따라 나오는 정도(배), hint: 도감에 보이는 곳·때
var FISH := [
	{"id": "pirami", "place": "ch1_pond", "rare": 0, "name": tr("피라미"), "hint": tr("남쪽 연못"), "pay": 3, "w": 30, "hard": 0.1, "col": Color(0.78, 0.84, 0.9), "len": 0.85, "thin": 0.34},
	{"id": "bungeo", "place": "ch1_pond", "rare": 0, "name": tr("붕어"), "hint": tr("남쪽 연못"), "pay": 4, "w": 28, "hard": 0.25, "col": Color(0.72, 0.64, 0.42), "len": 1.0, "thin": 0.48},
	{"id": "mikkuraji", "place": "ch1_pond", "rare": 1, "name": tr("미꾸라지"), "hint": tr("남쪽 연못 · 비 오는 날"), "wx": {"rain": 2.0}, "pay": 6, "w": 16, "hard": 0.5, "col": Color(0.58, 0.5, 0.32), "len": 1.5, "thin": 0.2},
	{"id": "ingeo", "place": "ch1_pond", "rare": 1, "name": tr("잉어"), "hint": tr("남쪽 연못 · 구름 낀 날"), "wx": {"cloudy": 2.0}, "pay": 8, "w": 14, "hard": 0.45, "col": Color(0.92, 0.58, 0.3), "len": 1.2, "thin": 0.44},
	{"id": "megi", "place": "ch1_pond", "rare": 2, "name": tr("메기"), "hint": tr("남쪽 연못 · 비 오는 날"), "wx": {"rain": 2.0}, "pay": 12, "w": 9, "hard": 0.7, "col": Color(0.38, 0.38, 0.34), "len": 1.35, "thin": 0.36},
	{"id": "gold_ingeo", "place": "ch1_pond", "rare": 3, "name": tr("금빛 잉어"), "hint": tr("남쪽 연못 · 맑은 날"), "wx": {"clear": 1.5}, "pay": 30, "w": 3, "hard": 0.9, "col": Color(1.0, 0.8, 0.22), "len": 1.2, "thin": 0.44},
	{"id": "beodeulchi", "place": "ch1_creek", "rare": 0, "name": tr("버들치"), "hint": tr("개울 여울 · 맑은 날"), "wx": {"clear": 1.5}, "pay": 3, "w": 30, "hard": 0.15, "col": Color(0.66, 0.66, 0.52), "len": 0.85, "thin": 0.3},
	{"id": "galgyeoni", "place": "ch1_creek", "rare": 1, "name": tr("갈겨니"), "hint": tr("개울 여울"), "pay": 5, "w": 20, "hard": 0.35, "col": Color(0.74, 0.8, 0.86), "len": 0.95, "thin": 0.32, "fin": Color(0.9, 0.45, 0.3)},
	{"id": "kkeokji", "place": "ch1_creek", "rare": 2, "name": tr("꺽지"), "hint": tr("개울 여울 · 구름, 비"), "wx": {"cloudy": 2.0, "rain": 2.0}, "pay": 10, "w": 9, "hard": 0.6, "col": Color(0.5, 0.46, 0.32), "len": 1.0, "thin": 0.44, "spots": Color(0.3, 0.28, 0.2)},
	{"id": "swiri", "place": "ch1_creek", "rare": 3, "name": tr("쉬리"), "hint": tr("개울 여울 · 맑은 날"), "wx": {"clear": 2.0}, "pay": 20, "w": 4, "hard": 0.8, "col": Color(0.85, 0.82, 0.7), "len": 1.05, "thin": 0.28, "stripe": Color(0.25, 0.3, 0.6)},
	{"id": "dongjagae", "place": "ch2_pool", "rare": 0, "name": tr("동자개"), "hint": tr("바위 웅덩이"), "pay": 4, "w": 30, "hard": 0.3, "col": Color(0.78, 0.62, 0.28), "len": 1.0, "thin": 0.32, "spots": Color(0.4, 0.3, 0.15)},
	{"id": "gajae", "place": "ch2_pool", "rare": 1, "name": tr("가재"), "hint": tr("웅덩이 가 돌 밑"), "pay": 6, "w": 0, "hard": 0.3, "col": Color(0.62, 0.36, 0.24), "len": 0.85, "thin": 0.28},
	{"id": "yeolmogeo", "place": "ch2_pool", "rare": 2, "name": tr("열목어"), "hint": tr("바위 웅덩이 · 안개"), "wx": {"mist": 2.5}, "pay": 14, "w": 10, "hard": 0.6, "col": Color(0.62, 0.56, 0.5), "len": 1.2, "thin": 0.34, "spots": Color(0.32, 0.24, 0.24)},
	{"id": "sancheoneo", "place": "ch2_pool", "rare": 3, "name": tr("산천어"), "hint": tr("바위 웅덩이 · 맑은 날"), "wx": {"clear": 2.0}, "pay": 22, "w": 4, "hard": 0.8, "col": Color(0.6, 0.66, 0.74), "len": 1.1, "thin": 0.34, "fin": Color(0.88, 0.45, 0.45), "spots": Color(0.32, 0.36, 0.52)},
	{"id": "mangdungeo", "place": "ch3_rock", "rare": 0, "name": tr("망둥어"), "hint": tr("갯바위"), "pay": 3, "w": 30, "hard": 0.15, "col": Color(0.66, 0.58, 0.44), "len": 1.0, "thin": 0.3, "spots": Color(0.42, 0.36, 0.26)},
	{"id": "noraemi", "place": "ch3_rock", "rare": 1, "name": tr("노래미"), "hint": tr("갯바위 · 구름 낀 날"), "wx": {"cloudy": 2.0}, "pay": 6, "w": 18, "hard": 0.4, "col": Color(0.58, 0.46, 0.3), "len": 1.05, "thin": 0.34, "spots": Color(0.35, 0.26, 0.16)},
	{"id": "ureok", "place": "ch3_rock", "rare": 1, "name": tr("우럭"), "hint": tr("갯바위"), "pay": 8, "w": 14, "hard": 0.5, "col": Color(0.36, 0.34, 0.32), "len": 1.1, "thin": 0.46},
	{"id": "gamseongdom", "place": "ch3_rock", "rare": 2, "name": tr("감성돔"), "hint": tr("갯바위 · 비 오는 날"), "wx": {"rain": 2.0}, "pay": 15, "w": 8, "hard": 0.7, "col": Color(0.58, 0.62, 0.68), "len": 1.1, "thin": 0.5},
	{"id": "doldom", "place": "ch3_rock", "rare": 3, "name": tr("돌돔"), "hint": tr("갯바위 · 맑은 날"), "wx": {"clear": 2.0}, "pay": 30, "w": 3, "hard": 0.9, "col": Color(0.86, 0.86, 0.8), "len": 1.05, "thin": 0.5, "bars": Color(0.15, 0.15, 0.18)},
	{"id": "songsari", "place": "home_pond", "rare": 0, "name": tr("송사리"), "hint": tr("이야기골 연못"), "pay": 2, "w": 30, "hard": 0.1, "col": Color(0.72, 0.74, 0.62), "len": 0.7, "thin": 0.26},
	{"id": "gaksi", "place": "home_pond", "rare": 1, "name": tr("각시붕어"), "hint": tr("이야기골 연못 · 맑은 날"), "wx": {"clear": 1.8}, "pay": 5, "w": 16, "hard": 0.3, "col": Color(0.78, 0.66, 0.6), "len": 0.85, "thin": 0.42, "fin": Color(0.95, 0.45, 0.4)},
	{"id": "napjaru", "place": "home_pond", "rare": 2, "name": tr("납자루"), "hint": tr("이야기골 연못 · 구름 낀 날"), "wx": {"cloudy": 2.0}, "pay": 9, "w": 8, "hard": 0.5, "col": Color(0.6, 0.66, 0.72), "len": 0.95, "thin": 0.4, "stripe": Color(0.3, 0.45, 0.65)},
	{"id": "moon_ingeo", "place": "home_pond", "rare": 3, "name": tr("달빛 잉어"), "hint": tr("이야기골 연못 · 밤에만"), "night_only": true, "pay": 25, "w": 6, "hard": 0.7, "col": Color(0.92, 0.94, 1.0), "len": 1.2, "thin": 0.44},
	{"id": "juldom", "place": "ch3_sea", "rare": 1, "name": tr("줄돔"), "hint": tr("바닷속 산호 숲"), "pay": 0, "w": 0, "hard": 0.3, "col": Color(0.98, 0.85, 0.3), "len": 1.0, "thin": 0.4, "tex": "sea_fish0"},
	{"id": "jwichi", "place": "ch3_sea", "rare": 1, "name": tr("쥐치"), "hint": tr("바닷속 해초 숲"), "pay": 0, "w": 0, "hard": 0.3, "col": Color(0.45, 0.72, 0.98), "len": 1.0, "thin": 0.4, "tex": "sea_fish1"},
	{"id": "bollak", "place": "ch3_sea", "rare": 2, "name": tr("볼락"), "hint": tr("바닷속 골짜기"), "pay": 0, "w": 0, "hard": 0.3, "col": Color(0.9, 0.45, 0.38), "len": 1.0, "thin": 0.4, "tex": "sea_fish2"},
	{"id": "deungbul", "place": "ch3_sea", "rare": 3, "name": tr("등불고기"), "hint": tr("깊은 골짜기"), "pay": 0, "w": 0, "hard": 0.3, "col": Color(0.55, 1.0, 0.9), "len": 1.0, "thin": 0.4, "tex": "sea_fish3"},
]
# 물고기 잡는 곳 (도감 마을 칸과 보상)
const FISH_PLACES_KO := {"ch1_pond": "남쪽 연못", "ch1_creek": "개울 여울", "ch2_pool": "바위 웅덩이", "ch3_rock": "갯바위", "ch3_sea": "바닷속", "home_pond": "이야기골 연못"}
var FISH_PLACES: Dictionary = trd(FISH_PLACES_KO)
var fish_caught: Array = zeros(FISH.size())
var fish_place := "ch1_pond"

func zeros(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(0)
	return a

func fish_index(id: String) -> int:
	for i in FISH.size():
		if FISH[i]["id"] == id:
			return i
	return -1

# 한 곳(또는 한 마을: "ch1")의 물고기 번호들
func fish_in(where: String) -> Array:
	var out := []
	for i in FISH.size():
		var pl: String = FISH[i]["place"]
		if pl == where or pl.begins_with(where + "_"):
			out.append(i)
	return out

func fish_found_in(where: String) -> int:
	var n := 0
	for i in fish_in(where):
		if int(fish_caught[i]) > 0:
			n += 1
	return n

var fish_kind := 0
var pond_deco: Array = []
var fisher_met := false
var fish_reward := false
const POND_C := Vector3(-22, 0, 31)
const FARM_C := Vector3(25, 0, 31)
const FARM_GROW := 45.0
var farm_state := -1      # -1 부탁 전, 0 빈 논, 1 자라는 중, 2 참새 떼, 3 다시 자라는 중, 4 다 익음
var farm_timer := 0.0
var farm_perfect := true
var harvests := 0
var farm_stages: Array = []   # [어린 모, 푸른 벼, 누런 벼]
var sparrows: Array = []      # [노드, 처음 위치]

func flat_ellipse(c: Vector3, rx: float, rz: float, y: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.04
	cm.radial_segments = 40
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.scale = Vector3(rx, 1, rz)
	mi.position = c + Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ---------- 마을 꾸미기 (돌담, 감나무, 장독대, 텃밭, 꽃, 징검돌, 시냇가) ----------

# 둥근 덩어리 여러 개를 한 번에 그려요. items 한 칸: [위치, 크기(가로,높이,세로), 색]
var rock_meshes: Array = []

func load_rocks() -> void:
	if not ResourceLoader.exists("res://models/rocks.glb"):
		return
	var root: Node = (load("res://models/rocks.glb") as PackedScene).instantiate()
	var found := root.find_children("Rock*", "MeshInstance3D", true, false)
	found.sort_custom(func(x, y): return String(x.name) < String(y.name))
	for node in found:
		rock_meshes.append((node as MeshInstance3D).mesh)
	root.free()

# 돌은 블렌더로 만든 울퉁불퉁한 돌 모양 네 가지를 번갈아 써요
func add_rocks(parent: Node3D, items: Array, mat_in: Material) -> MultiMeshInstance3D:
	var first: MultiMeshInstance3D = null
	for k in rock_meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = rock_meshes[k]
		var mine := []
		for i in items.size():
			if i % rock_meshes.size() == k:
				mine.append(items[i])
		if mine.is_empty():
			continue
		mm.instance_count = mine.size()
		for i in mine.size():
			var sc: Vector3 = mine[i][1]
			var yaw := (PI if i % 2 == 1 else 0.0) + sin(i * 2.7 + k) * 0.25
			var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(sc * 1.08)
			if mine[i].size() > 3:
				var rd: Vector3 = mine[i][3]
				basis = Basis.from_euler(Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))) * basis
			mm.set_instance_transform(i, Transform3D(basis, mine[i][0]))
			mm.set_instance_color(i, mine[i][2])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat_in
		parent.add_child(mi)
		if first == null:
			first = mi
	return first

func add_blobs(parent: Node3D, items: Array, mat_in: Material = null, flat: bool = false) -> MultiMeshInstance3D:
	if items.is_empty():
		return null
	if mat_in != null and mat_in == stone_blob_mat and not flat and rock_meshes.size() > 0:
		return add_rocks(parent, items, mat_in)
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 0.25 if flat else 1.0
	sph.radial_segments = 12
	sph.rings = 6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sph
	mm.instance_count = items.size()
	for i in items.size():
		var sc: Vector3 = items[i][1]
		if flat:
			sc.y /= 0.25
		var basis := Basis.from_scale(sc)
		if items[i].size() > 3:
			var rd: Vector3 = items[i][3]
			basis = Basis.from_euler(Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))) * basis
		mm.set_instance_transform(i, Transform3D(basis, items[i][0]))
		mm.set_instance_color(i, items[i][2])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat if mat_in == null else mat_in
	parent.add_child(mi)
	return mi

func stone_color(r: RandomNumberGenerator) -> Color:
	var v := r.randf()
	return Color(0.56 + 0.14 * v, 0.55 + 0.12 * v, 0.53 + 0.1 * v)

# 둥근 돌을 쌓은 낮은 돌담. 점프하면 넘을 수 있어요
func make_stone_wall(a: Vector2, b: Vector2, r: RandomNumberGenerator) -> void:
	var d := b - a
	var length := d.length()
	var root := StaticBody3D.new()
	root.position = Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0)
	root.rotation.y = atan2(-d.y, d.x)
	add_child(root)
	# 블렌더로 만든 돌담 한 칸(2m)을 이어 붙여요. 흥부네 쪽은 짚, 놀부네 쪽은 기와를 얹어요
	var file := "wall_tile" if (a.x + b.x) / 2.0 > 0.0 else "wall_straw"
	if ResourceLoader.exists("res://models/%s.glb" % file):
		var n := maxi(1, int(round(length / 2.0)))
		var seg := length / n
		var roof_c := Color(0.28, 0.3, 0.36) if file == "wall_tile" else Color(0.8, 0.66, 0.3)
		for i in n:
			var holder := Node3D.new()
			holder.position = Vector3(-length / 2.0 + (i + 0.5) * seg, 0, 0)
			root.add_child(holder)
			make_choga_from_model(holder, Vector3(seg, 1, 1), Color(0.92, 0.9, 0.86), roof_c, file, Vector3(2.0, 1, 1))
		var mcol := CollisionShape3D.new()
		var mshape := BoxShape3D.new()
		mshape.size = Vector3(length + 0.1, 1.3, 0.66)
		mcol.shape = mshape
		mcol.position.y = 0.65
		root.add_child(mcol)
		return
	var items := []
	var n := int(ceil(length / 0.62))
	var step := length / n
	for i in n:
		var x := -length / 2.0 + (i + 0.5) * step
		items.append([Vector3(x, 0.26, r.randf_range(-0.06, 0.06)), Vector3(step * 1.15, 0.52, 0.64), stone_color(r)])
		if i < n - 1:
			items.append([Vector3(x + step * 0.5, 0.74, r.randf_range(-0.05, 0.05)), Vector3(step * 1.1, 0.46, 0.58), stone_color(r)])
		items.append([Vector3(x, 1.06, r.randf_range(-0.04, 0.04)), Vector3(step * 0.95, 0.3, 0.5), stone_color(r)])
	add_blobs(root, items, stone_blob_mat)
	for e in [-1.0, 1.0]:
		add_mbox(root, dark_wood_mat, Vector3(0.3, 1.3, 0.3), Vector3(e * length / 2.0, 0.65, 0))
		add_mbox(root, stone_mat, Vector3(0.44, 0.16, 0.44), Vector3(e * length / 2.0, 1.38, 0))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length + 0.3, 1.2, 0.7)
	col.shape = shape
	col.position.y = 0.6
	root.add_child(col)

func make_jar(root: StaticBody3D, pos: Vector3, s: float, c: Color) -> void:
	if place_prop(root, "prop_jar", pos, s * 0.97, c, randf() * TAU):
		var jcol := CollisionShape3D.new()
		var jshape := BoxShape3D.new()
		jshape.size = Vector3(0.9 * s, 1.1 * s, 0.9 * s)
		jcol.shape = jshape
		jcol.position = pos + Vector3(0, 0.55 * s, 0)
		root.add_child(jcol)
		return
	var belly := add_ball(root, c, 0.5 * s, pos + Vector3(0, 0.5 * s, 0))
	belly.material_override = glossy_mat(c)
	belly.scale = Vector3(1.0, 1.08, 1.0)
	var neck := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.2 * s
	cy.bottom_radius = 0.3 * s
	cy.height = 0.28 * s
	neck.mesh = cy
	neck.material_override = glossy_mat(c.darkened(0.1))
	neck.position = pos + Vector3(0, 1.0 * s, 0)
	root.add_child(neck)
	add_disc(root, c.darkened(0.3), 0.3 * s, 0.07 * s, 0.3 * s, pos + Vector3(0, 1.17 * s, 0)).material_override = glossy_mat(c.darkened(0.25))
	add_ball(root, c.darkened(0.3), 0.07 * s, pos + Vector3(0, 1.23 * s, 0)).material_override = glossy_mat(c.darkened(0.3))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9 * s, 1.1 * s, 0.9 * s)
	col.shape = shape
	col.position = pos + Vector3(0, 0.55 * s, 0)
	root.add_child(col)

# 마을 한가운데 감나무와 돌단 위 장독대
func make_persimmon(pos: Vector3, r: RandomNumberGenerator) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	add_child(root)
	add_disc(root, Color(0.72, 0.7, 0.66), 2.7, 0.22, 2.7, Vector3(0, 0.11, 0)).material_override = stone_mat
	add_disc(root, Color(0.62, 0.6, 0.56), 2.3, 0.14, 2.3, Vector3(0, 0.29, 0)).material_override = stone_mat
	var trunk := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.32
	cy.bottom_radius = 0.55
	cy.height = 2.8
	trunk.mesh = cy
	trunk.material_override = dark_wood_mat
	trunk.position.y = 1.5
	root.add_child(trunk)
	var tcol := CollisionShape3D.new()
	var tshape := CylinderShape3D.new()
	tshape.radius = 0.55
	tshape.height = 2.8
	tcol.shape = tshape
	tcol.position.y = 1.5
	root.add_child(tcol)
	var canopy := [[0.0, 3.7, 0.0, 1.9], [1.3, 3.3, 0.4, 1.45], [-1.3, 3.4, -0.3, 1.45], [0.1, 4.6, 0.1, 1.3], [0.4, 3.2, -1.3, 1.3], [-0.3, 3.1, 1.3, 1.3]]
	var items := []
	var fruit_at := []
	if not tree_tried:
		load_trees()
	var use_model := tree_meshes.has("Broad1")
	if use_model:
		# 블렌더 나무에 감을 주렁주렁
		trunk.visible = false
		var mi := MeshInstance3D.new()
		mi.mesh = tree_meshes["Broad1"]
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, leaf_mat if (m != null and m.resource_name == "Leaf") else bark_mat)
		mi.scale = Vector3(1.15, 1.1, 1.15)
		root.add_child(mi)
		var aabb := mi.mesh.get_aabb()
		var ctr := (aabb.position + aabb.size * Vector3(0.5, 0.64, 0.5)) * mi.scale
		var rad := aabb.size.x * 0.5 * mi.scale.x * 0.6
		persimmon_ctr = pos + ctr
		persimmon_rad = rad
		for i in 22:
			var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.55, 0.7), r.randf_range(-1, 1)).normalized()
			fruit_at.append(ctr + dir * rad * Vector3(1, 0.62, 1))
	for c in canopy:
		if use_model:
			break
		var k: float = r.randf()
		items.append([Vector3(c[0], c[1], c[2]), Vector3(c[3] * 2.0, c[3] * 1.7, c[3] * 2.0), Color(0.3 + 0.08 * k, 0.6 + 0.1 * k, 0.25)])
	for i in (0 if use_model else 18):
		var c: Array = canopy[r.randi() % canopy.size()]
		var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.3, 1), r.randf_range(-1, 1)).normalized()
		fruit_at.append(Vector3(c[0], c[1], c[2]) + dir * float(c[3]) * 0.95)
	var canopy_mi := add_blobs(root, items)
	if canopy_mi != null:
		sway_items.append([canopy_mi, Vector3.ZERO, 1, 0.5, 0.012])
	# 주렁주렁 달린 단감: 네 쪽으로 각진 몸과 꽃받침 꼭지 (공 대신 감 모양 한 덩어리)
	var fruits := persimmon_cluster(fruit_at, r)
	root.add_child(fruits)
	if use_model:
		persimmon_fruit_mi = fruits
	sway_items.append([fruits, Vector3.ZERO, 1, 0.5, 0.012])
	make_falling_leaves(root)
	var jars := [[-1.3, -1.2, 1.0, Color(0.46, 0.28, 0.18)], [-0.4, -1.7, 1.3, Color(0.4, 0.24, 0.16)], [0.7, -1.4, 1.1, Color(0.5, 0.3, 0.2)], [1.5, -0.6, 0.8, Color(0.44, 0.27, 0.17)], [-1.8, -0.2, 0.7, Color(0.5, 0.31, 0.2)], [1.9, -1.3, 0.6, Color(0.42, 0.26, 0.17)]]
	for j in jars:
		make_jar(root, Vector3(j[0], 0.34, j[1]), j[2], j[3])

func make_garden(pos: Vector3, w: float, d: float, r: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var wood := Color(0.5, 0.33, 0.2)
	add_box(root, Color(0.4, 0.27, 0.18), Vector3(w, 0.14, d), Vector3(0, 0.07, 0))
	add_mbox(root, wood_mat, Vector3(w + 0.2, 0.22, 0.12), Vector3(0, 0.11, d / 2.0 + 0.06))
	add_mbox(root, wood_mat, Vector3(w + 0.2, 0.22, 0.12), Vector3(0, 0.11, -d / 2.0 - 0.06))
	add_mbox(root, wood_mat, Vector3(0.12, 0.22, d), Vector3(w / 2.0 + 0.06, 0.11, 0))
	add_mbox(root, wood_mat, Vector3(0.12, 0.22, d), Vector3(-w / 2.0 - 0.06, 0.11, 0))
	# 무와 배추를 잎 한 장 한 장 입체로 지어 텃밭 하나를 한 덩어리로 (두둑 흙 무더기 포함)
	var st := MeshKit.begin()
	var nx := int(w / 0.8)
	var nz := int(d / 0.8)
	for ix in nx:
		for iz in nz:
			var x := -w / 2.0 + (ix + 0.5) * (w / nx)
			var z := -d / 2.0 + (iz + 0.5) * (d / nz)
			var b := Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3.ONE * r.randf_range(0.9, 1.12))
			var at := Vector3(x + r.randf_range(-0.06, 0.06), 0.14, z + r.randf_range(-0.06, 0.06))
			# 포기 밑동에 북돋운 흙
			MeshKit.ball(st, at + Vector3(0, -0.01, 0), Vector3(0.24, 0.05, 0.24), Color(0.36, 0.24, 0.16), 10, 4)
			if (ix + iz) % 3 == 0:
				kit_append(st, radish_mesh(), Transform3D(b, at))
			else:
				kit_append(st, cabbage_mesh(), Transform3D(b, at))
	kit_instance(root, MeshKit.finish(st))

var flower_meshes := {}
var flower_mat: StandardMaterial3D = null

func make_flowers(pos: Vector3, r: RandomNumberGenerator) -> void:
	var petals := [Color(0.95, 0.4, 0.6), Color(0.98, 0.98, 0.95), Color(0.98, 0.78, 0.12), Color(0.72, 0.45, 0.92)]
	var k := r.randi() % petals.size()
	if not flower_meshes.has(k):
		flower_meshes[k] = flower_clump_mesh(petals[k], 30 + k)
	if flower_mat == null:
		flower_mat = StandardMaterial3D.new()
		flower_mat.vertex_color_use_as_albedo = true
		flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		flower_mat.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.mesh = flower_meshes[k]
	mi.material_override = flower_mat
	mi.position = pos
	mi.rotation.y = r.randf() * TAU
	mi.scale = Vector3.ONE * r.randf_range(0.85, 1.15)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	sway_items.append([mi, Vector3.ZERO, 1, pos.x * 1.1 + pos.z, 0.05])

# 길쭉한 잎 포기 사이로 가는 줄기가 올라와 다섯 잎 꽃이 핀 들꽃 한 무더기
func flower_clump_mesh(pc: Color, seed_v: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	# 잎
	for i in 9:
		var ang := i * TAU / 9.0 + r.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-dir.z, 0, dir.x)
		var h := r.randf_range(0.18, 0.32)
		var lean := r.randf_range(0.5, 0.9)
		var w := r.randf_range(0.035, 0.05)
		var prev := []
		for s2 in 4:
			var t := s2 / 3.0
			var c := dir * lean * h * t * (0.6 + t * 0.4) + Vector3(0, h * t - h * 0.35 * t * t, 0) + dir * 0.03
			var hw := w * sin(minf(1.0, t + 0.15) * PI) + 0.004
			var col := Color(0.24, 0.42, 0.18).lerp(Color(0.5, 0.72, 0.3), t)
			var cur := [c - side * hw, c + side * hw, col]
			if s2 > 0:
				for v in [[prev[0], prev[2]], [prev[1], prev[2]], [cur[1], cur[2]], [prev[0], prev[2]], [cur[1], cur[2]], [cur[0], cur[2]]]:
					st.set_color(v[1]); st.set_normal(up); st.add_vertex(v[0])
			prev = cur
	# 줄기와 꽃
	for i in 6:
		var ang2 := r.randf() * TAU
		var d := r.randf_range(0.02, 0.2)
		var base := Vector3(cos(ang2) * d, 0, sin(ang2) * d)
		var top := base + Vector3(r.randf_range(-0.06, 0.06), r.randf_range(0.3, 0.46), r.randf_range(-0.06, 0.06))
		var sd := (top - base).cross(Vector3(1, 0, 0)).normalized() * 0.008
		var stem_c := Color(0.32, 0.52, 0.22)
		for v in [base - sd, base + sd, top + sd, base - sd, top + sd, top - sd]:
			st.set_color(stem_c); st.set_normal(up); st.add_vertex(v)
		var fr := r.randf_range(0.045, 0.06)
		var tilt := Basis(Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized(), r.randf_range(0.2, 0.5))
		var col_p := pc.lightened(r.randf() * 0.15)
		for pidx in 5:
			var a0 := pidx * TAU / 5.0
			var tip := tilt * Vector3(cos(a0) * fr, 0.01, sin(a0) * fr)
			var l := tilt * Vector3(cos(a0 - 0.5) * fr * 0.55, 0.0, sin(a0 - 0.5) * fr * 0.55)
			var rr := tilt * Vector3(cos(a0 + 0.5) * fr * 0.55, 0.0, sin(a0 + 0.5) * fr * 0.55)
			for v in [[Vector3.ZERO, col_p.darkened(0.15)], [l, col_p], [tip, col_p.lightened(0.2)], [Vector3.ZERO, col_p.darkened(0.15)], [tip, col_p.lightened(0.2)], [rr, col_p]]:
				st.set_color(v[1]); st.set_normal(up); st.add_vertex(top + v[0])
		var cc := Color(1.0, 0.86, 0.3)
		for q in 3:
			var a1 := q * TAU / 3.0
			for v in [Vector3.ZERO, Vector3(cos(a1), 0.4, sin(a1)) * 0.016, Vector3(cos(a1 + TAU / 3.0), 0.4, sin(a1 + TAU / 3.0)) * 0.016]:
				st.set_color(cc); st.set_normal(up); st.add_vertex(top + tilt * v + Vector3(0, 0.012, 0))
	return st.commit()

func make_firewood(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var rows := [[-0.3, 0.14], [0.0, 0.14], [0.3, 0.14], [-0.15, 0.4], [0.15, 0.4], [0.0, 0.66]]
	for row in rows:
		var log_mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.14
		cy.bottom_radius = 0.14
		cy.height = 0.95
		cy.radial_segments = 10
		log_mi.mesh = cy
		log_mi.material_override = wood_mat
		log_mi.rotation_degrees.x = 90.0
		log_mi.position = Vector3(row[0], row[1], 0)
		root.add_child(log_mi)

func add_ridge_ring(r0: float, depth: float, hmin: float, hmax: float, low: Color, high: Color, seed_v: int, center: Vector3 = Vector3.ZERO, arc: Vector2 = Vector2(0.0, TAU)) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.6
	noise.fractal_octaves = 2
	var n := 220
	var rows := 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for i in n + 1:
		var ang := lerpf(arc.x, arc.y, float(i) / n)
		var nx := cos(ang) * 3.0
		var nz := sin(ang) * 3.0
		var hh := lerpf(hmin, hmax, clampf(noise.get_noise_2d(nx, nz) * 0.9 + 0.5, 0.0, 1.0))
		var col := []
		for j in rows:
			var t := float(j) / (rows - 1)
			# 앞쪽은 완만하게 올라가고, 능선을 넘어 뒤로 내려가요
			var prof := sin(t * PI)
			prof = pow(prof, 0.8)
			var rr := r0 + t * depth
			var y := -3.0 + prof * (hh + 3.0)
			col.append(center + Vector3(cos(ang) * rr, y, sin(ang) * rr))
		grid.append(col)
	for i in n:
		for j in rows - 1:
			var quad := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			for idx in [0, 2, 1, 0, 3, 2]:
				var v: Vector3 = quad[idx]
				var k := clampf((v.y + 3.0) / (hmax + 3.0), 0.0, 1.0)
				st.set_color(low.lerp(high, k))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------- 살아있는 느낌 (바람, 물결, 나비, 구름, 낙엽) ----------

# 끝이 뾰족한 감잎 모양 (떨어지는 낙엽용, 가운데 잎맥이 보여요)
func leaf_card_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(-0.1, 0.11, t)
		var wd := sin(t * PI) * 0.065 * (1.0 - t * 0.25)
		pts.append([Vector3(-wd, y, 0), Vector3(wd, y, 0), Vector3(0, y, 0)])
	var edge := Color(1, 1, 1)
	var vein := Color(0.8, 0.72, 0.6)
	for i in n:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		for tri in [[a[0], a[2], b[2]], [a[0], b[2], b[0]], [a[2], a[1], b[1]], [a[2], b[1], b[2]]]:
			for v in tri:
				st.set_color(vein if absf((v as Vector3).x) < 0.001 else edge)
				st.set_normal(Vector3(0, 0, 1))
				st.add_vertex(v)
	return st.commit()

func make_falling_leaves(parent: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 3.8, 0)
	p.amount = 8
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.8
	p.direction = Vector3(0, -1, 0)
	p.spread = 25.0
	p.gravity = Vector3(0.25, -0.55, 0.1)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var q := leaf_card_mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.surface_set_material(0, mat)
	p.mesh = q
	p.color_ramp = null
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.75, 0.3), Color(0.98, 0.5, 0.18), Color(0.85, 0.35, 0.15)])
	p.color_initial_ramp = grad
	parent.add_child(p)

# 위아래 날개가 둥글게 이어진 나비 날개 (오른쪽 날개, 왼쪽은 뒤집어 써요)
func butterfly_wing_mesh(c: Color) -> ArrayMesh:
	var outline := [
		Vector2(0.0, 0.03), Vector2(0.05, 0.11), Vector2(0.12, 0.16), Vector2(0.19, 0.165), Vector2(0.235, 0.13),
		Vector2(0.24, 0.07), Vector2(0.2, 0.02), Vector2(0.15, -0.005),
		Vector2(0.18, -0.05), Vector2(0.175, -0.11), Vector2(0.13, -0.15), Vector2(0.07, -0.15), Vector2(0.025, -0.1), Vector2(0.0, -0.04),
	]
	var edge := c.darkened(0.45)
	var inner := c.lightened(0.25)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centers := [Vector2(0.1, 0.07), Vector2(0.09, -0.07)]
	for k in outline.size():
		var a: Vector2 = outline[k]
		var b: Vector2 = outline[(k + 1) % outline.size()]
		var ctr: Vector2 = centers[0] if (a.y + b.y) * 0.5 >= 0.0 else centers[1]
		# 가운데는 밝고, 가장자리는 진한 테두리에 흰 점
		var spot := (k % 3 == 1)
		var ca := edge.lerp(Color(1, 1, 1), 0.6) if spot else edge
		for v in [[ctr, inner], [ctr.lerp(a, 0.72), c], [ctr.lerp(b, 0.72), c]]:
			st.set_color(v[1]); st.add_vertex(Vector3(v[0].x, 0, v[0].y))
		for v in [[ctr.lerp(a, 0.72), c], [a, ca], [b, edge]]:
			st.set_color(v[1]); st.add_vertex(Vector3(v[0].x, 0, v[0].y))
		for v in [[ctr.lerp(a, 0.72), c], [b, edge], [ctr.lerp(b, 0.72), c]]:
			st.set_color(v[1]); st.add_vertex(Vector3(v[0].x, 0, v[0].y))
	st.generate_normals()
	return st.commit()

func make_clouds(r: RandomNumberGenerator) -> void:
	for i in 10:
		var root := Node3D.new()
		var ang := r.randf_range(0, TAU)
		var rad := r.randf_range(55, 110)
		root.position = Vector3(cos(ang) * rad, r.randf_range(26, 38), sin(ang) * rad)
		add_child(root)
		var puffs := []
		for k in 5:
			puffs.append([Vector3(k * 3.2 - 6.4 + r.randf_range(-1, 1), r.randf_range(-0.6, 0.8), r.randf_range(-1.5, 1.5)), Vector3(r.randf_range(6, 9), r.randf_range(3, 4.5), r.randf_range(5, 7)), Color(1.0, 1.0, 1.0)])
		add_blobs(root, puffs)
		clouds.append([root, r.randf_range(0.5, 1.2)])

func _process(delta: float) -> void:
	if player == null:
		return
	update_autosave(delta)
	update_exits(delta)
	if not wild_spots.is_empty():
		update_wild(delta)
	update_cam_hint(delta)
	update_walk_hint(delta)
	update_weather(delta)
	anim_t += delta
	update_audio()
	if in_card and card_scroll != null:
		card_scroll.queue_redraw()
	update_south(delta)
	var t := anim_t
	# 바람에 살랑이는 나무와 꽃
	for it in sway_items:
		if not is_instance_valid(it[0]):
			continue
		var node: Node3D = it[0]
		var ph: float = it[3]
		if it[2] == 0:
			node.position = it[1] + Vector3(sin(t * 1.2 + ph) * 0.07, 0, cos(t * 0.9 + ph) * 0.05)
			node.scale = Vector3(1, 1.0 + sin(t * 1.7 + ph) * 0.015, 1)
		else:
			var a: float = it[4]
			node.rotation = Vector3(cos(t * 1.1 + ph) * a * 0.7, 0, sin(t * 1.4 + ph) * a)
	# 등롱이 깜빡깜빡
	for l in lantern_mats:
		var m: StandardMaterial3D = l[0]
		m.emission_energy_multiplier = 0.6 + sin(t * 3.1 + l[1]) * 0.12 + sin(t * 7.3 + l[1] * 2.0) * 0.06
	# 사람들이 숨 쉬듯 살짝 오르내리기
	for nb in npc_bodies:
		var body: Node3D = nb[0]
		if is_instance_valid(body) and not body.has_meta("pose_lock"):
			body.position.y = nb[1] + sin(t * 2.2 + nb[2]) * 0.03
	# 눈 깜빡임과 손 살랑살랑
	for pb in people:
		if not is_instance_valid(pb):
			continue
		var next_blink: float = pb.get_meta("blink_at")
		if t >= next_blink:
			if t < next_blink + 0.13:
				blink_person(pb, true)
			else:
				blink_person(pb, false)
				pb.set_meta("blink_at", t + rng.randf_range(2.0, 5.0))
	for nb in npc_bodies:
		var nbody: Node3D = nb[0]
		if is_instance_valid(nbody) and not nbody.has_meta("pose_lock"):
			pose_person(nbody, sin(t * 1.6 + nb[2]) * 0.1, 0.0)
	# 시냇물 흐름
	if creek_mat != null:
		creek_mat.albedo_color = Color(0.35, 0.6, 0.85).lerp(Color(0.44, 0.7, 0.92), 0.5 + 0.5 * sin(t * 0.8))
		creek_mat.uv1_offset = Vector3(t * 0.03, sin(t * 0.5) * 0.04, 0)
	if foam_mm != null:
		for i in foam_data.size():
			var fd: Array = foam_data[i]
			var x := fposmod(fd[0] + t * 0.7 + 38.0, 76.0) - 38.0
			foam_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(fd[2], 0.04, 0.12)), Vector3(x, 0.07, creek_z(x) + fd[1])))
	# 나비
	for b in butterflies:
		var root: Node3D = b[0]
		var c: Vector3 = b[3]
		var rad: float = b[4]
		var sp: float = b[5]
		var ang: float = t * sp + b[6]
		var nxt := ang + 0.1
		var pos := c + Vector3(cos(ang) * rad, 1.1 + sin(ang * 1.7) * 0.35, sin(ang * 0.8) * rad)
		var pos2 := c + Vector3(cos(nxt) * rad, 1.1, sin(nxt * 0.8) * rad)
		root.position = pos
		var d := pos2 - pos
		root.rotation.y = atan2(-d.x, -d.z)
		var flap := 0.35 + sin(t * 16.0 + b[6]) * 0.85
		(b[1] as Node3D).rotation.z = -flap
		(b[2] as Node3D).rotation.z = flap
	# 구름이 천천히 흘러가요
	for cl in clouds:
		var node: Node3D = cl[0]
		node.position.x += delta * float(cl[1])
		if node.position.x > 130.0:
			node.position.x = -130.0

func make_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(-2, 0, 16)
	add_child(player)
	player_body = make_person(player, hero_kind, Color(0.25, 0.42, 0.78), true)

# ---------- 화면 부품 ----------

func style(c: Control, scale: float = 1.0) -> void:
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", int(font_size * scale))

func place(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.set_anchor(SIDE_RIGHT, r, true, true)
	c.set_anchor(SIDE_BOTTOM, b, true, true)
	c.set_anchor(SIDE_LEFT, l, true, true)
	c.set_anchor(SIDE_TOP, t, true, true)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0

func make_paper(radius: float) -> StyleBoxFlat:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(PAPER.r, PAPER.g, PAPER.b, 0.96)
	paper.border_color = Color(0.45, 0.3, 0.15)
	paper.set_border_width_all(4)
	paper.set_corner_radius_all(int(radius))
	paper.set_content_margin_all(radius)
	return paper

func make_round(c: Color, radius: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(radius))
	return s

func skin_button(b: Button, box: StyleBoxFlat, text_color: Color, scale: float) -> void:
	style(b, scale)
	for state in ["normal", "pressed", "hover", "focus"]:
		b.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(state, text_color)

func make_overlay(alpha: float) -> ColorRect:
	var o := ColorRect.new()
	o.color = Color(0, 0, 0, alpha)
	o.visible = false
	ui_layer.add_child(o)
	place(o, 0, 0, 1, 1)
	return o

func add_label(parent: Node, text: String, scale: float, l: float, t: float, r: float, b: float) -> Label:
	var lb := Label.new()
	lb.text = text
	style(lb, scale)
	lb.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lb.add_theme_constant_override("outline_size", 8)
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(lb)
	place(lb, l, t, r, b)
	return lb

func add_hud_button(text: String, l: float, r: float, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	skin_button(b, make_paper(font_size * 0.4), INK, 0.8)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE  # 터치는 _input에서 직접 처리
	ui_layer.add_child(b)
	place(b, l, 0.83, r, 0.92)
	return b

func make_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	# 할 일 글씨 뒤에 반투명한 바탕을 깔아 하늘 위에서도 잘 읽혀요
	quest_panel = PanelContainer.new()
	var qbox := StyleBoxFlat.new()
	qbox.bg_color = Color(0.16, 0.1, 0.05, 0.38)
	qbox.set_corner_radius_all(int(font_size * 0.45))
	qbox.content_margin_left = font_size * 0.45
	qbox.content_margin_right = font_size * 0.45
	qbox.content_margin_top = font_size * 0.2
	qbox.content_margin_bottom = font_size * 0.25
	quest_panel.add_theme_stylebox_override("panel", qbox)
	quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(quest_panel)
	place(quest_panel, 0.03, 0.148, 0.97, 0.148)
	quest_panel.grow_vertical = Control.GROW_DIRECTION_END
	quest_label = Label.new()
	style(quest_label, 0.8)
	quest_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	quest_label.add_theme_constant_override("outline_size", 5)
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	quest_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	quest_panel.add_child(quest_label)

	turn_button = add_hud_button(tr("돌리기"), 0.03, 0.25, on_turn)
	place(turn_button, 0.03, 0.075, 0.16, 0.135)
	turn_button.text = ""
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_button.add_child(icon)
	place(icon, 0, 0, 1, 1)
	icon.draw.connect(func(): draw_turn_icon(icon))
	# 손가락 닿은 자리에 보이는 조이스틱
	stick_view = Control.new()
	stick_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(stick_view)
	stick_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	stick_view.draw.connect(draw_stick)
	action_button = add_hud_button("", 0.28, 0.72, on_action)
	jump_button = add_hud_button(tr("점프"), 0.75, 0.97, on_jump)
	action_button.visible = false

	dialog_panel = PanelContainer.new()
	var dbox := StyleBoxFlat.new()
	dbox.bg_color = Color(0.98, 0.94, 0.84)
	dbox.shadow_color = Color(0, 0, 0, 0.25)
	dbox.shadow_size = 10
	dbox.shadow_offset = Vector2(4, 6)
	dbox.content_margin_left = font_size * 0.95
	dbox.content_margin_right = font_size * 0.95
	dbox.content_margin_top = font_size * 0.85
	dbox.content_margin_bottom = font_size * 0.8
	dialog_panel.add_theme_stylebox_override("panel", dbox)
	dialog_panel.draw.connect(func(): draw_scroll_frame(dialog_panel))
	dialog_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialog_panel.visible = false
	dialog_panel.gui_input.connect(on_dialog_input)
	ui_layer.add_child(dialog_panel)
	place(dialog_panel, 0.04, 0.72, 0.96, 0.95)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_panel.add_child(vbox)
	name_label = Label.new()
	style(name_label, 0.85)
	name_label.add_theme_color_override("font_color", Color(0.7, 0.3, 0.1))
	# 긴 이름(영어 이야기 조각 제목 등)이 대화 창을 화면 밖으로 밀지 않게 줄을 바꿔요
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_label)
	text_label = Label.new()
	style(text_label)
	text_label.add_theme_color_override("font_color", INK)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(text_label)
	options_box = VBoxContainer.new()
	options_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	options_box.visible = false
	vbox.add_child(options_box)
	next_hint = Label.new()
	next_hint.text = tr("다음 >")
	style(next_hint, 0.8)
	next_hint.add_theme_color_override("font_color", Color(0.7, 0.3, 0.1))
	next_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vbox.add_child(next_hint)

# 대화창을 시작 화면처럼 두루마리로: 양옆 짙은 여백, 붉은 두 줄 테두리, 위아래 나무 막대
func draw_scroll_frame(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	var side := font_size * 0.35
	ci.draw_rect(Rect2(0, 0, side, h), Color(0.93, 0.87, 0.74))
	ci.draw_rect(Rect2(w - side, 0, side, h), Color(0.93, 0.87, 0.74))
	var inset := Rect2(Vector2(side + 6, font_size * 0.32), Vector2(w - side * 2.0 - 12, h - font_size * 0.64))
	ci.draw_rect(inset, Color(0.72, 0.22, 0.18, 0.85), false, 2.5)
	ci.draw_rect(inset.grow(-6), Color(0.72, 0.22, 0.18, 0.5), false, 1.2)
	var rod_h := font_size * 0.42
	for yy in [0.0, h]:
		var rod := Rect2(-font_size * 0.4, yy - rod_h * 0.5, w + font_size * 0.8, rod_h)
		ci.draw_rect(rod, Color(0.45, 0.26, 0.14))
		ci.draw_rect(Rect2(rod.position.x, rod.position.y + rod_h * 0.15, rod.size.x, rod_h * 0.25), Color(0.62, 0.4, 0.22))
		for ex in [rod.position.x, rod.end.x]:
			d_ell(ci, Vector2(ex, yy), rod_h * 0.45, rod_h * 0.65, Color(0.95, 0.75, 0.3), 0.0, 2.0)


# ---------- 미니게임 꾸미기 (마을과 같은 따뜻한 색) ----------

# 테두리와 부드러운 그림자가 있는 둥근 모양
func make_fancy(c: Color, radius: float) -> StyleBoxFlat:
	var sb := make_round(c, radius)
	sb.set_border_width_all(5)
	sb.border_color = c.darkened(0.28)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 5)
	return sb

# 위치(비율)에 고정 크기의 동그라미를 놓아요
func add_dot_at(parent: Control, fx: float, fy: float, px: float, c: Color) -> Panel:
	var d := Panel.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_theme_stylebox_override("panel", make_round(c, px))
	parent.add_child(d)
	place(d, fx, fy, fx, fy)
	d.offset_left = -px
	d.offset_top = -px
	d.offset_right = px
	d.offset_bottom = px
	return d

func add_deco(parent: Control, l: float, t: float, r: float, b: float, sb: StyleBox) -> Panel:
	var d := Panel.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_theme_stylebox_override("panel", sb)
	parent.add_child(d)
	place(d, l, t, r, b)
	return d

func make_plaque() -> StyleBoxFlat:
	var sb := make_paper(26)
	sb.set_border_width_all(6)
	sb.border_color = Color(0.5, 0.33, 0.2)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 5)
	return sb

# 하늘, 해, 구름, 언덕, 풀밭, 꽃으로 된 미니게임 배경
func make_mg_back() -> void:
	mg_overlay.color = Color(0.62, 0.83, 0.96, 1.0)
	mg_overlay.clip_contents = true
	var back := Control.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_overlay.add_child(back)
	place(back, 0, 0, 1, 1)
	mg_overlay.move_child(back, 0)
	mg_back = back
	add_deco(back, 0.8, 0.015, 0.94, 0.075, make_round(Color(1.0, 0.92, 0.55), 400))
	for cl in [[0.05, 0.02, 0.32, 0.07], [0.18, 0.045, 0.42, 0.09], [0.55, 0.05, 0.78, 0.095]]:
		add_deco(back, cl[0], cl[1], cl[2], cl[3], make_round(Color(1, 1, 1, 0.9), 400))
	add_deco(back, -0.3, 0.46, 0.6, 1.1, make_round(Color(0.6, 0.8, 0.48), 900))
	add_deco(back, 0.35, 0.4, 1.3, 1.1, make_round(Color(0.5, 0.74, 0.42), 900))
	var meadow := ColorRect.new()
	meadow.color = Color(0.56, 0.8, 0.4)
	meadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(meadow)
	place(meadow, 0, 0.66, 1, 1)
	var fr := RandomNumberGenerator.new()
	fr.seed = 5
	var cols := [Color(0.97, 0.55, 0.7), Color(1, 1, 0.95), Color(1.0, 0.85, 0.3)]
	for i in 22:
		add_dot_at(back, fr.randf_range(0.04, 0.96), fr.randf_range(0.69, 0.83), 9.0, cols[i % 3])
	add_deco(back, 0.03, 0.115, 0.97, 0.285, make_plaque())
	add_deco(back, 0.03, 0.85, 0.97, 0.965, make_plaque())

# 제비 얼굴: 하얀 배, 눈, 볼터치, 주황 부리
func mg_swallow_face(p: Panel, r: float) -> void:
	add_dot_at(p, 0.5, 0.74, r * 0.52, Color(0.97, 0.95, 0.9))
	for ex in [0.34, 0.66]:
		add_dot_at(p, ex, 0.38, r * 0.11, Color(0.1, 0.08, 0.08))
		add_dot_at(p, ex + 0.02, 0.35, r * 0.04, Color(1, 1, 1))
		add_dot_at(p, 0.2 if ex < 0.5 else 0.8, 0.5, r * 0.1, Color(1.0, 0.6, 0.6, 0.75))
	add_dot_at(p, 0.5, 0.5, r * 0.09, Color(1.0, 0.65, 0.2))

# 박: 위쪽에 작은 혹과 꼭지
func mg_gourd_decor(big: Panel, r: float, c: Color) -> void:
	var bulb := Panel.new()
	bulb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bulb.add_theme_stylebox_override("panel", make_fancy(c, r))
	bulb.size = Vector2(r * 1.0, r * 1.0)
	bulb.position = Vector2(r - r * 0.5, -r * 0.95)
	big.add_child(bulb)
	var stem := Panel.new()
	stem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stem.add_theme_stylebox_override("panel", make_round(Color(0.45, 0.3, 0.18), 8))
	stem.size = Vector2(r * 0.14, r * 0.3)
	stem.position = Vector2(r - r * 0.07, -r * 1.2)
	big.add_child(stem)

func mg_item_color(name: String) -> Color:
	var cols := {tr("밥풀"): Color(0.98, 0.97, 0.93), tr("주걱"): Color(0.82, 0.62, 0.34), tr("물"): Color(0.55, 0.8, 0.98),
		tr("돌"): Color(0.62, 0.62, 0.66), tr("구렁이"): Color(0.5, 0.66, 0.3), tr("장작"): Color(0.72, 0.5, 0.28)}
	return cols.get(name, Color(0.9, 0.8, 0.6))

func make_game_ui() -> void:
	mg_overlay = make_overlay(0.6)
	mg_overlay.gui_input.connect(on_mg_input)
	make_mg_back()
	mg_world_ui = Control.new()
	mg_world_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_overlay.add_child(mg_world_ui)
	place(mg_world_ui, 0, 0, 1, 1)
	var wp1 := make_plaque()
	wp1.bg_color.a = 0.82
	add_deco(mg_world_ui, 0.03, 0.115, 0.97, 0.285, wp1)
	var wp2 := make_plaque()
	wp2.bg_color.a = 0.82
	add_deco(mg_world_ui, 0.03, 0.85, 0.97, 0.965, wp2)
	mg_world_ui.visible = false
	mg_title = add_label(mg_overlay, "", 0.8, 0.05, 0.125, 0.95, 0.275)
	mg_title.add_theme_color_override("font_color", INK)
	mg_title.add_theme_constant_override("outline_size", 0)
	mg_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mg_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mg_bar = ProgressBar.new()
	mg_bar.show_percentage = false
	mg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg := make_round(Color(0.5, 0.33, 0.2), 16)
	var bar_fill := make_round(Color(1.0, 0.72, 0.2), 16)
	mg_bar.add_theme_stylebox_override("background", bar_bg)
	mg_bar.add_theme_stylebox_override("fill", bar_fill)
	mg_overlay.add_child(mg_bar)
	place(mg_bar, 0.1, 0.31, 0.9, 0.34)
	mg_info = add_label(mg_overlay, "", 0.8, 0.05, 0.855, 0.95, 0.96)
	mg_info.add_theme_color_override("font_color", INK)
	mg_info.add_theme_constant_override("outline_size", 0)
	mg_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mg_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mg_stage = Control.new()
	mg_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_overlay.add_child(mg_stage)
	place(mg_stage, 0, 0, 1, 1)

# ---------- 효과 상자 ----------
# 소리는 파일 없이 코드로 만들어요. 각 줄은 [시작 음높이, 끝 음높이, 길이(초), 크기, 종류]
# 종류: 0 부드러운 음, 1 거친 음, 2 바람 소리, 3 통통한 음

func make_sounds() -> void:
	var defs := {
		"tap": [[700, 900, 0.05, 0.45, 0]],
		"blip": [[520, 520, 0.04, 0.3, 3]],
		"tick": [[900, 900, 0.025, 0.25, 0]],
		"good": [[660, 660, 0.07, 0.5, 0], [990, 990, 0.12, 0.5, 0]],
		"bad": [[180, 110, 0.22, 0.35, 1]],
		"coin": [[1320, 1320, 0.06, 0.4, 0], [1760, 1760, 0.16, 0.4, 0]],
		"pop": [[480, 1100, 0.07, 0.5, 0]],
		"saw": [[0, 0, 0.1, 0.35, 2]],
		"step": [[140, 80, 0.05, 0.3, 0]],
		"jump": [[300, 650, 0.12, 0.4, 3]],
		"land": [[160, 70, 0.09, 0.5, 0]],
		"drum": [[120, 55, 0.25, 0.8, 0]],
		"crack": [[0, 0, 0.06, 0.6, 2], [240, 60, 0.3, 0.7, 0]],
		"chirp": [[2200, 3000, 0.05, 0.3, 0], [3000, 2200, 0.05, 0.3, 0], [2400, 3200, 0.06, 0.3, 0]],
		"win": [[523, 523, 0.09, 0.5, 0], [659, 659, 0.09, 0.5, 0], [784, 784, 0.09, 0.5, 0], [1046, 1046, 0.28, 0.5, 0]],
		"fail": [[400, 300, 0.15, 0.45, 3], [300, 170, 0.32, 0.45, 3]],
	}
	for key in defs:
		sounds[key] = make_wave(defs[key])
	# 미리 만들어 둔 소리 파일이 있으면 그걸 써요 (tools/make_audio.py)
	for key in defs.keys() + ["step1", "step2", "step3", "step4", "scroll", "splash"]:
		var path := "res://sounds/%s.wav" % key
		if ResourceLoader.exists(path):
			sounds[key] = load(path)
	setup_audio()
	for i in 8:
		var sp := AudioStreamPlayer.new()
		add_child(sp)
		sound_players.append(sp)

# ---------- 배경음, 자연 소리, 소리 켜고 끄기 ----------
var music_on := true
var sfx_on := true
var bgm_player: AudioStreamPlayer
var amb_player: AudioStreamPlayer
var creek_player: AudioStreamPlayer3D

func setup_audio() -> void:
	# 웹에서는 실행 중에 만든 오디오 버스가 소리를 막아서, 모두 기본(Master) 버스로 내보내요
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		music_on = cf.get_value("ui", "music_on", true)
		sfx_on = cf.get_value("ui", "sfx_on", true)
	if ResourceLoader.exists("res://sounds/bgm.ogg"):
		bgm_player = AudioStreamPlayer.new()
		bgm_player.stream = load("res://sounds/bgm.ogg")
		bgm_player.volume_db = -11.0
		add_child(bgm_player)
		bgm_player.play()
	if ResourceLoader.exists("res://sounds/ambience.ogg"):
		amb_player = AudioStreamPlayer.new()
		amb_player.stream = load("res://sounds/ambience.ogg")
		amb_player.volume_db = -14.0
		add_child(amb_player)
		amb_player.play()
	if ResourceLoader.exists("res://sounds/creek.ogg"):
		# 개울에서 가장 가까운 곳을 따라다니며 졸졸 소리가 나요
		creek_player = AudioStreamPlayer3D.new()
		creek_player.stream = load("res://sounds/creek.ogg")
		creek_player.unit_size = 4.0
		creek_player.max_distance = 22.0
		creek_player.volume_db = -4.0
		add_child(creek_player)
		creek_player.play()
	apply_audio_toggles()

func apply_audio_toggles() -> void:
	if bgm_player != null:
		bgm_player.stream_paused = not music_on
	for ap in [amb_player, creek_player]:
		if ap != null:
			ap.stream_paused = not sfx_on

func update_audio() -> void:
	if creek_player != null and player != null:
		creek_player.position = Vector3(player.position.x, 0.3, creek_z(player.position.x))

func make_wave(parts: Array) -> AudioStreamWAV:
	var rate := 22050
	var total := 0
	for part in parts:
		var d: float = part[2]
		total += int(d * rate)
	var data := PackedByteArray()
	data.resize(total * 2)
	var at := 0
	for part in parts:
		var f0: float = part[0]
		var f1: float = part[1]
		var dur: float = part[2]
		var vol: float = part[3]
		var kind: int = part[4]
		var n := int(dur * rate)
		var phase := 0.0
		for i in n:
			var t := float(i) / n
			phase += lerpf(f0, f1, t) / rate
			var v := 0.0
			if kind == 0:
				v = sin(phase * TAU)
			elif kind == 1:
				v = 0.6 if fmod(phase, 1.0) < 0.5 else -0.6
			elif kind == 2:
				v = rng.randf_range(-1.0, 1.0)
			else:
				v = absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
			var env := minf(1.0, t * 20.0) * (1.0 - t)
			data.encode_s16(at, int(clampf(v * env * vol, -1.0, 1.0) * 32000.0))
			at += 2
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav

func sfx(key: String, pitch: float = 1.0) -> void:
	if not sfx_on:
		return
	if key == "step" and sounds.has("step1"):
		key = "step%d" % (rng.randi() % 4 + 1)
	if not sounds.has(key):
		return
	var sp: AudioStreamPlayer = sound_players[sound_index]
	sound_index = (sound_index + 1) % sound_players.size()
	sp.stream = sounds[key]
	sp.pitch_scale = pitch
	sp.play()

func make_fx_ui() -> void:
	fx_layer = Control.new()
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(fx_layer)
	place(fx_layer, 0, 0, 1, 1)
	flash_rect = ColorRect.new()
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1, 1, 1, 0)
	fx_layer.add_child(flash_rect)
	place(flash_rect, 0, 0, 1, 1)

# 화면 흔들기 (숫자가 클수록 세게)
func shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)

# 화면이 잠깐 번쩍
func flash(c: Color) -> void:
	flash_rect.color = Color(c.r, c.g, c.b, 0.35)
	flash_rect.create_tween().tween_property(flash_rect, "color:a", 0.0, 0.25)

# 아주 잠깐 멈칫 (묵직한 손맛)
func hit_stop(sec: float) -> void:
	Engine.time_scale = 0.05
	get_tree().create_timer(sec, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

# 화면 부품이 커졌다가 통 하고 돌아오기
func pop(c: Control, amount: float = 1.25) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(amount, amount)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# 3D 물체가 통 하고 튀기 (from_zero 가 참이면 뿅 하고 나타나기)
func pop3d(n: Node3D, from_zero: bool = false) -> void:
	if not n.has_meta("base"):
		n.set_meta("base", n.scale)
	var base: Vector3 = n.get_meta("base")
	n.scale = base * (0.05 if from_zero else 1.25)
	n.create_tween().tween_property(n, "scale", base, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# 위로 떠오르며 사라지는 글자
func float_text(text: String, pos: Vector2, c: Color, scale: float = 1.0) -> void:
	var lb := Label.new()
	lb.text = text
	style(lb, scale)
	lb.add_theme_color_override("font_color", c)
	lb.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lb.add_theme_constant_override("outline_size", 10)
	fx_layer.add_child(lb)
	lb.reset_size()
	lb.position = pos - lb.size / 2.0
	pop(lb, 1.6)
	var tw := lb.create_tween()
	tw.tween_property(lb, "position:y", lb.position.y - font_size * 1.8, 0.7)
	tw.parallel().tween_property(lb, "modulate:a", 0.0, 0.3).set_delay(0.4)
	tw.tween_callback(lb.queue_free)

# 화면에서 조각이 사방으로 튀기
func burst(pos: Vector2, c: Color, count: int = 8) -> void:
	var s := short_side * 0.016
	for i in count:
		var bit := ColorRect.new()
		bit.color = c
		bit.size = Vector2(s, s)
		bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_layer.add_child(bit)
		bit.position = pos
		var angle := rng.randf() * TAU
		var dist := short_side * rng.randf_range(0.06, 0.16)
		var target := pos + Vector2(cos(angle), sin(angle)) * dist + Vector2(0, dist * 0.5)
		var tw := bit.create_tween()
		tw.tween_property(bit, "position", target, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(bit, "modulate:a", 0.0, 0.45)
		tw.tween_callback(bit.queue_free)

# 3D 세상에서 알갱이가 튀기
func burst3d(pos: Vector3, c: Color, count: int = 14) -> void:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	mesh.material = make_color(c)
	p.mesh = mesh
	p.amount = count
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12, 0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)

# ---------- 이야기 카드 ----------

func show_card(text: String, start_alpha: float, hold: float, done: Callable) -> void:
	in_card = true
	sfx("scroll" if sounds.has("scroll") else "drum")
	card_done = done
	card_label.text = text
	card_overlay.modulate.a = start_alpha
	card_overlay.visible = true
	set_scroll_open(0.0)
	var tw := create_tween()
	card_tween = tw
	if start_alpha < 1.0:
		tw.tween_property(card_overlay, "modulate:a", 1.0, 0.5)
	# 두루마리가 위아래로 스르륵 펼쳐져요
	tw.tween_method(set_scroll_open, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_method(set_scroll_open, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(card_overlay, "modulate:a", 0.0, 0.45)
	tw.tween_callback(end_card)

# ---------- 두루마리 글 카드 ----------
var scroll_open := 0.0
var card_scroll: Control

func set_scroll_open(v: float) -> void:
	scroll_open = v
	card_label.modulate.a = clampf((v - 0.6) / 0.4, 0.0, 1.0)
	if card_scroll != null:
		card_scroll.queue_redraw()

func make_card_scroll() -> void:
	card_overlay.color = Color(1, 1, 1, 1)
	card_scroll = Control.new()
	card_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_overlay.add_child(card_scroll)
	card_overlay.move_child(card_scroll, 0)
	place(card_scroll, 0, 0, 1, 1)
	card_scroll.draw.connect(draw_card_scroll)
	card_label.add_theme_color_override("font_color", INK)
	card_label.add_theme_constant_override("outline_size", 0)

func draw_card_scroll() -> void:
	var ci: CanvasItem = card_scroll
	var w := card_scroll.size.x
	var h := card_scroll.size.y
	# 쪽빛 밤하늘 바탕 + 구름 무늬 + 반짝이는 별
	ci.draw_rect(Rect2(0, 0, w, h), Color(0.2, 0.22, 0.36))
	ci.draw_rect(Rect2(0, h * 0.55, w, h * 0.45), Color(0.24, 0.25, 0.4))
	var rr := RandomNumberGenerator.new()
	rr.seed = 12
	for i in 40:
		var p := Vector2(rr.randf() * w, rr.randf() * h)
		var tw2 := 0.5 + 0.5 * sin(anim_t * 2.0 + i)
		ci.draw_circle(p, 1.5 + rr.randf() * 2.0, Color(1, 0.95, 0.75, 0.25 + 0.5 * tw2))
	for c in [[0.15, 0.1, 1.0], [0.82, 0.13, 0.8], [0.12, 0.9, 0.9], [0.86, 0.88, 1.1]]:
		draw_cloud_motif(ci, Vector2(w * float(c[0]), h * float(c[1])), short_side * 0.07 * float(c[2]))
	# 펼쳐지는 종이
	var cx := w * 0.5
	var cy := h * 0.5
	var pw := w * 0.86
	var full_h := h * 0.6
	var ph := maxf(full_h * scroll_open, 6.0)
	var paper := Rect2(cx - pw / 2.0, cy - ph / 2.0, pw, ph)
	ci.draw_rect(Rect2(paper.position + Vector2(8, 10), paper.size), Color(0, 0, 0, 0.25))
	ci.draw_rect(paper, Color(0.98, 0.94, 0.84))
	ci.draw_rect(Rect2(paper.position.x, paper.position.y, 18, ph), Color(0.93, 0.87, 0.74))
	ci.draw_rect(Rect2(paper.end.x - 18, paper.position.y, 18, ph), Color(0.93, 0.87, 0.74))
	if scroll_open > 0.3:
		# 옛 책처럼 붉은 테두리 두 줄
		var a := clampf((scroll_open - 0.3) / 0.4, 0.0, 1.0)
		var inset := paper.grow(-28)
		ci.draw_rect(inset, Color(0.72, 0.22, 0.18, a), false, 4.0)
		ci.draw_rect(inset.grow(-9), Color(0.72, 0.22, 0.18, a * 0.7), false, 1.5)
		# 모서리 매화
		for corner in [inset.position + Vector2(26, 26), Vector2(inset.end.x - 26, inset.position.y + 26), Vector2(inset.position.x + 26, inset.end.y - 26), inset.end - Vector2(26, 26)]:
			draw_blossom(ci, corner, 13.0, a)
		# 오른쪽 아래 붉은 도장
		if scroll_open > 0.95:
			var sp := Vector2(inset.end.x - 100, inset.end.y - 104)
			ci.draw_rect(Rect2(sp, Vector2(52, 52)), Color(0.78, 0.18, 0.15, 0.9))
			ci.draw_rect(Rect2(sp + Vector2(4, 4), Vector2(44, 44)), Color(0.98, 0.9, 0.85, 0.9), false, 2.0)
			ci.draw_string(font, sp + Vector2(5, 24), tr("전래"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.55), Color(0.98, 0.92, 0.88))
			ci.draw_string(font, sp + Vector2(5, 46), tr("동화"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.55), Color(0.98, 0.92, 0.88))
	# 위아래 두루마리 막대 (끝에 금빛 장식)
	for yy in [paper.position.y, paper.end.y]:
		var rod := Rect2(cx - pw / 2.0 - 26, yy - 15, pw + 52, 30)
		ci.draw_rect(rod, Color(0.45, 0.26, 0.14))
		ci.draw_rect(Rect2(rod.position.x, rod.position.y + 4, rod.size.x, 7), Color(0.62, 0.4, 0.22))
		for ex in [rod.position.x, rod.end.x]:
			d_ell(ci, Vector2(ex, yy), 14, 20, Color(0.95, 0.75, 0.3), 0.0, 3.0)
	# 다 펼쳐지면 넘기기 안내가 깜빡여요
	if scroll_open > 0.98:
		var al := 0.45 + 0.35 * sin(anim_t * 3.0)
		ci.draw_string(font, Vector2(0, paper.end.y + 78), tr("화면을 누르면 넘어가요"), HORIZONTAL_ALIGNMENT_CENTER, w, int(font_size * 0.75), Color(1, 0.95, 0.82, al))

# 전통 구름 무늬 (동글동글 말린 구름)
func draw_cloud_motif(ci: CanvasItem, c: Vector2, s: float) -> void:
	var col := Color(0.95, 0.88, 0.7, 0.22)
	for k in 3:
		var p := c + Vector2((k - 1) * s * 0.9, absf(k - 1) * s * 0.15)
		ci.draw_arc(p, s * 0.55, PI, TAU * 1.1, 24, col, s * 0.12, true)
		ci.draw_arc(p + Vector2(s * 0.15, s * 0.05), s * 0.25, PI * 0.8, TAU * 0.95, 16, col, s * 0.1, true)
	ci.draw_line(c + Vector2(-s * 1.5, s * 0.1), c + Vector2(s * 1.6, s * 0.1), col, s * 0.12, true)

func draw_blossom(ci: CanvasItem, c: Vector2, s: float, a: float) -> void:
	for k in 5:
		var ang := TAU * k / 5.0 - PI / 2.0
		ci.draw_circle(c + Vector2(cos(ang), sin(ang)) * s * 0.75, s * 0.55, Color(0.98, 0.62, 0.7, a))
	ci.draw_circle(c, s * 0.35, Color(1.0, 0.85, 0.35, a))


var card_tween: Tween

# 글 카드는 화면을 누르면 넘어가요
func on_card_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		if in_card and card_tween != null and card_tween.is_valid() and card_overlay.modulate.a > 0.6:
			card_tween.kill()
			end_card()

func end_card() -> void:
	card_overlay.visible = false
	in_card = false
	if card_done.is_valid():
		card_done.call()

# ---------- 대화와 선택 ----------

func say(lines: Array, done: Callable) -> void:
	current_lines = lines
	talk_done = done
	talking = true
	line_index = 0
	last_advance_ms = Time.get_ticks_msec()
	show_line()
	dialog_panel.visible = true
	pop(dialog_panel, 1.04)

func show_line() -> void:
	name_label.text = current_lines[line_index][0]
	text_label.text = current_lines[line_index][1]
	if current_lines[line_index][0] == tr("제비"):
		sfx("chirp")
	else:
		sfx("blip", rng.randf_range(0.9, 1.15))

func on_dialog_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		next_line()

func next_line() -> void:
	if asking or not talking:
		return
	var now := Time.get_ticks_msec()
	if now - last_advance_ms < 250:
		return
	last_advance_ms = now
	line_index += 1
	if line_index < current_lines.size():
		show_line()
		return
	talking = false
	dialog_panel.visible = false
	var done := talk_done
	talk_done = Callable()
	if done.is_valid():
		done.call()

func ask(who: String, text: String, options: Array, done: Callable) -> void:
	asking = true
	talking = true
	ask_done = done
	name_label.text = who
	text_label.text = text
	next_hint.visible = false
	for old in options_box.get_children():
		options_box.remove_child(old)
		old.queue_free()
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		var ob := StyleBoxFlat.new()
		ob.bg_color = Color(1.0, 0.97, 0.9)
		ob.border_color = Color(0.72, 0.22, 0.18, 0.8)
		ob.set_border_width_all(2)
		ob.set_corner_radius_all(int(font_size * 0.25))
		ob.set_content_margin_all(font_size * 0.22)
		skin_button(b, ob, INK, 0.85)
		b.pressed.connect(on_option.bind(i))
		options_box.add_child(b)
	options_box.visible = true
	dialog_panel.visible = true
	sfx("blip")

func on_option(i: int) -> void:
	sfx("tap")
	asking = false
	talking = false
	options_box.visible = false
	next_hint.visible = true
	dialog_panel.visible = false
	var done := ask_done
	ask_done = Callable()
	if done.is_valid():
		done.call(i)

# ---------- 퀘스트 표시 ----------

func set_quest(q: int) -> void:
	quest = q
	update_quest_text()
	save_progress()

func earn(amount: int) -> void:
	coins += amount
	sfx("coin")
	float_text(tr("+%d냥") % amount, quest_label.global_position + Vector2(short_side * 0.25, quest_label.size.y * 0.75), Color(1, 0.85, 0.3), 1.2)
	update_quest_text()

# ---------- 말 걸기, 줍기 ----------

func is_busy() -> bool:
	return talking or mg_active or in_card or book_open or settings_open or hero_choice_open

func is_active(t: Dictionary) -> bool:
	var node: Node3D = t["node"]
	if not node.visible:
		return false
	var kind: String = t["kind"]
	if kind == "herb":
		return quest == Q_HERB
	if kind == "gourd":
		return quest == Q_GOURD
	if kind == "nest":
		return quest == Q_SNAKE
	if kind == "tale":
		var k := tale_key(t)
		return not tale_flags(k[0])[k[1]] and tale_spot_ready(k[0], k[1])
	return true

func find_thing() -> Dictionary:
	var best: Dictionary = {}
	var best_d := REACH
	for t in things:
		if is_active(t):
			var node: Node3D = t["node"]
			var d := player.position.distance_to(node.position)
			if d < best_d:
				best_d = d
				best = t
	return best

func action_text(t: Dictionary) -> String:
	var kind: String = t["kind"]
	if kind == "herb":
		return tr("약초 캐기")
	if kind == "gourd":
		return tr("박 타기")
	if kind == "nest":
		return tr("둥지 지키기")
	if kind == "piece" or kind == "tale":
		return tr("살펴보기")
	if kind == "laundry":
		return tr("빨래 줍기")
	if kind == "hider":
		return tr("찾았다!")
	if kind == "bush":
		return tr("덤불 베기")
	if kind == "gate":
		return tr("이정표 보기")
	if kind == "wild":
		return tr("약초 캐기")
	if kind == "fish":
		return tr("낚시하기")
	if kind == "farm":
		return farm_action_text()
	if kind == "mat":
		return mat_action_text(t)
	if kind == "job":
		var jt := ""
		if t["id"] == "water":
			jt = tr("물 긷기")
		elif t["id"] == "wood":
			jt = tr("나무하기")
		elif t["id"] == "gam":
			jt = tr("감 따기")
		else:
			jt = tr("짚신 삼기")
		return jt + job_badge(t["id"])
	return tr("말 걸기")

func on_action() -> void:
	if current_thing.is_empty() or is_busy():
		return
	var t := current_thing
	var node: Node3D = t["node"]
	var kind: String = t["kind"]
	var above := node.position + Vector3(0, 0.6, 0)
	sfx("tap")
	if kind == "npc":
		pop3d(node)
		if request_talk(t["id"]):
			return
		talk_to(t["id"])
	elif kind == "herb":
		node.visible = false
		sfx("pop")
		burst3d(above, Color(0.95, 0.4, 0.6))
		herbs_found += 1
		if herbs_found >= HERB_TOTAL:
			set_quest(Q_GIVE)
		else:
			update_quest_text()
	elif kind == "gourd":
		saw_thing = t
		start_saw()
	elif kind == "nest":
		start_snake()
	elif kind == "piece":
		node.visible = false
		sfx("good")
		burst3d(above, Color(1.0, 0.85, 0.3), 20)
		get_piece_id(int(t["id"]), "")
	elif kind == "tale":
		node.visible = false
		burst3d(above, Color(1.0, 0.85, 0.3), 20)
		var k := tale_key(t)
		get_tale(k[0], k[1])
	elif kind == "laundry":
		node.visible = false
		sfx("pop")
		burst3d(above, Color(1, 1, 1))
		laundry_found += 1
		say([["", tr("빨래를 주웠다. (%d/3)") % laundry_found]], Callable())
	elif kind == "hider":
		node.visible = false
		sfx("good")
		burst3d(above, Color(0.98, 0.85, 0.65))
		hiders_found += 1
		say([[tr("동생"), tr("앗, 들켰다! 헤헤. (%d/4)") % hiders_found]], Callable())
	elif kind == "gate":
		on_gate()
	elif kind == "bush":
		if has_sickle:
			node.visible = false
			sfx("saw")
			shake(8)
			burst3d(above, Color(0.3, 0.5, 0.2), 24)
			bush_col.set_deferred("disabled", true)
			say([["", tr("낫으로 가시덤불을 베어 냈다. 안쪽에서 울음소리가 들린다...")]], Callable())
		else:
			say([["", tr("가시덤불이 길을 막고 있다. 낫이 있으면 벨 수 있겠다. (장터에서 팔아요)")]], Callable())
	elif kind == "job":
		start_job(t["id"])
	elif kind == "wild":
		pick_wild(t)
	elif kind == "fish":
		start_fishing()
	elif kind == "farm":
		farm_action()
	elif kind == "mat":
		mat_action(t)

# ---------- 놀부네 ----------

# ---------- 흥부네 ----------

# ---------- 1장 엔딩 ----------

# ---------- 마을 사람 돕기 ----------

# ---------- 품팔이와 장터 ----------

# ---------- 숨은 이야기: 금도끼 은도끼 ----------

const AXE_GOAL := 3

# ---------- 감나무: 장대로 감 따기 (꼭대기 까치밥은 남겨요) ----------

const GAM_GOAL := 8
var persimmon_ctr := Vector3(3, 3.7, 2.5)
var persimmon_rad := 2.0
var persimmon_fruit_mi: Node3D = null

# ---------- 주변 세상에서 하는 미니게임 (공통) ----------

func world_hide(n: Node) -> void:
	if n != null and is_instance_valid(n) and (n as Node3D).visible:
		(n as Node3D).visible = false
		world_hidden.append(n)

func world_game_begin(stand: Vector3, face: Vector3, cam_pos: Vector3, cam_at: Vector3, spot: Node3D = null) -> void:
	mg_world = true
	if spot != null:
		for lb in spot.find_children("*", "Label3D", true, false):
			world_hide(lb)
	player.position = stand
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(face.x - stand.x, face.z - stand.z)
	player_body.rotation = Vector3.ZERO
	world_cam = Transform3D(Basis(), cam_pos).looking_at(cam_at, Vector3.UP)
	hud_hidden = []
	for c in [action_button, jump_button, turn_button, book_button, settings_button, quest_panel]:
		if c != null and c.visible:
			hud_hidden.append(c)
			c.visible = false

func world_game_end() -> void:
	mg_world = false
	for n in world_hidden:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	world_hidden = []
	for n in mg_nodes:
		if is_instance_valid(n):
			n.queue_free()
	mg_nodes = []
	for c in hud_hidden:
		if is_instance_valid(c):
			c.visible = true
	hud_hidden = []
	drop_tool()
	world_restore()
	update_quest_text()

func world_node(n: Node3D) -> Node3D:
	if n.get_parent() == null:
		add_child(n)
	mg_nodes.append(n)
	return n

const DITCH_LEN := 2.3   # 박 첨지 논: 두렁 물꼬에서 동쪽으로 파는 도랑 길이

# 삽: 끝이 둥글게 뾰족하고 오목한 쇠 날, 날을 감싼 목, 긴 나무 자루와 T자 손잡이 (자루 끝 y=0, 날 끝 y=1.48)
func shovel_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("shovel"):
		return prop_mesh_cache["shovel"]
	var st := MeshKit.begin()
	var wood := Color(0.6, 0.43, 0.25)
	var steel := Color(0.5, 0.52, 0.55)
	MeshKit.tube(st, Vector3(0, 0.0, 0), Vector3(0, 1.04, 0), 0.026, 0.03, wood, 10, wood.darkened(0.12))
	# T자 손잡이
	MeshKit.tube(st, Vector3(-0.075, 0.0, 0), Vector3(0.075, 0.0, 0), 0.022, 0.022, wood.darkened(0.08), 8)
	MeshKit.tube(st, Vector3(0, -0.02, 0), Vector3(0, 0.03, 0), 0.034, 0.03, wood.darkened(0.2), 8)
	# 날을 잡아 주는 쇠 목
	MeshKit.tube(st, Vector3(0, 0.98, 0), Vector3(0, 1.17, 0.012), 0.033, 0.05, steel.darkened(0.15), 10)
	# 날: 오목하게 휜 판 두 겹 (앞면 +z 쪽이 흙을 뜨는 면)
	var nu := 10
	var nv := 12
	var grid := []
	for j in nv + 1:
		var v := float(j) / nv
		var hw := 0.125 if v < 0.55 else 0.125 * (1.0 - pow((v - 0.55) / 0.45, 1.7))
		hw = maxf(hw, 0.006)
		var row := []
		for i in nu + 1:
			var u := lerpf(-1.0, 1.0, float(i) / nu)
			row.append(Vector3(u * hw, 1.15 + v * 0.34, 0.03 * u * u - 0.01 + 0.012 * v))
		grid.append(row)
	for side in [1.0, -1.0]:
		for j in nv:
			for i in nu:
				var v := float(j) / nv
				var col := steel.lightened(0.12 if side > 0 else 0.0)
				if side > 0 and v > 0.55:
					col = col.lerp(Color(0.45, 0.33, 0.22), clampf((v - 0.6) * 2.0, 0.0, 0.5))
				if i == 0 or i == nu - 1 or j == nv - 1:
					col = col.lightened(0.15)
				var o := Vector3(0, 0, 0.004 * side)
				var a: Vector3 = grid[j][i] + o
				var b: Vector3 = grid[j + 1][i] + o
				var c: Vector3 = grid[j + 1][i + 1] + o
				var d: Vector3 = grid[j][i + 1] + o
				if side > 0:
					MeshKit.quad(st, a, b, c, d, col, col, col, col)
				else:
					MeshKit.quad(st, a, d, c, b, col, col, col, col)
	# 날 윗단: 발을 딛는 접힌 턱
	MeshKit.tube(st, Vector3(-0.125, 1.15, 0.02), Vector3(0.125, 1.15, 0.02), 0.012, 0.012, steel.darkened(0.1), 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["shovel"] = m
	return m

func hold_tool(kind: String) -> void:
	drop_tool()
	tool_kind = kind
	tool_node = MeshInstance3D.new()
	var root := Node3D.new()
	if kind == "shovel":
		# 둥글게 뾰족한 오목 날, 쇠 목, 긴 자루와 T자 손잡이 (한 덩어리 입체)
		kit_instance(root, shovel_mesh())
	elif kind == "stick":
		add_mcyl(root, make_color(Color(0.6, 0.45, 0.25)), 0.025, 0.035, 1.1, Vector3(0, 0.55, 0))
		add_blobs(root, [[Vector3(0, 1.12, 0), Vector3(0.22, 0.3, 0.22), Color(0.85, 0.72, 0.45)]], thatch_blob_mat)
	elif kind == "pole":
		# 끝이 갈라진 대나무 장대
		add_mcyl(root, make_color(Color(0.72, 0.68, 0.38)), 0.022, 0.03, 2.6, Vector3(0, 1.3, 0))
		for k in 4:
			add_mcyl(root, make_color(Color(0.5, 0.48, 0.26)), 0.034, 0.034, 0.03, Vector3(0, 0.4 + k * 0.6, 0))
		var fa := add_mcyl(root, make_color(Color(0.72, 0.68, 0.38)), 0.012, 0.016, 0.25, Vector3(0.05, 2.68, 0))
		fa.rotation.z = -0.35
		var fb := add_mcyl(root, make_color(Color(0.72, 0.68, 0.38)), 0.012, 0.016, 0.25, Vector3(-0.05, 2.68, 0))
		fb.rotation.z = 0.35
	elif kind == "mallet":
		# 떡메: 긴 자루 끝에 굵은 나무 방망이
		add_mcyl(root, wood_mat, 0.035, 0.04, 1.05, Vector3(0, 0.52, 0))
		var head := add_mcyl(root, make_color(Color(0.62, 0.45, 0.28)), 0.15, 0.15, 0.5, Vector3(0, 1.08, 0))
		head.rotation.x = PI / 2.0
	elif kind == "saw":
		# 탕개톱: 양옆 나무 틀, 가운데 버팀대, 아래 톱날, 위를 감아 조인 끈
		for sx in [-0.32, 0.32]:
			add_mcyl(root, wood_mat, 0.022, 0.026, 0.62, Vector3(sx, 0.55, 0))
		add_mcyl(root, dark_wood_mat, 0.018, 0.018, 0.64, Vector3(0, 0.55, 0)).rotation.z = PI / 2.0
		add_mbox(root, make_color(Color(0.72, 0.74, 0.78)), Vector3(0.7, 0.07, 0.008), Vector3(0, 0.3, 0))
		add_mbox(root, make_color(Color(0.86, 0.88, 0.9)), Vector3(0.7, 0.012, 0.01), Vector3(0, 0.262, 0))
		add_mcyl(root, make_color(Color(0.7, 0.58, 0.4)), 0.01, 0.01, 0.64, Vector3(0, 0.84, 0)).rotation.z = PI / 2.0
	elif kind == "joseh":
		# 조새: 굴 따는 짧은 연장. 나무 자루 끝에 쇠 갈고리와 납작한 쇠 날
		add_mcyl(root, wood_mat, 0.02, 0.024, 0.32, Vector3(0, 0.16, 0))
		var steel := make_color(Color(0.5, 0.5, 0.53))
		add_mcyl(root, steel, 0.026, 0.026, 0.05, Vector3(0, 0.33, 0))
		var hook := add_mcyl(root, steel, 0.008, 0.012, 0.16, Vector3(0.05, 0.4, 0))
		hook.rotation.z = -0.9
		add_mbox(root, steel, Vector3(0.03, 0.09, 0.012), Vector3(-0.03, 0.4, 0))
	elif kind == "axe":
		var handle := add_mcyl(root, wood_mat, 0.035, 0.04, 0.95, Vector3(0, 0.47, 0))
		handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_mbox(root, make_color(Color(0.5, 0.52, 0.56)), Vector3(0.07, 0.2, 0.3), Vector3(0, 0.9, 0.1))
		add_mbox(root, make_color(Color(0.85, 0.86, 0.88)), Vector3(0.075, 0.18, 0.04), Vector3(0, 0.9, 0.26))
	else:
		add_mcyl(root, make_color(Color(0.55, 0.42, 0.22)), 0.012, 0.03, 2.3, Vector3(0, 1.15, 0))
		add_mcyl(root, make_color(Color(0.3, 0.2, 0.12)), 0.04, 0.04, 0.3, Vector3(0, 0.1, 0))
	tool_node.add_child(root)
	add_child(tool_node)

func drop_tool() -> void:
	if tool_node != null and is_instance_valid(tool_node):
		tool_node.queue_free()
	tool_node = null
	tool_kind = ""

func bone_world(bn: String) -> Vector3:
	if not player_body.has_meta("skel"):
		return player.position + Vector3(0, 1.0, 0)
	var skel: Skeleton3D = player_body.get_meta("skel")
	var bones: Dictionary = player_body.get_meta("bones")
	if not bones.has(bn):
		return player.position + Vector3(0, 1.0, 0)
	var i: int = (bones[bn] as Array)[0]
	return skel.global_transform * skel.get_bone_global_pose(i).origin

# 도구는 손에 붙이고, 정해 준 방향(dir)으로 뻗게 해요
func place_tool(dir: Vector3) -> void:
	if tool_node == null:
		return
	var hand := bone_world("handR").lerp(bone_world("handL"), 0.5 if tool_kind in ["axe", "mallet"] else 0.0)
	var y := dir.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.FORWARD).normalized()
	var z := x.cross(y).normalized()
	tool_node.global_transform = Transform3D(Basis(x, y, z), hand - y * 0.12)

func tool_tip(length: float) -> Vector3:
	if tool_node == null:
		return player.position
	return tool_node.global_transform * Vector3(0, length, 0)

# 여러 자세를 직접 잡아요 (팔: 앞으로 드는 정도·벌림·팔꿈치, 몸 숙임)
func pose_custom(arm_l: Vector3, arm_r: Vector3, lean: float, crouch: float) -> void:
	if not player_body.has_meta("skel"):
		pose_person(player_body, 0.0, 0.0)
		return
	var skel: Skeleton3D = player_body.get_meta("skel")
	var bones: Dictionary = player_body.get_meta("bones")
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var arm: Vector3 = arm_l if side == "L" else arm_r
		var twist: Vector3 = (bones["arm" + side] as Array)[3] if bones.has("arm" + side) else Vector3.UP
		var adj: float = player_body.get_meta("arm_adj", 0.0)
		turn_bone(skel, bones, "arm" + side, [[Vector3.RIGHT, arm.x], [Vector3.BACK, -sx * (arm.y - adj)], [twist, sx * 0.9]])
		turn_bone(skel, bones, "fore" + side, [[Vector3.RIGHT, arm.z]])
		turn_bone(skel, bones, "thigh" + side, [[Vector3.RIGHT, -0.14 - crouch * 0.5]])
		turn_bone(skel, bones, "shin" + side, [[Vector3.RIGHT, 0.26 + crouch]])
		turn_bone(skel, bones, "foot" + side, [[Vector3.RIGHT, -0.12 - crouch * 0.45]])
	turn_bone(skel, bones, "hips", [])
	turn_bone(skel, bones, "spine", [[Vector3.RIGHT, lean]])
	turn_bone(skel, bones, "head", [[Vector3.RIGHT, -lean * 0.4]])
	player_body.position.y = 1.0 - crouch * 0.12

# 다른 사람(마을 사람) 몸에 코드로 자세를 잡아요. legs = [왼 허벅지, 왼 정강이, 오른 허벅지, 오른 정강이]
# 자세를 잡는 동안은 숨쉬기·흔들기가 덮어쓰지 않게 pose_lock 표시를 붙여요 (풀 때는 release_pose)
func pose_other(body: Node3D, arm_l: Vector3, arm_r: Vector3, lean: float, legs: Array) -> void:
	if body == null or not body.has_meta("skel"):
		return
	if not body.has_meta("pose_lock"):
		body.set_meta("pose_lock", true)
		if body.has_meta("anim"):
			(body.get_meta("anim") as AnimationPlayer).stop()
	var skel: Skeleton3D = body.get_meta("skel")
	var bones: Dictionary = body.get_meta("bones")
	var adj: float = body.get_meta("arm_adj", 0.0)
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var arm: Vector3 = arm_l if side == "L" else arm_r
		var twist: Vector3 = (bones["arm" + side] as Array)[3] if bones.has("arm" + side) else Vector3.UP
		turn_bone(skel, bones, "arm" + side, [[Vector3.RIGHT, arm.x], [Vector3.BACK, -sx * (arm.y - adj)], [twist, sx * 0.9]])
		turn_bone(skel, bones, "fore" + side, [[Vector3.RIGHT, arm.z]])
		var li := 0 if side == "L" else 2
		turn_bone(skel, bones, "thigh" + side, [[Vector3.RIGHT, float(legs[li])]])
		turn_bone(skel, bones, "shin" + side, [[Vector3.RIGHT, float(legs[li + 1])]])
		turn_bone(skel, bones, "foot" + side, [[Vector3.RIGHT, -0.2]])
	turn_bone(skel, bones, "hips", [])
	turn_bone(skel, bones, "spine", [[Vector3.RIGHT, lean]])
	turn_bone(skel, bones, "head", [[Vector3.RIGHT, -lean * 0.6]])

func release_pose(body: Node3D) -> void:
	if body == null or not body.has_meta("pose_lock"):
		return
	body.remove_meta("pose_lock")
	if body.has_meta("skel"):
		(body.get_meta("skel") as Skeleton3D).reset_bone_poses()
	if body.has_meta("anim"):
		var ap: AnimationPlayer = body.get_meta("anim")
		if ap.has_animation("Idle"):
			ap.play("Idle")

# 몸(뼈대 있는 모델)을 찾아요: 마을 사람 노드 아래 skel 표시가 붙은 것
func body_of(n: Node3D) -> Node3D:
	if n == null:
		return null
	for c in n.get_children():
		if c is Node3D and (c as Node3D).has_meta("skel"):
			return c
	return null

# ---------- 손맛 미니게임: 리듬 · 스와이프 · 번갈아 오르기 · 연타 ----------
# 화면 위 그림(cg_draw)과 판정은 여기서, 3D 세상 쪽 연출은 장마다 cg_event()로 해요.
const CUSTOM_GAMES := ["rhythm", "swipe", "alternate", "mash", "stack", "aim", "simon", "dance", "dig", "lift"]
var cg := {}
var cg_draw: Control
var mg_lives_start := 3

# 장마다 바꿔 쓰는 연출 (kind: perfect, good, miss, bad, block, hit, feint, climb, slip, pull, fall, round, ...)
func cg_event(_kind: String, _info: Dictionary = {}) -> void:
	pass

func custom_begin() -> void:
	cg = {"t": -1.4, "combo": 0, "best": 0, "press": null, "msg": "", "msg_t": 0.0}
	g3 = {}
	mg_lives = int(mg_cfg.get("lives", 5 if mg_type == "rhythm" else 3))
	cg_draw = Control.new()
	cg_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_stage.add_child(cg_draw)
	place(cg_draw, 0, 0, 1, 1)
	cg_draw.draw.connect(custom_draw)
	match mg_type:
		"rhythm":
			cg["notes"] = []
			cg["next"] = 0.4
			cg["beat"] = 60.0 / float(mg_cfg.get("bpm", 96))
			cg["made"] = 0
		"swipe":
			cg["atk"] = {}
			cg["next"] = 1.0
		"alternate":
			cg["side"] = 0 if rng.randf() < 0.5 else 1
			cg["step_t"] = 0.0
			cg["shake"] = ""
			cg["shake_t"] = 0.0
			cg["shake_in"] = float(mg_cfg.get("shake_every", 5.0))
			cg["held"] = 0.0
		"mash":
			cg["tilt"] = 0.0
			cg["drift"] = 0.0
			cg["gauge"] = 0.0
			cg["round_t"] = 0.0
			cg["pulse"] = 0.0
		"stack":
			var bw := float(mg_cfg.get("base_w", 0.5))
			cg["layers"] = [[0.5, bw]]
			cg["cur"] = [0.1 + bw / 2.0, bw, 1.0]
			cg["falls"] = []
			cg["scroll"] = 0.0
		"aim":
			cg["climb"] = 0.0
			cg["shot"] = {}
			cg["drag"] = null
			cg["hit_flash"] = 0.0
		"simon":
			cg["seq"] = []
			for k in int(mg_cfg.get("start_len", 3)):
				(cg["seq"] as Array).append(rng.randi() % 5)
			cg["phase"] = "wait"
			cg["show_i"] = 0
			cg["show_t"] = -0.4
			cg["input_i"] = 0
			cg["lit"] = -1
			cg["lit_t"] = 0.0
		"dig":
			cg["tgt"] = {}
			cg["gap"] = 0.3
			cg["last"] = -1
			cg["razor_press"] = null
		"dance":
			cg["seq"] = []
			for k in int(mg_cfg.get("start_len", 3)):
				(cg["seq"] as Array).append(SW_DIRS4[rng.randi() % 4])
			cg["phase"] = "wait"
			cg["show_i"] = 0
			cg["show_t"] = -0.4
			cg["input_i"] = 0
			cg["flash_dir"] = ""
			cg["flash_t"] = 0.0
	cg_say(tr("준비!"), Color(1, 0.95, 0.7))

func cg_say(text: String, col: Color) -> void:
	cg["msg"] = text
	cg["msg_c"] = col
	cg["msg_t"] = 0.0

func cg_judge(text: String, col: Color, big: bool) -> void:
	var at := Vector2(mg_overlay.size.x * 0.5, mg_overlay.size.y * 0.42)
	float_text(text, at, col, 1.7 if big else 1.2)

func cg_combo_up() -> void:
	cg["combo"] = int(cg["combo"]) + 1
	cg["best"] = maxi(int(cg["best"]), int(cg["combo"]))
	if int(cg["combo"]) >= 3:
		float_text(tr("%d 콤보!") % cg["combo"], Vector2(mg_overlay.size.x * 0.5, mg_overlay.size.y * 0.5), Color(1, 0.8, 0.35), 1.0)

func cg_combo_break() -> void:
	cg["combo"] = 0

func cg_lose(text: String) -> void:
	mg_lives -= 1
	mg_perfect = false
	cg_combo_break()
	sfx("bad")
	shake(14)
	cg_judge(text, Color(1, 0.5, 0.42), true)

func cg_progress() -> void:
	mg_progress = clampf(float(mg_count) / float(mg_cfg.get("goal", 10)), 0.0, 1.0)
	mg_info.text = tr("%s %d/%d | 남은 기회 %d") % [mg_cfg.get("unit", ""), mg_count, int(mg_cfg.get("goal", 10)), mg_lives]

func custom_input(event: InputEvent) -> void:
	var is_button: bool = event is InputEventScreenTouch or event is InputEventMouseButton
	var is_move: bool = event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask != 0)
	# 터치에서 따라 만들어진 가짜 마우스 신호는 버려요 (두 번 눌리지 않게)
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == -1:
		return
	if is_button and event.pressed:
		mg_touch = true
		mg_pos = event.position
		cg["press"] = event.position
		cg["swiped"] = false
		custom_press(event.position)
	elif is_button:
		mg_touch = false
		custom_release(event.position)
		cg["press"] = null
	elif is_move:
		mg_pos = event.position
		custom_drag(event.position)

func update_custom(delta: float) -> void:
	cg["t"] = float(cg["t"]) + delta
	cg["msg_t"] = float(cg["msg_t"]) + delta
	if float(cg["t"]) >= 0.0 and cg.get("go_said", false) == false:
		cg["go_said"] = true
		cg_say(tr("시작!"), Color(1, 0.9, 0.4))
		sfx("drum")
	match mg_type:
		"rhythm":
			update_rhythm(delta)
		"swipe":
			update_swipe(delta)
			update_paw3d()
		"alternate":
			update_alternate(delta)
		"mash":
			update_mash(delta)
		"stack":
			update_stack(delta)
		"aim":
			update_aim(delta)
		"simon":
			update_simon(delta)
		"dance":
			update_dance(delta)
		"dig":
			update_dig(delta)
		"lift":
			call("update_lift", delta)
	update_g3(delta)
	if mg_cfg.has("mat"):
		update_mat_game(delta)
	cg_progress()
	if is_instance_valid(cg_draw):
		cg_draw.queue_redraw()

func custom_press(pos: Vector2) -> void:
	if float(cg["t"]) < 0.0:
		return
	match mg_type:
		"rhythm":
			rhythm_press()
		"alternate":
			alternate_press(pos)
		"mash":
			mash_press(pos)
		"stack":
			stack_press()
		"aim":
			cg["drag"] = pos
		"simon":
			simon_press(pos)
		"dig":
			dig_press(pos)
		"lift":
			call("lift_press")

func custom_release(pos: Vector2) -> void:
	if mg_type == "lift":
		call("lift_release")
	if mg_type == "swipe":
		swipe_check(pos, true)
	elif mg_type == "aim":
		aim_release(pos)
	elif mg_type == "dance":
		dance_check(pos)
	elif mg_type == "dig":
		dig_release(pos)

func custom_drag(pos: Vector2) -> void:
	if mg_type == "swipe":
		swipe_check(pos, false)
	elif mg_type == "aim" and cg.get("drag") != null:
		cg["drag"] = pos
	elif mg_type == "dance":
		dance_check(pos)
	elif mg_type == "dig":
		dig_drag(pos)

# --- 리듬: 오른쪽에서 다가오는 박자가 동그라미에 겹칠 때 누르기. 빨간 손 박자는 누르면 안 돼요 ---
const R_PERFECT := 0.075
const R_GOOD := 0.17
const R_TRAVEL := 1.6

func update_rhythm(_delta: float) -> void:
	var t: float = cg["t"]
	var beat: float = cg["beat"]
	var goal := int(mg_cfg.get("goal", 14))
	# 박자 미리 만들기 (화면 오른쪽 끝에서 나타나요)
	while float(cg["next"]) < t + R_TRAVEL + 0.2 and int(cg["made"]) < goal * 3:
		var bad: bool = rng.randf() < float(mg_cfg.get("bad_ratio", 0.18)) and int(cg["made"]) > 2
		(cg["notes"] as Array).append({"t": float(cg["next"]), "bad": bad, "done": false})
		cg["made"] = int(cg["made"]) + 1
		var gaps := [1.0, 1.0, 1.0, 0.5, 0.5, 1.5, 2.0]
		cg["next"] = float(cg["next"]) + beat * float(gaps[rng.randi() % gaps.size()])
	for n in cg["notes"]:
		if n["done"]:
			continue
		if t - float(n["t"]) > R_GOOD:
			n["done"] = true
			if not n["bad"]:
				cg_lose(tr("놓쳤어요!"))
				cg_event("miss")
			else:
				cg_event("dodge")

func rhythm_press() -> void:
	var t: float = cg["t"]
	var best: Dictionary = {}
	var bd := 9.0
	for n in cg["notes"]:
		if n["done"]:
			continue
		var d := absf(t - float(n["t"]))
		if d < bd:
			bd = d
			best = n
	if best.is_empty() or bd > R_GOOD + 0.05:
		cg_combo_break()
		cg_judge(tr("헛손질!"), Color(0.85, 0.85, 0.9), false)
		cg_event("whiff")
		return
	best["done"] = true
	if best["bad"]:
		cg_lose(String(mg_cfg.get("bad_text", tr("앗, 손!"))))
		hit_stop(0.08)
		cg_event("bad")
		return
	mg_count += 1
	cg_combo_up()
	if bd <= R_PERFECT:
		cg_judge(tr("퍼펙트!"), Color(1, 0.88, 0.3), true)
		sfx("good", 1.1)
		hit_stop(0.05)
		shake(10)
		cg_event("perfect")
	else:
		cg_judge(tr("좋아!"), Color(0.7, 0.95, 1.0), false)
		mg_perfect = false
		shake(5)
		cg_event("good")

# --- 스와이프: 화면 가장자리에서 공격이 오면, 그쪽으로 손가락을 휙! 가짜 공격엔 속지 마세요 ---
const SW_DIRS := ["left", "right", "up"]

func update_swipe(delta: float) -> void:
	if float(cg["t"]) < 0.0:
		return
	var a: Dictionary = cg["atk"]
	if a.is_empty():
		cg["next"] = float(cg["next"]) - delta
		if float(cg["next"]) <= 0.0:
			var fake: bool = rng.randf() < float(mg_cfg.get("feint_ratio", 0.22)) and mg_count > 1
			cg["atk"] = {"dir": SW_DIRS[rng.randi() % 3], "phase": "tele", "time": 0.0, "fake": fake}
			sfx("tick", 0.8)
		return
	a["time"] = float(a["time"]) + delta
	var tele := float(mg_cfg.get("tele", 0.85)) * maxf(0.6, 1.0 - mg_count * 0.025)
	match a["phase"]:
		"tele":
			if float(a["time"]) >= tele:
				a["time"] = 0.0
				if a["fake"]:
					a["phase"] = "back"
					cg_event("feint", a)
				else:
					a["phase"] = "strike"
					sfx("crack", 1.3)
		"strike":
			if float(a["time"]) >= float(mg_cfg.get("window", 0.5)):
				cg_lose(String(mg_cfg.get("hit_text", tr("앗, 당했다!"))))
				cg_event("hit", a)
				cg["atk"] = {}
				cg["next"] = float(mg_cfg.get("gap", 0.9))
		"back":
			if float(a["time"]) >= 0.45:
				cg["atk"] = {}
				cg["next"] = 0.4

func swipe_check(pos: Vector2, released: bool) -> void:
	if cg.get("press") == null or cg.get("swiped", false) or float(cg["t"]) < 0.0:
		return
	var from: Vector2 = cg["press"]
	var d := pos - from
	if d.length() < short_side * 0.09:
		return
	cg["swiped"] = true
	var dir := "up"
	if absf(d.x) > absf(d.y):
		dir = "right" if d.x > 0.0 else "left"
	elif d.y > 0.0:
		dir = "down"
	var a: Dictionary = cg["atk"]
	if a.is_empty():
		cg_judge(tr("휙~"), Color(0.85, 0.85, 0.9), false)
		cg_combo_break()
		return
	if a["phase"] == "back" or (a["phase"] == "tele" and a["fake"]):
		cg_lose(tr("속았지롱!"))
		cg_event("fooled", a)
		cg["atk"] = {}
		cg["next"] = 0.7
		return
	if a["phase"] == "tele":
		cg_judge(tr("너무 빨라요!"), Color(1, 0.75, 0.5), false)
		cg_combo_break()
		return
	if dir != a["dir"]:
		cg_lose(tr("반대쪽이에요!"))
		cg_event("hit", a)
		cg["atk"] = {}
		cg["next"] = 0.8
		return
	mg_count += 1
	cg_combo_up()
	var quick: bool = float(a["time"]) < float(mg_cfg.get("window", 0.5)) * 0.45
	cg_judge(tr("퍽! 막았다!") if quick else tr("막았다!"), Color(1, 0.88, 0.3) if quick else Color(0.7, 0.95, 1.0), quick)
	sfx("crack", 1.0)
	hit_stop(0.07)
	shake(12 if quick else 7)
	cg_event("block", a)
	cg["atk"] = {}
	cg["next"] = float(mg_cfg.get("gap", 0.9)) * rng.randf_range(0.6, 1.2)

# --- 번갈아 오르기: 가지가 있는 쪽(왼쪽/오른쪽)을 눌러 한 칸씩. 흔들릴 땐 꾹 누르고 버티기 ---
func update_alternate(delta: float) -> void:
	if float(cg["t"]) < 0.0:
		return
	if cg["shake"] == "":
		cg["step_t"] = float(cg["step_t"]) + delta
		cg["shake_in"] = float(cg["shake_in"]) - delta
		if float(cg["step_t"]) > float(mg_cfg.get("step_time", 1.6)):
			cg["step_t"] = 0.0
			cg_lose(tr("미끄러져요!"))
			cg_event("slip")
		if float(cg["shake_in"]) <= 0.0:
			cg["shake"] = "warn"
			cg["shake_t"] = 0.0
			cg_say(tr("흔들린다! 꾹 누르고 버텨요!"), Color(1, 0.6, 0.45))
			sfx("crack", 0.7)
			cg_event("warn")
	else:
		cg["shake_t"] = float(cg["shake_t"]) + delta
		if cg["shake"] == "warn" and float(cg["shake_t"]) > 0.9:
			cg["shake"] = "shake"
			cg["shake_t"] = 0.0
			cg["held"] = 0.0
			shake(18)
			cg_event("shake")
		elif cg["shake"] == "shake":
			shake(4)
			if mg_touch:
				cg["held"] = float(cg["held"]) + delta
			if not mg_touch and float(cg["shake_t"]) > 0.15:
				cg_lose(tr("손을 놓쳤어요!"))
				cg_event("slip")
				cg["shake"] = ""
				cg["shake_in"] = float(mg_cfg.get("shake_every", 5.0)) * rng.randf_range(0.8, 1.2)
				cg["step_t"] = 0.0
			elif float(cg["shake_t"]) > 1.2:
				cg["shake"] = ""
				cg["shake_in"] = float(mg_cfg.get("shake_every", 5.0)) * rng.randf_range(0.8, 1.2)
				cg["step_t"] = 0.0
				cg_judge(tr("버텼다!"), Color(1, 0.88, 0.3), true)
				sfx("good")
				cg_event("held")

func alternate_press(pos: Vector2) -> void:
	if cg["shake"] != "":
		return
	var side := 0 if pos.x < mg_overlay.size.x * 0.5 else 1
	if side != int(cg["side"]):
		cg_combo_break()
		cg_judge(tr("헛디딤!"), Color(1, 0.75, 0.5), false)
		sfx("tick", 0.6)
		cg["step_t"] = float(cg["step_t"]) + 0.35
		return
	mg_count += 1
	var quick: bool = float(cg["step_t"]) < 0.45
	if quick:
		cg_combo_up()
	cg_judge(tr("영차!") if not quick else tr("영차영차!"), Color(1, 0.88, 0.3) if quick else Color(0.8, 0.95, 1.0), quick)
	sfx("tick", 1.0 + mg_count * 0.03)
	shake(4)
	cg["step_t"] = 0.0
	cg["side"] = (1 - side) if rng.randf() < 0.7 else side
	cg_event("climb")

# --- 연타: 빠르게 눌러 당기기. balance 이면 기운 반대쪽을 눌러 균형, rounds 이면 제한 시간 안에 게이지 채우기 ---
func update_mash(delta: float) -> void:
	if float(cg["t"]) < 0.0:
		return
	cg["pulse"] = maxf(0.0, float(cg["pulse"]) - delta * 4.0)
	if mg_cfg.get("balance", false):
		if rng.randf() < delta * 1.2:
			cg["drift"] = rng.randf_range(-1.0, 1.0) * float(mg_cfg.get("sway", 0.9))
		cg["tilt"] = float(cg["tilt"]) + (float(cg["drift"]) + float(cg["tilt"]) * 0.8) * delta
		if absf(float(cg["tilt"])) >= 1.0:
			cg["tilt"] = 0.0
			mg_count = maxi(0, mg_count - 2)
			cg_lose(tr("휘청!"))
			cg_event("fall")
	else:
		cg["round_t"] = float(cg["round_t"]) + delta
		cg["gauge"] = maxf(0.0, float(cg["gauge"]) - delta * float(mg_cfg.get("decay", 0.22)))
		if float(cg["round_t"]) > float(mg_cfg.get("round_time", 2.6)):
			cg_lose(String(mg_cfg.get("lose_text", tr("쏙 숨었어요!"))))
			cg_event("escape")
			cg["round_t"] = 0.0
			cg["gauge"] = 0.0

func mash_press(pos: Vector2) -> void:
	cg["pulse"] = 1.0
	if mg_cfg.get("balance", false):
		var left: bool = pos.x < mg_overlay.size.x * 0.5
		cg["tilt"] = float(cg["tilt"]) + (-0.16 if left else 0.16)
		if absf(float(cg["tilt"])) < 0.6:
			cg["pull"] = int(cg.get("pull", 0)) + 1
			if int(cg["pull"]) % int(mg_cfg.get("per", 3)) == 0:
				mg_count += 1
				cg_combo_up()
				sfx("tick", 1.0 + mg_count * 0.02)
				cg_event("pull")
		else:
			cg_judge(tr("균형부터!"), Color(1, 0.75, 0.5), false)
	else:
		cg["gauge"] = float(cg["gauge"]) + 1.0 / float(mg_cfg.get("taps", 9))
		sfx("tap", 0.9 + float(cg["gauge"]) * 0.4)
		cg_event("tap")
		if float(cg["gauge"]) >= 1.0:
			mg_count += 1
			var quick: bool = float(cg["round_t"]) < float(mg_cfg.get("round_time", 2.6)) * 0.55
			if quick:
				cg_combo_up()
			cg_judge(tr("쑥!") if not quick else tr("쑥! 빠르다!"), Color(1, 0.88, 0.3), quick)
			sfx("good")
			hit_stop(0.05)
			shake(9)
			cg_event("round")
			cg["gauge"] = 0.0
			cg["round_t"] = 0.0

# --- 떡 쌓기: 좌우로 움직이는 떡판을 톡! 어긋난 만큼 잘려 나가요 ---
func update_stack(delta: float) -> void:
	if float(cg["t"]) < 0.0:
		return
	var cur: Array = cg["cur"]
	var sp := float(mg_cfg.get("speed", 0.45)) * (1.0 + mg_count * 0.06)
	cur[0] = float(cur[0]) + float(cur[2]) * sp * delta
	var half := float(cur[1]) / 2.0
	if float(cur[0]) + half > 0.97:
		cur[2] = -1.0
	if float(cur[0]) - half < 0.03:
		cur[2] = 1.0
	for f in cg["falls"]:
		f[3] = float(f[3]) + delta * 2.2
		f[2] = float(f[2]) + float(f[3]) * delta
	cg["scroll"] = lerpf(float(cg["scroll"]), maxf(0.0, (cg["layers"] as Array).size() - 6.0), minf(1.0, delta * 5.0))

func stack_press() -> void:
	var layers: Array = cg["layers"]
	var top: Array = layers[layers.size() - 1]
	var cur: Array = cg["cur"]
	var l0 := maxf(float(top[0]) - float(top[1]) / 2.0, float(cur[0]) - float(cur[1]) / 2.0)
	var r0 := minf(float(top[0]) + float(top[1]) / 2.0, float(cur[0]) + float(cur[1]) / 2.0)
	var over := r0 - l0
	var lvl := layers.size()
	if over <= 0.02:
		cg_lose(tr("툭, 떨어졌어요!"))
		(cg["falls"] as Array).append([float(cur[0]), float(cur[1]), 0.0, 0.0, lvl])
		cg["cur"] = [0.1 + float(top[1]) / 2.0, float(top[1]), 1.0]
		cg_event("fall")
		return
	var perfect := absf(float(cur[0]) - float(top[0])) < 0.018
	var nx := (l0 + r0) / 2.0
	var nw := over
	if perfect:
		nx = float(top[0])
		nw = minf(float(top[1]) + 0.01, float(mg_cfg.get("base_w", 0.5)))
		cg_combo_up()
		cg_judge(tr("퍼펙트!"), Color(1, 0.88, 0.3), true)
		sfx("good", 1.0 + lvl * 0.03)
		hit_stop(0.04)
		shake(7)
		cg_event("perfect")
	else:
		# 잘려 나간 조각
		var cut_l := float(cur[0]) - float(cur[1]) / 2.0
		var cut_r := float(cur[0]) + float(cur[1]) / 2.0
		if cut_l < l0:
			(cg["falls"] as Array).append([(cut_l + l0) / 2.0, l0 - cut_l, 0.0, 0.0, lvl])
		if cut_r > r0:
			(cg["falls"] as Array).append([(r0 + cut_r) / 2.0, cut_r - r0, 0.0, 0.0, lvl])
		cg_combo_break()
		cg_judge(tr("탁!"), Color(0.8, 0.95, 1.0), false)
		sfx("land", 1.2)
		shake(4)
		cg_event("drop")
	layers.append([nx, nw])
	mg_count += 1
	var from_left := mg_count % 2 == 0
	cg["cur"] = [(0.03 + nw / 2.0) if from_left else (0.97 - nw / 2.0), nw, 1.0 if from_left else -1.0]
	if nw < 0.05:
		cg_lose(tr("너무 좁아졌어요!"))
		cg["cur"] = [0.1 + 0.2, 0.4, 1.0]
		layers.append([0.5, 0.4])

# --- 조준해 던지기: 아래쪽에서 손가락을 뒤로 끌었다 놓으면 휙! 목표(장마다 정해요)를 맞혀요 ---
func aim_target() -> Vector2:
	var W := mg_overlay.size.x
	var H := mg_overlay.size.y
	return Vector2(W * (0.5 + sin(float(cg["t"]) * 1.1) * 0.3), H * lerpf(0.62, 0.22, float(cg["climb"])))

func aim_anchor() -> Vector2:
	return Vector2(mg_overlay.size.x * 0.5, mg_overlay.size.y * 0.8)

func update_aim(delta: float) -> void:
	if float(cg["t"]) < 0.0:
		return
	cg["hit_flash"] = maxf(0.0, float(cg["hit_flash"]) - delta * 3.0)
	cg["climb"] = float(cg["climb"]) + delta * float(mg_cfg.get("climb_speed", 0.045))
	if float(cg["climb"]) >= 1.0:
		mg_lives = 0
		cg_judge(String(mg_cfg.get("lose_text", tr("다 올라와 버렸어요!"))), Color(1, 0.5, 0.42), true)
		cg_event("top")
		return
	var sh: Dictionary = cg["shot"]
	if sh.is_empty():
		return
	sh["v"] = (sh["v"] as Vector2) + Vector2(0, mg_overlay.size.y * 1.4) * delta
	sh["p"] = (sh["p"] as Vector2) + (sh["v"] as Vector2) * delta
	sh["spin"] = float(sh["spin"]) + delta * 12.0
	var tgt := aim_target()
	var rad := short_side * float(mg_cfg.get("target_r", 0.09))
	if (sh["p"] as Vector2).distance_to(tgt) < rad:
		mg_count += 1
		cg["climb"] = maxf(0.0, float(cg["climb"]) - float(mg_cfg.get("knock", 0.14)))
		cg["hit_flash"] = 1.0
		cg_combo_up()
		cg_judge(String(mg_cfg.get("hit_text", tr("딱! 맞았다!"))), Color(1, 0.88, 0.3), true)
		sfx("crack", 1.1)
		hit_stop(0.07)
		shake(12)
		cg_event("hit")
		cg["shot"] = {}
	elif (sh["p"] as Vector2).y > mg_overlay.size.y + 40.0 or (sh["p"] as Vector2).y < -200.0 or (sh["p"] as Vector2).x < -60.0 or (sh["p"] as Vector2).x > mg_overlay.size.x + 60.0:
		cg_combo_break()
		cg_judge(tr("빗나갔어요"), Color(0.85, 0.85, 0.9), false)
		cg_event("miss")
		cg["shot"] = {}

func aim_release(pos: Vector2) -> void:
	if cg.get("drag") == null or float(cg["t"]) < 0.0:
		cg["drag"] = null
		return
	var pull := aim_anchor() - (cg["drag"] as Vector2)
	cg["drag"] = null
	if pull.length() < short_side * 0.05 or not (cg["shot"] as Dictionary).is_empty():
		return
	cg["shot"] = {"p": aim_anchor(), "v": pull * 5.2, "spin": 0.0}
	sfx("jump", 1.3)
	cg_event("throw")

# --- 소리 기억: 조개가 울리는 순서를 기억했다가 똑같이 눌러요 ---
func simon_pads() -> Array:
	if mg_world and w.has("simon_pts"):
		var o := []
		for p in w["simon_pts"]:
			o.append(cam.unproject_position(p))
		return o
	var W := mg_overlay.size.x
	var H := mg_overlay.size.y
	var out := []
	for k in 5:
		var a := PI + PI * (k + 0.5) / 5.0
		out.append(Vector2(W * 0.5, H * 0.86) + Vector2(cos(a), sin(a)) * W * 0.36)
	return out

const SIMON_COLS := [Color(1.0, 0.55, 0.55), Color(1.0, 0.8, 0.4), Color(0.6, 0.9, 0.6), Color(0.55, 0.75, 1.0), Color(0.8, 0.6, 1.0)]

func simon_light(k: int) -> void:
	cg["lit"] = k
	cg["lit_t"] = 0.0
	sfx("tick", 0.75 + k * 0.14)
	cg_event("pad", {"k": k})

func update_simon(delta: float) -> void:
	cg["lit_t"] = float(cg["lit_t"]) + delta
	if float(cg["t"]) < 0.0:
		return
	var seq: Array = cg["seq"]
	match cg["phase"]:
		"wait":
			cg["show_t"] = float(cg["show_t"]) + delta
			if float(cg["show_t"]) > 0.5:
				cg["phase"] = "show"
				cg["show_i"] = 0
				cg["show_t"] = 0.0
				cg_say(tr("잘 들어 봐요..."), Color(1, 0.95, 0.7))
		"show":
			cg["show_t"] = float(cg["show_t"]) + delta
			var step := maxf(0.38, 0.62 - mg_count * 0.04)
			if float(cg["show_t"]) >= step:
				cg["show_t"] = 0.0
				if int(cg["show_i"]) < seq.size():
					simon_light(int(seq[int(cg["show_i"])]))
					cg["show_i"] = int(cg["show_i"]) + 1
				else:
					cg["phase"] = "input"
					cg["input_i"] = 0
					cg_say(tr("이제 따라 눌러요!"), Color(1, 0.9, 0.4))

func simon_press(pos: Vector2) -> void:
	if cg["phase"] != "input":
		return
	var pads := simon_pads()
	var best := -1
	for k in 5:
		if pos.distance_to(pads[k]) < short_side * 0.11:
			best = k
	if best < 0:
		return
	simon_light(best)
	var seq: Array = cg["seq"]
	if best != int(seq[int(cg["input_i"])]):
		cg_lose(tr("앗, 틀렸어요!"))
		cg_event("wrong")
		cg["phase"] = "wait"
		cg["show_t"] = -0.3
		return
	cg["input_i"] = int(cg["input_i"]) + 1
	if int(cg["input_i"]) >= seq.size():
		mg_count += 1
		cg_combo_up()
		cg_judge(tr("딩동댕!"), Color(1, 0.88, 0.3), true)
		sfx("good")
		shake(6)
		cg_event("round")
		seq.append(rng.randi() % 5)
		cg["phase"] = "wait"
		cg["show_t"] = -0.4

# --- 춤 따라 하기: 보여 준 화살표 순서대로 휙휙! ---
const SW_DIRS4 := ["left", "right", "up", "down"]
const ARROW_VEC := {"left": Vector2(-1, 0), "right": Vector2(1, 0), "up": Vector2(0, -1), "down": Vector2(0, 1)}

func update_dance(delta: float) -> void:
	cg["flash_t"] = float(cg["flash_t"]) + delta
	if float(cg["t"]) < 0.0:
		return
	var seq: Array = cg["seq"]
	match cg["phase"]:
		"wait":
			cg["show_t"] = float(cg["show_t"]) + delta
			if float(cg["show_t"]) > 0.5:
				cg["phase"] = "show"
				cg["show_i"] = 0
				cg["show_t"] = 0.0
				cg_say(tr("잘 봐요!"), Color(1, 0.95, 0.7))
		"show":
			cg["show_t"] = float(cg["show_t"]) + delta
			var step := maxf(0.42, 0.7 - mg_count * 0.05)
			if float(cg["show_t"]) >= step:
				cg["show_t"] = 0.0
				if int(cg["show_i"]) < seq.size():
					cg["flash_dir"] = seq[int(cg["show_i"])]
					cg["flash_t"] = 0.0
					sfx("drum", 1.1)
					cg_event("show", {"dir": seq[int(cg["show_i"])]})
					cg["show_i"] = int(cg["show_i"]) + 1
				else:
					cg["phase"] = "input"
					cg["input_i"] = 0
					cg["flash_dir"] = ""
					cg_say(tr("이제 따라 휙휙!"), Color(1, 0.9, 0.4))

func dance_check(pos: Vector2) -> void:
	if cg["phase"] != "input" or cg.get("press") == null or cg.get("swiped", false):
		return
	var d := pos - (cg["press"] as Vector2)
	if d.length() < short_side * 0.08:
		return
	cg["swiped"] = true
	var dir := ""
	if absf(d.x) > absf(d.y):
		dir = "right" if d.x > 0.0 else "left"
	else:
		dir = "down" if d.y > 0.0 else "up"
	cg["flash_dir"] = dir
	cg["flash_t"] = 0.0
	var seq: Array = cg["seq"]
	if dir != String(seq[int(cg["input_i"])]):
		cg_lose(tr("스텝이 꼬였어요!"))
		cg_event("wrong")
		cg["phase"] = "wait"
		cg["show_t"] = -0.3
		return
	sfx("drum", 0.9)
	cg_event("step", {"dir": dir})
	cg["input_i"] = int(cg["input_i"]) + 1
	if int(cg["input_i"]) >= seq.size():
		mg_count += 1
		cg_combo_up()
		cg_judge(tr("얼쑤!"), Color(1, 0.88, 0.3), true)
		sfx("good")
		hit_stop(0.05)
		shake(8)
		cg_event("round")
		seq.append(SW_DIRS4[rng.randi() % 4])
		cg["phase"] = "wait"
		cg["show_t"] = -0.5

func draw_arrow(ci: Control, c: Vector2, dir: String, size: float, col: Color) -> void:
	var v: Vector2 = ARROW_VEC[dir]
	var tip := c + v * size
	var tail := c - v * size
	ci.draw_line(tail, tip, col, size * 0.32)
	ci.draw_colored_polygon(PackedVector2Array([tip + v * size * 0.35, tip + v.rotated(PI / 2.0) * size * 0.55, tip - v.rotated(PI / 2.0) * size * 0.55]), col)

# --- 화면 그림 ---
func custom_draw() -> void:
	var ci := cg_draw
	var W := mg_overlay.size.x
	var H := mg_overlay.size.y
	var ink := Color(0.2, 0.13, 0.08)
	var paper := Color(1.0, 0.97, 0.88)
	# 알림 글씨
	if float(cg.get("msg_t", 9.0)) < 1.2 and cg.get("msg", "") != "":
		var a := clampf(1.2 - float(cg["msg_t"]), 0.0, 1.0)
		var col: Color = cg.get("msg_c", paper)
		col.a = a
		ci.draw_string(font, Vector2(0, H * 0.33), cg["msg"], HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 1.5), col)
	match mg_type:
		"lift":
			call("lift_draw", ci, W, H)
		"dig":
			dig_draw(ci, W, H, paper)
		"rhythm":
			var y := H * 0.74
			var hx := W * 0.24
			var span := W * 0.7
			if mg_cfg.get("lane", "") == "wood":
				rhythm_wood_draw(ci, W, H, y, hx, span)
				return
			ci.draw_rect(Rect2(W * 0.06, y - font_size * 0.9, W * 0.88, font_size * 1.8), Color(0, 0, 0, 0.28))
			var t: float = cg["t"]
			var beat_pulse := 1.0 + 0.08 * maxf(0.0, cos(fposmod(t, float(cg["beat"])) / float(cg["beat"]) * TAU))
			ci.draw_circle(Vector2(hx, y), font_size * 1.15 * beat_pulse, Color(1, 0.86, 0.3, 0.35))
			ci.draw_arc(Vector2(hx, y), font_size * 1.15 * beat_pulse, 0, TAU, 40, Color(1, 0.86, 0.3), 5.0)
			for n in cg["notes"]:
				if n["done"]:
					continue
				var k := (float(n["t"]) - t) / R_TRAVEL
				if k > 1.05:
					continue
				var x := hx + k * span
				var r := font_size * 0.8
				if n["bad"]:
					ci.draw_circle(Vector2(x, y), r, Color(0.9, 0.25, 0.22))
					ci.draw_line(Vector2(x - r * 0.45, y - r * 0.45), Vector2(x + r * 0.45, y + r * 0.45), paper, 6.0)
					ci.draw_line(Vector2(x + r * 0.45, y - r * 0.45), Vector2(x - r * 0.45, y + r * 0.45), paper, 6.0)
				else:
					ci.draw_circle(Vector2(x, y), r, paper)
					ci.draw_arc(Vector2(x, y), r, 0, TAU, 32, ink, 4.0)
					ci.draw_string(font, Vector2(x - r, y + font_size * 0.32), String(mg_cfg.get("note", tr("쿵"))), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(font_size * 0.8), ink)
			ci.draw_string(font, Vector2(0, y + font_size * 2.2), tr("동그라미에 겹칠 때 톡! 빨간 X는 누르지 마세요"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.8), paper)
		"swipe":
			var a: Dictionary = cg["atk"]
			if not a.is_empty():
				var geo := swipe_geom(a, W, H, true)
				var p: Vector2 = geo[0]
				var r: float = geo[1]
				var c: Vector2 = geo[2]
				var col := Color(0.96, 0.56, 0.18)
				if mg_cfg.get("scene", "") == "paws":
					if not (paw3d != null and is_instance_valid(paw3d)):
						draw_cat_paw(ci, p, c, r, a["phase"] == "strike")
				else:
					ci.draw_circle(p, r, col)
					for k in 3:
						var ang := -0.6 + k * 0.6
						var off := (c - p).normalized().rotated(ang) * r * 0.75
						ci.draw_circle(p + off, r * 0.22, Color(1, 0.96, 0.9))
					ci.draw_circle(p + (c - p).normalized() * r * 0.05, r * 0.38, Color(1, 0.96, 0.9))
				if a["phase"] == "strike":
					ci.draw_arc(p, r * 1.12, 0, TAU, 40, Color(1, 0.3, 0.25), 6.0)
					var dirv := (p - c).normalized()
					var s := c + dirv * W * 0.08
					var e := c + dirv * W * 0.26
					ci.draw_line(s, e, paper, 10.0)
					ci.draw_line(e, e - dirv.rotated(0.5) * font_size, paper, 10.0)
					ci.draw_line(e, e - dirv.rotated(-0.5) * font_size, paper, 10.0)
			ci.draw_string(font, Vector2(0, H * 0.86), tr("공격이 오는 쪽으로 손가락을 휙! (가짜엔 속지 마요)"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.8), paper)
		"alternate":
			var side := int(cg["side"])
			for k in 2:
				var rect := Rect2(W * (0.04 + k * 0.5), H * 0.7, W * 0.42, H * 0.16)
				var on: bool = k == side and cg["shake"] == ""
				ci.draw_rect(rect, Color(1, 0.86, 0.3, 0.75) if on else Color(0, 0, 0, 0.25))
				ci.draw_string(font, rect.position + Vector2(0, rect.size.y * 0.62), tr("< 왼쪽") if k == 0 else tr("오른쪽 >"), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(font_size * 1.1), ink if on else paper)
			if cg["shake"] == "":
				var lim := float(mg_cfg.get("step_time", 1.6))
				var left := 1.0 - float(cg["step_t"]) / lim
				ci.draw_rect(Rect2(W * 0.1, H * 0.67, W * 0.8 * left, font_size * 0.3), Color(1, 0.86, 0.3) if left > 0.35 else Color(1, 0.4, 0.3))
			else:
				var hold := 1.0
				if cg["shake"] == "shake":
					hold = 1.0 - float(cg["shake_t"]) / 1.2
				ci.draw_string(font, Vector2(0, H * 0.62), tr("꾹 누르고 버텨요!"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 1.4), Color(1, 0.55, 0.45))
				ci.draw_arc(Vector2(W * 0.5, H * 0.78), font_size * 2.0, -PI / 2.0, -PI / 2.0 + TAU * hold, 40, Color(1, 0.86, 0.3), 10.0)
		"mash":
			var pulse: float = cg["pulse"]
			if mg_cfg.get("balance", false):
				var tilt: float = cg["tilt"]
				var c2 := Vector2(W * 0.5, H * 0.74)
				var len := H * 0.14
				var tip := c2 + Vector2(sin(tilt * 0.9), -cos(tilt * 0.9)) * len
				ci.draw_arc(c2, len, -PI / 2.0 - 0.9, -PI / 2.0 + 0.9, 30, Color(0, 0, 0, 0.35), 18.0)
				ci.draw_arc(c2, len, -PI / 2.0 - 0.54, -PI / 2.0 + 0.54, 30, Color(0.5, 0.9, 0.5, 0.6), 18.0)
				ci.draw_line(c2, tip, Color(0.86, 0.74, 0.5), 12.0)
				ci.draw_circle(tip, font_size * (0.5 + pulse * 0.15), paper)
				var warn: bool = absf(tilt) > 0.55
				var hint := tr("< 왼쪽을 눌러요") if tilt > 0.0 else tr("오른쪽을 눌러요 >")
				ci.draw_string(font, Vector2(0, H * 0.84), hint if warn else tr("빠르게 연타! 기울면 반대쪽을 눌러요"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * (1.0 if warn else 0.8)), Color(1, 0.6, 0.45) if warn else paper)
			else:
				var g: float = cg["gauge"]
				var c3 := Vector2(W * 0.5, H * 0.74)
				var rr := font_size * (2.2 + pulse * 0.25)
				ci.draw_circle(c3, rr, Color(0, 0, 0, 0.3))
				ci.draw_arc(c3, rr, -PI / 2.0, -PI / 2.0 + TAU * g, 48, Color(1, 0.86, 0.3), 14.0)
				var tl := 1.0 - float(cg["round_t"]) / float(mg_cfg.get("round_time", 2.6))
				ci.draw_arc(c3, rr + 14.0, -PI / 2.0, -PI / 2.0 + TAU * maxf(0.0, tl), 48, Color(1, 0.45, 0.35) if tl < 0.35 else Color(0.7, 0.95, 1.0), 5.0)
				ci.draw_string(font, c3 + Vector2(-rr, font_size * 0.35), tr("연타!"), HORIZONTAL_ALIGNMENT_CENTER, rr * 2.0, int(font_size * 1.1), paper)
		"stack":
			if g3_on("stack_base"):
				return
			var lh := H * 0.04
			var by := H * 0.84
			var scroll: float = cg["scroll"]
			var cols := [Color(0.98, 0.97, 0.92), Color(0.55, 0.72, 0.4), Color(1.0, 0.75, 0.8), Color(0.98, 0.85, 0.45)]
			var layers: Array = cg["layers"]
			for k in layers.size():
				var y := by - (k - scroll) * lh
				if y > H or y < H * 0.25:
					continue
				var L: Array = layers[k]
				var rect := Rect2(W * (float(L[0]) - float(L[1]) / 2.0), y - lh, W * float(L[1]), lh - 2.0)
				ci.draw_rect(rect, cols[k % 4])
				ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 4.0)), (cols[k % 4] as Color).lightened(0.25))
			var cur: Array = cg["cur"]
			var cy := by - (layers.size() - scroll) * lh
			var crect := Rect2(W * (float(cur[0]) - float(cur[1]) / 2.0), cy - lh, W * float(cur[1]), lh - 2.0)
			ci.draw_rect(crect, cols[layers.size() % 4])
			ci.draw_rect(crect, ink, false, 3.0)
			for f in cg["falls"]:
				var fy := by - (int(f[4]) - scroll) * lh + float(f[2]) * H
				if fy < H + 40.0:
					ci.draw_rect(Rect2(W * (float(f[0]) - float(f[1]) / 2.0), fy - lh, W * float(f[1]), lh - 2.0), Color(0.9, 0.88, 0.8, 0.8))
			ci.draw_string(font, Vector2(0, H * 0.36), tr("움직이는 떡판이 아래 떡과 딱 겹칠 때 톡!"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.8), paper)
		"aim":
			if g3_on("aim3d"):
				var climb3: float = cg["climb"]
				ci.draw_rect(Rect2(W * 0.92, H * 0.25, font_size * 0.5, H * 0.45), Color(0, 0, 0, 0.3))
				ci.draw_rect(Rect2(W * 0.92, H * 0.25 + H * 0.45 * (1.0 - climb3), font_size * 0.5, H * 0.45 * climb3), Color(1, 0.45, 0.3) if climb3 > 0.7 else Color(1, 0.8, 0.4))
				return
			var tgt := aim_target()
			var rad := short_side * float(mg_cfg.get("target_r", 0.09))
			var hf: float = cg["hit_flash"]
			ci.draw_arc(tgt, rad * (1.0 + hf * 0.3), 0, TAU, 40, Color(1, 0.4 + hf * 0.5, 0.3), 5.0)
			ci.draw_arc(tgt, rad * 0.5, 0, TAU, 30, Color(1, 0.5, 0.35, 0.6), 3.0)
			# 올라오는 정도
			var climb: float = cg["climb"]
			ci.draw_rect(Rect2(W * 0.92, H * 0.25, font_size * 0.5, H * 0.45), Color(0, 0, 0, 0.3))
			ci.draw_rect(Rect2(W * 0.92, H * 0.25 + H * 0.45 * (1.0 - climb), font_size * 0.5, H * 0.45 * climb), Color(1, 0.45, 0.3) if climb > 0.7 else Color(1, 0.8, 0.4))
			var an := aim_anchor()
			ci.draw_line(an + Vector2(-font_size * 1.2, -font_size * 1.6), an, Color(0.45, 0.3, 0.18), 10.0)
			ci.draw_line(an + Vector2(font_size * 1.2, -font_size * 1.6), an, Color(0.45, 0.3, 0.18), 10.0)
			ci.draw_line(an, an + Vector2(0, font_size * 1.4), Color(0.45, 0.3, 0.18), 12.0)
			if cg.get("drag") != null:
				var dp: Vector2 = cg["drag"]
				ci.draw_line(an + Vector2(-font_size * 1.2, -font_size * 1.6), dp, Color(0.95, 0.85, 0.6), 4.0)
				ci.draw_line(an + Vector2(font_size * 1.2, -font_size * 1.6), dp, Color(0.95, 0.85, 0.6), 4.0)
				ci.draw_circle(dp, font_size * 0.45, Color(0.55, 0.38, 0.2))
				# 날아갈 길 미리 보기
				var pp := an
				var vv := (an - dp) * 5.2
				for k in 14:
					vv += Vector2(0, H * 1.4) * 0.05
					pp += vv * 0.05
					ci.draw_circle(pp, 4.0, Color(1, 1, 1, 0.7 - k * 0.045))
			var sh: Dictionary = cg["shot"]
			if not sh.is_empty():
				var sp: Vector2 = sh["p"]
				ci.draw_set_transform(sp, float(sh["spin"]), Vector2.ONE)
				ci.draw_circle(Vector2.ZERO, font_size * 0.42, Color(0.55, 0.38, 0.2))
				for k in 3:
					ci.draw_line(Vector2(-font_size * 0.35, -font_size * 0.2 + k * font_size * 0.2), Vector2(font_size * 0.35, -font_size * 0.2 + k * font_size * 0.2), Color(0.35, 0.22, 0.12), 3.0)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			ci.draw_string(font, Vector2(0, H * 0.36), tr("아래에서 손가락을 뒤로 끌었다 놓아 던져요"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.8), paper)
		"simon":
			var pads := simon_pads()
			var lit := int(cg["lit"])
			var lt: float = cg["lit_t"]
			for k in (0 if g3_on("simon_pts") else 5):
				var on := k == lit and lt < 0.3
				var col: Color = SIMON_COLS[k]
				var r := short_side * 0.095 * (1.15 if on else 1.0)
				ci.draw_circle(pads[k], r, col.lightened(0.45) if on else col.darkened(0.15))
				for f in 5:
					var fa := -PI * 0.85 + f * PI * 0.17
					ci.draw_line(pads[k], (pads[k] as Vector2) + Vector2(cos(fa), sin(fa)) * r * 0.9, col.darkened(0.35), 3.0)
				if on:
					ci.draw_arc(pads[k], r * 1.25, 0, TAU, 36, Color(1, 1, 0.85), 5.0)
			var msg2 := tr("따라 누르는 중 %d/%d") % [int(cg["input_i"]), (cg["seq"] as Array).size()] if cg["phase"] == "input" else tr("조개 소리를 잘 들어요")
			ci.draw_string(font, Vector2(0, H * 0.6), msg2, HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.95), paper)
		"dance":
			var fd: String = cg["flash_dir"]
			var ft: float = cg["flash_t"]
			var center := Vector2(W * 0.5, H * 0.58)
			if not g3_on("dance_a"):
				ci.draw_circle(center, short_side * 0.14, Color(0, 0, 0, 0.18))
			if fd != "" and ft < 0.45 and not g3_on("dance_a"):
				draw_arrow(cg_draw, center, fd, short_side * 0.1, Color(1, 0.86, 0.3) if cg["phase"] == "show" else Color(0.7, 0.95, 1.0))
			var seqn := (cg["seq"] as Array).size()
			for k in seqn:
				var px := W * 0.5 + (k - (seqn - 1) / 2.0) * font_size * 1.1
				var done: bool = cg["phase"] == "input" and k < int(cg["input_i"])
				ci.draw_circle(Vector2(px, H * 0.72), font_size * 0.3, Color(1, 0.86, 0.3) if done else Color(1, 1, 1, 0.35))
			ci.draw_string(font, Vector2(0, H * 0.79), tr("보여 준 순서대로 손가락을 휙휙!") if cg["phase"] == "input" else tr("화살표 순서를 잘 봐요"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.85), paper)

# --- 갯벌 캐기: 여러 숨구멍 중 뽀글뽀글 거품이 오르는 곳을 찾아요 ---
# 바지락은 톡톡, 큰 백합은 빠르게 연타, 맛조개는 쏙 나올 때 위로 쓱!, 꽃게는 건드리면 따끔!
const DIG_KINDS_KO := {
	"clam": {"name": "바지락", "taps": 3, "life": 2.4},
	"big": {"name": "백합", "taps": 7, "life": 2.8},
	"razor": {"name": "맛조개", "taps": 0, "life": 1.1},
	"crab": {"name": "꽃게", "taps": 0, "life": 1.5},
}
var DIG_KINDS: Dictionary = trd(DIG_KINDS_KO)

func dig_holes() -> Array:
	return w.get("dig_holes", [])

func dig_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.45
	return m

func dig_make_node(kind: String) -> Node3D:
	var n := Node3D.new()
	world_node(n)
	match kind:
		"clam":
			add_blobs(n, [[Vector3(0, 0.06, 0), Vector3(0.26, 0.12, 0.2), Color(0.82, 0.74, 0.62)], [Vector3(0, 0.1, 0), Vector3(0.2, 0.06, 0.16), Color(0.65, 0.55, 0.45)]], blob_gloss())
		"big":
			add_blobs(n, [[Vector3(0, 0.1, 0), Vector3(0.46, 0.22, 0.38), Color(0.9, 0.86, 0.78)], [Vector3(0, 0.17, 0), Vector3(0.36, 0.1, 0.3), Color(0.72, 0.62, 0.52)]], blob_gloss())
		"razor":
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.045
			cm.bottom_radius = 0.045
			cm.height = 0.55
			mi.mesh = cm
			mi.material_override = dig_mat(Color(0.86, 0.76, 0.5))
			mi.position = Vector3(0, 0.2, 0)
			n.add_child(mi)
			add_blobs(n, [[Vector3(0, 0.49, 0), Vector3(0.07, 0.07, 0.07), Color(1.0, 0.9, 0.85)]])
		"crab":
			var items := [[Vector3(0, 0.12, 0), Vector3(0.4, 0.16, 0.3), Color(0.85, 0.3, 0.2)], [Vector3(-0.08, 0.22, 0.12), Vector3(0.05, 0.08, 0.05), Color(0.1, 0.05, 0.05)], [Vector3(0.08, 0.22, 0.12), Vector3(0.05, 0.08, 0.05), Color(0.1, 0.05, 0.05)], [Vector3(-0.26, 0.14, 0.12), Vector3(0.14, 0.1, 0.12), Color(0.9, 0.35, 0.22)], [Vector3(0.26, 0.14, 0.12), Vector3(0.14, 0.1, 0.12), Color(0.9, 0.35, 0.22)]]
			for k in 3:
				items.append([Vector3(-0.22, 0.06, -0.06 - k * 0.07), Vector3(0.16, 0.03, 0.03), Color(0.75, 0.25, 0.15)])
				items.append([Vector3(0.22, 0.06, -0.06 - k * 0.07), Vector3(0.16, 0.03, 0.03), Color(0.75, 0.25, 0.15)])
			add_blobs(n, items)
	return n

func update_dig(delta: float) -> void:
	if float(cg["t"]) < 0.0:
		return
	var holes := dig_holes()
	if holes.is_empty():
		return
	var tg: Dictionary = cg["tgt"]
	if tg.is_empty():
		cg["gap"] = float(cg["gap"]) - delta
		if float(cg["gap"]) <= 0.0:
			var i := rng.randi() % holes.size()
			if i == int(cg["last"]):
				i = (i + 1 + rng.randi() % (holes.size() - 1)) % holes.size()
			cg["last"] = i
			var r := rng.randf()
			var kind := "clam"
			if mg_count >= 1:
				if r < 0.22:
					kind = "big"
				elif r < 0.44:
					kind = "razor"
				elif r < 0.6:
					kind = "crab"
			cg["tgt"] = {"i": i, "kind": kind, "state": "tell", "t": 0.0, "taps": 0, "bub": 0.0}
		return
	tg["t"] = float(tg["t"]) + delta
	var hp: Vector3 = holes[int(tg["i"])]
	var kind2: String = tg["kind"]
	var sp := 1.0 + mg_count * 0.04
	if tg["state"] == "tell":
		tg["bub"] = float(tg["bub"]) - delta
		if float(tg["bub"]) <= 0.0:
			tg["bub"] = 0.1
			burst3d(hp + Vector3(0, 0.05, 0), Color(0.85, 0.95, 1.0) if kind2 != "crab" else Color(0.95, 0.75, 0.6), 3)
			sfx("tick", 1.6 + rng.randf() * 0.3)
		if float(tg["t"]) > 0.55 / sp:
			tg["state"] = "up"
			tg["t"] = 0.0
			var n := dig_make_node(kind2)
			n.global_position = hp + Vector3(0, -0.25, 0)
			n.rotation.y = rng.randf() * TAU
			var rise := 0.0 if kind2 in ["clam", "big"] else (0.18 if kind2 == "razor" else 0.05)
			n.create_tween().tween_property(n, "global_position:y", hp.y + rise, 0.15).set_ease(Tween.EASE_OUT)
			tg["node"] = n
			if kind2 == "crab":
				sfx("crack", 1.6)
		return
	var life: float = float(DIG_KINDS[kind2]["life"]) / sp
	var node: Node3D = tg.get("node")
	if kind2 == "crab" and node != null:
		node.rotation.y += sin(anim_t * 18.0) * 0.08
	if kind2 == "razor" and node != null:
		node.position.y = hp.y + 0.18 + sin(anim_t * 20.0) * 0.03
	if float(tg["t"]) > life:
		if kind2 == "crab":
			cg_judge(tr("휴~ 꽃게가 지나갔어요"), Color(0.85, 0.95, 1.0), false)
			if node != null:
				var tw := node.create_tween()
				tw.tween_property(node, "global_position", node.global_position + Vector3(1.8, 0, 0.3), 0.5)
				tw.tween_callback(node.queue_free)
		else:
			cg_lose(tr("쏙 숨었어요!"))
			cg_event("escape", {"at": hp})
			if node != null:
				var tw2 := node.create_tween()
				tw2.tween_property(node, "global_position:y", hp.y - 0.4, 0.2)
				tw2.tween_callback(node.queue_free)
		cg["tgt"] = {}
		cg["gap"] = 0.45

func dig_hole_at(pos: Vector2) -> int:
	var best := -1
	var bd := short_side * 0.14
	var holes := dig_holes()
	for k in holes.size():
		var d := pos.distance_to(cam.unproject_position(holes[k]))
		if d < bd:
			bd = d
			best = k
	return best

func dig_go(hp: Vector3) -> void:
	# 주인공이 그 구멍 옆으로 폴짝 옮겨 가요
	var stand := hp + Vector3(-0.55, 0, 0.45)
	stand.y = player.position.y
	if player.position.distance_to(stand) > 0.2:
		player.create_tween().tween_property(player, "position", stand, 0.12)
	player.rotation.y = atan2(hp.x - stand.x, hp.z - stand.z)

func dig_press(pos: Vector2) -> void:
	var k := dig_hole_at(pos)
	if k < 0:
		return
	var holes := dig_holes()
	var hp: Vector3 = holes[k]
	dig_go(hp)
	var tg: Dictionary = cg["tgt"]
	if tg.is_empty() or int(tg["i"]) != k:
		w["swing"] = 1.0
		burst3d(hp + Vector3(0, 0.05, 0), Color(0.45, 0.38, 0.3), 4)
		cg_judge(tr("거긴 빈 구멍!"), Color(0.85, 0.85, 0.9), false)
		cg_combo_break()
		return
	if tg["state"] == "tell":
		cg_judge(tr("아직! 나오면 캐요"), Color(1, 0.9, 0.6), false)
		return
	var kind: String = tg["kind"]
	var node: Node3D = tg.get("node")
	match kind:
		"crab":
			cg_lose(tr("앗 따가워! 꽃게였어요"))
			flash(Color(1, 0.6, 0.5))
			if node != null:
				var tw := node.create_tween()
				tw.tween_property(node, "global_position", node.global_position + Vector3(-1.6, 0, 0.6), 0.4)
				tw.tween_callback(node.queue_free)
			cg["tgt"] = {}
			cg["gap"] = 0.5
		"razor":
			cg["razor_press"] = pos
		_:
			w["swing"] = 1.0
			tg["taps"] = int(tg["taps"]) + 1
			cam_kick = 0.06
			sfx("tap", 0.9 + int(tg["taps"]) * 0.05)
			burst3d(hp + Vector3(0, 0.08, 0), Color(0.42, 0.36, 0.3), 5)
			if node != null:
				node.global_position.y = hp.y + 0.03 * int(tg["taps"])
				node.scale = Vector3.ONE * 1.12
				node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.1)
			if int(tg["taps"]) >= int(DIG_KINDS[kind]["taps"]):
				dig_got(tg, hp)

func dig_drag(pos: Vector2) -> void:
	var tg: Dictionary = cg["tgt"]
	if cg.get("razor_press") == null or tg.is_empty() or tg["kind"] != "razor" or tg["state"] != "up":
		return
	var d := (cg["razor_press"] as Vector2) - pos
	if d.y > short_side * 0.07:
		cg["razor_press"] = null
		var hp: Vector3 = dig_holes()[int(tg["i"])]
		dig_got(tg, hp)

func dig_release(_pos: Vector2) -> void:
	if cg.get("razor_press") != null:
		cg["razor_press"] = null
		var tg: Dictionary = cg["tgt"]
		if not tg.is_empty() and tg["kind"] == "razor":
			cg_judge(tr("위로 쓱 당겨요!"), Color(1, 0.9, 0.6), false)

func dig_got(tg: Dictionary, hp: Vector3) -> void:
	var kind: String = tg["kind"]
	var node: Node3D = tg.get("node")
	mg_count += 1
	w["swing"] = 1.0
	var quick := float(tg["t"]) < 0.9
	if quick:
		cg_combo_up()
	cg_judge(tr("%s 쏙!%s") % [DIG_KINDS[kind]["name"], tr(" 빠르다!") if quick else ""], Color(1, 0.88, 0.3), kind != "clam")
	sfx("pop", 1.0 if kind != "big" else 0.8)
	hit_stop(0.05 if kind == "big" else 0.03)
	shake(10 if kind == "big" else 6)
	cam_kick = 0.14
	burst3d(hp + Vector3(0, 0.2, 0), Color(0.45, 0.38, 0.3), 14)
	cg_event("round", {"at": hp})
	if node != null:
		var tw := node.create_tween()
		tw.tween_property(node, "global_position", hp + Vector3(-0.5, 1.4, 0.5), 0.28).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(node, "rotation", Vector3(3, 2, 0), 0.28)
		tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.18)
		tw.tween_callback(node.queue_free)
	cg["tgt"] = {}
	cg["gap"] = 0.35

func dig_draw(ci: CanvasItem, W: float, H: float, paper: Color) -> void:
	var tg: Dictionary = cg["tgt"]
	if tg.is_empty() or tg["state"] != "up":
		ci.draw_string(font, Vector2(0, H * 0.8), tr("뽀글뽀글 거품이 오르는 구멍을 봐요"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.85), paper)
		return
	var hp: Vector3 = dig_holes()[int(tg["i"])]
	var sp := cam.unproject_position(hp + Vector3(0, 0.5, 0))
	var kind: String = tg["kind"]
	var txt := ""
	var col := paper
	match kind:
		"clam", "big":
			txt = tr("톡톡! %d") % (int(DIG_KINDS[kind]["taps"]) - int(tg["taps"]))
			col = Color(1, 0.95, 0.7)
		"razor":
			txt = tr("위로 쓱!")
			col = Color(0.75, 0.95, 1.0)
		"crab":
			txt = tr("꽃게! 건드리지 마요")
			col = Color(1, 0.55, 0.45)
	ci.draw_string(font, sp - Vector2(W * 0.3, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, W * 0.6, int(font_size * 1.1), col)


# ---------- 미니게임 3D 연출: 월드에서 하는 쌓기·던지기·조개·춤은 그림 대신 진짜 물건으로 ----------
var g3 := {}

func g3_on(key: String) -> bool:
	return mg_world and w.has(key)

func g3_mat(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func g3_box(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = g3_mat(c)
	world_node(mi)
	return mi

# 두 점 사이를 잇는 가는 막대 (새총 고무줄)
func g3_stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		mi.visible = false
		return
	mi.visible = true
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * l, z), (a + b) / 2.0)

func update_g3(delta: float) -> void:
	if not mg_world:
		return
	if g3.get("cam0") == null:
		g3["cam0"] = world_cam
	match mg_type:
		"stack":
			if w.has("stack_base"):
				g3_stack(delta)
		"aim":
			if w.has("aim3d"):
				g3_aim(delta)
		"simon":
			if w.has("simon_pts"):
				g3_simon(delta)
		"dance":
			if w.has("dance_a"):
				g3_dance(delta)

const STACK_COLS := [Color(0.98, 0.97, 0.92), Color(0.55, 0.72, 0.4), Color(1.0, 0.75, 0.8), Color(0.98, 0.85, 0.45)]
const STACK_TH := 0.13

func stack_world(x: float, k: int) -> Vector3:
	var base: Vector3 = w["stack_base"]
	var span: float = w.get("stack_span", 1.5)
	return base + Vector3((x - 0.5) * span, k * STACK_TH + STACK_TH / 2.0, 0)

func g3_stack(delta: float) -> void:
	var span: float = w.get("stack_span", 1.5)
	var layers: Array = cg["layers"]
	if not g3.has("layers"):
		g3["layers"] = []
		g3["falls_n"] = 0
		g3["cur"] = g3_box(Vector3(1, STACK_TH * 0.92, 0.55), STACK_COLS[1])
	var made: Array = g3["layers"]
	while made.size() < layers.size():
		var k := made.size()
		var L: Array = layers[k]
		var n := g3_box(Vector3(float(L[1]) * span, STACK_TH * 0.92, 0.55), STACK_COLS[k % 4])
		n.position = stack_world(float(L[0]), k)
		if k > 0:
			# 내려앉는 맛: 살짝 눌렸다가 펴져요
			n.scale = Vector3(1.06, 0.6, 1.06)
			n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			burst3d(n.position + Vector3(0, STACK_TH / 2.0, 0.28), Color(1, 0.97, 0.85), 6)
		made.append(n)
	var cur: Array = cg["cur"]
	var cn: MeshInstance3D = g3["cur"]
	(cn.mesh as BoxMesh).size = Vector3(float(cur[1]) * span, STACK_TH * 0.92, 0.55)
	(cn.material_override as StandardMaterial3D).albedo_color = STACK_COLS[layers.size() % 4]
	cn.position = stack_world(float(cur[0]), layers.size()) + Vector3(0, 0.03 + sin(anim_t * 6.0) * 0.015, 0)
	# 잘려 떨어지는 조각
	var falls: Array = cg["falls"]
	while int(g3["falls_n"]) < falls.size():
		var f: Array = falls[int(g3["falls_n"])]
		g3["falls_n"] = int(g3["falls_n"]) + 1
		var fnode := g3_box(Vector3(float(f[1]) * span, STACK_TH * 0.92, 0.55), STACK_COLS[int(f[4]) % 4])
		var p0 := stack_world(float(f[0]), int(f[4]))
		fnode.position = p0
		var side := signf(float(f[0]) - 0.5) if absf(float(f[0]) - 0.5) > 0.01 else 1.0
		var tw := fnode.create_tween()
		tw.tween_property(fnode, "position", p0 + Vector3(side * 0.6, -1.4 - int(f[4]) * STACK_TH, 0.2), 0.7).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(fnode, "rotation", Vector3(0.8, 0.0, -side * 2.2), 0.7)
		tw.tween_callback(fnode.queue_free)
	# 높이 쌓일수록 카메라가 따라 올라가요
	var lift := maxf(0.0, layers.size() - 5.0) * STACK_TH
	var c0: Transform3D = g3["cam0"]
	g3["lift"] = lerpf(float(g3.get("lift", 0.0)), lift, minf(1.0, delta * 4.0))
	world_cam = c0.translated(Vector3(0, float(g3["lift"]), 0))

func g3_aim(delta: float) -> void:
	if not g3.has("pine"):
		var pine := Node3D.new()
		world_node(pine)
		var body := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.3
		body.mesh = sm
		body.material_override = g3_mat(Color(0.5, 0.33, 0.18))
		pine.add_child(body)
		for k in 6:
			var sc := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.24, 0.03, 0.08)
			sc.mesh = bm
			sc.material_override = g3_mat(Color(0.38, 0.24, 0.12))
			sc.position = Vector3(0, -0.1 + k * 0.04, 0)
			sc.rotation.y = k * 1.1
			pine.add_child(sc)
		pine.visible = false
		g3["pine"] = pine
		# 새총: Y자 나뭇가지 + 고무줄 두 가닥 + 가죽 주머니
		var sling := Node3D.new()
		world_node(sling)
		var wood := g3_mat(Color(0.45, 0.3, 0.18))
		for part in [[Vector3(0, -0.09, 0), Vector3(0.035, 0.2, 0.035), 0.0], [Vector3(-0.05, 0.05, 0), Vector3(0.03, 0.14, 0.03), 0.5], [Vector3(0.05, 0.05, 0), Vector3(0.03, 0.14, 0.03), -0.5]]:
			var mi := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = part[1]
			mi.mesh = bx
			mi.material_override = wood
			mi.position = part[0]
			mi.rotation.z = part[2]
			sling.add_child(mi)
		g3["sling"] = sling
		var band := g3_mat(Color(0.9, 0.78, 0.55))
		for nm in ["bandL", "bandR"]:
			var b := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.008, 1.0, 0.008)
			b.mesh = bb
			b.material_override = band
			world_node(b)
			g3[nm] = b
		var pouch := MeshInstance3D.new()
		var ps := SphereMesh.new()
		ps.radius = 0.03
		ps.height = 0.05
		pouch.mesh = ps
		pouch.material_override = g3_mat(Color(0.5, 0.33, 0.2))
		world_node(pouch)
		g3["pouch"] = pouch
		var dots := []
		var dm := SphereMesh.new()
		dm.radius = 0.012
		dm.height = 0.024
		for k in 10:
			var d := MeshInstance3D.new()
			d.mesh = dm
			d.material_override = g3_mat(Color(1, 1, 0.9), 1.5)
			d.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			world_node(d)
			dots.append(d)
		g3["dots"] = dots
		# 과녁: 호랑이 머리 둘레에 도는 빛 고리
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.5
		ring.mesh = tm
		var rm := g3_mat(Color(1, 0.5, 0.35), 2.0)
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.no_depth_test = true
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color.a = 0.75
		ring.material_override = rm
		world_node(ring)
		g3["ring"] = ring
	var near := 1.0
	var an := aim_anchor()
	var fork := cam.project_position(an + Vector2(0, -font_size * 1.2), near)
	var sling: Node3D = g3["sling"]
	sling.global_transform = Transform3D(cam.global_transform.basis.scaled(Vector3.ONE * 1.0), cam.project_position(an, near))
	var cb := cam.global_transform.basis
	var tipL := sling.global_position + cb * Vector3(-0.09, 0.12, 0)
	var tipR := sling.global_position + cb * Vector3(0.09, 0.12, 0)
	var pouch_p := (tipL + tipR) / 2.0
	var dots: Array = g3["dots"]
	for d in dots:
		(d as Node3D).visible = false
	if cg.get("drag") != null:
		var dp: Vector2 = cg["drag"]
		pouch_p = cam.project_position(dp, near)
		var pp := an
		var vv := (an - dp) * 5.2
		var H := mg_overlay.size.y
		for k in dots.size():
			vv += Vector2(0, H * 1.4) * 0.05
			pp += vv * 0.05
			var dn: Node3D = dots[k]
			dn.visible = true
			dn.global_position = cam.project_position(pp, near + k * 0.35)
	g3_stretch(g3["bandL"], tipL, pouch_p)
	g3_stretch(g3["bandR"], tipR, pouch_p)
	(g3["pouch"] as Node3D).global_position = pouch_p
	var tgt3: Vector3 = w["aim3d"].call()
	var ring: Node3D = g3["ring"]
	var hf: float = cg["hit_flash"]
	ring.global_transform = Transform3D(Basis(cb.x, cb.z, -cb.y).scaled(Vector3.ONE * (1.0 + hf * 0.4 + sin(anim_t * 5.0) * 0.05)), tgt3)
	var pine: Node3D = g3["pine"]
	var sh: Dictionary = cg["shot"]
	if sh.is_empty():
		pine.visible = cg.get("drag") != null
		if pine.visible:
			pine.global_position = pouch_p
	else:
		pine.visible = true
		sh["age"] = float(sh.get("age", 0.0)) + delta
		var far := cam.global_position.distance_to(tgt3)
		var depth := lerpf(near, far, clampf(float(sh["age"]) / 0.45, 0.0, 1.0))
		pine.global_position = cam.project_position(sh["p"], depth)
		pine.rotation = Vector3(float(sh["spin"]), float(sh["spin"]) * 0.7, 0)
		pine.scale = Vector3.ONE * (0.5 + depth * 0.12)

func g3_simon(_delta: float) -> void:
	var pts: Array = w["simon_pts"]
	if not g3.has("shells"):
		var shells := []
		for k in pts.size():
			var n := Node3D.new()
			world_node(n)
			n.global_position = pts[k]
			var col: Color = SIMON_COLS[k]
			var m := g3_mat(col, 0.0)
			m.roughness = 0.3
			# 부채꼴 가리비: 납작한 반구 + 골 다섯 줄
			var cap := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.32
			sm.height = 0.3
			sm.is_hemisphere = true
			cap.mesh = sm
			cap.material_override = m
			cap.scale = Vector3(1.0, 0.55, 0.85)
			n.add_child(cap)
			for f in 5:
				var rib := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.035, 0.05, 0.3)
				rib.mesh = bm
				rib.material_override = g3_mat(col.darkened(0.3))
				rib.position = Vector3(0, 0.1, 0.02)
				rib.rotation = Vector3(0.35, (f - 2) * 0.38, 0)
				n.add_child(rib)
			var hinge := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(0.16, 0.06, 0.08)
			hinge.mesh = hb
			hinge.material_override = g3_mat(col.darkened(0.2))
			hinge.position = Vector3(0, 0.03, -0.24)
			n.add_child(hinge)
			n.set_meta("mat", m)
			shells.append(n)
		g3["shells"] = shells
	var lit := int(cg["lit"])
	var lt: float = cg["lit_t"]
	var shells2: Array = g3["shells"]
	for k in shells2.size():
		var n: Node3D = shells2[k]
		var m: StandardMaterial3D = n.get_meta("mat")
		var on := k == lit and lt < 0.3
		m.emission_enabled = on
		m.emission = SIMON_COLS[k]
		m.emission_energy_multiplier = 2.2
		var s := 1.0 + (0.25 * (1.0 - lt / 0.3) if on else 0.0)
		n.scale = Vector3(s, s, s)
		n.position.y = (pts[k] as Vector3).y + (0.12 * (1.0 - lt / 0.3) if on else 0.0)

func g3_dance(_delta: float) -> void:
	if not g3.has("arrow"):
		var a := Node3D.new()
		world_node(a)
		var m := g3_mat(Color(1, 0.86, 0.3), 1.6)
		var shaft := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.14, 0.08)
		shaft.mesh = bm
		shaft.material_override = m
		shaft.position = Vector3(-0.12, 0, 0)
		a.add_child(shaft)
		var head := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.2
		cm.height = 0.3
		cm.radial_segments = 3
		head.mesh = cm
		head.material_override = m
		head.position = Vector3(0.2, 0, 0)
		head.rotation.z = -PI / 2.0
		a.add_child(head)
		a.set_meta("mat", m)
		g3["arrow"] = a
	var arrow: Node3D = g3["arrow"]
	var fd: String = cg["flash_dir"]
	var ft: float = cg["flash_t"]
	arrow.visible = fd != "" and ft < 0.45
	if not arrow.visible:
		return
	var who: Node3D = w["dance_a"] if cg["phase"] == "show" else w["dance_b"]
	var cb := cam.global_transform.basis
	var ang := {"right": 0.0, "up": PI / 2.0, "left": PI, "down": -PI / 2.0}
	var rot := Basis(cb.z, float(ang.get(fd, 0.0)))
	var pop := 1.0 + maxf(0.0, 0.15 - ft) * 3.0
	arrow.global_transform = Transform3D((rot * cb).scaled(Vector3.ONE * pop), who.global_position + Vector3(0, 2.3, 0))
	(arrow.get_meta("mat") as StandardMaterial3D).albedo_color = Color(1, 0.86, 0.3) if cg["phase"] == "show" else Color(0.7, 0.95, 1.0)
	(arrow.get_meta("mat") as StandardMaterial3D).emission = (arrow.get_meta("mat") as StandardMaterial3D).albedo_color


# ---------- 미니게임 공통 ----------

# ---------- 미니게임 단계 (2026-11-28: 이야기 미니게임을 2~3단계로 길게) ----------
# cfg "rounds": [{바꿀 값...}, ...] 를 주면 한 단계를 이길 때마다 값을 바꿔 다음 단계를 이어서 해요.
# 남은 기회는 단계를 넘어 이어지고, 지면 처음 단계부터 다시. 별점은 모든 단계를 합쳐서 매겨요.
var mg_round := 0
var mg_round_total := 1
var mg_round_base: Dictionary = {}
var mg_hold := 0.0
var mg_carry_lives := -1
var mg_carry_perfect := true
var mg_first_lives := 3

# 여러 단계를 통틀어 얼마나 왔는지 (0~1). 나무 오르기·동아줄처럼 단계가 바뀌어도 이어서 오르는 놀이에 써요
func overall_progress() -> float:
	var goal := maxf(float(mg_cfg.get("goal", 1)), 0.001)
	var here := clampf(float(mg_count) / goal, 0.0, 1.0)
	if mg_type == "circle":
		here = clampf(mg_progress, 0.0, 1.0)
	return (float(mg_round) + here) / float(maxi(mg_round_total, 1))

# 품팔이 단골 표시 (흥부네 마을이 바꿔요)
func job_badge(_id: String) -> String:
	return ""

func round_cfg(i: int) -> Dictionary:
	var c := mg_round_base.duplicate()
	var rounds: Array = mg_round_base.get("rounds", [])
	if i > 0 and i - 1 < rounds.size():
		var o: Dictionary = rounds[i - 1]
		for k in o:
			c[k] = o[k]
	c["_round"] = i
	return c

# 단계 사이 안내: 화면 가운데 두루마리 띠에 "N단계 성공!"과 다음 단계 설명 (줄바꿈되어 화면 안에)
func round_banner(head: String, text: String, hold: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var pw := minf(vs.x * 0.86, font_size * 22.0)
	var pad := font_size * 0.7
	var inner := pw - pad * 2.0
	var hs := int(font_size * 1.3)
	var ts := int(font_size * 0.95)
	var hh: float = font.get_multiline_string_size(head, HORIZONTAL_ALIGNMENT_CENTER, inner, hs).y
	var th: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, inner, ts).y
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", make_round(Color(1.0, 0.96, 0.86, 0.94), font_size * 0.5))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = Vector2(pw, pad * 2.0 + hh + th + font_size * 0.3)
	panel.position = Vector2((vs.x - pw) / 2.0, vs.y * 0.42 - panel.size.y / 2.0)
	fx_layer.add_child(panel)
	var y := pad
	for row in [[head, hs, Color(0.78, 0.4, 0.08), hh], [text, ts, INK, th]]:
		var lb := Label.new()
		lb.text = row[0]
		lb.add_theme_font_override("font", font)
		lb.add_theme_font_size_override("font_size", row[1])
		lb.add_theme_color_override("font_color", row[2])
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.position = Vector2(pad, y)
		lb.size = Vector2(inner, row[3])
		panel.add_child(lb)
		y += float(row[3]) + font_size * 0.3
	panel.pivot_offset = panel.size / 2.0
	pop(panel, 1.1)
	var tw := panel.create_tween()
	tw.tween_interval(maxf(hold - 0.35, 0.3))
	tw.tween_property(panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(panel.queue_free)

func next_round() -> void:
	mg_carry_lives = maxi(mg_lives, 1)
	mg_carry_perfect = mg_perfect
	mg_round += 1
	var t := mg_type
	var d := mg_done
	# 이번 단계를 치우고 (카메라와 장면은 같은 프레임에 다시 차려요) 다음 단계를 차려요
	mg_active = false
	if mg_world:
		world_game_end()
	for child in mg_stage.get_children():
		# 지울 그림판은 바로 숨겨요 (이번 프레임에 새 그림판 대신 그려지지 않게)
		if child is CanvasItem:
			(child as CanvasItem).visible = false
		child.queue_free()
	mg_items = []
	start_game(t, round_cfg(mg_round), d)

func start_game(type: String, cfg: Dictionary, done: Callable) -> void:
	if not cfg.has("_round"):
		mg_round = 0
		mg_round_base = cfg
		mg_round_total = 1 + (cfg.get("rounds", []) as Array).size()
		mg_carry_lives = -1
		mg_carry_perfect = true
	mg_hold = 0.0
	w = {}
	world_hidden = []
	mg_type = type
	mg_cfg = cfg
	mg_done = done
	mg_progress = 0.0
	mg_lives = 3
	mg_perfect = true
	mg_count = 0
	mg_timer = 0.5
	mg_touch = false
	mg_started = false
	mg_phase = 0.0
	mg_off = 0.0
	mg_frame_angle = 0.0
	mg_speed = 0.0
	mg_has_last = false
	mg_warn_time = 0.0
	mg_items = []
	mg_step = 0
	mg_trail = 0.0
	mg_dir = 1.0
	sfx("drum")
	mg_title.text = cfg["title"] if mg_round_total <= 1 else tr("[%d/%d] %s") % [mg_round + 1, mg_round_total, cfg["title"]]
	mg_info.text = ""
	mg_bar.value = 0
	mg_overlay.visible = true
	mg_pos = mg_overlay.size / 2.0
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var c: Color = cfg.get("color", PAPER)
	if type == "circle":
		if cfg["label"] == tr("제비"):
			mg_big = mg_dot(c, mg_r, "")
			mg_swallow_face(mg_big, mg_r)
		else:
			mg_big = mg_dot(c, mg_r, cfg["label"])
		mg_move(mg_big, w * 0.5, h * 0.6)
		mg_a = mg_dot(PAPER, font_size * 0.45, "")
		mg_a.visible = false
	elif type == "follow":
		var big := mg_dot(c, mg_r, "")
		mg_big = big
		mg_move(big, w * 0.5, h * 0.6)
		mg_gourd_decor(big, mg_r, c)
		mg_c = ColorRect.new()
		mg_c.color = Color(0.25, 0.18, 0.1)
		mg_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		big.add_child(mg_c)
		place(mg_c, 0.5, 0, 0.5, 0)
		mg_c.offset_left = -5
		mg_c.offset_right = 5
		var track := Panel.new()
		track.add_theme_stylebox_override("panel", make_round(Color(0.62, 0.45, 0.28), 8))
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.size = Vector2(w * 0.8, 14)
		track.position = Vector2(w * 0.1, h * 0.78 - 7)
		mg_stage.add_child(track)
		mg_a = mg_dot(Color(0.6, 0.38, 0.16), short_side * 0.06, "")
		mg_b = mg_dot(PAPER, short_side * 0.042, "")
	elif type == "catch":
		mg_a = mg_dot(Color(0.78, 0.58, 0.32), short_side * 0.09, cfg["basket"])
	elif type == "tap":
		mg_big = mg_dot(c, mg_r * 0.8, cfg["center"])
		mg_move(mg_big, w * 0.5, h * 0.62)
	elif type == "fish":
		mg_timer = rng.randf_range(1.2, 2.4)
	mg_fx = []
	if art_key() != "":
		# 판정용 동그라미는 숨기고, 그 위치에 진짜 그림을 그려요
		for child in mg_stage.get_children():
			if child is CanvasItem and not child.is_queued_for_deletion():
				(child as CanvasItem).modulate.a = 0.0
		mg_art = Control.new()
		mg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg_stage.add_child(mg_art)
		place(mg_art, 0, 0, 1, 1)
		mg_art.draw.connect(draw_mg_art)
	var is_world: bool = cfg.get("world", false)
	mg_overlay.color = Color(0, 0, 0, 0) if is_world else Color(0.62, 0.83, 0.96, 1.0)
	mg_back.visible = not is_world
	mg_world_ui.visible = is_world
	mg_active = true
	if cfg.has("scene"):
		scene_setup(cfg["scene"])
	if CUSTOM_GAMES.has(type):
		custom_begin()
	if mg_round == 0:
		mg_lives_start = mg_lives
		mg_first_lives = mg_lives
	else:
		mg_lives_start = mg_first_lives
		mg_lives = mg_carry_lives
		mg_perfect = mg_carry_perfect
		mg_hold = 2.0
		sfx("good")
		round_banner(tr("%d단계 성공!") % mg_round, String(cfg.get("round_text", tr("다음 단계!"))), mg_hold)
	pop(mg_title, 1.15)

func end_game(ok: bool) -> void:
	if ok and mg_active and mg_round + 1 < mg_round_total:
		next_round()
		return
	mg_active = false
	if mg_world:
		if ok and mg_type == "fish":
			fish_leap(fish_kind)
		world_game_end()
		mg_back.visible = true
		mg_world_ui.visible = false
		mg_overlay.color = Color(0.62, 0.83, 0.96, 1.0)
	mg_overlay.visible = false
	mg_items = []
	for child in mg_stage.get_children():
		child.queue_free()
	var mid := mg_overlay.size / 2.0
	if ok:
		sfx("win")
		float_text(tr("성공!"), mid, Color(1, 0.9, 0.4), 2.0)
		burst(mid, Color(1, 0.85, 0.3), 18)
		# 별점: 기회를 하나도 안 잃으면 별 셋 (덤으로 엽전)
		var lost := mg_lives_start - mg_lives
		var stars := 3 if lost <= 0 else (2 if lost == 1 else 1)
		float_text("★".repeat(stars) + "☆".repeat(3 - stars), mid + Vector2(0, font_size * 2.6), Color(1, 0.86, 0.25), 2.2)
		if stars == 3 and CUSTOM_GAMES.has(mg_type):
			coins += 5
			float_text(tr("별 셋! +5냥"), mid + Vector2(0, font_size * 4.6), Color(1, 0.95, 0.6), 1.2)
	else:
		sfx("fail")
		shake(16)
		float_text(tr("아이쿠!"), mid, Color(1, 0.55, 0.45), 2.0)
	var done := mg_done
	mg_done = Callable()
	if done.is_valid():
		done.call(ok, mg_perfect)

func mg_dot(c: Color, r: float, text: String) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", make_fancy(c, r))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(r * 2.0, r * 2.0)
	mg_stage.add_child(p)
	if text != "":
		add_label(p, text, 0.7, 0, 0, 1, 1)
	return p

func mg_move(p: Control, x: float, y: float) -> void:
	p.position = Vector2(x, y) - p.size / 2.0

func on_mg_input(event: InputEvent) -> void:
	if not mg_active:
		return
	if mg_hold > 0.0:
		return
	if CUSTOM_GAMES.has(mg_type):
		custom_input(event)
		return
	var is_button: bool = event is InputEventScreenTouch or event is InputEventMouseButton
	var is_move: bool = event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask != 0)
	if is_button and not event.pressed:
		mg_touch = false
		return
	if not (is_button or is_move):
		return
	mg_touch = true
	mg_started = true
	mg_pos = event.position
	var real_press: bool = is_button and not (event is InputEventMouseButton and event.device == -1)
	if mg_type == "well3d":
		var now := float(Time.get_ticks_msec())
		if is_button:
			w["last_y"] = mg_pos.y
			w["last_ms"] = now
		elif w.has("last_y"):
			well_drag(float(w["last_y"]) - mg_pos.y, now - float(w.get("last_ms", now)))
			w["last_y"] = mg_pos.y
			w["last_ms"] = now
	if real_press and mg_type == "wood3d":
		wood_strike()
	elif real_press and mg_type == "fish":
		fish_tap()
	elif real_press and mg_type == "plant":
		plant_tap()
	elif real_press and mg_type == "axe":
		axe_tap()
	elif real_press and mg_type == "gam":
		gam_tap(mg_pos)
	if mg_type == "circle":
		if is_button:
			mg_has_last = false
		var center := Vector2(mg_overlay.size.x * 0.5, mg_overlay.size.y * 0.6)
		var offset: Vector2 = mg_pos - center
		mg_move(mg_a, mg_pos.x, mg_pos.y)
		mg_a.visible = true
		if offset.length() < mg_r * 0.5:
			mg_has_last = false
			return
		var a := offset.angle()
		if mg_has_last:
			var turned := absf(wrapf(a - mg_last_angle, -PI, PI))
			mg_frame_angle += turned
			mg_trail += turned
			if mg_trail > 0.3:
				# 손가락이 지나간 자리에 실 자국 남기기
				mg_trail = 0.0
				var mark := mg_dot(mg_cfg.get("trail", PAPER), font_size * 0.18, "")
				mg_move(mark, mg_pos.x, mg_pos.y)
				var tw := mark.create_tween()
				tw.tween_property(mark, "modulate:a", 0.0, 1.2)
				tw.tween_callback(mark.queue_free)
		mg_last_angle = a
		mg_has_last = true

func update_game(delta: float) -> void:
	for f in mg_fx:
		f[2] += delta
	mg_fx = mg_fx.filter(func(f): return f[2] < 0.6)
	if is_instance_valid(mg_art) and art_key() != "":
		mg_art.queue_redraw()
	if mg_hold > 0.0:
		# 다음 단계로 넘어가는 잠깐 (안내 글을 읽을 시간)
		mg_hold -= delta
		if mg_world:
			scene_update(0.0)
		return
	if mg_type == "circle":
		update_circle(delta)
	elif mg_type == "follow":
		update_follow(delta)
	elif mg_type == "catch":
		update_catch(delta)
	elif mg_type == "fish":
		update_fish(delta)
		update_fish_world(delta)
	elif mg_type == "net":
		update_net(delta)
	elif mg_type == "wood3d":
		update_wood3d(delta)
	elif mg_type == "well3d":
		update_well3d(delta)
	elif mg_type == "plant":
		update_plant(delta)
	elif mg_type == "gam":
		update_gam(delta)
	elif mg_type == "axe":
		update_axe(delta)
		mg_progress = float(mg_count) / AXE_GOAL
	elif CUSTOM_GAMES.has(mg_type):
		update_custom(delta)
	else:
		update_tap(delta)
	if mg_world:
		scene_update(delta)
	mg_bar.value = mg_progress * 100.0
	if mg_lives <= 0:
		end_game(false)
	elif mg_progress >= 1.0:
		end_game(true)

# 빙글빙글 돌리기: 너무 빠르면 기회가 줄어요
func update_circle(delta: float) -> void:
	var max_speed: float = mg_cfg["max_speed"]
	var turns: float = mg_cfg["turns"]
	mg_speed = lerpf(mg_speed, mg_frame_angle / delta, 0.2)
	if mg_speed > max_speed:
		# 빠르게 돌리기 시작할 때, 그리고 계속 빠르면 1초마다 기회가 줄어요
		mg_off += delta
		if mg_warn_time <= 0.0 or mg_off >= 1.0:
			mg_lives -= 1
			mg_perfect = false
			mg_off = 0.0
			sfx("bad")
			shake(14)
			flash(Color(1, 0.3, 0.3))
			pop(mg_big, 0.8)
		mg_warn_time = 1.0
	else:
		mg_progress += mg_frame_angle / (turns * TAU)
		var step := int(mg_progress * 16.0)
		if step != mg_step:
			mg_step = step
			sfx("tick", 1.0 + mg_progress)
			pop(mg_big, 1.04)
	mg_frame_angle = 0.0
	mg_warn_time -= delta
	if mg_warn_time > 0.0:
		mg_info.text = tr("%s\n남은 기회 %d") % [mg_cfg["warn"], mg_lives]
	else:
		mg_info.text = tr("남은 기회 %d") % mg_lives

# 박자 따라가기: 너무 오래 어긋나면 실패해요
func update_follow(delta: float) -> void:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var slow: float = mg_cfg["slow"]
	var goal: float = mg_cfg["goal"]
	var patience: float = mg_cfg["patience"]
	var tol: float = mg_cfg["tol"]
	var amp := w * 0.33
	var period := lerpf(slow, slow - 0.5, mg_progress)
	mg_phase += delta * TAU / period
	var guide_x := w * 0.5 + amp * sin(mg_phase)
	mg_move(mg_a, guide_x, h * 0.78)
	mg_move(mg_b, mg_pos.x, h * 0.78)
	var in_sync := mg_touch and absf(mg_pos.x - guide_x) < amp * tol
	var dir_now := signf(cos(mg_phase))
	if dir_now != mg_dir:
		# 톱이 방향을 바꾸는 순간: 박자가 맞으면 쓱싹!
		mg_dir = dir_now
		if in_sync:
			sfx("saw", rng.randf_range(0.9, 1.15))
			shake(5)
			pop(mg_big, 1.05)
			pop(mg_b, 1.5)
			burst(mg_big.position + Vector2(mg_r, mg_progress * mg_r * 2.0), PAPER, 5)
	if in_sync:
		mg_progress += delta / goal
		mg_b.modulate = Color(0.6, 1.0, 0.6)
		mg_info.text = tr("박자가 맞아요!")
	else:
		mg_b.modulate = Color(1, 1, 1)
		if mg_started:
			mg_off += delta
		mg_info.text = tr("갈색을 따라 좌우로!\n남은 여유 %d초") % int(ceil(patience - mg_off))
	if mg_off > patience * 0.4:
		mg_perfect = false
	if mg_off >= patience:
		mg_lives = 0
	mg_c.offset_bottom = mg_progress * mg_r * 2.0

# 떨어지는 것 받기: 나쁜 것을 세 번 받으면 실패해요
func update_catch(delta: float) -> void:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var goal: int = mg_cfg["goal"]
	var interval: float = mg_cfg["interval"]
	var speed: float = mg_cfg["speed"]
	var bad_ratio: float = mg_cfg["bad_ratio"]
	var basket_y: float = mg_cfg.get("basket_px", h * 0.78)
	var r := short_side * 0.055
	mg_move(mg_a, mg_pos.x, basket_y)
	mg_timer -= delta
	if mg_timer <= 0.0:
		mg_timer = interval
		var bad := rng.randf() < bad_ratio
		var item: Panel
		if bad:
			item = mg_dot(mg_item_color(mg_cfg["bad"]), r, mg_cfg["bad"])
		else:
			item = mg_dot(mg_item_color(mg_cfg["good"]), r * 0.8, mg_cfg["good"])
		mg_move(item, rng.randf_range(w * 0.12, w * 0.88), float(mg_cfg.get("spawn_px", h * 0.37)))
		if art_key() != "":
			item.modulate.a = 0.0
		mg_items.append([item, bad])
	for i in range(mg_items.size() - 1, -1, -1):
		var node: Panel = mg_items[i][0]
		var is_bad: bool = mg_items[i][1]
		node.position.y += h * speed * delta
		var center := node.position + node.size / 2.0
		var caught := absf(center.y - basket_y) < r * 1.5 and absf(center.x - mg_pos.x) < short_side * 0.09 + r * 0.5
		if caught:
			if is_bad:
				mg_lives -= 1
				mg_perfect = false
				sfx("bad")
				shake(16)
				hit_stop(0.05)
				flash(Color(1, 0.3, 0.3))
				float_text(tr("아야!"), center, Color(1, 0.55, 0.45), 1.2)
			else:
				mg_count += 1
				sfx("pop", 1.0 + mg_count * 0.04)
				pop(mg_a, 1.3)
				burst(center, Color(1, 1, 1), 5)
				float_text("+1", center, Color(1, 1, 1), 1.0)
		if caught or center.y > h * 0.9:
			node.queue_free()
			mg_items.remove_at(i)
	mg_progress = float(mg_count) / goal
	mg_info.text = tr("%s %d/%d | 남은 기회 %d") % [mg_cfg["good"], mg_count, goal, mg_lives]

# 나타나는 것 누르기: 세 번 놓치면 실패해요
func update_tap(delta: float) -> void:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var goal: int = mg_cfg["goal"]
	var interval: float = mg_cfg["interval"]
	var life: float = mg_cfg["life"]
	var r := short_side * 0.085
	mg_timer -= delta
	if mg_timer <= 0.0:
		mg_timer = interval
		var b := Button.new()
		b.text = mg_cfg["target"]
		skin_button(b, make_fancy(mg_item_color(mg_cfg["target"]), r), Color(1, 1, 1), 0.7)
		b.size = Vector2(r * 2.0, r * 2.0)
		if mg_world:
			# 3D 장면에서는 움직이는 목표라서, 손가락이 닿는 순간 바로 눌리고 판정도 넉넉하게 해요
			b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
			b.size = Vector2(r * 3.0, r * 3.0)
		mg_stage.add_child(b)
		var angle := rng.randf() * TAU
		var dist := mg_r * rng.randf_range(1.2, 1.9)
		var x := clampf(w * 0.5 + cos(angle) * dist, r, w - r)
		var y := clampf(h * 0.62 + sin(angle) * dist, h * 0.38, h * 0.84)
		mg_move(b, x, y)
		pop(b, 0.3)
		b.pressed.connect(on_tap.bind(b))
		mg_items.append([b, 0.0])
	for i in range(mg_items.size() - 1, -1, -1):
		var node: Button = mg_items[i][0]
		var age: float = mg_items[i][1] + delta
		mg_items[i][1] = age
		if art_key() != "":
			node.modulate = Color(1, 1, 1, 0)
		else:
			node.modulate = Color(1, 1, 1).lerp(Color(1.0, 0.45, 0.4), age / life)
		if age >= life:
			mg_lives -= 1
			mg_perfect = false
			sfx("bad")
			shake(12)
			flash(Color(1, 0.3, 0.3))
			node.queue_free()
			mg_items.remove_at(i)
	mg_progress = float(mg_count) / goal
	mg_info.text = tr("%s %d/%d | 남은 기회 %d") % [mg_cfg["target"], mg_count, goal, mg_lives]

func on_tap(b: Button) -> void:
	for i in mg_items.size():
		if mg_items[i][0] == b:
			mg_items.remove_at(i)
			mg_count += 1
			var at := b.position + b.size / 2.0
			match art_key():
				"wood": add_mg_fx("split", at)
				"kim": add_mg_fx("stake", at)
				"snake": add_mg_fx("snake", at)
				"sparrow": add_mg_fx("sparrow", at)
			sfx("pop", 1.0 + mg_count * 0.04)
			shake(4)
			burst(at, Color(0.6, 0.9, 0.5), 7)
			float_text([tr("뽁!"), tr("쏙!"), tr("얍!")][mg_count % 3], at, Color(1, 1, 1), 1.1)
			# 눌린 것은 커지면서 사라져요
			b.disabled = true
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.pivot_offset = b.size / 2.0
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2(1.6, 1.6), 0.15)
			tw.parallel().tween_property(b, "modulate:a", 0.0, 0.15)
			tw.tween_callback(b.queue_free)
			return

# ---------- 조작과 매 프레임 ----------

func stretch_player(shape: Vector3) -> void:
	player_body.scale = shape
	player_body.create_tween().tween_property(player_body, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

var stick_view: Control
var stick_alpha := 0.0
var auto_cam := true          # 걸어가는 쪽으로 카메라가 천천히 따라 돌아요

func draw_stick() -> void:
	if stick_alpha <= 0.01:
		return
	var r := drag_range
	var a := stick_alpha
	stick_view.draw_circle(touch_start, r * 1.05, Color(0, 0, 0, 0.18 * a))
	stick_view.draw_arc(touch_start, r, 0, TAU, 48, Color(1, 1, 1, 0.55 * a), maxf(3.0, r * 0.05), true)
	var knob := touch_start + move_input * r
	stick_view.draw_circle(knob, r * 0.42, Color(1, 0.97, 0.88, 0.75 * a))
	stick_view.draw_arc(knob, r * 0.42, 0, TAU, 32, Color(0.45, 0.32, 0.2, 0.6 * a), maxf(2.0, r * 0.03), true)

func update_stick_and_cam(delta: float) -> void:
	var want := 1.0 if touching and stick_index != -1 else 0.0
	stick_alpha = move_toward(stick_alpha, want, delta * (8.0 if want > 0.0 else 4.0))
	if stick_view != null:
		stick_view.queue_redraw()
	# 옆으로 걸으면 카메라가 천천히 주인공 뒤로 돌아와요 (뒤로 걸을 땐 그대로)
	if auto_cam and touching and move_input.length() > 0.35 and not swimming:
		var a := atan2(move_input.x, -move_input.y)
		if absf(a) < 2.2:
			cam_yaw_target -= a * minf(1.0, delta * 0.6) * move_input.length()

func on_turn() -> void:
	cam_yaw_target += PI / 2.0

func on_jump() -> void:
	jump_wanted = true
	# 물속에서는 한 번 톡 눌러도 쑥 떠올라요 (꾹 누르면 계속 올라가요)
	if swimming and player != null:
		player.velocity.y = maxf(player.velocity.y, SWIM_UP * 1.15)
		sfx("splash", 1.4)

# ---------- 헤엄치기 (장마다 물속인지 알려 줘요) ----------
const SWIM_UP := 3.2
const SWIM_SINK := 0.9
var swimming := false
var cam_prev := Vector3.ZERO
var cam_smooth_ok := false
var jump_touch := -1
var jump_mouse := false

func is_swimming() -> bool:
	return false

# 헤엄칠 때 발이 올라갈 수 있는 가장 높은 곳 (물 위로 튀어나가지 않게)
func swim_ceiling() -> float:
	return 0.0

const MOUSE_STICK := -2
var rmb_turning := false
func release_mouse_holds() -> void:
	rmb_turning = false
	jump_mouse = false
	if stick_index == MOUSE_STICK:
		stick_index = -1
		touching = false
		move_input = Vector2.ZERO
# 휴대폰/태블릿이면 터치 안내, 컴퓨터면 키보드·마우스 안내를 보여 줘요
func is_touch_device() -> bool:
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios"):
		return true
	if OS.has_feature("web"):
		return DisplayServer.is_touchscreen_available() and not JavaScriptBridge.eval("matchMedia('(pointer: fine)').matches", true)
	return false
var kb_moving := false
func keyboard_move() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.normalized()

func jump_held() -> bool:
	return jump_touch >= 0 or jump_mouse or Input.is_physical_key_pressed(KEY_SPACE)

# 카메라가 올라갈 수 있는 가장 높은 곳 (물속에서는 물 밑에 머물러요)
func cam_ceiling() -> float:
	return INF

func fall_limit() -> float:
	return -10.0

func respawn_point() -> Vector3:
	return Vector3(-2, 0, 16)

# 화면 버튼(돌리기/점프/행동)은 터치를 직접 처리해요.
# 한 손가락으로 걷는 중에도 다른 손가락으로 점프를 누를 수 있게 하기 위해서예요.
var btn_touches: Array = []
var stick_index := -1

func hud_button_hit(pos: Vector2) -> Button:
	if book_open or settings_open:
		return null
	for b in [jump_button, turn_button, action_button, book_button, settings_button]:
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return b
	return null

func hud_press(b: Button) -> void:
	if b == jump_button:
		on_jump()
	elif b == turn_button:
		on_turn()
	elif b == action_button:
		on_action()
	elif b == book_button:
		open_book()
	elif b == settings_button:
		open_settings()

func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var b := hud_button_hit(event.position)
			if b != null:
				btn_touches.append(event.index)
				if b == jump_button:
					jump_touch = event.index
				hud_press(b)
				get_viewport().set_input_as_handled()
		elif event.index in btn_touches:
			btn_touches.erase(event.index)
			if event.index == jump_touch:
				jump_touch = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index in btn_touches:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed:
		jump_mouse = false
	elif event is InputEventMouseButton and event.pressed and event.device != -1:
		# 컴퓨터 마우스 (터치에서 만들어진 가짜 마우스 이벤트는 제외)
		var b2 := hud_button_hit(event.position)
		if b2 != null:
			if b2 == jump_button:
				jump_mouse = true
			hud_press(b2)
			get_viewport().set_input_as_handled()

func pinch_dist() -> float:
	var ps := pinch_points.values()
	return (ps[0] as Vector2).distance_to(ps[1])

func pinch_angle() -> float:
	var ps := pinch_points.values()
	var d: Vector2 = (ps[1] as Vector2) - (ps[0] as Vector2)
	return atan2(d.y, d.x)

func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	# ---------- 컴퓨터 조작: WASD/방향키 걷기, 스페이스 점프, E/엔터 말 걸기·행동, Q/R 화면 돌리기 ----------
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		# 글 카드와 대화는 스페이스/엔터/E로도 넘겨요
		if k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			if in_card and card_tween != null and card_tween.is_valid() and card_overlay.modulate.a > 0.6:
				card_tween.kill()
				end_card()
				return
			if talking and not asking:
				next_line()
				return
		match k:
			KEY_SPACE:
				if not is_busy():
					on_jump()
			KEY_E, KEY_ENTER, KEY_KP_ENTER:
				if action_button != null and action_button.visible:
					on_action()
			KEY_Q:
				cam_yaw_target += PI / 4.0
			KEY_R:
				cam_yaw_target -= PI / 4.0
	# 진짜 마우스로 끌기 = 휴대폰의 손가락 끌기와 같은 조이스틱 (터치에서 만든 가짜 마우스는 device -1이라 제외)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != -1:
		if event.pressed and stick_index == -1:
			stick_index = MOUSE_STICK
			touching = true
			touch_start = event.position
			move_input = Vector2.ZERO
		elif not event.pressed and stick_index == MOUSE_STICK:
			stick_index = -1
			touching = false
			move_input = Vector2.ZERO
	elif event is InputEventMouseMotion and event.device != -1 and stick_index == MOUSE_STICK:
		move_input = ((event.position - touch_start) / drag_range).limit_length(1.0)
	# 마우스 오른쪽 버튼을 누른 채 좌우로 끌면 시야가 돌아가요 (컴퓨터용)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.device != -1:
		rmb_turning = event.pressed
	elif event is InputEventMouseMotion and event.device != -1 and rmb_turning:
		if (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			rmb_turning = false   # 버튼을 뗀 신호를 놓쳤어도 실제로 안 눌려 있으면 멈춰요
		else:
			cam_yaw_target -= event.relative.x * 0.006
			cam_yaw = cam_yaw_target
	# 두 손가락으로 벌리고 오므려 확대/축소, 컴퓨터는 마우스 휠
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_zoom_target = clampf(cam_zoom_target * 0.9, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_zoom_target = clampf(cam_zoom_target * 1.1, ZOOM_MIN, ZOOM_MAX)
	if event is InputEventScreenTouch:
		if event.pressed:
			pinch_points[event.index] = event.position
		else:
			pinch_points.erase(event.index)
		if pinch_points.size() == 2:
			pinch_start_dist = maxf(pinch_dist(), 1.0)
			pinch_start_zoom = cam_zoom_target
			pinch_start_angle = pinch_angle()
			pinch_start_yaw = cam_yaw_target
			pinch_rotating = false
			# 확대 중에는 걷지 않아요
			stick_index = -1
			touching = false
			move_input = Vector2.ZERO
			return
		if pinch_points.size() > 2:
			return
	elif event is InputEventScreenDrag and pinch_points.has(event.index):
		pinch_points[event.index] = event.position
		if pinch_points.size() == 2:
			cam_zoom_target = clampf(pinch_start_zoom * pinch_start_dist / maxf(pinch_dist(), 1.0), ZOOM_MIN, ZOOM_MAX)
			# 두 손가락을 비틀면 화면이 돌아가요 (지도 앱처럼 손가락을 따라 세상이 돌아요)
			var turn := wrapf(pinch_angle() - pinch_start_angle, -PI, PI)
			if not pinch_rotating and absf(turn) > 0.14:
				pinch_rotating = true
				pinch_start_angle = pinch_angle()
				turn = 0.0
			if pinch_rotating:
				cam_yaw_target = pinch_start_yaw + turn
			return
	if event is InputEventScreenTouch:
		if event.pressed:
			if stick_index == -1 and pinch_points.size() == 1:
				stick_index = event.index
				touching = true
				touch_start = event.position
				move_input = Vector2.ZERO
		elif event.index == stick_index:
			stick_index = -1
			touching = false
			move_input = Vector2.ZERO
	elif event is InputEventScreenDrag and touching and event.index == stick_index:
		move_input = ((event.position - touch_start) / drag_range).limit_length(1.0)

func _physics_process(delta: float) -> void:
	if player == null:
		return
	if mg_active:
		update_game(delta)
	var busy := is_busy()
	if busy:
		move_input = Vector2.ZERO
		jump_wanted = false
		stick_index = -1
		touching = false
		btn_touches.clear()
		pinch_points.clear()
	update_stick_and_cam(delta)
	var kb := keyboard_move() if not busy else Vector2.ZERO
	if kb != Vector2.ZERO:
		move_input = kb
		kb_moving = true
	elif kb_moving:
		kb_moving = false
		if stick_index == -1:
			move_input = Vector2.ZERO
	cam_yaw = lerp_angle(cam_yaw, cam_yaw_target, minf(1.0, delta * 8.0))
	var speed := SPEED
	if has_shoes:
		speed = SPEED * 1.3
	if speed_boost > 0.0:
		# 물살을 탄 동안 쑥쑥 (용궁 탈출)
		speed_boost -= delta
		speed *= 1.55
	var dir := Vector3(move_input.x, 0, move_input.y).rotated(Vector3.UP, cam_yaw)
	player.velocity.x = dir.x * speed
	player.velocity.z = dir.z * speed
	swimming = is_swimming()
	if swimming:
		# 물속: 위로 버튼을 누르고 있으면 떠오르고, 떼면 천천히 가라앉아요
		player.velocity.x *= 0.72
		player.velocity.z *= 0.72
		var want_vy := SWIM_UP if (jump_held() and not busy) else -SWIM_SINK
		player.velocity.y = lerpf(player.velocity.y, want_vy, minf(1.0, delta * 3.0))
		if player.position.y > swim_ceiling() and player.velocity.y > 0.0:
			player.velocity.y = 0.0
	elif player.is_on_floor():
		if jump_wanted:
			player.velocity.y = JUMP
			sfx("jump")
			stretch_player(Vector3(0.8, 1.25, 0.8))
		else:
			player.velocity.y = 0
	else:
		player.velocity.y -= GRAVITY * delta
	jump_wanted = false
	var fall_speed := -player.velocity.y
	player.move_and_slide()
	var on_floor := player.is_on_floor()
	if on_floor and not was_on_floor and fall_speed > 3.0 and not swimming:
		# 착지: 쿵 하고 납작해졌다 돌아오기
		sfx("land")
		stretch_player(Vector3(1.3, 0.7, 1.3))
		burst3d(player.position, Color(0.85, 0.8, 0.65), 8)
	was_on_floor = on_floor
	if on_floor and dir.length() > 0.1 and not swimming:
		# 걸을 때 통통 튀고 발소리 내기
		# 살짝 밀면 걷고, 끝까지 밀면 달려요. 빠를수록 걸음 박자도 빨라져요
		var push := dir.length()
		gait_run = lerpf(gait_run, clampf((push - 0.45) / 0.45, 0.0, 1.0), 0.15)
		walk_phase += delta * lerpf(6.5, 12.5, gait_run) * maxf(push, 0.35)
		if player_body.has_meta("skel"):
			player_body.position.y = 1.0 + gait_bob(fposmod(walk_phase / TAU, 1.0), gait_run) * limb_amt
		else:
			player_body.position.y = 1.0 + absf(sin(walk_phase)) * 0.12
		limb_amt = lerpf(limb_amt, 1.0, 0.3)
		var steps := int(walk_phase / PI)
		if steps != step_count:
			step_count = steps
			# 동작 클립으로 걸을 땐 발이 땅에 닿는 순간에 맞춰 따로 울려요
			if not player_body.get_meta("anim_on", false) or not player_body.has_meta("step_times"):
				sfx("step", rng.randf_range(0.85, 1.15))
	else:
		player_body.position.y = lerpf(player_body.position.y, 1.0, 0.3)
		limb_amt = lerpf(limb_amt, 0.0, 0.25)
	arm_up_amt = lerpf(arm_up_amt, 0.0 if (on_floor or swimming) else 1.0, 0.3)
	player_body.set_meta("gait", [fposmod(walk_phase / TAU, 1.0), limb_amt, gait_run])
	var cur_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if swimming:
		limb_amt = lerpf(limb_amt, clampf(cur_speed / 2.0, 0.0, 1.0), 0.2)
	if not (mg_active and mg_world) and (on_floor or swimming) and arm_up_amt < 0.15 and drive_anim(player_body, limb_amt, gait_run, cur_speed / lerpf(2.6, 6.5, gait_run)):
		# 동작 클립이 몸의 오르내림까지 해 줘요
		player_body.position.y = lerpf(player_body.position.y, 1.0, 0.3)
		anim_footsteps(on_floor and not swimming)
	else:
		stop_anim(player_body)
		if mg_active and mg_world:
			world_pose(delta)
		else:
			pose_person(player_body, sin(walk_phase) * limb_amt, arm_up_amt)
	if dir.length() > 0.1 and on_floor:
		player_body.rotation.x = lerpf(player_body.rotation.x, 0.04 if player_body.has_meta("skel") else 0.12, 0.2)
	else:
		player_body.rotation.x = lerpf(player_body.rotation.x, 0.0, 0.2)
	if player.position.y < fall_limit():
		player.position = respawn_point()
		player.velocity = Vector3.ZERO
	if dir.length() > 0.1:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 14.0))
	cam_zoom = lerpf(cam_zoom, cam_zoom_target, minf(1.0, delta * 10.0))
	if mg_active and mg_world:
		# 미니게임 자리로 카메라가 스르륵 다가가요
		cam.global_transform = cam.global_transform.interpolate_with(world_cam, minf(1.0, delta * 5.0))
	else:
		# 기본보다 가까이 당기면 카메라가 점점 낮아지며 앞을 바라봐요 (하늘이 보여요)
		var offs := CAM_OFFSET * cam_zoom
		var look_y := 1.3
		if cam_zoom < 1.0:
			var nk := clampf((cam_zoom - ZOOM_MIN) / (1.0 - ZOOM_MIN), 0.0, 1.0)
			nk = nk * nk * (3.0 - 2.0 * nk)
			offs = CAM_NEAR.lerp(CAM_OFFSET, nk)
			look_y = lerpf(2.6, 1.3, nk)
		if swimming:
			# 물속: 뒤에서 낮게 따라가며 앞을 바라봐요 (물 위로 튀어나가지 않게)
			offs = Vector3(0, 2.2, 7.0) * clampf(cam_zoom, 0.6, 1.4)
			look_y = 0.6
		cam.position = player.position + offs.rotated(Vector3.UP, cam_yaw)
		var gh := cam_ground(cam.position.x, cam.position.z)
		if cam.position.y < gh + 1.2:
			cam.position.y = gh + 1.2
		var ceil_y := cam_ceiling()
		if cam.position.y > ceil_y:
			cam.position.y = maxf(ceil_y, gh + 0.5)
		# 물속에서는 카메라가 부드럽게 따라와요 (출렁임 줄이기)
		if swimming and cam_smooth_ok:
			cam.position = cam_prev.lerp(cam.position, minf(1.0, delta * 6.0))
		cam_prev = cam.position
		cam_smooth_ok = true
		cam.look_at(player.position + Vector3(0, look_y, 0))
	if cam_kick > 0.01:
		cam.position -= cam.global_transform.basis.z * cam_kick * 0.5
		cam.position.y -= cam_kick * 0.15
		cam_kick = lerpf(cam_kick, 0.0, minf(1.0, delta * 14.0))

	# 화면 흔들림
	if shake_amt > 0.3:
		var jolt := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake_amt * short_side / 1000.0
		ui_layer.offset = jolt
		cam.position += Vector3(jolt.x, jolt.y, 0) * 0.012
		shake_amt = lerpf(shake_amt, 0.0, minf(1.0, delta * 12.0))
	else:
		shake_amt = 0.0
		ui_layer.offset = Vector2.ZERO
	# 엽전 숫자가 또르르 올라가기
	if shown_coins != coins:
		shown_coins += signi(coins - shown_coins)
		update_quest_text()
	# 이야기 조각이 둥실둥실
	idle_time += delta
	for t in things:
		if t["kind"] == "tale":
			var tk := tale_key(t)
			(t["node"] as Node3D).visible = not tale_flags(tk[0])[tk[1]] and tale_spot_ready(tk[0], tk[1])
		if t["kind"] == "piece" or t["kind"] == "tale":
			var piece: Node3D = t["node"]
			var ball: Node3D = piece.get_child(0)
			ball.position.y = 0.75 + sin(idle_time * 3.0 + piece.position.x) * 0.12
			ball.rotation.y = idle_time * 1.4 + piece.position.x

	current_thing = {}
	if not busy:
		current_thing = find_thing()
	if current_thing.is_empty():
		action_button.visible = false
	else:
		action_button.text = action_text(current_thing)
		action_button.visible = true
	jump_button.visible = not busy
	turn_button.visible = false

# ---------- 장마다 덮어쓰는 훅 (빈 함수: 각 장 스크립트가 실제 내용을 채워요) ----------

# 맵과 마을을 지어요 (주인공과 화면을 만들기 전에 불려요)
func build_chapter() -> void:
	pass

# 화면 부품을 만든 뒤 물건을 흩어 놓는 등 마무리해요
func after_ui() -> void:
	pass

# 첫 이야기 카드를 보여 주며 장을 시작해요
func start_chapter() -> void:
	pass

# 흙길·마당 같은 땅 얼룩을 칠해요 (splat_stamp 로 splat_r, splat_g 에)
func paint_ground_splat() -> void:
	pass

# 숲 바닥처럼 땅을 살짝 짙게 할 곳 (0~1)
func splat_forest(_x: float, _z: float) -> float:
	return 0.0

# 이정표(다음 이야기로 가는 길)를 눌렀을 때
func on_gate() -> void:
	pass

# 카메라 자리의 땅 높이 (언덕이 있는 장은 덮어써서 카메라가 땅속에 묻히지 않게 해요)
func cam_ground(_x: float, _z: float) -> float:
	return -100.0

func make_world() -> void:
	pass

func make_village() -> void:
	pass

func herb_kinds_done() -> int:
	var n := 0
	for c in herb_counts:
		if int(c) >= HERB_NEED:
			n += 1
	return n

func read_story(i: int) -> void:
	sfx("tap")
	if not tale_flags(book_village)[i]:
		return
	var st: Dictionary = tale_list(book_village)[i]
	story_reader_label.text = "%d. %s\n\n%s" % [i + 1, st["title"], st["text"]]
	story_box.visible = false
	story_reader.visible = true

func scatter_items() -> void:
	pass

func story_count() -> int:
	var n := 0
	for r in story_read:
		if r:
			n += 1
	return n

func get_piece_id(id: int, extra: String) -> void:
	pass

func world_pose(delta: float) -> void:
	if scene_pose():
		return
	if mg_type == "fish" and fish_place == "ch2_chik":
		# 칡뿌리: 쪼그려 앉아 두 손으로 덩굴을 잡고 몸을 뒤로 젖혀 당겨요
		var tug := sin(anim_t * 9.0) * (0.12 if mg_step == 3 else 0.05)
		pose_custom(Vector3(-0.75 + tug, 0.15, -0.35), Vector3(-0.75 - tug, 0.15, -0.35), -0.35 - mg_progress * 0.15, 0.55)
		return
	if mg_type == "fish":
		var jerk: float = w.get("jerk", 0.0)
		var fight := 0.0
		if mg_step >= 2:
			fight = sin(anim_t * 18.0) * 0.06
		pose_custom(Vector3(-0.5, 0.45, -0.3), Vector3(-1.05 - jerk * 0.6 + fight, 0.3, -0.85 + jerk * 0.3), 0.06 - jerk * 0.1, 0.12)
		if tool_node != null and tool_node.visible:
			var fwd := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
			place_tool((fwd * 0.75 + Vector3(0, 0.62 + jerk * 0.5, 0)).normalized())


func splash3d(pos: Vector3, big: bool = false) -> void:
	burst3d(pos + Vector3(0, 0.1, 0), Color(0.75, 0.9, 1.0), 26 if big else 12)
	ripple3d(pos, 1.6 if big else 0.9)

func chips3d(pos: Vector3) -> void:
	pass

func wood_marker() -> float:
	return 0.0

func wood_zone() -> float:
	return 0.0

func update_wood3d(delta: float) -> void:
	pass

func wood_strike() -> void:
	pass

func update_well3d(delta: float) -> void:
	pass

func well_drag(dy: float, dt_ms: float) -> void:
	pass

# 개울 흘림 낚시 찌 흐르기 (흥부네가 덮어써요)
func update_creek_drift(_delta: float) -> void:
	pass

# 바위 웅덩이 들여다보기 낚시, 칡 당기기 (고갯길이 덮어써요)
func update_pool_bite(_delta: float) -> void:
	pass

func update_chik_world(_delta: float) -> void:
	pass

var reel_was_touch := false
var reel_from_y := 0.0
var reel_from_off := 0.0

# 초록 칸 반 높이 (넉넉하게: 어려운 물고기도 맞추기 쉽게)
func reel_half(hard: float) -> float:
	return lerpf(0.21, 0.15, hard)

# 힘겨루기가 얼마나 어려운지 (칡뿌리는 물고기가 아니라 따로)
func fish_hard() -> float:
	if fish_place == "ch2_chik":
		return 0.55
	return float(FISH[fish_kind]["hard"])

func update_fish_world(delta: float) -> void:
	if mg_world and fish_place == "ch2_chik" and mg_type == "fish":
		update_chik_world(delta)
		return
	if not mg_world or not w.has("bobber"):
		return
	var bob: Node3D = w["bobber"]
	var base: Vector3 = w["bob_at"]
	var shadow: Node3D = w["shadow"]
	var bang: Label3D = w["bang"]
	w["jerk"] = maxf(0.0, float(w["jerk"]) - delta * 3.0)
	var target := base
	if fish_place == "ch2_chik":
		update_chik_world(delta)
		return
	if fish_place == "ch1_creek" and mg_step <= 1:
		update_creek_drift(delta)
		base = w["bob_at"]
	elif fish_place == "ch2_pool" and mg_step <= 1:
		update_pool_bite(delta)
		base = w["bob_at"]
	if mg_step == 0:
		var nib := 0.03 if fmod(mg_phase, 1.7) < 0.15 else 0.0
		if fish_place == "ch1_creek":
			nib = 0.0
		bob.visible = true
		bob.position = base + Vector3(0, sin(mg_phase * 2.2) * 0.015 - nib, 0)
		shadow.visible = false
		bang.visible = false
		if nib > 0.0 and rng.randf() < 0.1:
			ripple3d(base, 0.5)
	elif mg_step == 1:
		bob.position = base + Vector3(0, -0.08, 0)
		bang.visible = true
		bang.position = base + Vector3(0, 0.75 + sin(anim_t * 20.0) * 0.05, 0)
		if rng.randf() < delta * 6.0:
			ripple3d(base, 0.8)
	else:
		bob.visible = false
		bang.visible = false
		shadow.visible = true
		var fx := (mg_trail - 0.5) * 3.4
		var fz := sin(mg_phase * 2.3) * 0.9
		var fc: Vector3 = w["fight_c"]
		if fish_place == "ch1_creek":
			# 개울에서는 물살을 따라 좌우로 끌려다녀요
			target = fc + Vector3(fx * 0.8, 0.0, fz * 0.25)
		else:
			target = fc + Vector3(fz * 0.4, 0.0, fx)
		shadow.position = target
		shadow.rotation.y = atan2(mg_dir - mg_trail, 0.2) * 0.8
		w["splash_t"] = float(w["splash_t"]) - delta
		if float(w["splash_t"]) <= 0.0:
			w["splash_t"] = rng.randf_range(0.35, 0.8)
			splash3d(target)
			sfx("splash", rng.randf_range(1.2, 1.5))
		target += Vector3(0, 0.02, 0)
	# 낚싯줄
	var tip := tool_tip(2.3)
	var end := bob.position + Vector3(0, 0.06, 0) if mg_step < 2 else target
	line_mesh.clear_surfaces()
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := 0.25 if mg_step < 2 else 0.05
	for i in 13:
		var t := i / 12.0
		var p := tip.lerp(end, t) - Vector3(0, sag * sin(t * PI), 0)
		line_mesh.surface_add_vertex(p)
	line_mesh.surface_end()

func fish_leap(kind: int) -> void:
	if fish_place == "ch2_chik":
		return
	var f: Dictionary = FISH[kind]
	var col: Color = f["col"]
	var fish := Node3D.new()
	add_child(fish)
	var ln: float = f["len"]
	fish.add_child(fish_node(kind))
	var from: Vector3 = (w["bob_at"] as Vector3) + Vector3(0, 0.01, 0) if w.has("bob_at") else POND_C + Vector3(1.0, 0.1, 0.3)
	var to := player.position + Vector3(0, 1.3, 0)
	fish.position = from
	splash3d(from, true)
	sfx("splash", 0.9)
	var tw := fish.create_tween()
	tw.tween_method(func(t):
		fish.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.6, 0)
		fish.rotation = Vector3(0, 0, sin(t * 12.0) * 0.6 + t * 6.0), 0.0, 1.0, 0.7)
	tw.tween_callback(func():
		burst3d(fish.position, Color(1, 0.9, 0.4), 18)
		sfx("coin"))
	tw.tween_property(fish, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
	tw.tween_callback(fish.queue_free)

func draw_reel_meter(ci: CanvasItem) -> void:
	var w2 := mg_overlay.size.x
	var h := mg_overlay.size.y
	var mx := w2 * 0.88
	var y0 := h * 0.4
	var y1 := h * 0.82
	var span := y1 - y0
	d_box(ci, Vector2(mx, (y0 + y1) / 2.0), Vector2(54, span + 20), 0.0, Color(0.62, 0.45, 0.28), 4)
	d_box(ci, Vector2(mx, (y0 + y1) / 2.0), Vector2(38, span), 0.0, Color(0.3, 0.5, 0.66), 0.0)
	var hard: float = fish_hard()
	var half := reel_half(hard)
	var zone_c := y1 - mg_off * span
	var inside := mg_step == 2
	var z_top := maxf(zone_c - half * span, y0)
	var z_bot := minf(zone_c + half * span, y1)
	d_box(ci, Vector2(mx, (z_top + z_bot) / 2.0), Vector2(40, z_bot - z_top), 0.0, Color(0.45, 0.9, 0.45, 0.85) if inside else Color(0.6, 0.85, 0.5, 0.6), 3)
	if fish_place == "ch2_chik":
		# 칡뿌리 표시: 갈색 뿌리 토막
		var rc := Vector2(mx, y1 - mg_trail * span)
		d_ell(ci, rc, 9, 20, Color(0.55, 0.38, 0.22), sin(anim_t * 8.0) * 0.2, 3.0)
		d_line(ci, rc + Vector2(0, 18), rc + Vector2(-7, 30), Color(0.55, 0.38, 0.22), 3)
		return
	draw_fish2d(ci, Vector2(mx, y1 - mg_trail * span), 17, fish_kind, -PI / 2.0 + sin(anim_t * 10.0) * 0.3, true)

func scene_setup(scene: String) -> void:
	pass

func plant_world_pos(row: int, col: int) -> Vector3:
	return Vector3.ZERO

func update_south(delta: float) -> void:
	pass

func farm_action_text() -> String:
	return ""


func load_south() -> void:
	pass


func fish_kinds_found() -> int:
	return fish_found_in(fish_place)

func start_fishing() -> void:
	pass

func fish_tap() -> void:
	var at := Vector2(mg_overlay.size.x * 0.42, mg_overlay.size.y * 0.58)
	if mg_step == 0:
		mg_lives -= 1
		mg_perfect = false
		mg_timer = rng.randf_range(1.6, 3.2)
		sfx("bad")
		shake(10)
		float_text(tr("너무 일찍 챘어요!"), at, Color(1, 0.6, 0.5), 1.1)
	elif mg_step == 1:
		mg_step = 2
		sfx("splash", rng.randf_range(0.9, 1.1))
		fish_world_hooked()
		mg_progress = 0.3
		mg_off = 0.25
		mg_trail = 0.3
		mg_dir = 0.5
		mg_speed = 0.0
		mg_frame_angle = 0.0
		sfx("good")
		shake(8)
		burst(at, Color(0.8, 0.95, 1.0), 10)
		float_text(tr("걸렸다!"), at, Color(1, 1, 1), 1.3)

func update_fish(delta: float) -> void:
	mg_phase += delta
	var at := Vector2(mg_overlay.size.x * 0.42, mg_overlay.size.y * 0.58)
	if mg_step == 0:
		mg_timer -= delta * (1.6 if good_rod else 1.0)
		mg_info.text = tr("찌를 잘 보세요... | 남은 기회 %d") % mg_lives
		if mg_timer <= 0.0:
			fish_kind = pick_fish()
			mg_step = 1
			mg_timer = lerpf(0.95, 0.6, FISH[fish_kind]["hard"])
			sfx("pop", 0.7)
			shake(4)
	elif mg_step == 1:
		mg_timer -= delta
		mg_info.text = tr("지금이에요! 눌러요!")
		if mg_timer <= 0.0:
			mg_step = 0
			mg_timer = rng.randf_range(1.5, 3.2)
			float_text(tr("미끼만 먹고 갔어요..."), at, Color(1, 1, 1), 1.0)
	else:
		var hard: float = fish_hard()
		# 손가락(마우스)을 위아래로 끌면 초록 칸이 그만큼 따라 움직여요. 손을 떼면 그 자리에 멈춰요
		# (예전엔 누르면 올라가고 떼면 떨어지는 방식이라 미끄러져서 맞추기 어려웠어요)
		if mg_touch and not reel_was_touch:
			reel_from_y = mg_pos.y
			reel_from_off = mg_off
		reel_was_touch = mg_touch
		if mg_touch:
			var span_px := maxf(1.0, mg_overlay.size.y * 0.42)
			var want := clampf(reel_from_off + (reel_from_y - mg_pos.y) / span_px, 0.0, 1.0)
			mg_off = move_toward(mg_off, want, delta * 6.0)
		mg_speed = 0.0
		mg_frame_angle -= delta
		if fish_place == "ch3_rock":
			# 갯바위: 물고기가 파도를 타고 밀려왔다 빠졌다 해요 (박자가 일정해요)
			mg_dir = 0.5 + 0.42 * sin(mg_phase * 1.7)
			mg_frame_angle = 1.0
		elif mg_frame_angle <= 0.0:
			mg_dir = rng.randf_range(0.05, 0.95)
			mg_frame_angle = rng.randf_range(lerpf(1.5, 0.45, hard), lerpf(2.4, 1.0, hard))
		mg_trail = move_toward(mg_trail, mg_dir, delta * lerpf(0.18, 0.6, hard))
		mg_trail = clampf(mg_trail + sin(mg_phase * 9.0) * 0.004 * hard, 0.0, 1.0)
		var half := reel_half(hard)
		if absf(mg_trail - mg_off) < half:
			mg_progress += delta / lerpf(2.4, 4.2, hard)
			mg_step = 2
		else:
			mg_progress -= delta * 0.2
			mg_step = 3
		if mg_progress <= 0.0:
			mg_lives -= 1
			mg_perfect = false
			mg_progress = 0.0
			mg_step = 0
			mg_timer = rng.randf_range(1.5, 3.0)
			sfx("bad")
			shake(14)
			flash(Color(1, 0.3, 0.3))
			float_text(tr("줄이 풀려 놓쳤어요!"), at, Color(1, 0.6, 0.5), 1.1)
		else:
			mg_info.text = tr("위아래로 끌어 초록 칸 맞추기 | 남은 기회 %d") % mg_lives

func draw_fish2d(ci: CanvasItem, c: Vector2, s: float, kind: int, rot: float, shadow: bool) -> void:
	var f: Dictionary = FISH[kind]
	if f.has("tex"):
		var tx: Texture2D = tex_or(f["tex"], null)
		if tx != null:
			var sz := Vector2(s * 2.6, s * 1.95)
			ci.draw_set_transform(c, rot, Vector2.ONE)
			ci.draw_texture_rect(tx, Rect2(-sz / 2.0, sz), false, Color(0.1, 0.18, 0.28, 0.45) if shadow else Color(1, 1, 1))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
	if f["id"] == "gajae":
		var cc: Color = Color(0.12, 0.22, 0.32, 0.45) if shadow else f["col"]
		var o := 0.0 if shadow else 3.0
		d_ell(ci, c, s * 0.55, s * 0.26, cc, rot, o)
		for k in 3:
			d_ell(ci, c + Vector2(-s * (0.65 + k * 0.22), 0).rotated(rot), s * 0.14, s * (0.22 - k * 0.03), cc, rot, o)
		for side in [-1.0, 1.0]:
			d_line(ci, c + Vector2(s * 0.4, side * s * 0.1).rotated(rot), c + Vector2(s * 0.75, side * s * 0.35).rotated(rot), cc, 4)
			d_ell(ci, c + Vector2(s * 0.85, side * s * 0.38).rotated(rot), s * 0.2, s * 0.1, cc, rot + side * 0.3, o)
		if not shadow:
			ci.draw_circle(c + Vector2(s * 0.42, -s * 0.12).rotated(rot), s * 0.05, Color(0.05, 0.05, 0.05))
		return
	var col: Color = f["col"]
	var ln: float = f["len"]
	var th: float = f["thin"]
	var ol := 3.0
	if shadow:
		col = Color(0.12, 0.22, 0.32, 0.45)
		ol = 0.0
	var wig := sin(anim_t * 12.0) * 0.25
	var tail := PackedVector2Array([c + Vector2(-s * ln * 0.75, 0).rotated(rot), c + Vector2(-s * ln * 1.25, -s * 0.38).rotated(rot + wig), c + Vector2(-s * ln * 1.2, s * 0.38).rotated(rot + wig)])
	d_poly(ci, tail, col.darkened(0.1), ol)
	d_ell(ci, c, s * ln * 0.85, s * th, col, rot, ol)
	if shadow:
		return
	d_ell(ci, c + Vector2(-s * 0.1, -s * th * 0.75).rotated(rot), s * 0.3, s * 0.12, col.darkened(0.15), rot, 2.0)
	d_ell(ci, c + Vector2(s * ln * 0.05, s * th * 0.35).rotated(rot), s * ln * 0.55, s * th * 0.4, col.lightened(0.3), rot, 0.0)
	var eye := c + Vector2(s * ln * 0.55, -s * th * 0.25).rotated(rot)
	ci.draw_circle(eye, s * 0.11, Color(1, 1, 1))
	ci.draw_circle(eye + Vector2(s * 0.02, 0).rotated(rot), s * 0.065, Color(0.1, 0.08, 0.08))
	if f.has("stripe"):
		d_ell(ci, c + Vector2(s * 0.05, 0).rotated(rot), s * ln * 0.7, s * th * 0.22, f["stripe"], rot, 0.0)
	if f.has("bars"):
		for k in 4:
			d_ell(ci, c + Vector2((k - 1.5) * s * 0.3, 0).rotated(rot), s * 0.07, s * th * 0.85, f["bars"], rot, 0.0)
	if f.has("spots"):
		for k in 5:
			ci.draw_circle(c + Vector2((k - 2) * s * 0.18, (k % 2) * s * th * 0.4 - s * th * 0.2).rotated(rot), s * 0.06, f["spots"])
	if f.has("fin"):
		d_ell(ci, c + Vector2(-s * 0.05, s * th * 0.85).rotated(rot), s * 0.22, s * 0.08, f["fin"], rot, 0.0)
	if f["id"] == "megi":
		for k in [-1.0, 1.0]:
			d_line(ci, c + Vector2(s * ln * 0.8, s * 0.05).rotated(rot), c + Vector2(s * ln * 1.25, k * s * 0.35).rotated(rot), col.darkened(0.3), 3)
	if f["id"] == "gold_ingeo":
		for k in 3:
			ci.draw_circle(c + Vector2((k - 1) * s * 0.35, -s * 0.05).rotated(rot), s * 0.08, Color(1, 1, 0.85, 0.8))

func draw_pond_scene(ci: CanvasItem) -> void:
	pass


func plant_slot(row: int, col: int) -> Vector2:
	return Vector2.ZERO

func plant_cursor_x() -> float:
	return 0.0

func plant_tap() -> void:
	pass

func update_plant(delta: float) -> void:
	pass

func draw_plant_scene(ci: CanvasItem) -> void:
	pass


func draw_sparrow2d(ci: CanvasItem, c: Vector2, s: float, danger: float, flap: float) -> void:
	pass

func draw_scarecrow2d(ci: CanvasItem, c: Vector2, s: float) -> void:
	pass

func draw_rice_field(ci: CanvasItem) -> void:
	pass

func farm_action() -> void:
	pass

func make_decor() -> void:
	pass

func make_forest() -> void:
	pass

func update_quest_text() -> void:
	pass

func talk_to(id: String) -> void:
	pass

func start_snake() -> void:
	pass

func start_saw() -> void:
	pass

func start_job(id: String) -> void:
	pass

func update_axe(delta: float) -> void:
	pass

func axe_tap() -> void:
	pass

func update_gam(delta: float) -> void:
	pass

func gam_tap(pos: Vector2) -> void:
	pass

# ---------- 다른 마을 부탁 (collect_plan.md 5장) ----------
# 모은 물고기·약초를 다른 마을 사람에게 가져다줘요. 가진 수 = 도감에 센 수 - 이미 드린 수
# 저장: [common] requests {id: "asked"/"done"}, given {"herb.miyeok": 3}, gifts [이름표]
# [id, 말 거는 사람 id, 그 사람 마을, 부르는 이름, 필요한 것 [[종류, id, 수]], 부탁 대사, 고맙다는 대사, 엽전, 선물 이름표]
const REQUESTS_KO := [
	{"id": "heungbu_miyeok", "npc": "heungbu", "region": "ch1", "who": "흥부", "need": [["herb", "miyeok", 3]],
		"ask": ["얘야, 부탁이 하나 있단다. 곧 우리 막내 생일이거든.", "생일엔 미역국을 끓여 줘야 하는데, 이 산골엔 미역이 없지 뭐냐.", "바닷가 마을 얕은 바닷속에 미역이 자란다더구나. 미역 세 줄기만 구해다 주겠느냐?"],
		"thanks": ["아이고, 미역이로구나! 바다 냄새가 물씬 나는걸.", "막내가 미역국 한 그릇에 얼마나 좋아할지... 정말 고맙다.", "이건 내가 박 속을 파서 만든 바가지란다. 네 집에 두고 쓰렴."],
		"coins": 15, "gift": "gourd_bowl"},
	{"id": "fisher_doldom", "npc": "fisher", "region": "ch1", "who": "강태공", "need": [["fish", "doldom", 1]],
		"ask": ["허허, 평생 이 연못에서 세월만 낚았구나.", "바다엔 줄무늬가 선명한 돌돔이란 놈이 산다던데, 그놈 얼굴 한번 보는 게 소원이란다.", "바닷가 갯바위에서 맑은 날 잘 문다더구나. 한 마리만 보여 주겠느냐?"],
		"thanks": ["오오, 이게 돌돔이로구나! 줄무늬가 꼭 먹으로 그은 것 같구나.", "평생소원을 풀었다. 답례로 내가 아끼던 대나무 낚싯대를 주마.", "이 낚싯대로 낚으면 물고기가 훨씬 빨리 물 게다."],
		"coins": 0, "gift": "good_rod"},
	{"id": "herbalist_hamcho", "npc": "herbalist", "region": "ch2", "who": "약초꾼 할아버지", "need": [["herb", "hamcho", 2]],
		"ask": ["이보게, 바닷가 갯벌엔 짠맛이 나는 풀이 자란다던데 들어 봤나?", "함초라고 하더군. 산에서만 약초를 캔 나는 평생 구경도 못 했지.", "바닷가 동쪽 갯벌에서 함초 두 포기만 캐다 주게나. 약효를 꼭 알아보고 싶구먼."],
		"thanks": ["허허, 이게 함초로군! 마디마디가 통통한 게 꼭 작은 대나무 같구먼.", "어디 보자... 짭짤하구먼! 고마우이.", "답례로 귀띔 하나 해 주지. 영지버섯은 비나 안개 낀 날, 첫째 고개 너머와 수수밭 둑 근처 그루터기에 돋는다네."],
		"coins": 10, "gift": "", "tale": ["ch2", 4], "tale_say": "약초꾼 할아버지가 어릴 적 들은 옛이야기를 하나 들려주었다."},
	{"id": "host_fish", "npc": "host", "region": "ch2", "who": "잔칫집 영감", "need": [["fish", "bungeo", 2], ["fish", "ingeo", 1]],
		"ask": ["자네 덕에 고갯길이 다시 조용해졌으니 동네 잔치를 한 번 더 열까 하네.", "그런데 잔치 국을 끓일 물고기가 없구먼. 이 고갯길 웅덩이 물고기는 너무 작아.", "흥부네 마을 남쪽 연못에서 붕어 두 마리와 잉어 한 마리만 구해다 주겠나?"],
		"thanks": ["옳지, 붕어가 통통하고 잉어도 실하구먼!", "이 정도면 온 동네 사람들이 한 그릇씩 먹고도 남겠네.", "떡집 할머니가 쪄 둔 떡을 광주리째 주겠네. 집에 가져가게나."],
		"coins": 20, "gift": "rice_cake_basket"},
	{"id": "haenyeo_ssuk", "npc": "haenyeo", "region": "ch3", "who": "해녀", "need": [["herb", "ssuk", 3]],
		"ask": ["물질하고 나오면 몸이 꽁꽁 얼어서 말이야.", "쑥뜸을 뜨면 금방 따뜻해지는데, 이 바닷가엔 쑥이 잘 안 자라.", "흥부네 마을 길가에 쑥이 많다던데, 쑥 세 줌만 뜯어다 줄래?"],
		"thanks": ["어머, 향긋한 쑥이네! 벌써 몸이 따뜻해지는 것 같아.", "고마워. 이건 내가 물질하다 주운 진주야. 작지만 참 곱지?"],
		"coins": 15, "gift": "pearl", "tale": ["ch3", 4], "tale_say": "해녀가 물질하다 만난 문어 장군 이야기를 들려주었다."},
	{"id": "yongwang_yeongji", "npc": "yongwang", "region": "ch3", "who": "용왕", "need": [["herb", "yeongji", 1]],
		"ask": ["뭍의 아이여, 덕분에 병은 나았소만 아직 기운이 없구려.", "뭍의 산에는 영지라는 귀한 버섯이 있다지? 몸보신에 그만이라 들었소.", "오누이 고갯길 그루터기에 비 오거나 안개 낀 날 돋는다 하오. 하나만 구해 주겠소?"],
		"thanks": ["오오, 이것이 영지로구려! 빛깔이 꼭 옻칠한 것 같소.", "벌써 기운이 솟는구려. 이번엔 욕심이 아니라 고마움으로 주는 것이오.", "용궁 앞뜰에서 자란 붉은 산호 가지라오. 뭍에서도 오래 고울 게요."],
		"coins": 30, "gift": "coral"},
	{"id": "granny_sancheoneo", "npc": "storyteller", "region": "home", "who": "이야기꾼 할머니", "need": [["fish", "sancheoneo", 1]],
		"ask": ["얘야, 할미가 젊었을 적 이야기 하나 해 줄까?", "고갯길 바위 웅덩이에 산천어라는 물고기가 살았는데, 몸에 고운 점무늬가 있었지.", "그걸 다시 한번 보면 잊어버린 옛이야기 하나가 떠오를 것 같구나. 맑은 날 잘 나온단다."],
		"thanks": ["아이고, 산천어로구나... 이 점무늬, 그대로야.", "옛날 옛적, 할미가 너만 했을 때 고갯길 웅덩이에서 한 소년을 만났단다. 그 아이는 웅덩이 물고기들에게 이름을 하나씩 붙여 주었지.", "그러고는 '이야기는 누가 들려줘야 살아 있는 거야' 하고 웃었단다. 그 말 때문에 할미는 평생 이야기꾼이 되었지.", "고맙다. 오래 잊었던 이야기를 되찾았구나. 이건 그때 그 웅덩이 가에서 주운 매끈한 돌이란다."],
		"coins": 10, "gift": "pool_stone", "tale": ["home", 3], "tale_say": "할머니가 이야기골이라는 마을 이름에 얽힌 이야기도 들려주었다."},
]
var REQUESTS: Array = []
const GIFT_NAMES_KO := {"gourd_bowl": "박 바가지", "good_rod": "대나무 낚싯대", "rice_cake_basket": "떡 광주리", "pearl": "진주", "coral": "붉은 산호 가지", "pool_stone": "웅덩이 매끈한 돌"}
var GIFT_NAMES: Dictionary = {}
var req_state := {}
var req_given := {}
var req_gifts: Array = []
var req_declined := {}   # 이번에 들렀을 때 "다음에" 한 부탁 (다시 말 걸면 평소 대화)
var good_rod := false

func load_requests(cf: ConfigFile) -> void:
	if REQUESTS.is_empty():
		REQUESTS = trd(REQUESTS_KO)
		GIFT_NAMES = trd(GIFT_NAMES_KO)
		for i in REQUESTS.size():
			REQUESTS[i]["id"] = REQUESTS_KO[i]["id"]
			REQUESTS[i]["npc"] = REQUESTS_KO[i]["npc"]
			REQUESTS[i]["region"] = REQUESTS_KO[i]["region"]
			REQUESTS[i]["need"] = REQUESTS_KO[i]["need"]
			REQUESTS[i]["gift"] = REQUESTS_KO[i]["gift"]
			if REQUESTS_KO[i].has("tale"):
				REQUESTS[i]["tale"] = REQUESTS_KO[i]["tale"]
	req_state = (cf.get_value("common", "requests", {}) as Dictionary).duplicate()
	req_given = (cf.get_value("common", "given", {}) as Dictionary).duplicate()
	req_gifts = (cf.get_value("common", "gifts", []) as Array).duplicate()
	good_rod = req_gifts.has("good_rod")
	# 이야기 조각이 생기기 전에 끝낸 부탁은 그 조각을 이미 받은 걸로 (2026-11-27)
	for r in REQUESTS:
		if r.has("tale") and req_state.get(r["id"], "") == "done":
			var flags := tale_flags(r["tale"][0])
			if int(r["tale"][1]) < flags.size():
				flags[int(r["tale"][1])] = true

func save_requests() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("common", "requests", req_state)
	cf.set_value("common", "given", req_given)
	cf.set_value("common", "gifts", req_gifts)
	cf.save(SAVE_PATH)

func item_index(kind: String, id: String) -> int:
	if kind == "fish":
		return fish_index(id)
	for i in HERBS.size():
		if HERBS[i]["id"] == id:
			return i
	return -1

func item_name(kind: String, id: String) -> String:
	var i := item_index(kind, id)
	if i < 0:
		return id
	return FISH[i]["name"] if kind == "fish" else HERBS[i]["name"]

# 지금 가진 수 (모은 수 - 이미 드린 수)
func item_have(kind: String, id: String) -> int:
	var i := item_index(kind, id)
	if i < 0:
		return 0
	var got := int(fish_caught[i]) if kind == "fish" else int(herb_counts[i])
	return maxi(0, got - int(req_given.get(kind + "." + id, 0)))

# 그 물건이 나는 마을
func item_village(kind: String, id: String) -> String:
	var i := item_index(kind, id)
	if i < 0:
		return ""
	var pl: String = FISH[i]["place"] if kind == "fish" else HERBS[i]["place"]
	return pl.split("_")[0]

func item_where(kind: String, id: String) -> String:
	var i := item_index(kind, id)
	if i < 0:
		return ""
	var v := item_village(kind, id)
	return "%s · %s" % [VILLAGE_SHORT.get(v, v), FISH[i]["hint"] if kind == "fish" else HERBS[i]["hint"]]

func request_of(id: String) -> Dictionary:
	for r in REQUESTS:
		if r["id"] == id:
			return r
	return {}

# 이 부탁을 말할 수 있는 때인가 (마을마다 덮어써요: 그 사람을 만났는지, 이야기를 끝냈는지)
func request_open(_id: String) -> bool:
	return false

# 부탁이 생길 수 있나: 이 마을 사람이고, 필요한 물건이 나는 마을 길이 열렸고, 마을 조건도 맞고
func request_can_ask(r: Dictionary) -> bool:
	if r["region"] != chapter_id():
		return false
	for n in r["need"]:
		if not road_open(item_village(n[0], n[1])):
			return false
	return request_open(r["id"])

func request_has_all(r: Dictionary) -> bool:
	for n in r["need"]:
		if item_have(n[0], n[1]) < int(n[2]):
			return false
	return true

func request_need_text(r: Dictionary) -> String:
	var parts := []
	for n in r["need"]:
		parts.append("%s %d/%d" % [item_name(n[0], n[1]), mini(item_have(n[0], n[1]), int(n[2])), int(n[2])])
	return ", ".join(parts)

func requests_done() -> int:
	var c := 0
	for r in REQUESTS:
		if req_state.get(r["id"], "") == "done":
			c += 1
	return c

# 말 걸 때 부탁을 먼저 들려줘요. 부탁 이야기를 했으면 true
func request_talk(npc: String) -> bool:
	if nb_deliver_talk(npc):
		return true
	if REQUESTS.is_empty():
		return false
	for r in REQUESTS:
		if r["npc"] != npc:
			continue
		var st: String = req_state.get(r["id"], "")
		if st == "done":
			continue
		if st == "" and request_can_ask(r):
			var lines := []
			for l in r["ask"]:
				lines.append([r["who"], l])
			lines.append(["", tr("부탁을 받았어요: %s\n(도감 \"부탁\" 쪽에서 볼 수 있어요)") % request_need_text(r)])
			req_state[r["id"]] = "asked"
			save_requests()
			say(lines, func():
				sfx("good")
				update_quest_text())
			return true
		if st == "asked" and r["region"] == chapter_id() and request_has_all(r) and not req_declined.has(r["id"]):
			ask(r["who"], tr("(부탁받은 것을 모두 가지고 있어요: %s)") % request_need_text(r), [tr("드리기"), tr("다음에")], func(i: int):
				if i == 0:
					finish_request(r)
				else:
					req_declined[r["id"]] = true)
			return true
	return false

func finish_request(r: Dictionary) -> void:
	for n in r["need"]:
		var key: String = n[0] + "." + n[1]
		req_given[key] = int(req_given.get(key, 0)) + int(n[2])
	req_state[r["id"]] = "done"
	var gift: String = r["gift"]
	if gift != "" and not req_gifts.has(gift):
		req_gifts.append(gift)
	good_rod = req_gifts.has("good_rod")
	save_requests()
	var lines := []
	for l in r["thanks"]:
		lines.append([r["who"], l])
	if gift != "":
		lines.append(["", tr("선물을 받았어요: %s") % GIFT_NAMES.get(gift, gift)])
	if r.has("tale"):
		lines.append_array(tale_lines(r["tale"][0], int(r["tale"][1]), r.get("tale_say", "")))
	if requests_done() >= REQUESTS.size():
		lines.append(["", tr("마을 사람 부탁을 모두 들어주었어요! (%d/%d)") % [requests_done(), REQUESTS.size()]])
	say(lines, func():
		if int(r["coins"]) > 0:
			earn(int(r["coins"]))
		sfx("good")
		burst(get_viewport().get_visible_rect().size * Vector2(0.5, 0.45), Color(1.0, 0.85, 0.4), 16)
		update_quest_text()
		save_progress())

# 도감 "부탁" 쪽 글
func request_rows() -> Array:
	var out := []
	for r in REQUESTS:
		var st: String = req_state.get(r["id"], "")
		var v: String = r["region"]
		var where: String = VILLAGE_SHORT.get(v, v)
		if st == "done":
			var g: String = r["gift"]
			var got := tr("엽전 %d냥") % int(r["coins"]) if int(r["coins"]) > 0 else ""
			if g != "":
				got = (got + ", " if got != "" else "") + GIFT_NAMES.get(g, g)
			out.append([true, "★ %s (%s)\n%s" % [r["who"], where, tr("다 들어줌 · 받은 것: %s") % got]])
		elif st == "asked":
			var wh := []
			for n in r["need"]:
				var w: String = item_where(n[0], n[1])
				wh.append(w if r["need"].size() == 1 else "%s: %s" % [item_name(n[0], n[1]), w])
			out.append([false, "%s (%s): %s\n%s" % [r["who"], where, request_need_text(r), tr("어디서: %s") % " / ".join(wh)]])
		else:
			out.append([false, "??? (%s)\n%s" % [where, tr("이 마을 누군가가 부탁할 일이 있대요.")]])
	return out

# ---------- 동그라미 고치기 마을 공통 (2026-12-02): 흥부네에서 쓰던 감·바구니·흙 반죽을 모든 마을이 함께 써요 ----------

# 감 몸통: 위아래가 살짝 눌리고 네 쪽으로 각진 단감 (지름 약 0.45, 가운데 원점). 색은 재질로 입혀요(흰 바탕 명암만)
func persimmon_body_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("persimmon_body"):
		return prop_mesh_cache["persimmon_body"]
	var st := MeshKit.begin()
	var ctrl := [
		[-0.19, 0.0, 0.015, 0.015],
		[-0.178, 0.0, 0.11, 0.11],
		[-0.13, 0.0, 0.198, 0.198],
		[-0.03, 0.0, 0.226, 0.226],
		[0.07, 0.0, 0.218, 0.218],
		[0.13, 0.0, 0.178, 0.178],
		[0.162, 0.0, 0.1, 0.1],
		[0.158, 0.0, 0.02, 0.02],
	]
	var rings := smooth_rings(ctrl, 4, false)
	var colf := func(t: float, a: float) -> Color:
		var groove := maxf(0.0, -cos(a * 4.0))
		var k := Color(1, 1, 1).darkened(0.2 * clampf(0.4 - t, 0.0, 0.4) / 0.4)
		k = k.darkened(groove * 0.08 * sin(PI * t))
		# 햇빛 받은 윗볼은 조금 밝게, 꼭지 둘레는 살짝 짙게
		k = k.lightened(0.12 * clampf(sin(a + 0.6) * (t - 0.4) * 2.0, 0.0, 1.0))
		if t > 0.9:
			k = k.darkened(0.12)
		return k
	var radf := func(t: float, a: float) -> float:
		return 1.0 + 0.035 * cos(a * 4.0) * sin(PI * t)
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 32, colf, radf)
	var m := MeshKit.finish(st)
	prop_mesh_cache["persimmon_body"] = m
	return m

# 감 꼭지: 네 장의 넓은 꽃받침과 짧고 굵은 꼭지
func persimmon_cap_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("persimmon_cap"):
		return prop_mesh_cache["persimmon_cap"]
	var st := MeshKit.begin()
	var top := Vector3(0, 0.152, 0)
	var g := Color(0.3, 0.38, 0.16)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var out := Vector3(cos(a), 0.05, sin(a))
		MeshKit.leaf(st, top, out, Vector3(-sin(a), 0, cos(a)), 0.12, 0.1, g.lerp(Color(0.42, 0.32, 0.16), 0.3 * (i % 2)), -0.12, "oval")
	MeshKit.tube(st, top + Vector3(0, -0.01, 0), top + Vector3(0, 0.012, 0), 0.04, 0.04, g.darkened(0.15), 4)
	MeshKit.tube(st, top + Vector3(0, 0.012, 0), top + Vector3(0.01, 0.06, 0.005), 0.013, 0.01, Color(0.36, 0.26, 0.14), 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["persimmon_cap"] = m
	return m

# 대오리 바구니: 아래가 좁은 사발 모양, 날과 씨를 엇갈려 엮은 무늬, 굵게 감은 테두리 (바닥 y=0, 높이 0.3)
func basket_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("basket"):
		return prop_mesh_cache["basket"]
	var st := MeshKit.begin()
	var light := Color(0.82, 0.68, 0.42)
	var dark := Color(0.6, 0.46, 0.26)
	var ctrl := [
		[0.0, 0.0, 0.2, 0.2],
		[0.03, 0.0, 0.235, 0.235],
		[0.15, 0.0, 0.3, 0.3],
		[0.3, 0.0, 0.34, 0.34],
	]
	var rings := smooth_rings(ctrl, 5, false)
	var colf := func(t: float, a: float) -> Color:
		var col_i := int(floor(a / TAU * 36.0))
		var row_i := int(floor(t * 9.0))
		var k := light if (col_i + row_i) % 2 == 0 else dark
		return k.darkened(0.15 * (1.0 - t))
	var radf := func(t: float, a: float) -> float:
		var col_i := int(floor(a / TAU * 36.0))
		var row_i := int(floor(t * 9.0))
		return 1.0 + (0.018 if (col_i + row_i) % 2 == 0 else 0.0)
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(1, 0, 0), 72, colf, radf, false)
	# 안쪽 벽 (조금 작게, 어둡게) 과 바닥
	var inner := []
	for rg in rings:
		inner.append([(rg[0] as Vector3) + Vector3(0, 0.012, 0), float(rg[1]) * 0.95, float(rg[2]) * 0.95])
	kit_loft(st, inner, Vector3(0, 0, 1), Vector3(1, 0, 0), 36, func(t: float, a: float) -> Color: return dark.darkened(0.25 - 0.15 * t), Callable(), false)
	var pts := []
	for i in 37:
		var a := TAU * i / 36.0
		pts.append(Vector3(cos(a) * 0.2, 0.015, sin(a) * 0.2))
	MeshKit.fan(st, Vector3(0, 0.015, 0), pts, dark.darkened(0.3), dark.darkened(0.2))
	# 굵게 감은 테두리
	var n := 40
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var c := dark.darkened(0.1) if i % 2 == 0 else light.darkened(0.05)
		MeshKit.tube(st, Vector3(cos(a0) * 0.35, 0.3, sin(a0) * 0.35), Vector3(cos(a1) * 0.35, 0.3, sin(a1) * 0.35), 0.026, 0.026, c, 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["basket"] = m
	return m

# 흙 반죽 한 덩이를 독에 펴 바른 자국 (앞면 +z, 가로 0.34 세로 0.5, 흙손으로 문지른 결)
func clay_patch_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("clay_patch"):
		return prop_mesh_cache["clay_patch"]
	var st := MeshKit.begin()
	var clay := Color(0.6, 0.43, 0.28)
	var wet := Color(0.42, 0.29, 0.19)
	var seg := 28
	var nr := 6
	var pts := []
	var cols := []
	for j in nr + 1:
		var s := float(j) / nr
		var row := []
		var crow := []
		for i in seg + 1:
			var a := TAU * i / seg
			var edge := 1.0 + 0.13 * sin(a * 3.0 + 1.0) + 0.07 * sin(a * 7.0 + 0.4)
			var x := cos(a) * 0.17 * edge * s
			var y := sin(a) * 0.25 * edge * s
			# 가운데가 도톰하고 흙손이 지나간 비스듬한 결
			var z := 0.03 * (1.0 - s * s) + 0.004 * sin(x * 50.0 + y * 30.0) * (1.0 - s)
			row.append(Vector3(x, y, z))
			var stroke := 0.5 + 0.5 * sin(x * 45.0 + y * 28.0)
			crow.append(clay.lerp(clay.lightened(0.14), stroke * (1.0 - s)).lerp(wet, s * s))
		pts.append(row)
		cols.append(crow)
	for j in nr:
		for i in seg:
			MeshKit.quad(st, pts[j][i], pts[j + 1][i], pts[j + 1][i + 1], pts[j][i + 1], cols[j][i], cols[j + 1][i], cols[j + 1][i + 1], cols[j][i + 1])
	# 가장자리에 밀려 붙은 흙 부스러기
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for k in 7:
		var a := r.randf() * TAU
		var p := Vector3(cos(a) * 0.19, sin(a) * 0.27, 0.006)
		MeshKit.ball(st, p, Vector3(0.018, 0.014, 0.01) * r.randf_range(0.7, 1.3), wet.lightened(0.05), 5, 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["clay_patch"] = m
	return m


# 이미 지은 메시를 옮기고 돌리고 색을 곱해서 다른 SurfaceTool 에 이어 붙여요 (여러 소품을 한 덩어리로)
func kit_append(st: SurfaceTool, mesh: Mesh, xf: Transform3D, tint: Color = Color(1, 1, 1)) -> void:
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs = arr[Mesh.ARRAY_COLOR]
	var idx = arr[Mesh.ARRAY_INDEX]
	var has_c: bool = cs != null and (cs as PackedColorArray).size() == vs.size()
	var order := PackedInt32Array()
	if idx != null and (idx as PackedInt32Array).size() > 0:
		order = idx
	else:
		order.resize(vs.size())
		for i in vs.size():
			order[i] = i
	for i in order:
		var c := Color(1, 1, 1)
		if has_c:
			c = (cs as PackedColorArray)[i]
		st.set_color(Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))
		st.add_vertex(xf * vs[i])

# 바구니에 담긴 것: 채운 색으로 고르던 예전 방식을 그대로 이어요
func basket_kind(fill: Color) -> String:
	if fill.a <= 0.0:
		return ""
	if fill.r > 0.9 and fill.g > 0.9:
		return "tteok"
	if fill.r > 0.85:
		return "gam"
	if fill.b > 0.6:
		return "fish"
	if fill.g > 0.65:
		return "cucumber"
	return "greens"

# 오이: 가늘고 길쭉하게 살짝 휜 몸, 오톨도톨한 돌기, 꼭지 쪽은 짙고 끝은 연한 줄무늬 (x 방향 길이 0.3)
func cucumber_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("cucumber"):
		return prop_mesh_cache["cucumber"]
	var st := MeshKit.begin()
	var rings := []
	var n := 12
	for i in n + 1:
		var t := float(i) / n
		var rad := 0.034 * pow(sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)), 0.35)
		rings.append([Vector3(lerpf(-0.15, 0.15, t), 0.012 * sin(PI * t), 0), rad, rad])
	var dg := Color(0.16, 0.32, 0.12)
	var lg := Color(0.5, 0.64, 0.3)
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(0, 1, 0), 14, func(t: float, a: float) -> Color:
		var stripe := 0.5 + 0.5 * sin(a * 5.0)
		var k := dg.lerp(lg, clampf(t * 0.9 - 0.2, 0.0, 1.0) * stripe)
		# 오톨도톨한 돌기 자리는 살짝 밝게
		if sin(t * 40.0) * sin(a * 7.0) > 0.85:
			k = k.lightened(0.25)
		return k, func(t: float, a: float) -> float:
		return 1.0 + 0.06 * maxf(0.0, sin(t * 40.0) * sin(a * 7.0)))
	# 꼭지
	MeshKit.tube(st, Vector3(-0.15, 0.0, 0), Vector3(-0.172, 0.006, 0), 0.008, 0.006, Color(0.36, 0.3, 0.14), 5)
	# 끝에 마른 꽃자국
	MeshKit.ball(st, Vector3(0.151, 0.0, 0), Vector3(0.008, 0.008, 0.008), Color(0.8, 0.7, 0.3), 5, 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["cucumber"] = m
	return m

# 가래떡 한 가닥: 매끈한 흰 떡 (x 방향 길이 0.34), 잘린 면은 살짝 누렇게. tint 로 쑥떡도 만들어요
func garaetteok_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("garaetteok"):
		return prop_mesh_cache["garaetteok"]
	var st := MeshKit.begin()
	var rings := []
	for i in 7:
		var t := float(i) / 6.0
		var rad := 0.03 * (1.0 + 0.04 * sin(t * 9.0))
		if i == 0 or i == 6:
			rad *= 0.85
		rings.append([Vector3(lerpf(-0.17, 0.17, t), 0, 0), rad, rad * 0.92])
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(0, 1, 0), 12, func(t: float, a: float) -> Color:
		var k := Color(0.97, 0.96, 0.92).lightened(0.04 * sin(a))
		if t < 0.05 or t > 0.95:
			k = Color(0.9, 0.87, 0.78)
		return k)
	var m := MeshKit.finish(st)
	prop_mesh_cache["garaetteok"] = m
	return m

# 나물 한 줌: 데치지 않은 잎사귀가 소복이 (가운데 원점, 폭 0.4)
func greens_heap(st: SurfaceTool, at: Vector3, r: RandomNumberGenerator) -> void:
	for i in 22:
		var a := r.randf() * TAU
		var rr := r.randf_range(0.0, 0.18)
		var base := at + Vector3(cos(a) * rr, 0.02 + (0.18 - rr) * 0.45 + r.randf() * 0.03, sin(a) * rr)
		var d := Vector3(cos(a + r.randf_range(-1.0, 1.0)), r.randf_range(-0.1, 0.35), sin(a + r.randf_range(-1.0, 1.0)))
		var col := Color(0.3, 0.5, 0.2).lerp(Color(0.5, 0.68, 0.28), r.randf())
		MeshKit.leaf(st, base, d, Vector3(-d.z, 0, d.x), r.randf_range(0.12, 0.2), r.randf_range(0.05, 0.08), col, 0.2, "tooth" if i % 3 == 0 else "oval")
		if i % 4 == 0:
			MeshKit.tube(st, base, base - d * 0.06 + Vector3(0, -0.01, 0), 0.006, 0.005, Color(0.55, 0.42, 0.3), 4)

# 바구니와 담긴 것을 한 덩어리로 (바닥 y=0, 반지름 0.35): gam 감, cucumber 오이, tteok 가래떡·쑥떡, fish 물고기, greens 나물
func fruit_basket_mesh(kind: String) -> ArrayMesh:
	var key := "fruit_basket_" + kind
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	kit_append(st, basket_mesh(), Transform3D.IDENTITY)
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	match kind:
		"gam":
			# 아래 다섯, 위 셋, 꼭대기 하나 소복이 쌓인 단감
			var spots := []
			for i in 6:
				var a := TAU * i / 6.0
				spots.append(Vector3(cos(a) * 0.145, 0.22, sin(a) * 0.145))
			spots.append(Vector3(0.0, 0.2, 0.0))
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				spots.append(Vector3(cos(a) * 0.075, 0.32, sin(a) * 0.075))
			for p in spots:
				var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(1, 0, 0), r.randf_range(-0.35, 0.35)) * Basis.from_scale(Vector3.ONE * 0.62)
				var xf := Transform3D(b, p)
				var tint := Color(0.96, 0.4 + 0.08 * r.randf(), 0.1)
				kit_append(st, persimmon_body_mesh(), xf, tint)
				kit_append(st, persimmon_cap_mesh(), xf)
		"cucumber":
			for layer in 2:
				for i in 4 - layer:
					var z := (i - (3 - layer) / 2.0) * 0.072
					var b := Basis(Vector3.UP, (0.2 if layer == 0 else 1.4) + r.randf_range(-0.15, 0.15)) * Basis(Vector3(1, 0, 0), r.randf() * TAU)
					var p := Basis(Vector3.UP, 0.2 if layer == 0 else 1.4) * Vector3(0, 0, z)
					kit_append(st, cucumber_mesh(), Transform3D(b, p + Vector3(0, 0.22 + layer * 0.065, 0)))
		"tteok":
			# 가래떡을 엇갈려 세 켜로 쌓고 맨 위에 쑥떡 몇 가닥
			for layer in 3:
				var yaw := 0.0 if layer % 2 == 0 else PI / 2.0
				var cnt := 5 - layer
				for i in cnt:
					var z := (i - (cnt - 1) / 2.0) * 0.064
					var b := Basis(Vector3.UP, yaw + r.randf_range(-0.08, 0.08))
					var tint := Color(1, 1, 1) if layer < 2 or i % 2 == 0 else Color(0.5, 0.66, 0.36)
					kit_append(st, garaetteok_mesh(), Transform3D(b, b * Vector3(0, 0, z) + Vector3(0, 0.2 + layer * 0.056, 0)), tint)
		"fish":
			# 옆으로 누운 물고기 셋이 엇갈려 담겼어요
			var kinds := [0, 1, 2]
			for i in kinds.size():
				var fm := fish_mesh(kinds[i])
				var ab := fm.get_aabb()
				var s := 0.44 / maxf(ab.size.x, 0.01)
				var b := Basis(Vector3.UP, -0.5 + i * 0.55) * Basis(Vector3(1, 0, 0), PI / 2.0) * Basis.from_scale(Vector3.ONE * s)
				kit_append(st, fm, Transform3D(b, Vector3((i - 1) * 0.03, 0.21 + i * 0.045, (i - 1) * 0.07)))
		"greens":
			greens_heap(st, Vector3(0, 0.18, 0), r)
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

# 하얀 사발: 굽, 둥글게 벌어진 몸, 도톰한 입술, 안에 식혜가 찰랑 (바닥 y=0, 지름 0.3)
func bowl_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("bowl"):
		return prop_mesh_cache["bowl"]
	var st := MeshKit.begin()
	var wc := Color(0.95, 0.94, 0.9)
	var prof := [[0.0, 0.055], [0.022, 0.058], [0.025, 0.07], [0.05, 0.11], [0.09, 0.14], [0.12, 0.152], [0.128, 0.15]]
	var rings := []
	for p in prof:
		rings.append([Vector3(0, p[0], 0), p[1], p[1]])
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 28, func(t: float, a: float) -> Color:
		if t < 0.3:
			return Color(0.82, 0.78, 0.7)
		# 입술 아래 옅은 푸른 띠
		if t > 0.72 and t < 0.82:
			return Color(0.6, 0.7, 0.8)
		return wc.darkened(0.08 * (1.0 - t)), Callable(), false)
	var inner := []
	for i in range(prof.size() - 1, 1, -1):
		var p: Array = prof[i]
		inner.append([Vector3(0, float(p[0]) + 0.006, 0), float(p[1]) - 0.01, float(p[1]) - 0.01])
	kit_loft(st, inner, Vector3(1, 0, 0), Vector3(0, 0, 1), 28, func(t: float, a: float) -> Color: return wc.darkened(0.05), Callable(), false)
	# 식혜 (밥알 몇 톨)
	var pts := []
	for i in 29:
		var a := TAU * i / 28.0
		pts.append(Vector3(cos(a) * 0.128, 0.1, sin(a) * 0.128))
	MeshKit.fan(st, Vector3(0, 0.1, 0), pts, Color(0.92, 0.86, 0.68), Color(0.86, 0.8, 0.62))
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 7:
		var a := r.randf() * TAU
		MeshKit.ball(st, Vector3(cos(a), 0, sin(a)) * r.randf_range(0.0, 0.09) + Vector3(0, 0.103, 0), Vector3(0.012, 0.004, 0.006), Color(1, 1, 0.97), 5, 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["bowl"] = m
	return m

# 두레박: 나무쪽을 둘러 맞춘 통, 쇠테 두 줄, 둥근 손잡이 끈. 줄에 매다는 자리가 원점(손잡이 꼭대기)
func durebak_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("durebak"):
		return prop_mesh_cache["durebak"]
	var st := MeshKit.begin()
	var wood := Color(0.56, 0.4, 0.24)
	var y0 := -0.34
	var y1 := -0.1
	var rings := []
	for i in 6:
		var t := float(i) / 5.0
		var rad := lerpf(0.135, 0.165, t)
		rings.append([Vector3(0, lerpf(y0, y1, t), 0), rad, rad])
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 32, func(t: float, a: float) -> Color:
		# 나무쪽 18장: 쪽마다 결 빛이 조금씩 다르고 이음매는 짙게
		var s := a / TAU * 18.0
		var f := s - floorf(s)
		var k := wood.lightened(0.08 * sin(floorf(s) * 2.3)).darkened(0.1 * sin(t * 9.0 + floorf(s)))
		if f < 0.08:
			k = k.darkened(0.35)
		return k, func(t: float, a: float) -> float:
		var s := a / TAU * 18.0
		return 1.0 + 0.012 * sin((s - floorf(s)) * PI), false)
	# 안쪽 벽과 바닥
	var inner := []
	for i in range(5, -1, -1):
		var rg: Array = rings[i]
		inner.append([(rg[0] as Vector3) + Vector3(0, 0.012, 0), float(rg[1]) - 0.014, float(rg[2]) - 0.014])
	kit_loft(st, inner, Vector3(1, 0, 0), Vector3(0, 0, 1), 24, func(t: float, a: float) -> Color: return wood.darkened(0.45 + 0.1 * t), Callable(), false)
	var pts := []
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(Vector3(cos(a) * 0.123, y0 + 0.02, sin(a) * 0.123))
	MeshKit.fan(st, Vector3(0, y0 + 0.02, 0), pts, wood.darkened(0.5), wood.darkened(0.45))
	pts = []
	for i in 25:
		var a := -TAU * i / 24.0
		pts.append(Vector3(cos(a) * 0.135, y0, sin(a) * 0.135))
	MeshKit.fan(st, Vector3(0, y0, 0), pts, wood.darkened(0.3), wood.darkened(0.3))
	# 쇠테 두 줄
	var iron := Color(0.22, 0.2, 0.2)
	for yy in [y0 + 0.04, y1 - 0.035]:
		var rad := lerpf(0.135, 0.165, (yy - y0) / (y1 - y0)) + 0.008
		for i in 24:
			var a0 := TAU * i / 24.0
			var a1 := TAU * (i + 1) / 24.0
			MeshKit.tube(st, Vector3(cos(a0) * rad, yy, sin(a0) * rad), Vector3(cos(a1) * rad, yy, sin(a1) * rad), 0.009, 0.009, iron, 4)
	# 귀 두 개와 둥글게 휜 새끼줄 손잡이
	var prev := Vector3(0.17, y1 - 0.03, 0)
	for k in 1 + 12:
		var t := float(k) / 12.0
		var a := PI * t
		var p := Vector3(cos(a) * 0.17, y1 - 0.03 + sin(a) * 0.13, 0)
		if k > 0:
			MeshKit.tube(st, prev, p, 0.011, 0.011, Color(0.72, 0.6, 0.4) if k % 2 == 0 else Color(0.62, 0.5, 0.32), 5)
		prev = p
	for sx in [-1.0, 1.0]:
		MeshKit.tube(st, Vector3(sx * 0.16, y1 - 0.02, 0), Vector3(sx * 0.16, y1 - 0.08, 0), 0.02, 0.02, wood.darkened(0.2), 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["durebak"] = m
	return m

# 옹기 물독: 넓은 배와 넓은 입, 도톰한 입술, 반들반들한 검붉은 잿물, 어깨에 손가락으로 그린 물결 띠 (바닥 y=0, 높이 0.66, 입 열림)
const WATER_JAR_PROF := [[0.0, 0.19], [0.03, 0.22], [0.16, 0.32], [0.32, 0.37], [0.46, 0.36], [0.56, 0.33], [0.61, 0.315], [0.645, 0.325], [0.66, 0.335]]
func water_jar_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("water_jar"):
		return prop_mesh_cache["water_jar"]
	var st := MeshKit.begin()
	var glaze := Color(0.36, 0.2, 0.12)
	var rings := []
	for p in WATER_JAR_PROF:
		rings.append([Vector3(0, p[0], 0), p[1], p[1]])
	var sm := smooth_rings_y(rings)
	kit_loft(st, sm, Vector3(1, 0, 0), Vector3(0, 0, 1), 36, func(t: float, a: float) -> Color:
		var y := t * 0.66
		var k := glaze.lightened(0.06 * sin(a * 3.0 + y * 8.0))
		# 어깨의 손가락 물결 띠 (잿물이 긁혀 흙빛이 비침)
		if y > 0.4 and y < 0.54:
			var wv := 0.47 + 0.035 * sin(a * 9.0)
			if absf(y - wv) < 0.012:
				k = Color(0.6, 0.42, 0.28)
		# 바닥 쪽은 잿물이 덜 묻어 흙빛
		if y < 0.05:
			k = Color(0.55, 0.4, 0.28)
		return k, Callable(), false)
	var inner := []
	for i in range(sm.size() - 1, 0, -1):
		var rg: Array = sm[i]
		inner.append([(rg[0] as Vector3), float(rg[1]) - 0.022, float(rg[2]) - 0.022])
	kit_loft(st, inner, Vector3(1, 0, 0), Vector3(0, 0, 1), 28, func(t: float, a: float) -> Color: return glaze.darkened(0.55 - 0.3 * t), Callable(), false)
	# 입술 윗면
	for i in 36:
		var a0 := TAU * i / 36.0
		var a1 := TAU * (i + 1) / 36.0
		MeshKit.tube(st, Vector3(cos(a0) * 0.323, 0.66, sin(a0) * 0.323), Vector3(cos(a1) * 0.323, 0.66, sin(a1) * 0.323), 0.016, 0.016, glaze.lightened(0.1), 5)
	var pts := []
	for i in 29:
		var a := TAU * i / 28.0
		pts.append(Vector3(cos(a) * 0.16, 0.035, sin(a) * 0.16))
	MeshKit.fan(st, Vector3(0, 0.035, 0), pts, glaze.darkened(0.6), glaze.darkened(0.55))
	var m := MeshKit.finish(st)
	prop_mesh_cache["water_jar"] = m
	return m

# 세로(y) 단면 표를 촘촘하게
func smooth_rings_y(rings: Array) -> Array:
	var ctrl := []
	for rg in rings:
		ctrl.append([(rg[0] as Vector3).y, 0.0, rg[1], rg[2]])
	var out := []
	for rg in smooth_rings(ctrl, 3, true):
		var c: Vector3 = rg[0]
		out.append([Vector3(0, c.z, 0), rg[1], rg[2]])
	return out

# 항아리 안쪽 반지름 (높이 y에서), 물 높이를 맞추는 데 써요
func water_jar_inner_r(y: float) -> float:
	for i in WATER_JAR_PROF.size() - 1:
		var a: Array = WATER_JAR_PROF[i]
		var b: Array = WATER_JAR_PROF[i + 1]
		if y <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), clampf((y - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)) - 0.024
	return 0.2

# 우물가 물항아리: 길어 온 물이 차오르는 게 보여요 (우물 긷기 미니게임). meta "jar" 로 우물 노드에 달아 둬요
func make_well_jar(well: Node3D, offset: Vector3, level: float) -> Node3D:
	var root := StaticBody3D.new()
	root.position = offset
	root.rotation.y = 0.7
	well.add_child(root)
	var jar := kit_instance(root, water_jar_mesh())
	var glossy := kit_material().duplicate() as StandardMaterial3D
	glossy.roughness = 0.22
	glossy.metallic_specular = 0.8
	jar.material_override = glossy
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.37
	cs.height = 0.66
	col.shape = cs
	col.position.y = 0.33
	root.add_child(col)
	var wmi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 28
	wmi.mesh = disc
	wmi.material_override = water_material(1, Vector4(0, 0, 0.3, 0.3), Color(0.12, 0.3, 0.42), Color(0.4, 0.62, 0.72), Vector2.ZERO, 0.0)
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wmi)
	well.set_meta("jar", root)
	well.set_meta("jar_water", wmi)
	set_well_jar_level(well, level)
	return root

# 물항아리 물 높이 (0 빈 항아리 ~ 1 가득)
func set_well_jar_level(well: Node3D, f: float) -> void:
	if well == null or not well.has_meta("jar_water"):
		return
	var wmi: MeshInstance3D = well.get_meta("jar_water")
	var y := lerpf(0.06, 0.62, clampf(f, 0.0, 1.0))
	wmi.position.y = y
	var rr := water_jar_inner_r(y)
	wmi.scale = Vector3(rr, 1, rr)
	# 물 셰이더는 세계 좌표로 물가를 찾아요: 항아리 안쪽 둘레에 맞춰요
	var gp := wmi.global_position if wmi.is_inside_tree() else well.position + (well.get_meta("jar") as Node3D).position
	(wmi.material_override as ShaderMaterial).set_shader_parameter("area", Vector4(gp.x, gp.z, rr * 1.15, rr * 1.15))
	wmi.visible = f > 0.01
	well.set_meta("jar_level", f)

# 무: 흙 위로 솟은 하얀 뿌리, 연두빛 어깨, 깃털처럼 갈라진 잎이 둥글게 퍼져요 (땅 y=0)
func radish_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("radish"):
		return prop_mesh_cache["radish"]
	var st := MeshKit.begin()
	var ctrl := [[-0.06, 0.0, 0.05, 0.05], [0.04, 0.0, 0.085, 0.085], [0.14, 0.0, 0.09, 0.09], [0.21, 0.0, 0.07, 0.07], [0.235, 0.0, 0.02, 0.02]]
	var rings := []
	for rg in smooth_rings(ctrl, 3, true):
		var c: Vector3 = rg[0]
		rings.append([Vector3(0, c.z, 0), rg[1], rg[2]])
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 18, func(t: float, a: float) -> Color:
		var white := Color(0.97, 0.97, 0.92)
		var green := Color(0.62, 0.78, 0.42)
		var k := white.lerp(green, clampf((t - 0.45) * 2.2, 0.0, 1.0))
		if sin(t * 30.0 + a * 2.0) > 0.9:
			k = k.darkened(0.08)
		return k)
	var r := RandomNumberGenerator.new()
	r.seed = 41
	for i in 7:
		var a := TAU * i / 7.0 + r.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6)
		var base := Vector3(cos(a) * 0.02, 0.23, sin(a) * 0.02)
		MeshKit.tube(st, base, base + d.normalized() * 0.12, 0.008, 0.006, Color(0.5, 0.66, 0.3), 4)
		MeshKit.leaf(st, base + d.normalized() * 0.08, d, Vector3(-sin(a), 0, cos(a)), r.randf_range(0.3, 0.4), 0.11, Color(0.26, 0.5, 0.2).lerp(Color(0.36, 0.6, 0.24), r.randf()), 0.55, "tooth")
	var m := MeshKit.finish(st)
	prop_mesh_cache["radish"] = m
	return m

# 배추: 바닥에 벌어진 넓은 겉잎(흰 잎줄기, 주름진 잎), 그 안에 꼭 오므린 노르스름한 속통 (땅 y=0)
func cabbage_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("cabbage"):
		return prop_mesh_cache["cabbage"]
	var st := MeshKit.begin()
	var r := RandomNumberGenerator.new()
	r.seed = 52
	# 속통: 위가 살짝 뾰족한 달걀꼴, 잎이 겹친 세로 결
	var ctrl := [[0.0, 0.0, 0.1, 0.1], [0.1, 0.0, 0.15, 0.15], [0.24, 0.0, 0.14, 0.14], [0.36, 0.0, 0.09, 0.09], [0.42, 0.0, 0.02, 0.02]]
	var rings := []
	for rg in smooth_rings(ctrl, 3, true):
		var c: Vector3 = rg[0]
		rings.append([Vector3(0, c.z, 0), rg[1], rg[2]])
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 24, func(t: float, a: float) -> Color:
		var inner := Color(0.86, 0.92, 0.62)
		var outer := Color(0.52, 0.72, 0.36)
		var seam := absf(sin(a * 3.0 + t * 2.0))
		var k := inner.lerp(outer, clampf(t * 1.2 - 0.1, 0.0, 1.0) * (0.4 + 0.6 * seam))
		if seam < 0.12:
			k = k.lightened(0.2)
		return k, func(t: float, a: float) -> float:
		return 1.0 + 0.05 * absf(sin(a * 3.0 + t * 2.0)))
	# 겉잎: 둥근 잎이 바닥으로 벌어지며 가장자리가 물결
	for layer in 2:
		var cnt := 7 if layer == 0 else 5
		for i in cnt:
			var a := TAU * i / cnt + layer * 0.45 + r.randf_range(-0.15, 0.15)
			var out := Vector3(cos(a), 0.0, sin(a))
			var d := out * (1.0 if layer == 0 else 0.55) + Vector3(0, 0.45 if layer == 0 else 1.0, 0)
			var base := out * 0.06 + Vector3(0, 0.03 + layer * 0.05, 0)
			var col := Color(0.3, 0.55, 0.24).lerp(Color(0.44, 0.66, 0.3), r.randf() * 0.6 + layer * 0.3)
			MeshKit.leaf(st, base, d, Vector3(-sin(a), 0, cos(a)), 0.3 - layer * 0.05, 0.26 - layer * 0.04, col, 0.35 if layer == 0 else -0.1, "round")
			# 하얀 잎줄기
			MeshKit.tube(st, base, base + d.normalized() * 0.16, 0.016, 0.008, Color(0.92, 0.94, 0.82), 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache["cabbage"] = m
	return m

# 감나무에 달린 감 여러 알: 몸통은 색을 입히고(조금씩 다른 주황), 꼭지는 제 색 그대로 (멀티메시 두 개를 한 노드에)
func persimmon_cluster(spots: Array, r: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var mats := [kit_material(), kit_material()]
	var meshes := [persimmon_body_mesh(), persimmon_cap_mesh()]
	var xfs := []
	for p in spots:
		var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(1, 0, 0), r.randf_range(-0.25, 0.25)) * Basis.from_scale(Vector3.ONE * r.randf_range(0.88, 1.02))
		xfs.append(Transform3D(b, p))
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[k]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_color(i, Color(0.97, 0.42 + 0.12 * r.randf(), 0.08) if k == 0 else Color(1, 1, 1))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[k]
		root.add_child(mi)
	return root

# ---------- 내 집 고치기 재료 (2026-12-02, docs/house_plan.md) ----------
# 마을마다 두 가지 재료 자리. 한 번 모으면 비고, 다른 마을에 다녀오면 다시 차요. 재료는 [common] mats 에 모여요
const MATS_KO := {"straw": "볏짚", "clay": "진흙", "log": "통나무", "stone": "주춧돌", "mud": "갯흙", "shell": "굴 껍데기"}
var MATS: Dictionary = trd(MATS_KO)
const MAT_ORDER := ["straw", "clay", "log", "stone", "mud", "shell"]
# 날씨 덤: 이 날씨면 두 배
const MAT_BONUS := {"straw": "clear", "clay": "rain", "mud": "rain"}
var mats := {}
var mat_spots := {}
var trips := 0
var mat_thing: Dictionary = {}

func mat_key(id: String) -> String:
	return chapter_id() + "_" + id

func mat_ready(id: String) -> bool:
	var k := mat_key(id)
	return not mat_spots.has(k) or trips > int(mat_spots[k])

func mat_count(id: String) -> int:
	return int(mats.get(id, 0))

# 재료 자리 표시: 가득일 때 보이는 더미(meta "full")
func make_mat_spot(pos: Vector3, id: String, label: String) -> Node3D:
	var n := make_spot(pos, "mat", id, label, true)
	var full := Node3D.new()
	n.add_child(full)
	n.set_meta("full", full)
	match id:
		"straw":
			for i in 5:
				var sh := kit_instance(full, straw_sheaf_mesh(), Vector3(-0.5 + i * 0.25, 0, 0.1 * (i % 2)))
				sh.rotation = Vector3(0, i * 1.1, (i - 2) * 0.1)
		"clay":
			kit_instance(n, mud_patch_mesh())
			kit_instance(full, mud_heap_mesh(), Vector3(0.35, 0, -0.2))
		"log":
			# 바람에 쓰러진 소나무 줄기(늘 있음)와 미리 잘라 둔 통나무 토막 셋(가득일 때)
			var trunk := kit_instance(n, fallen_log_mesh(), Vector3(-0.2, mat_ground(pos, Vector3(-0.2, 0, -0.9)) - 0.03, -0.9))
			trunk.rotation.y = 0.15
			var g2 := mat_ground(pos, Vector3(0.9, 0, 0.3))
			for i in 3:
				var lg := kit_instance(full, log_round_mesh(), Vector3(0.9, g2 + 0.16 + (0.28 if i == 2 else 0.0), 0.15 + (i % 2) * 0.34 - (0.17 if i == 2 else 0.0)))
				lg.rotation.y = 0.1 * i
		"stone":
			# 바퀴 둘 달린 나무 수레(늘 있음)와 웅덩이 가 둥근 돌 넷(가득일 때)
			var cart := stone_cart(n)
			cart.position = Vector3(-1.5, mat_ground(pos, Vector3(-1.5, 0, 0.3)), 0.3)
			cart.rotation.y = 0.4
			var items := []
			for i in 4:
				var a := i * 1.6
				var lp := Vector3(cos(a) * 0.55 - 0.2, 0.0, sin(a) * 0.45)
				items.append([lp + Vector3(0, 0.2 + mat_ground(pos, lp), 0), Vector3(0.42, 0.34, 0.4) * (1.0 - i * 0.06), Color(0.6, 0.58, 0.54).lerp(Color(0.5, 0.5, 0.48), i * 0.25)])
			add_rocks(full, items, stone_blob_mat)
		"mud":
			# 물 빠진 갯흙밭과 널배(늘 있음), 퍼 둔 갯흙 무더기(가득일 때)
			# 물가 비탈에 맞춰 살짝 기울여 깔아요 (모래에 묻히지 않게)
			var flat := kit_instance(n, tidal_mud_mesh(), Vector3(0, mat_ground(pos, Vector3.ZERO) + 0.04, 0))
			flat.scale = Vector3(1.35, 1.0, 1.2)
			var gx := (mat_ground(pos, Vector3(1.2, 0, 0)) - mat_ground(pos, Vector3(-1.2, 0, 0))) / 2.4
			var gz := (mat_ground(pos, Vector3(0, 0, 1.2)) - mat_ground(pos, Vector3(0, 0, -1.2))) / 2.4
			flat.rotation = Vector3(atan(gz), 0, -atan(gx))
			var sled := mud_sled(n)
			sled.position = Vector3(-1.6, mat_ground(pos, Vector3(-1.6, 0, -0.4)), -0.4)
			sled.rotation.y = 0.5
			kit_instance(full, mud_heap_mesh(true), Vector3(0.45, mat_ground(pos, Vector3(0.45, 0, -0.35)), -0.35))
			kit_instance(full, mud_heap_mesh(true), Vector3(-0.3, mat_ground(pos, Vector3(-0.3, 0, -0.55)), -0.55)).scale = Vector3.ONE * 0.7
		"shell":
			# 검은 굴 바위(늘 있음)와 바위에 다닥다닥 붙은 굴(가득일 때)
			add_rocks(n, [[Vector3(0.0, 0.3 + mat_ground(pos, Vector3(0, 0, -0.6)), -0.6), Vector3(1.6, 0.9, 1.0), Color(0.26, 0.26, 0.28)],
				[Vector3(-0.95, 0.18 + mat_ground(pos, Vector3(-0.95, 0, -0.1)), -0.1), Vector3(0.8, 0.5, 0.7), Color(0.32, 0.31, 0.32)]], stone_blob_mat)
			# 바위 앞면(뭍 쪽)과 윗면에 붙어요. 앞면 것은 뭍 쪽으로 기울어 잘 보여요
			for oc in [[Vector3(-0.4, 0.4, -0.02), 1.7, Vector3(1.0, 0, 0.1)], [Vector3(0.35, 0.32, 0.0), 1.5, Vector3(1.1, 0.6, -0.1)], [Vector3(-0.95, 0.28, 0.25), 1.3, Vector3(0.9, 0, 0.3)], [Vector3(0.05, 0.72, -0.4), 1.6, Vector3(0.3, 0, 0.0)], [Vector3(0.6, 0.55, -0.3), 1.3, Vector3(0.6, 1.0, -0.4)]]:
				var lp: Vector3 = oc[0]
				var cl := kit_instance(full, oyster_cluster_mesh(), lp + Vector3(0, mat_ground(pos, lp), 0))
				cl.scale = Vector3.ONE * float(oc[1])
				cl.rotation = oc[2]
	refresh_mat_spot(n, id)
	return n

# 비탈진 땅(고갯길)에서 재료 더미가 땅에 묻히거나 뜨지 않게: 자리(pos)에서 lp 만큼 옆의 땅 높이 차
func mat_ground(pos: Vector3, lp: Vector3) -> float:
	if not has_method("height_at"):
		return 0.0
	return float(call("height_at", pos.x + lp.x, pos.z + lp.z)) - pos.y

func refresh_mat_spot(n: Node3D, id: String) -> void:
	if n.has_meta("full"):
		(n.get_meta("full") as Node3D).visible = mat_ready(id)

func refresh_mat_spots() -> void:
	for t in things:
		if t["kind"] == "mat":
			refresh_mat_spot(t["node"], t["id"])

func mat_action_text(t: Dictionary) -> String:
	var id: String = t["id"]
	return (tr("%s 모으기") % MATS[id]) if mat_ready(id) else tr("살펴보기")

func mat_action(t: Dictionary) -> void:
	var id: String = t["id"]
	if not mat_ready(id):
		say([["", tr("%s은(는) 오늘 다 모았어요.\n다른 마을에 다녀오면 다시 쌓여 있을 거예요.") % MATS[id]]], Callable())
		return
	mat_thing = t
	var node: Node3D = t["node"]
	var p := node.position
	var title := ""
	match id:
		"straw":
			title = tr("볏짚을 한 아름 안고 새끼로 꽁꽁 묶어요!\n빠르게 연타해서 한 단씩")
		"clay":
			title = tr("삽으로 진흙을 푹푹 떠 담아요!\n빠르게 연타해서 한 덩이씩")
		"log":
			title = tr("쓰러진 소나무를 슬근슬근 톱질해요!\n빠르게 연타해서 한 토막씩")
		"stone":
			title = tr("둥근 돌을 영차영차 굴려 수레에 실어요!\n빠르게 연타해서 한 덩이씩")
		"mud":
			title = tr("물 빠진 갯벌에서 고운 갯흙을 푹푹 퍼 담아요!\n빠르게 연타해서 한 덩이씩")
		"shell":
			title = tr("조새로 바위에 붙은 굴을 톡톡 따요!\n빠르게 연타해서 한 무더기씩")
		_:
			title = tr("%s 모으기! 빠르게 연타") % MATS[id]
	start_game("mash", {"world": true, "art": "world", "mat": id, "title": title, "goal": 3, "taps": 7, "round_time": 3.4, "decay": 0.18, "unit": MATS[id], "lose_text": tr("놓쳤어요!")}, mat_done)
	# 둥근 돌은 웅덩이를 등지고(북쪽에서) 봐요. 바위에 가려지지 않게
	var side := -1.0 if id == "stone" else 1.0
	world_game_begin(p + Vector3(0, mat_ground(p, Vector3(0, 0, 1.3 * side)), 1.3 * side), p, p + Vector3(-2.3, 2.1 + mat_ground(p, Vector3(-2.3, 0, 3.6 * side)) * 0.5, 3.6 * side), p + Vector3(0, 0.6, 0), node)
	if id == "clay" or id == "mud":
		hold_tool("shovel")
	elif id == "log":
		hold_tool("saw")
	elif id == "shell":
		hold_tool("joseh")
	var pile := Node3D.new()
	pile.position = p + Vector3(1.0, mat_ground(p, Vector3(1.0, 0, 1.0 * side)), 1.0 * side)
	world_node(pile)
	w["mat_pile"] = pile
	w["mat_last"] = 0
	w["mat_pulse"] = 0.0
	w["mat_at"] = p

# 재료 모으기 놀이의 3D 연출 (연타할 때마다 짚·흙이 튀고, 한 단·한 덩이 모일 때마다 옆에 쌓여요)
func update_mat_game(_delta: float) -> void:
	var id: String = mg_cfg["mat"]
	var at: Vector3 = w.get("mat_at", player.position)
	var pulse: float = cg.get("pulse", 0.0)
	if pulse > float(w.get("mat_pulse", 0.0)) + 0.5:
		var dust: Color = {"straw": Color(0.92, 0.8, 0.45), "log": Color(0.95, 0.86, 0.66), "stone": Color(0.7, 0.68, 0.62), "mud": Color(0.4, 0.39, 0.36), "shell": Color(0.86, 0.85, 0.82)}.get(id, Color(0.42, 0.3, 0.2))
		burst3d(at + Vector3(0, 0.35, 0), dust, 6 if id == "log" else 4)
	w["mat_pulse"] = pulse
	if tool_node != null and is_instance_valid(tool_node):
		tool_node.rotation.x = -0.9 * pulse
	while mg_count > int(w.get("mat_last", 0)):
		var k := int(w.get("mat_last", 0))
		w["mat_last"] = k + 1
		var pile: Node3D = w["mat_pile"]
		var item: MeshInstance3D
		if id == "straw":
			item = kit_instance(pile, straw_sheaf_mesh(), Vector3((k - 1) * 0.28, 0, 0))
			item.rotation = Vector3(0, k * 1.3, (k - 1) * 0.12)
		elif id == "log":
			item = kit_instance(pile, log_round_mesh(), Vector3(0, 0.16 + (0.28 if k == 2 else 0.0), (k % 2) * 0.34 - (0.17 if k == 2 else 0.0)))
		elif id == "stone":
			var holder := Node3D.new()
			holder.position = Vector3((k - 1) * 0.42, 0, 0)
			pile.add_child(holder)
			add_rocks(holder, [[Vector3(0, 0.18, 0), Vector3(0.38, 0.3, 0.36), Color(0.6, 0.58, 0.54)]], stone_blob_mat)
			pop3d(holder, true)
			burst3d(pile.global_position + Vector3(0, 0.4, 0), Color(1.0, 0.88, 0.4), 10)
			continue
		elif id == "shell":
			item = kit_instance(pile, shell_pile_mesh(), Vector3((k - 1) * 0.45, 0, 0.05 * k))
			item.rotation.y = k * 1.7
			item.scale = Vector3.ONE * 1.25
		else:
			item = kit_instance(pile, mud_heap_mesh(id == "mud"), Vector3((k - 1) * 0.3, 0, 0.05 * k))
			item.scale = Vector3.ONE * 0.7
		pop3d(item, true)
		burst3d(pile.global_position + Vector3(0, 0.4, 0), Color(1.0, 0.88, 0.4), 10)

func mat_done(ok: bool, _good: bool) -> void:
	var t := mat_thing
	if t.is_empty():
		return
	var id: String = t["id"]
	var got := mg_count if not ok else int(mg_cfg.get("goal", 3))
	if got <= 0:
		say([["", tr("하나도 못 모았어요. 다시 해 봐요!")]], Callable())
		return
	var mult := 2 if MAT_BONUS.get(id, "") == weather else 1
	mats[id] = mat_count(id) + got * mult
	mat_spots[mat_key(id)] = trips
	refresh_mat_spot(t["node"], id)
	sfx("good")
	var lines := []
	if mult > 1:
		lines.append(["", tr("날씨 덕분에 두 배로 모았어요!")])
	lines.append(["", tr("%s %d개를 모았어요. (가진 것 %d개)\n이야기골 내 집 마당에 쌓아 둘게요.") % [MATS[id], got * mult, mat_count(id)]])
	save_progress()
	say(lines, Callable())

# 흙더미 한 덩어리: 둥근 판을 고리 nr 줄 x 각도 na 칸으로 나누고, 높이는 삽으로 퍼 얹은 덩이 몇 개(blobs: [x, z, 반지름, 높이])를
# 부드럽게 합친 모양이라 공을 붙인 것처럼 보이지 않아요. 둘레도 들쭉날쭉. colf(높이 비율 0~1, 위치) -> 색
func kit_mound(st: SurfaceTool, c: Vector3, radius: float, blobs: Array, seed_v: int, colf: Callable, nr: int = 8, na: int = 30) -> void:
	var rows := []
	for ri in nr + 1:
		var t := float(ri) / nr
		var row := []
		for ai in na:
			var a := TAU * ai / na
			var edge := radius * (1.0 + 0.13 * sin(a * 3.0 + seed_v) + 0.07 * sin(a * 7.0 + seed_v * 1.7) + 0.04 * sin(a * 13.0 + seed_v * 0.3))
			var rr := edge * t
			var x := cos(a) * rr
			var z := sin(a) * rr
			var h := 0.0
			for b in blobs:
				var dx := x - float(b[0])
				var dz := z - float(b[1])
				var w2 := float(b[2]) * float(b[2])
				h = maxf(h, float(b[3]) * exp(-(dx * dx + dz * dz) / w2))
			# 둘레로 갈수록 땅에 붙고, 흙손·삽 자국처럼 잔결이 있어요
			h *= 1.0 - pow(t, 3.0)
			var ns := radius / 0.32
			h += 0.022 * ns * sin(x / ns * 37.0 + z / ns * 11.0 + seed_v) * sin(z / ns * 29.0 - x / ns * 7.0) * (1.0 - t)
			h += 0.012 * ns * sin(x / ns * 71.0 - z / ns * 53.0 + seed_v * 2.0) * (1.0 - t * t)
			row.append(Vector3(x, maxf(h, 0.0) + 0.004, z))
		rows.append(row)
	var hmax := 0.001
	for b in blobs:
		hmax = maxf(hmax, float(b[3]))
	for ri in nr:
		for ai in na:
			var a1 := (ai + 1) % na
			var p00: Vector3 = rows[ri][ai]
			var p01: Vector3 = rows[ri][a1]
			var p10: Vector3 = rows[ri + 1][ai]
			var p11: Vector3 = rows[ri + 1][a1]
			var cs := []
			for q in [p00, p10, p11, p01]:
				var qc: Color = colf.call(clampf((q as Vector3).y / hmax, 0.0, 1.0), q)
				# 얼룩덜룩: 물기 어린 짙은 자국과 마른 흙 부스러기
				var nz := sin(q.x * 53.0 + q.z * 31.0 + seed_v) * sin(q.z * 47.0 - q.x * 19.0)
				cs.append(qc.darkened(0.12) if nz > 0.45 else (qc.lightened(0.1) if nz < -0.6 else qc))
			MeshKit.quad(st, c + p00, c + p10, c + p11, c + p01, cs[0], cs[1], cs[2], cs[3])

# 진흙밭: 물기 어린 질척한 땅. 삽으로 떠낸 오목한 자국, 반짝이는 흙탕물 웅덩이, 발자국, 가장자리 마른 흙 (땅 y=0, 지름 약 1.8)
func mud_patch_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("mud_patch"):
		return prop_mesh_cache["mud_patch"]
	var st := MeshKit.begin()
	var wet := Color(0.27, 0.2, 0.14)
	var dry := Color(0.5, 0.4, 0.29)
	var water := Color(0.42, 0.44, 0.42)
	# 질척한 바닥: 낮은 둔덕 여럿, 웅덩이 자리는 움푹
	var pools := [[0.25, 0.1, 0.22], [-0.38, -0.2, 0.16], [0.05, -0.42, 0.12]]
	var colf := func(k: float, q: Vector3) -> Color:
		var d := Vector2(q.x, q.z).length()
		for pl in pools:
			if Vector2(q.x - float(pl[0]), q.z - float(pl[1])).length() < float(pl[2]):
				return water.lerp(Color(0.6, 0.64, 0.66), 0.3 + 0.3 * sin(q.x * 40.0))
		var c0: Color = wet.lerp(dry, smoothstep(0.55, 0.95, d / 0.9))
		return c0.lerp(c0.lightened(0.15), k * 0.6)
	var blobs := [[-0.5, 0.35, 0.25, 0.06], [0.55, -0.35, 0.22, 0.05], [-0.1, 0.5, 0.2, 0.045], [0.6, 0.45, 0.18, 0.04], [-0.6, -0.5, 0.2, 0.05]]
	kit_mound(st, Vector3.ZERO, 0.92, blobs, 5, colf, 9, 36)
	# 삽으로 퍼낸 흙덩이 몇 개가 가장자리에 철퍽
	var r := RandomNumberGenerator.new()
	r.seed = 17
	for i in 4:
		var a := r.randf() * TAU
		var cc := Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.62)
		var clod := func(k: float, _q: Vector3) -> Color:
			return wet.lerp(Color(0.4, 0.3, 0.21), k)
		kit_mound(st, cc, 0.12, [[0.02, 0.0, 0.07, 0.06], [-0.04, 0.03, 0.05, 0.045]], 30 + i, clod, 4, 12)
	var m := MeshKit.finish(st)
	prop_mesh_cache["mud_patch"] = m
	return m

# 진흙 무더기: 삽으로 떠 얹은 덩이가 서로 엉겨 붙은 젖은 흙더미. 위는 꾸덕하게 마르고 아래는 물기, 짚 부스러기가 섞였어요
# (바닥 y=0, 지름 약 0.6)
# sea: 바닷가 갯흙 무더기 (잿빛, 짚 대신 잘게 부서진 조개껍데기가 섞여요)
func mud_heap_mesh(sea: bool = false) -> ArrayMesh:
	var key := "sea_mud_heap" if sea else "mud_heap"
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var wet := Color(0.3, 0.29, 0.27) if sea else Color(0.3, 0.21, 0.14)
	var dry := Color(0.5, 0.48, 0.44) if sea else Color(0.5, 0.39, 0.27)
	var colf := func(k: float, q: Vector3) -> Color:
		var c0: Color = wet.lerp(dry, smoothstep(0.25, 0.95, k))
		# 삽날에 눌려 반들한 자국
		if sin(q.x * 23.0 + q.z * 17.0) > 0.85:
			c0 = c0.darkened(0.12)
		return c0
	var blobs := [[0.0, 0.0, 0.2, 0.22], [0.1, 0.08, 0.12, 0.24], [-0.12, 0.05, 0.12, 0.21], [0.05, -0.13, 0.12, 0.19], [-0.05, 0.16, 0.1, 0.16], [0.17, -0.08, 0.1, 0.15], [-0.17, -0.1, 0.09, 0.12]]
	kit_mound(st, Vector3.ZERO, 0.32, blobs, 23, colf, 10, 32)
	# 섞어 넣은 짚 부스러기
	var r := RandomNumberGenerator.new()
	r.seed = 23
	for i in 9:
		var a := r.randf() * TAU
		var rr := r.randf_range(0.05, 0.22)
		var x := cos(a) * rr
		var z := sin(a) * rr
		var h := 0.0
		for b in blobs:
			var dx := x - float(b[0])
			var dz := z - float(b[1])
			h = maxf(h, float(b[3]) * exp(-(dx * dx + dz * dz) / (float(b[2]) * float(b[2]))))
		h *= 1.0 - pow(rr / 0.32, 3.0)
		var p0 := Vector3(x, h - 0.01, z)
		var dir := Vector3(cos(a + 1.2), r.randf_range(0.1, 0.4), sin(a + 1.2)).normalized()
		if sea:
			MeshKit.ball(st, p0 + Vector3(0, 0.008, 0), Vector3(0.018, 0.006, 0.012), Color(0.9, 0.88, 0.84), 4, 2)
		else:
			MeshKit.tube(st, p0, p0 + dir * r.randf_range(0.06, 0.11), 0.004, 0.003, Color(0.86, 0.72, 0.42), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

# 통나무 토막: 껍질 결이 진 짧은 소나무 토막(x 방향, 길이 0.9, 반지름 0.16), 두 끝에 나이테 (바닥이 y=-0.16)
func log_round_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("log_round"):
		return prop_mesh_cache["log_round"]
	var st := MeshKit.begin()
	var bark := Color(0.42, 0.28, 0.17)
	var bark_dk := Color(0.24, 0.16, 0.1)
	var rings := []
	var n := 6
	for i in n + 1:
		var t := float(i) / n
		var r := 0.16 * (1.0 + 0.04 * sin(t * 9.0 + 1.0))
		rings.append([Vector3(lerpf(-0.45, 0.45, t), 0, 0), r, r])
	var colf := func(t: float, a: float) -> Color:
		return bark_dk if sin(a * 9.0 + sin(t * 20.0) * 0.7) > 0.5 else bark.lerp(bark.lightened(0.15), clampf(sin(a), 0.0, 1.0))
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(0, 1, 0), 14, colf, Callable(), false)
	for e in [0, n]:
		var c: Vector3 = rings[e][0]
		var rr: float = rings[e][1]
		var sgn := -1.0 if e == 0 else 1.0
		for ring in 4:
			var r0 := rr * ring / 4.0
			var r1 := rr * (ring + 1) / 4.0
			var col := Color(0.9, 0.76, 0.52) if ring % 2 == 0 else Color(0.8, 0.64, 0.42)
			if ring == 3:
				col = bark_dk
			for k in 14:
				var a0 := TAU * k / 14.0
				var a1 := TAU * (k + 1) / 14.0
				var p00 := c + Vector3(0, sin(a0) * r0, cos(a0) * r0)
				var p01 := c + Vector3(0, sin(a1) * r0, cos(a1) * r0)
				var p10 := c + Vector3(0, sin(a0) * r1, cos(a0) * r1)
				var p11 := c + Vector3(0, sin(a1) * r1, cos(a1) * r1)
				if sgn < 0.0:
					MeshKit.quad(st, p00, p10, p11, p01, col, col, col, col)
				else:
					MeshKit.quad(st, p00, p01, p11, p10, col, col, col, col)
	var m := MeshKit.finish(st)
	prop_mesh_cache["log_round"] = m
	return m

# 돌 나르는 나무 수레: 널빤지 바닥과 옆판, 바퀴 둘(테와 바큇살), 앞으로 뻗은 손잡이 둘 (앞이 -x)
func stone_cart(parent: Node3D) -> Node3D:
	var cart := Node3D.new()
	parent.add_child(cart)
	add_mbox(cart, plank_mat, Vector3(1.1, 0.06, 0.7), Vector3(0, 0.48, 0))
	for sz in [-0.34, 0.34]:
		add_mbox(cart, plank_mat, Vector3(1.1, 0.18, 0.04), Vector3(0, 0.6, sz))
	add_mbox(cart, plank_mat, Vector3(0.04, 0.18, 0.7), Vector3(0.53, 0.6, 0))
	for sz in [-0.3, 0.3]:
		var arm := add_mcyl(cart, dark_wood_mat, 0.03, 0.035, 1.5, Vector3(-0.85, 0.36, sz))
		arm.rotation.z = PI / 2.0 + 0.3
	for sz in [-0.43, 0.43]:
		var wheel := Node3D.new()
		wheel.position = Vector3(0.1, 0.36, sz)
		cart.add_child(wheel)
		var rim := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.3
		tor.outer_radius = 0.36
		tor.rings = 24
		tor.ring_segments = 6
		rim.mesh = tor
		rim.material_override = dark_wood_mat
		rim.rotation.x = PI / 2.0
		wheel.add_child(rim)
		for k in 4:
			var sp := add_mcyl(wheel, wood_mat, 0.018, 0.018, 0.62, Vector3.ZERO)
			sp.rotation.z = k * PI / 4.0
		var hub := add_mcyl(wheel, dark_wood_mat, 0.06, 0.06, 0.1, Vector3.ZERO)
		hub.rotation.x = PI / 2.0
	return cart

# ---------- 바닷가 재료 (2026-12-04, docs/house_plan.md 6-3): 갯흙, 굴 껍데기 ----------
# 굴 껍데기 한 장: 둘레가 들쭉날쭉한 납작한 접시, 겹겹이 자란 결(밝고 어두운 띠), 보랏빛 회색 가장자리.
# c: 가운데, bx/bz: 펼쳐지는 두 방향(길이 포함), up: 등 쪽, h: 볼록한 높이. inside 면 속이 보이는 빈 껍데기(오목, 진주빛 속)
func kit_oyster(st: SurfaceTool, c: Vector3, bx: Vector3, bz: Vector3, up: Vector3, h: float, seed_v: int, inside: bool = false) -> void:
	var nr := 4
	var na := 14
	var rows := []
	var cols := []
	for ri in nr + 1:
		var t := float(ri) / nr
		var row := []
		var crow := []
		for ai in na:
			var a := TAU * ai / na
			var edge := 1.0 + 0.16 * sin(a * 3.0 + seed_v) + 0.09 * sin(a * 5.0 + seed_v * 2.3)
			var bump := h * (1.0 - t * t) + h * 0.22 * sin(a * 9.0 + seed_v) * t
			if inside:
				bump = -h * 0.8 * (1.0 - t * t) + h * 0.15 * sin(a * 9.0 + seed_v) * t
			row.append(c + bx * cos(a) * edge * t + bz * sin(a) * edge * t + up * bump)
			var col: Color
			if inside:
				col = Color(0.93, 0.92, 0.88).lerp(Color(0.62, 0.55, 0.62), smoothstep(0.7, 1.0, t))
			else:
				var band := fposmod(t * 3.5 + 0.25 * sin(a * 3.0 + seed_v), 1.0)
				col = Color(0.62, 0.6, 0.57) if band < 0.5 else Color(0.45, 0.43, 0.43)
				col = col.lerp(Color(0.42, 0.35, 0.42), smoothstep(0.7, 1.0, t) * 0.75)
			crow.append(col)
		rows.append(row)
		cols.append(crow)
	for ri in nr:
		for ai in na:
			var a1 := (ai + 1) % na
			MeshKit.quad(st, rows[ri][ai], rows[ri + 1][ai], rows[ri + 1][a1], rows[ri][a1], cols[ri][ai], cols[ri + 1][ai], cols[ri + 1][a1], cols[ri][a1])

# 바위에 다닥다닥 붙은 굴 무더기: 겹겹이 기대 붙은 껍데기 여럿과 하얀 따개비 (바닥 y=0, 지름 약 0.5)
func oyster_cluster_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("oyster_cluster"):
		return prop_mesh_cache["oyster_cluster"]
	var st := MeshKit.begin()
	var r := RandomNumberGenerator.new()
	r.seed = 61
	for i in 11:
		var a := r.randf() * TAU
		var d := r.randf_range(0.0, 0.2)
		var c := Vector3(cos(a) * d, 0.02 + (0.2 - d) * 0.35 + r.randf_range(0.0, 0.03), sin(a) * d)
		var yaw := r.randf() * TAU
		var fwd := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-fwd.z, 0, fwd.x)
		# 가운데 것은 눕고, 둘레 것은 바깥으로 기울어 겹쳐요
		var tilt := Vector3(cos(a), 0, sin(a)) * (d * 2.2)
		var up := (Vector3.UP + tilt).normalized()
		var sz := r.randf_range(0.07, 0.12)
		kit_oyster(st, c, fwd * sz * 1.35, side * sz * 0.85, up, sz * 0.35, i * 7)
	for i in 7:
		var a2 := r.randf() * TAU
		var d2 := r.randf_range(0.18, 0.27)
		var p := Vector3(cos(a2) * d2, 0.0, sin(a2) * d2)
		MeshKit.tube(st, p, p + Vector3(0, 0.035, 0), 0.025, 0.012, Color(0.9, 0.88, 0.82), 6, Color(0.55, 0.52, 0.5))
	var m := MeshKit.finish(st)
	prop_mesh_cache["oyster_cluster"] = m
	return m

# 따 모은 굴 껍데기 더미: 낮은 무더기에 엎어지고 젖혀진 빈 껍데기 (바닥 y=0, 지름 약 0.5)
func shell_pile_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("shell_pile"):
		return prop_mesh_cache["shell_pile"]
	var st := MeshKit.begin()
	var r := RandomNumberGenerator.new()
	r.seed = 73
	for i in 18:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 0.24
		var c := Vector3(cos(a) * d, 0.015 + (0.24 - d) * 0.55, sin(a) * d)
		var yaw := r.randf() * TAU
		var fwd := Vector3(cos(yaw), r.randf_range(-0.25, 0.25), sin(yaw)).normalized()
		var up := (Vector3.UP + Vector3(cos(a), 0, sin(a)) * d * 2.0 + Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3))).normalized()
		var side := up.cross(fwd).normalized()
		fwd = side.cross(up).normalized()
		var sz := r.randf_range(0.06, 0.1)
		kit_oyster(st, c, fwd * sz * 1.35, side * sz * 0.85, up, sz * 0.3, i * 5 + 3, i % 3 == 0)
	var m := MeshKit.finish(st)
	prop_mesh_cache["shell_pile"] = m
	return m

# 갯흙밭: 물이 빠진 잿빛 갯벌. 물결 자국, 반들한 물막, 게 구멍, 가장자리 마른 모래흙 (땅 y=0, 지름 약 2)
func tidal_mud_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("tidal_mud"):
		return prop_mesh_cache["tidal_mud"]
	var st := MeshKit.begin()
	var wet := Color(0.3, 0.29, 0.27)
	var dry := Color(0.56, 0.52, 0.45)
	var film := [[0.35, -0.2, 0.3], [-0.45, 0.25, 0.22], [0.1, 0.55, 0.16]]
	var holes := [[-0.2, -0.3], [0.55, 0.3], [-0.6, -0.1], [0.15, 0.15], [-0.1, 0.4], [0.7, -0.45], [-0.35, 0.65]]
	var colf := func(k: float, q: Vector3) -> Color:
		for hl in holes:
			if Vector2(q.x - float(hl[0]), q.z - float(hl[1])).length() < 0.05:
				return Color(0.1, 0.09, 0.08)
		for fm in film:
			if Vector2(q.x - float(fm[0]), q.z - float(fm[1])).length() < float(fm[2]):
				return Color(0.5, 0.55, 0.58).lerp(Color(0.68, 0.74, 0.78), 0.4 + 0.4 * sin(q.x * 30.0 + q.z * 12.0))
		var d := Vector2(q.x, q.z).length()
		var c0: Color = wet.lerp(dry, smoothstep(0.7, 1.05, d))
		# 물결 자국: 잔잔한 이랑
		c0 = c0.lightened(0.07) if sin(q.z * 26.0 + sin(q.x * 4.0) * 1.5) > 0.6 else c0
		return c0.lerp(c0.lightened(0.12), k * 0.5)
	var blobs := [[-0.5, 0.35, 0.3, 0.05], [0.55, -0.35, 0.28, 0.04], [-0.1, 0.6, 0.2, 0.035], [0.65, 0.45, 0.2, 0.03], [-0.65, -0.55, 0.24, 0.04]]
	kit_mound(st, Vector3.ZERO, 1.05, blobs, 9, colf, 12, 44)
	# 게 구멍 둘레에 동글동글 흙 경단
	for hl in holes:
		for k in 3:
			var a := k * 2.1 + float(hl[0]) * 5.0
			var p := Vector3(float(hl[0]) + cos(a) * 0.08, 0.035, float(hl[1]) + sin(a) * 0.08)
			MeshKit.ball(st, p, Vector3(0.02, 0.014, 0.02), Color(0.38, 0.36, 0.33), 5, 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["tidal_mud"] = m
	return m

# 널배: 갯벌을 미끄러져 다니는 긴 널빤지 배(앞이 들림)와 손잡이, 위에 갯흙 담는 나무통 (앞이 -x)
func mud_sled(parent: Node3D) -> Node3D:
	var sled := Node3D.new()
	parent.add_child(sled)
	add_mbox(sled, plank_mat, Vector3(1.5, 0.04, 0.38), Vector3(0.1, 0.03, 0))
	var nose := add_mbox(sled, plank_mat, Vector3(0.36, 0.04, 0.38), Vector3(-0.78, 0.1, 0))
	nose.rotation.z = -0.45
	for sz in [-0.17, 0.17]:
		add_mbox(sled, dark_wood_mat, Vector3(1.3, 0.05, 0.03), Vector3(0.15, 0.07, sz))
	for sz in [-0.15, 0.15]:
		var post := add_mcyl(sled, dark_wood_mat, 0.018, 0.02, 0.75, Vector3(-0.35, 0.4, sz))
		post.rotation.z = 0.25
	var bar := add_mcyl(sled, wood_mat, 0.02, 0.02, 0.4, Vector3(-0.44, 0.76, 0))
	bar.rotation.x = PI / 2.0
	# 갯흙 통: 나무쪽 통, 쇠테 둘, 위에 잿빛 흙
	add_mcyl(sled, wood_mat, 0.17, 0.15, 0.3, Vector3(0.45, 0.2, 0))
	for y in [0.1, 0.3]:
		add_mcyl(sled, make_color(Color(0.3, 0.3, 0.32)), 0.172, 0.172, 0.025, Vector3(0.45, y, 0))
	add_mcyl(sled, make_color(Color(0.33, 0.32, 0.3)), 0.155, 0.155, 0.02, Vector3(0.45, 0.34, 0))
	return sled

# 목수 놀이 박자 줄: 나무 들보 위로 나무못(쐐기)이 굴러와 장부 구멍에 들어갈 때 톡! (2026-12-03, 2D 동그라미 대신)
func rhythm_wood_draw(ci: CanvasItem, W: float, H: float, y: float, hx: float, span: float) -> void:
	var t: float = cg["t"]
	var bh := font_size * 1.6
	var x0 := W * 0.06
	var bw := W * 0.88
	var wood := Color(0.62, 0.44, 0.27)
	# 들보: 그림자, 몸통(위는 밝고 아래는 어둡게), 나뭇결, 모서리
	ci.draw_rect(Rect2(x0 + 4, y - bh * 0.5 + 6, bw, bh), Color(0, 0, 0, 0.25))
	var steps := 6
	for k in steps:
		var c := wood.lightened(0.18).lerp(wood.darkened(0.25), float(k) / (steps - 1))
		ci.draw_rect(Rect2(x0, y - bh * 0.5 + bh * k / steps, bw, bh / steps + 1), c)
	for g in 7:
		var gy := y - bh * 0.38 + bh * 0.76 * g / 6.0
		var pts := PackedVector2Array()
		for xi in 25:
			var gx := x0 + bw * xi / 24.0
			pts.append(Vector2(gx, gy + sin(gx * 0.02 + g * 1.7) * 3.0 + sin(gx * 0.057 + g) * 1.5))
		ci.draw_polyline(pts, Color(0.38, 0.25, 0.14, 0.35), 1.5, true)
	ci.draw_rect(Rect2(x0, y - bh * 0.5, bw, bh), Color(0.3, 0.2, 0.12), false, 3.0)
	# 장부 구멍(때릴 자리): 박자마다 살짝 빛나요
	var beat_k := maxf(0.0, cos(fposmod(t, float(cg["beat"])) / float(cg["beat"]) * TAU))
	var hole := Vector2(font_size * 1.3, bh * 0.78)
	ci.draw_rect(Rect2(Vector2(hx, y) - hole * 0.5 - Vector2(6, 6), hole + Vector2(12, 12)), Color(1, 0.86, 0.3, 0.25 + 0.35 * beat_k))
	ci.draw_rect(Rect2(Vector2(hx, y) - hole * 0.5, hole), Color(0.2, 0.12, 0.07))
	ci.draw_rect(Rect2(Vector2(hx, y) - hole * 0.5, Vector2(hole.x, hole.y * 0.22)), Color(0.12, 0.07, 0.04))
	ci.draw_rect(Rect2(Vector2(hx, y) - hole * 0.5 - Vector2(6, 6), hole + Vector2(12, 12)), Color(1, 0.86, 0.3), false, 4.0)
	# 나무못: 둥근 머리(나이테가 보이는 마구리)와 그림자
	for n in cg["notes"]:
		if n["done"]:
			continue
		var k2 := (float(n["t"]) - t) / R_TRAVEL
		if k2 > 1.05:
			continue
		var x := hx + k2 * span
		var r := bh * 0.36
		var roll := (float(n["t"]) - t) * 6.0
		ci.draw_circle(Vector2(x + 3, y + 5), r, Color(0, 0, 0, 0.3))
		ci.draw_circle(Vector2(x, y), r, Color(0.86, 0.7, 0.46))
		ci.draw_arc(Vector2(x, y), r * 0.66, 0, TAU, 24, Color(0.68, 0.5, 0.3), 2.0, true)
		ci.draw_arc(Vector2(x, y), r * 0.33, 0, TAU, 16, Color(0.68, 0.5, 0.3), 2.0, true)
		ci.draw_line(Vector2(x, y), Vector2(x, y) + Vector2(cos(roll), sin(roll)) * r * 0.9, Color(0.55, 0.38, 0.22, 0.7), 2.0, true)
		ci.draw_arc(Vector2(x, y), r, 0, TAU, 28, Color(0.36, 0.22, 0.12), 3.0, true)
		ci.draw_arc(Vector2(x, y), r * 0.92, PI * 1.1, PI * 1.6, 10, Color(1, 0.95, 0.8, 0.7), 2.5, true)
	ci.draw_string(font, Vector2(0, y + bh * 0.5 + font_size * 1.3), tr("나무못이 장부 구멍에 들어갈 때 톡!"), HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.8), Color(1, 0.98, 0.92))

# ---------- 이사 온 이웃과 날마다 부탁 (2026-12-05, 작업 순서 C, docs/neighbor_plan.md) ----------
# 이야기를 끝내면 그 이야기 사람들이 이야기골 빈 집터로 이사 와요. 이웃 집마다 하루에 부탁 하나.
# 부탁을 들어주면 다음 부탁은 내 집 잠자리에서 아침까지 자거나, 다른 마을에 다녀오면 생겨요.
# 전하기 부탁은 다른 마을 사람에게 물건을 건네고(그 마을에서 말 걸기) 돌아와서 마쳐요.
# 저장: [common] nb {이야기 id: {"i": 부탁 번호(-1 없음), "st": ""/"asked"/"carry"/"given"/"rest", "trip", "day", "heart", "met", "last"}}, [common] nb_day
const NEIGHBORS := {"ch1": {"lot": 0, "giver": "heungbu", "people": ["heungbu", "kid1", "kid2"]},
	"ch2": {"lot": 1, "giver": "oppa", "people": ["oppa", "nui"], "day_only": ["oppa"], "night_only": ["nui"]}}
const NB_LEVELS := [3, 6, 10]
const NB_LEVEL_COINS := [20, 30, 50]
const NB_REQ := [
	{"id": "h_gosari", "home": "ch1", "who": "heungbu", "need": [["herb", "gosari", 2]], "coins": 12},
	{"id": "h_naengi", "home": "ch1", "who": "heungbu", "need": [["herb", "naengi", 2]], "coins": 10},
	{"id": "h_tot", "home": "ch1", "who": "heungbu", "need": [["herb", "tot", 2]], "coins": 14},
	{"id": "h_bungeo", "home": "ch1", "who": "heungbu", "need": [["fish", "bungeo", 1]], "coins": 12},
	{"id": "h_nolbu", "home": "ch1", "who": "heungbu", "deliver": ["ch1", "nolbu"], "coins": 15},
	{"id": "k_mindeulle", "home": "ch1", "who": "kid2", "need": [["herb", "mindeulle", 3]], "coins": 8},
	{"id": "k_songsari", "home": "ch1", "who": "kid2", "need": [["fish", "songsari", 2]], "coins": 8},
	{"id": "k_cook", "home": "ch1", "who": "kid2", "deliver": ["ch2", "cook"], "coins": 12},
	# 오누이 (2026-12-09, C-2): 오빠는 낮에, 누이는 밤에만 집 앞에 나와요
	{"id": "o_chwi", "home": "ch2", "who": "oppa", "need": [["herb", "chwi", 2]], "coins": 12},
	{"id": "o_beodeul", "home": "ch2", "who": "oppa", "need": [["fish", "beodeulchi", 2]], "coins": 12},
	{"id": "o_chik", "home": "ch2", "who": "oppa", "need": [["herb", "chik", 1]], "coins": 14},
	{"id": "o_haenyeo", "home": "ch2", "who": "oppa", "deliver": ["ch3", "haenyeo"], "coins": 16},
	{"id": "n_moon", "home": "ch2", "who": "nui", "need": [["fish", "moon_ingeo", 1]], "coins": 14},
	{"id": "n_jebi", "home": "ch2", "who": "nui", "need": [["herb", "jebikkot", 3]], "coins": 8},
	{"id": "n_omija", "home": "ch2", "who": "nui", "need": [["herb", "omija", 2]], "coins": 12},
	{"id": "n_cook", "home": "ch2", "who": "nui", "deliver": ["ch2", "cook"], "coins": 14},
]
const NB_NAMES_KO := {"heungbu": "흥부", "kid1": "첫째", "kid2": "막내", "nolbu": "놀부", "cook": "떡집 할머니", "ch1": "흥부네",
	"oppa": "오빠", "nui": "누이", "haenyeo": "해녀 아주머니", "ch2": "오누이네"}
var NB_NAMES: Dictionary = {}
const NB_TEXT_KO := {
	"h_gosari": {"ask": ["얘야, 이사 오고 나니 아이들 반찬이 늘 걱정이구나.", "오누이 고갯길 길가에 고사리가 난다더라. 고사리 두 줌만 구해 주겠느냐?"],
		"thanks": ["고사리로구나! 오늘 저녁엔 고사리나물에 밥 한 그릇씩 뚝딱이겠다.", "고맙다, 얘야. 이건 품삯 대신이란다."]},
	"h_naengi": {"ask": ["봄 냄새 나는 냉잇국이 먹고 싶구나.", "흥부네 마을 논 근처에 냉이가 있을 게다. 두 뿌리만 캐다 주렴."],
		"thanks": ["향긋하구나! 국 한 솥 끓여서 할머니 댁에도 나눠 드려야겠다."]},
	"h_tot": {"ask": ["바닷가 마을 사람들은 톳을 넣어 밥을 짓는다더구나.", "갯바위 아래 물가에 톳이 붙어 있다는데, 두 줌만 구해 주겠느냐? 아이들한테 바다 맛을 보여 주고 싶구나."],
		"thanks": ["오독오독 씹히는 게 바다 맛이로구나! 아이들이 신기해하겠다."]},
	"h_bungeo": {"ask": ["첫째가 요즘 기운이 없어서 걱정이란다.", "흥부네 마을 남쪽 연못 붕어를 고아 먹이면 기운이 난다던데, 한 마리만 낚아다 주겠느냐?"],
		"thanks": ["실한 붕어로구나! 푹 고아서 첫째 먹여야겠다. 고맙다."]},
	"h_nolbu": {"ask": ["형님 생각이 자꾸 나는구나. 아무리 그래도 하나뿐인 형님이니...", "새로 딴 박으로 박죽을 쑤었단다. 흥부네 마을 형님 댁에 한 그릇 전해 주겠느냐?"],
		"item": "박죽 한 그릇",
		"reply": ["뭐? 흥부가 박죽을 보냈다고?", "...험, 험. 맛있게 먹겠다고 전해라. 다음엔 내가 쌀 한 됫박 보내마."],
		"thanks": ["형님이 그렇게 말씀하셨다고? 허허, 이거 눈물이 다 나는구나.", "고맙다, 얘야. 네 덕에 형제 사이가 한 뼘 가까워졌구나."]},
	"k_mindeulle": {"ask": ["있잖아, 나 민들레 꽃반지 만들고 싶어!", "이야기골 길가에 노란 민들레가 있대. 세 송이만 따다 줄래?"],
		"thanks": ["와, 노란 꽃반지다! 하나는 너 줄게. 아니, 엽전이 더 좋으려나? 히히."]},
	"k_songsari": {"ask": ["우리 집 물독에 물고기를 키워 보고 싶어.", "이야기골 연못에 작은 송사리가 산대. 두 마리만 떠다 줄래? 뜰채로 살살!"],
		"thanks": ["송사리다! 이름은 '박'이랑 '씨'로 할래. 고마워!"]},
	"k_cook": {"ask": ["아빠가 짚신을 한 켤레 삼았는데, 고갯길 떡집 할머니께 드리고 싶대.", "할머니가 떡 팔러 다니시느라 신발이 다 닳으셨대. 대신 전해 줄래?"],
		"item": "흥부가 삼은 짚신 한 켤레",
		"reply": ["아이고, 흥부네 짚신이로구나! 발에 꼭 맞네.", "흥부한테 고맙다고 전해 다오. 다음에 떡 한 시루 쪄서 보내마."],
		"thanks": ["할머니가 좋아하셨어? 아빠한테 얼른 말해야지!", "이건 아빠가 심부름 값으로 주래."]},
	"o_chwi": {"ask": ["엄마가 해 주시던 취나물 무침이 먹고 싶어.", "오누이 고갯길 수수밭 둑에 취나물이 난대. 두 줌만 구해 줄래?"],
		"thanks": ["이 냄새야! 엄마 냄새. 누이랑 나눠 먹을게.", "고마워. 이건 내가 모아 둔 엽전이야."]},
	"o_beodeul": {"ask": ["곧 누이 생일이야. 생일상에 물고기 반찬을 올려 주고 싶어.", "흥부네 마을 개울 여울에 버들치가 산대. 두 마리만 잡아다 줄래?"],
		"thanks": ["버들치다! 누이한테는 비밀이야. 생일날 깜짝 놀래 줄 거야."]},
	"o_chik": {"ask": ["튼튼한 동아줄을 하나 꼬아 보고 싶어. 다시는 썩은 줄 걱정 없게!", "고갯길 첫째 고개 너머 언덕에 칡이 자란대. 칡뿌리 하나만 캐다 줄래?"],
		"thanks": ["질긴 칡이다! 이걸로 꼬면 호랑이가 매달려도 안 끊어질걸? 헤헤."]},
	"o_haenyeo": {"ask": ["내가 꼰 새끼줄이야. 바닷가 해녀 아주머니 테왁 줄이 다 닳았대.", "바닷가 마을 해녀 아주머니께 전해 줄래?"],
		"item": "오빠가 꼰 새끼줄",
		"reply": ["어머나, 이 줄 참 단단하게도 꼬았네!", "그 오라비한테 고맙다고 전해 주렴. 물질할 때마다 생각나겠구나."],
		"thanks": ["아주머니가 좋아하셨어? 다음엔 더 길게 꼬아야지!", "이건 심부름 값이야. 고마워!"]},
	"n_moon": {"ask": ["달을 보면 엄마 생각이 나.", "이야기골 연못에 밤에만 나오는 달빛 잉어가 있대. 한 마리만 떠다 줄래? 물독에 넣고 달이랑 같이 볼래."],
		"thanks": ["반짝반짝, 달님이 물속에 들어온 것 같아! 고마워."]},
	"n_jebi": {"ask": ["머리에 꽂을 꽃이 있으면 좋겠어.", "할머니 집 울타리에 보라색 제비꽃이 핀대. 세 송이만 따다 줄래?"],
		"thanks": ["예쁘다! 오빠한테 자랑해야지. 아, 오빠는 지금 자고 있지. 히히."]},
	"n_omija": {"ask": ["밤마다 오빠가 콜록콜록 기침을 해. 오미자 차를 끓여 주고 싶어.", "고갯길 셋째 고개 덤불에 빨간 오미자가 열린대. 두 송이만 구해 줄래?"],
		"thanks": ["새콤한 냄새! 오빠 몰래 끓여서 아침에 머리맡에 둘 거야."]},
	"n_cook": {"ask": ["해님이랑 달님을 수놓은 손수건이야.", "고갯길 떡집 할머니는 엄마처럼 떡을 이고 고개를 넘으신대. 땀 닦으시라고 전해 줄래?"],
		"item": "해님 달님 손수건",
		"reply": ["아이고, 해님 달님이 다 있네. 솜씨도 곱구나.", "고개 넘을 때마다 이걸로 땀 닦으며 그 아이들 생각하마."],
		"thanks": ["할머니가 좋아하셨구나... 엄마도 좋아했을 거야.", "고마워. 이건 내가 아껴 둔 엽전이야."]},
}
var NB_TEXT: Dictionary = {}
var nb := {}
var nb_day := 0

func load_nb(cf: ConfigFile) -> void:
	if NB_TEXT.is_empty():
		NB_TEXT = trd(NB_TEXT_KO)
		NB_NAMES = trd(NB_NAMES_KO)
	nb = (cf.get_value("common", "nb", {}) as Dictionary).duplicate(true)
	nb_day = int(cf.get_value("common", "nb_day", 0))

func save_nb() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("common", "nb", nb)
	cf.set_value("common", "nb_day", nb_day)
	cf.save(SAVE_PATH)

func nb_of(home: String) -> Dictionary:
	if not nb.has(home):
		nb[home] = {"i": -1, "st": "", "trip": 0, "day": 0, "heart": 0, "met": false, "last": -1}
	return nb[home]

func nb_moved_in(home: String) -> bool:
	return tales_done_list().has(home)

func nb_req(home: String) -> Dictionary:
	var d := nb_of(home)
	var i := int(d["i"])
	if i < 0 or i >= NB_REQ.size() or d["st"] == "rest":
		return {}
	return NB_REQ[i]

# 쉬던 이웃이 새 부탁을 할 수 있나: 아침까지 잤거나 다른 마을에 다녀왔으면
func nb_fresh(home: String) -> bool:
	var d := nb_of(home)
	if d["st"] == "rest":
		return trips > int(d["trip"]) or nb_day > int(d["day"])
	return int(d["i"]) < 0

# 이 부탁을 지금 할 수 있나: 필요한 물건이 나는 마을과 전할 마을 길이 열렸어야 해요
func nb_req_ok(r: Dictionary) -> bool:
	if r.has("deliver"):
		return road_open(r["deliver"][0])
	for n in r["need"]:
		if not road_open(item_village(n[0], n[1])):
			return false
	return true

# 새 부탁 고르기 (지난번과 다른 것)
func nb_pick(home: String) -> int:
	var d := nb_of(home)
	var cands := []
	for i in NB_REQ.size():
		if NB_REQ[i]["home"] == home and i != int(d["last"]) and nb_req_ok(NB_REQ[i]):
			cands.append(i)
	if cands.is_empty():
		return -1
	return cands[(nb_day * 7 + trips * 3 + int(d["heart"]) * 5) % cands.size()]

func nb_has_all(r: Dictionary) -> bool:
	for n in r.get("need", []):
		if item_have(n[0], n[1]) < int(n[2]):
			return false
	return true

func nb_need_text(r: Dictionary) -> String:
	if r.has("deliver"):
		var t: Dictionary = NB_TEXT[r["id"]]
		return tr("%s 전하기: %s에게 (%s)") % [t["item"], NB_NAMES[r["deliver"][1]], VILLAGE_SHORT[r["deliver"][0]]]
	var parts := []
	for n in r["need"]:
		parts.append("%s %d/%d" % [item_name(n[0], n[1]), mini(item_have(n[0], n[1]), int(n[2])), int(n[2])])
	return ", ".join(parts)

func nb_where_text(r: Dictionary) -> String:
	if r.has("deliver"):
		return ""
	var wh := []
	for n in r["need"]:
		wh.append(item_where(n[0], n[1]))
	return tr("어디서: %s") % " / ".join(wh)

# 정 단계 (0~3)
func nb_level(home: String) -> int:
	var h := int(nb_of(home)["heart"])
	var lv := 0
	for x in NB_LEVELS:
		if h >= int(x):
			lv += 1
	return lv

# 다른 마을에서 전하기: 받을 사람에게 말 걸면 건네요. 했으면 true
func nb_deliver_talk(npc: String) -> bool:
	for home in nb:
		var d: Dictionary = nb[home]
		if d.get("st", "") != "carry":
			continue
		var r := nb_req(home)
		if r.is_empty() or not r.has("deliver"):
			continue
		if r["deliver"][0] != chapter_id() or r["deliver"][1] != npc:
			continue
		var t: Dictionary = NB_TEXT[r["id"]]
		var lines := [["", tr("(%s을(를) 건넸어요)") % t["item"]]]
		for l in t["reply"]:
			lines.append([NB_NAMES[npc], l])
		lines.append(["", tr("이야기골 %s에게 돌아가 알려 주세요.") % NB_NAMES[r["who"]]])
		d["st"] = "given"
		save_nb()
		say(lines, func():
			sfx("good")
			update_quest_text())
		return true
	return false

# 도감 "부탁" 쪽 이웃 줄
func nb_rows() -> Array:
	var out := []
	for home in NEIGHBORS:
		if not nb_moved_in(home):
			continue
		var d := nb_of(home)
		var head := tr("♥ %s 이웃 (이야기골) · 정 %d") % [NB_NAMES[home], int(d["heart"])]
		var r := nb_req(home)
		if d["st"] == "rest" or r.is_empty() or d["st"] == "":
			if nb_fresh(home) and d["met"]:
				out.append([false, head + "\n" + tr("새 부탁이 있대요. 이야기골 이웃 집에 들러 보세요.")])
			elif not d["met"]:
				out.append([false, head + "\n" + tr("이야기골 빈 집터에 이사 왔어요. 인사하러 가 보세요.")])
			else:
				out.append([true, head + "\n" + tr("오늘 부탁은 다 들어줬어요. 아침까지 자거나 다른 마을에 다녀오면 새 부탁이 생겨요.")])
		elif d["st"] == "given":
			out.append([false, head + "\n" + tr("다 전했어요! %s에게 알려 주세요.") % NB_NAMES[r["who"]] + nb_when_text(r["who"])])
		else:
			var wt := nb_where_text(r)
			out.append([false, head + "\n" + nb_need_text(r) + ("\n" + wt if wt != "" else "") + nb_when_text(r["who"])])
	return out

# 낮에만, 밤에만 집 앞에 나오는 이웃 (오누이: 오빠는 낮, 누이는 밤)
func nb_night_only(id: String) -> bool:
	for home in NEIGHBORS:
		if (NEIGHBORS[home].get("night_only", []) as Array).has(id):
			return true
	return false

func nb_day_only(id: String) -> bool:
	for home in NEIGHBORS:
		if (NEIGHBORS[home].get("day_only", []) as Array).has(id):
			return true
	return false

func nb_when_text(id: String) -> String:
	if nb_night_only(id):
		return "\n" + tr("(%s는 밤에만 집 앞에 나와요. 내 집 잠자리에서 밤이 될 때까지 쉬어 보세요)") % NB_NAMES[id]
	return ""

# ---------- 글꼴 데이터 (주아체, SIL OFL 라이선스, 압축됨) ----------
const FONT_B64 := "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"
