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

# ---------- 언어 (한국어 / English / 日本語 / 中文) ----------
# 브라우저나 기기 언어를 보고 처음 언어를 골라요(한국어·일본어·중국어, 그 밖은 영어). 설정에서 바꾸면 user://lang.cfg 에 남아요.
# 일본어·중국어 표(lang_ja.gd, lang_zh.gd)에 아직 없는 문장은 영어로 보여요.
# 번역이 거의 다 되기 전(LANG_READY 미만)에는 기기 언어로 저절로 고르지 않고, 설정에서 직접 고를 때만 써요.
const LANG_PATH := "user://lang.cfg"
const LANGS := ["ko", "en", "ja", "zh"]
const LANG_NAMES := {"ko": "한국어", "en": "English", "ja": "日本語", "zh": "中文(简体)"}
const LANG_WIP := {"ja": "日本語 (翻訳中)", "zh": "中文(简体) (翻译中)"}
const LANG_READY := 0.95

# 일본어·중국어 번역표 (영어 표의 문장 수에 견준 비율이 번역된 정도)
func lang_table(code: String) -> Dictionary:
	if code == "ja":
		return preload("res://lang_ja.gd").JA
	if code == "zh":
		return preload("res://lang_zh.gd").ZH
	if code == "en":
		return preload("res://lang_en.gd").EN
	return {}

func lang_coverage(code: String) -> float:
	if code == "ko" or code == "en":
		return 1.0
	var en: Dictionary = preload("res://lang_en.gd").EN
	var t := lang_table(code)
	var n := 0
	for k in t:
		if en.has(k):
			n += 1
	return float(n) / float(maxi(1, en.size()))

# 기기·브라우저 언어 (두 글자: ko, ja, zh, en ...)
func system_lang() -> String:
	var sys := OS.get_locale_language()
	if OS.has_feature("web"):
		var nl = JavaScriptBridge.eval("(navigator.languages && navigator.languages[0]) || navigator.language || ''", true)
		if nl is String and nl != "":
			sys = nl.substr(0, 2).to_lower()
	return sys

func pick_lang(sys: String) -> String:
	if sys == "ko":
		return "ko"
	if (sys == "ja" or sys == "zh") and lang_coverage(sys) >= LANG_READY:
		return sys
	return "en"

func lang() -> String:
	var cf := ConfigFile.new()
	if cf.load(LANG_PATH) == OK:
		var l: String = cf.get_value("lang", "code", "")
		if l in LANGS:
			return l
	return pick_lang(system_lang())

func ensure_lang() -> void:
	if Engine.has_meta("jr_lang_ready"):
		return
	Engine.set_meta("jr_lang_ready", true)
	var en: Dictionary = preload("res://lang_en.gd").EN
	var t := Translation.new()
	t.locale = "en"
	for k in en:
		t.add_message(k, en[k])
	TranslationServer.add_translation(t)
	# 일본어·중국어: 번역된 문장은 그 말로, 아직 없는 문장은 영어로
	for code in ["ja", "zh"]:
		var tab := lang_table(code)
		var tt := Translation.new()
		tt.locale = code
		for k in en:
			tt.add_message(k, tab.get(k, en[k]))
		for k in tab:
			if not en.has(k):
				tt.add_message(k, tab[k])
		TranslationServer.add_translation(tt)
	TranslationServer.set_locale(lang())

func set_lang(l: String) -> void:
	var cf := ConfigFile.new()
	cf.set_value("lang", "code", l)
	cf.save(LANG_PATH)
	TranslationServer.set_locale(l)
	leaving_scene = true
	get_tree().reload_current_scene()

# 설정의 언어 버튼: 네 언어 중에서 고르기 (어느 언어에서도 읽히게 고르는 말은 네 언어로 함께 써요)
func lang_label(code: String) -> String:
	if LANG_WIP.has(code) and lang_coverage(code) < LANG_READY:
		return LANG_WIP[code]
	return LANG_NAMES[code]

func open_lang_choice() -> void:
	var names := []
	for code in LANGS:
		names.append(lang_label(code))
	ask("Language", "언어 · Language · 言語 · 语言", names, func(i: int):
		if LANGS[i] != lang():
			set_lang(LANGS[i]))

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
	# 주아체에 없는 일본어(가나·한자)와 중국어 글자는 본고딕(Noto Sans CJK, OFL)에서 게임에 쓰는 글자만 뽑아 둔 글꼴로 이어 그려요.
	# 같은 한자라도 일본어·중국어 모양이 달라서, 지금 언어의 글꼴을 먼저 써요
	var cjk := {"ja": FONT_JA_B64, "zh": FONT_ZH_B64}
	var order := ["zh", "ja"] if lang() == "zh" else ["ja", "zh"]
	var fbs := []
	for code in order:
		var cjf := FontFile.new()
		cjf.data = Marshalls.base64_to_raw(cjk[code]).decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
		fbs.append(cjf)
	fbs.append(sf)
	ff.fallbacks = fbs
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
	lang_btn.text = "Language: " + LANG_NAMES[lang()]
	skin_button(lang_btn, make_round(Color(0.72, 0.8, 0.95), font_size * 0.35), INK, 0.75)
	page.add_child(lang_btn)
	place(lang_btn, 0.52, 0.73, 0.94, 0.805)
	lang_btn.pressed.connect(func():
		sfx("tap")
		close_settings()
		open_lang_choice())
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
var req_bought := {}    # 해녀 좌판에서 산 것 (도감 수에는 안 들어가고 부탁에만 써요) [common] bought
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
	req_bought = (cf.get_value("common", "bought", {}) as Dictionary).duplicate()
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
	cf.set_value("common", "bought", req_bought)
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
	return maxi(0, got + int(req_bought.get(kind + "." + id, 0)) - int(req_given.get(kind + "." + id, 0)))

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
	"ch2": {"lot": 1, "giver": "oppa", "people": ["oppa", "nui"], "day_only": ["oppa"], "night_only": ["nui"]},
	"ch3": {"lot": 2, "giver": "rabbit", "people": ["rabbit", "jara"]}}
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
	# 토끼·자라 (2026-12-11, C-3): 토끼는 굴, 자라는 작은 연못
	{"id": "t_jilgyeong", "home": "ch3", "who": "rabbit", "need": [["herb", "jilgyeong", 3]], "coins": 8},
	{"id": "t_bangpung", "home": "ch3", "who": "rabbit", "need": [["herb", "bangpung", 2]], "coins": 12},
	{"id": "t_doraji", "home": "ch3", "who": "rabbit", "need": [["herb", "doraji", 2]], "coins": 12},
	{"id": "t_herbalist", "home": "ch3", "who": "rabbit", "deliver": ["ch2", "herbalist"], "coins": 14},
	{"id": "j_miyeok", "home": "ch3", "who": "jara", "need": [["herb", "miyeok", 2]], "coins": 14},
	{"id": "j_yeongji", "home": "ch3", "who": "jara", "need": [["herb", "yeongji", 1]], "coins": 16},
	{"id": "j_gaksi", "home": "ch3", "who": "jara", "need": [["fish", "gaksi", 2]], "coins": 10},
	{"id": "j_seafisher", "home": "ch3", "who": "jara", "deliver": ["ch3", "seafisher"], "coins": 16},
]
const NB_NAMES_KO := {"heungbu": "흥부", "kid1": "첫째", "kid2": "막내", "nolbu": "놀부", "cook": "떡집 할머니", "ch1": "흥부네",
	"oppa": "오빠", "nui": "누이", "haenyeo": "해녀 아주머니", "ch2": "오누이네",
	"rabbit": "토끼", "jara": "자라", "herbalist": "약초꾼 할아버지", "seafisher": "갯바위 어부", "ch3": "토끼·자라네"}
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
	"t_jilgyeong": {"ask": ["아야야... 깡충 뛰다가 뒷발을 삐끗했지 뭐야.", "정자나무 아래 질경이 잎을 찧어 붙이면 금방 낫는대. 세 장만 뜯어다 줄래?"],
		"thanks": ["시원하다! 이제 다시 깡충깡충 뛸 수 있겠어.", "고마워. 이건 굴 속에 숨겨 둔 엽전이야. 쉿, 자라한텐 비밀!"]},
	"t_bangpung": {"ask": ["바닷가 모래 언덕에 갯방풍이 난대. 잎이 향긋해서 토끼들이 제일 좋아하는 풀이야.", "두 포기만 구해 줄래? 이번엔 진짜로 간을 두고 오지 않을게. 헤헤."],
		"thanks": ["음~ 바다 냄새 나는 풀이다! 오물오물 아껴 먹어야지."]},
	"t_doraji": {"ask": ["자라가 요즘 목이 칼칼하대. 용궁에서 '토끼 선생!' 하고 하도 소리를 질러서 그렇대나.", "흥부네 마을 개울 건너 숲에 도라지가 있대. 두 뿌리만 캐다 줄래? 도라지청을 만들어 줄 거야."],
		"thanks": ["하얀 도라지다! 내가 놀린 게 미안해서 그래. 자라한테는 내가 만든 거라고 해 줘."]},
	"t_herbalist": {"ask": ["뒷산 산삼 자리, 사실 고갯길 약초꾼 할아버지가 먼저 알려 주신 거래.", "내가 빠진 털로 엮은 약초 주머니야. 고갯길 약초꾼 할아버지께 전해 줄래? 약초 캘 때 쓰시라고."],
		"item": "토끼털 약초 주머니",
		"reply": ["허허, 토끼털로 엮은 주머니라. 보드랍기도 하구나.", "꾀 많은 녀석이 이제 남 생각도 할 줄 아는구먼. 고맙다고 전해 다오."],
		"thanks": ["할아버지가 꾀 많은 녀석이래? 헤헤, 칭찬 맞지?", "고마워. 이건 심부름 값!"]},
	"j_miyeok": {"ask": ["용궁 살던 때 먹던 미역국 맛이 가끔 그리워요.", "바닷가 얕은 바닷속에 미역이 하늘하늘 자라요. 두 줄기만 구해 주겠어요?"],
		"thanks": ["바다 냄새! 오늘은 토끼 선생과 미역국을 끓여 먹어야겠어요.", "고마워요. 이건 용왕님께 받은 엽전이에요."]},
	"j_yeongji": {"ask": ["용왕님이 다 나으셨다지만, 그래도 걱정이 돼요.", "고갯길 그루터기에 비나 안개 낀 날만 돋는 영지버섯이 있대요. 하나만 구해 주면 용궁에 보내 드릴게요."],
		"thanks": ["반들반들한 영지버섯! 용왕님이 기뻐하실 거예요. 이번엔 정말 약이 되는 걸 보내 드리네요."]},
	"j_gaksi": {"ask": ["제 작은 연못이 너무 조용해요. 혼자 헤엄치니 심심하네요.", "이야기골 연못에 각시붕어가 산대요. 두 마리만 떠다 주겠어요? 함께 살 친구가 생기면 좋겠어요."],
		"thanks": ["알록달록 각시붕어! 이제 연못이 북적북적하겠어요. 천천히, 천천히 친해져야지."]},
	"j_seafisher": {"ask": ["용궁에 보내는 편지를 썼어요. 토끼 선생과 사이좋게 산다고요.", "바닷가 갯바위 어부 아저씨께 전해 주겠어요? 먼바다에 나갈 때 띄워 주신대요."],
		"item": "용궁에 보내는 편지",
		"reply": ["자라가 용궁에 편지를? 허허, 그 느림보가 별일이구먼.", "먼바다 나갈 때 꼭 띄워 주마. 용왕님도 반가워하시겠지."],
		"thanks": ["어부 아저씨가 띄워 주신대요? 다행이에요. 용왕님이 읽으시면 웃으시겠지요.", "고마워요. 천천히 모은 엽전이에요."]},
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

# ---------- 글꼴 데이터 (주아체·본고딕 Noto Sans CJK, 모두 SIL OFL 라이선스, 압축됨) ----------
const FONT_B64 := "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"
const FONT_JA_B64 := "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"
const FONT_ZH_B64 := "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"
