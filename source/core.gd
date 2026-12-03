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

# ---------- 글꼴 데이터 (주아체, SIL OFL 라이선스, 압축됨) ----------
const FONT_B64 := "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"
