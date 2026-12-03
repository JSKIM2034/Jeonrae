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
	mats = cf.get_value("common", "mats", {})
	mat_spots = cf.get_value("common", "mat_spots", {})
	trips = int(cf.get_value("common", "trips", 0))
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
		var dust: Color = {"straw": Color(0.92, 0.8, 0.45), "log": Color(0.95, 0.86, 0.66), "stone": Color(0.7, 0.68, 0.62)}.get(id, Color(0.42, 0.3, 0.2))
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
		else:
			item = kit_instance(pile, mud_heap_mesh(), Vector3((k - 1) * 0.3, 0, 0.05 * k))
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
func mud_heap_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("mud_heap"):
		return prop_mesh_cache["mud_heap"]
	var st := MeshKit.begin()
	var wet := Color(0.3, 0.21, 0.14)
	var dry := Color(0.5, 0.39, 0.27)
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
		MeshKit.tube(st, p0, p0 + dir * r.randf_range(0.06, 0.11), 0.004, 0.003, Color(0.86, 0.72, 0.42), 3)
	var m := MeshKit.finish(st)
	prop_mesh_cache["mud_heap"] = m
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

# ---------- 글꼴 데이터 (주아체, SIL OFL 라이선스, 압축됨) ----------
const FONT_B64 := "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"
