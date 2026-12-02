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
		return
	coins = cf.get_value("world", "coins", 0)
	shown_coins = coins
	var bag: Dictionary = cf.get_value("common", "bag", {})
	has_yeot = bool(bag.get("yeot", false))
	has_shoes = bool(bag.get("shoes", false))
	has_sickle = bool(bag.get("sickle", false))
	has_hanbok = bool(bag.get("hanbok", false))
	load_book(cf)
	load_requests(cf)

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
	"hero_girl": {"scale": 1.27, "offset": -1.0, "arm_down": 0.44, "arm_adj": 0.31, "idle_clip": true},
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
	for i in REQUESTS_KO.size():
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
	var rows := request_rows()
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
		hb.text = tr("남자아이") if hk == "hero" else tr("여자아이")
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
		b.text = tr("남자아이") if hk == "hero" else tr("여자아이")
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
					var hb: Node3D = npcs["heungbu"]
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
		var node: Node3D = it[0]
		if not is_instance_valid(node):
			continue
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

# ---------- 글꼴 데이터 (주아체, SIL OFL 라이선스, 압축됨) ----------
const FONT_B64 := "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"
