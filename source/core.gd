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
const NEIGHBORS := {"ch1": {"lot": 0, "giver": "heungbu", "people": ["heungbu", "kid1", "kid2"]}}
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
]
const NB_NAMES_KO := {"heungbu": "흥부", "kid1": "첫째", "kid2": "막내", "nolbu": "놀부", "cook": "떡집 할머니", "ch1": "흥부네"}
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
			out.append([false, head + "\n" + tr("다 전했어요! %s에게 알려 주세요.") % NB_NAMES[r["who"]]])
		else:
			var wt := nb_where_text(r)
			out.append([false, head + "\n" + nb_need_text(r) + ("\n" + wt if wt != "" else "")])
	return out

# ---------- 글꼴 데이터 (주아체, SIL OFL 라이선스, 압축됨) ----------
const FONT_B64 := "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"
