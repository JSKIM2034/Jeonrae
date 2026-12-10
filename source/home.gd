extends "res://core.gd"

# 집 마을 "이야기골" (첫 버전)
# 세 이야기 지역의 남쪽 가운데에 있는 작은 마을. 주인공의 허름한 초가, 이야기꾼 할머니, 큰 정자나무, 빈 집터 다섯 곳.
# 이야기를 하나 끝낼 때마다 정자나무에 등불이 하나씩 켜져요. (설계: docs/world_plan.md 2장)
# 이정표로 오가요: 서북 버드나무 길 ↔ 1장, 북쪽 돌고개 ↔ 2장, 동북 갈대 나루 ↔ 3장 (모두 각 장의 남쪽 이정표로 이어져요).
# 내 집 문으로 들어가면 마을 밖 멀리 지어 둔 방(ROOM_C)으로 옮겨 가요. 카메라 쪽 벽은 숨겨서 방 안이 보여요.
# 진행은 저장 파일의 [home] 칸에만 넣어요.

const HOME_HALF := 35.0
const HOUSE_POS := Vector3(0, 0, 15)       # 주인공 초가 (문이 북쪽 정자나무를 봐요)
const GRANNY_HOUSE := Vector3(17, 0, 2)
const TREE_POS := Vector3(-1.5, 0, -3)     # 큰 정자나무
const GRANNY_POS := Vector3(2.2, 0, -0.6)  # 할머니는 정자나무 그늘 평상 옆에
const POND_HOME := Vector3(22, 0, -9)
const POND_RX := 5.6
const POND_RZ := 2.3
const ARRIVE_CH1 := Vector3(-23.5, 0, -19.3)   # 버드나무 길로 들어온 자리
const EXIT_CH1 := Vector3(-29.2, 0, -27.0)     # 버드나무 길 끝 (두 장승 사이)
const ARRIVE_CH2 := Vector3(0.8, 0, -25.5)     # 돌고개로 들어온 자리
const ARRIVE_CH3 := Vector3(23.0, 0, -15.0)    # 갈대 나루로 들어온 자리
const ROOM_C := Vector3(80, 0, 0)              # 내 집 방 안 (마을 밖 멀리)
const ROOM_SIZE := Vector3(7.0, 3.0, 5.4)
# 빈 집터: [자리, 이사 올 이야기] (ch1 흥부네, ch2 오누이, ch3 토끼·자라, 나머지는 다음 이야기)
const LOTS := [[Vector3(-20, 0, -6), "ch1"], [Vector3(-9, 0, -21), "ch2"], [Vector3(11, 0, -21), "ch3"], [Vector3(-18, 0, 10), ""], [Vector3(17, 0, 16), ""]]
const LOT_SIZE := Vector2(6.0, 4.6)

var met_granny := false
var granny_hint := 0
var tales := {}            # 끝낸 이야기 {"ch1": true, ...} (각 장의 저장에서 읽어요)
var lot_tags: Array = []
var room_walls: Array = []  # [벽 메시, 바깥 방향]
var zoom_before := 1.0
var room_was_in := false
var leak_fx: CPUParticles3D
var house_stage := 1   # 1 허름한 초가 → 2 고친 초가 → 3 넓은 초가 → 4 기와집

func chapter_id() -> String:
	return "home"

# 다른 마을 부탁을 말할 때 (할머니: 처음 인사한 뒤)
func request_open(id: String) -> bool:
	return id == "granny_sancheoneo" and met_granny

func state_section() -> String:
	return "home"

func chapter_state() -> Dictionary:
	return {"met": met_granny, "hint": granny_hint, "stage": house_stage, "night": home_night}

func restore_chapter_state(d: Dictionary) -> void:
	met_granny = d.get("met", false)
	granny_hint = d.get("hint", 0)
	house_stage = d.get("stage", 1)
	home_night = d.get("night", false)

# 집 마을엔 개울이 없어요 (개울 소리와 풀 자리 계산이 멀리 가도록)
func creek_z(_x: float) -> float:
	return 9999.0

func arrive_from(from: String) -> void:
	var at := Vector3.ZERO
	var yaw := 0.0
	match from:
		"ch1":
			# 마을 안쪽(남동쪽)을 보고 서요
			at = ARRIVE_CH1
			yaw = -PI * 0.75
		"ch2":
			at = ARRIVE_CH2
			yaw = PI
		"ch3":
			at = ARRIVE_CH3
			yaw = PI * 0.75
		_:
			return
	player.position = at + Vector3(0, 0.3, 0)
	cam_yaw = yaw
	cam_yaw_target = yaw

# ---------- 끝낸 이야기 세기 (각 장의 저장을 읽기만 해요) ----------

func read_tales() -> void:
	tales = {}
	for t in tales_done_list():
		tales[t] = true

func tales_count() -> int:
	return tales.size()

# ---------- 짓기 ----------

func build_chapter() -> void:
	read_tales()
	make_surface_materials()
	make_light_and_sky()
	splat_rect = Rect2(-45, -45, 90, 90)
	var full := HOME_HALF * 2.0
	var none := Color(0, 0, 0, 0)
	var ground_col := add_solid(Vector3(0, -0.5, 0), Vector3(full + 20.0, 1, full + 20.0), Color(0.45, 0.7, 0.35))
	(ground_col.get_parent().get_child(0) as MeshInstance3D).material_override = ground_mat
	add_solid(Vector3(0, 2, -HOME_HALF), Vector3(full, 8, 1), none)
	add_solid(Vector3(0, 2, HOME_HALF), Vector3(full, 8, 1), none)
	add_solid(Vector3(-HOME_HALF, 2, 0), Vector3(1, 8, full), none)
	add_solid(Vector3(HOME_HALF, 2, 0), Vector3(1, 8, full), none)
	make_home_paths()
	make_my_house()
	make_granny_house()
	make_village_tree()
	make_lots()
	make_roads()
	make_small_pond()
	make_wild_spots("home")
	var r := RandomNumberGenerator.new()
	r.seed = 21
	make_home_border(r)
	make_home_decor(r)
	make_home_grass(r)
	make_clouds(r)
	add_ridge_ring(150.0, 40.0, 10.0, 24.0, Color(0.3, 0.5, 0.28), Color(0.42, 0.6, 0.36), 23)
	build_room()
	make_tales()
	make_npc("storyteller", tr("이야기꾼 할머니"), Color.WHITE, GRANNY_POS, 1.0, true)
	npcs["storyteller"].rotation.y = -0.5
	make_neighbors()

# ---------- 이야기 조각 (collect_plan.md 7장: 이야기골 5조각) ----------
# 0 할머니 집 장독대 옆, 1 정자나무 뒤(등불이 하나라도 켜지면), 2 서쪽 빈 집터 안,
# 3 할머니 부탁(산천어), 4 내 집 방 안 궤짝 옆(이야기골 연못 물고기와 약초를 다 모으면)
const TALE_HOME_POS := [Vector3(21.4, 0, 0.6), Vector3(-2.6, 0, -6.4), Vector3(-17.2, 0, 10.4)]
const TALE_ROOM_OFS := Vector3(-0.7, 0, -2.15)
func make_tales() -> void:
	for i in TALE_HOME_POS.size():
		make_tale_spot(TALE_HOME_POS[i], "home", i)
	make_tale_spot(ROOM_C + TALE_ROOM_OFS, "home", 4)

func home_book_done() -> bool:
	return book_rewards.has("fish_home_pond") and book_rewards.has("herb_home")

func tale_spot_ready(g: String, i: int) -> bool:
	if g != "home":
		return true
	match i:
		0, 2:
			return met_granny
		1:
			return met_granny and tales_count() >= 1
		3:
			return false
		4:
			return home_book_done()
	return true

func after_ui() -> void:
	# 새 게임은 내 집 마당에서 정자나무와 할머니를 바라보며 시작해요
	player.position = HOUSE_POS + Vector3(0, 0.3, -9.0)
	cam_yaw = 0.0
	cam_yaw_target = 0.0
	update_guide()

# 할머니께 인사한 뒤 아직 흥부네 마을에 안 가 봤으면, 버드나무 길 끝 햇살을 더 환하고 넓게 비춰 길을 알려 줘요
var guide_beam: Node3D
func update_guide() -> void:
	if guide_beam == null:
		guide_beam = Node3D.new()
		guide_beam.position = EXIT_CH1
		add_child(guide_beam)
		var rr := RandomNumberGenerator.new()
		rr.seed = 31
		guide_mat = make_sun_shafts(guide_beam, rr, 3, 1.2, 12.0, Vector2(1.4, 2.2))
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	guide_beam.visible = met_granny and not cf.has_section("ch1_state")
	for e in exits:
		if e["to"] == "ch1":
			e["boost"] = 0.8 if guide_beam.visible else 0.0
	if guide_mat != null:
		guide_mat.set_shader_parameter("strength", 0.15 if guide_beam.visible else 0.0)

var guide_mat: ShaderMaterial

func start_chapter() -> void:
	# 저장된 집 단계는 지은 뒤에 읽혀요: 고친 집이면 몸채와 방을 다시 지어요
	if house_stage > 1:
		apply_house_stage()
	update_moksu()
	refresh_mat_piles()
	update_lots()
	set_time_of_day(0.9 if home_night else 0.0)
	refill_pond_fish()
	nb_daynight()
	if in_room():
		cam_zoom = 0.6
		cam_zoom_target = 0.6
	if resumed and met_granny:
		show_card(tr("이야기골\n집 마을에 돌아왔어요."), 0.6, 1.6, Callable())
		return
	show_card(tr("흥부와 놀부, 해와 달이 된 오누이, 별주부전...\n\n점점 잊혀 가는 옛이야기들이\n한 권의 책 속에 잠들어 있어요.\n\n여기는 이야기골.\n정자나무 아래에서\n이야기꾼 할머니가 기다리고 있어요."), 1.0, 7.0, func():
		if not walk_hint_seen:
			show_walk_hint())

func make_home_paths() -> void:
	# 서북 버드나무 길 (1장), 북쪽 돌고개 (2장), 동북 갈대 나루 (3장), 남쪽 안개 숲길 (닫힘)
	make_dirt_path([Vector2(-30.0, -27.5), Vector2(-25.0, -21.5), Vector2(-18.0, -16.0), Vector2(-11.0, -10.0), Vector2(-5.0, -6.5), Vector2(-1.0, -5.5)], 2.4, 2.0)
	make_dirt_path([Vector2(0.5, -6.0), Vector2(1.2, -12.0), Vector2(0.4, -19.0), Vector2(1.0, -26.0), Vector2(0.5, -33.5)], 2.2, 3.0)
	make_dirt_path([Vector2(2.5, -5.5), Vector2(8.0, -8.5), Vector2(14.0, -12.0), Vector2(20.0, -16.5), Vector2(26.5, -21.5), Vector2(30.5, -25.0)], 2.2, 4.0)
	# 정자나무에서 내 집 마당으로, 그리고 마당 옆을 돌아 남쪽 안개 길로
	make_dirt_path([Vector2(0.0, -0.5), Vector2(0.6, 4.0), Vector2(-0.2, 8.5), Vector2(0.2, 11.8)], 2.0, 5.0)
	make_dirt_path([Vector2(3.8, 12.0), Vector2(6.2, 16.0), Vector2(5.6, 21.0), Vector2(2.6, 25.5), Vector2(0.6, 30.0), Vector2(0.4, 34.0)], 1.8, 6.0)
	# 할머니 집으로
	make_dirt_path([Vector2(3.0, -1.0), Vector2(7.5, 0.6), Vector2(12.0, 3.6), Vector2(15.5, 5.6)], 1.8, 7.0)

func paint_ground_splat() -> void:
	for pl in path_lines:
		var line: Array = pl[0]
		var w: float = pl[1]
		for i in line.size():
			var p: Vector2 = line[i]
			splat_stamp(splat_r, p.x, p.y, w * 0.2, w * 0.72)
	# 내 집 마당, 할머니네 마당, 정자나무 그늘은 흙이 드러나요
	for yard in [Rect2(-5.0, 9.5, 10.0, 6.0), Rect2(12.0, 3.0, 10.0, 4.5), Rect2(-5.5, -6.5, 10.0, 7.5)]:
		var y := 0.0
		while y <= yard.size.y:
			var x := 0.0
			while x <= yard.size.x:
				splat_stamp(splat_r, yard.position.x + x, yard.position.y + y, 0.6, 2.2, 0.55)
				x += 1.2
			y += 1.2
	# 물가 젖은 흙: 둘레를 고르게 칠하지 않고 군데군데 얼룩지게
	var mr := RandomNumberGenerator.new()
	mr.seed = 91
	for i in 26:
		var a := mr.randf() * TAU
		var f := mr.randf_range(0.85, 1.1)
		splat_stamp(splat_g, POND_HOME.x + cos(a) * POND_RX * f, POND_HOME.z + sin(a) * POND_RZ * f, mr.randf_range(0.1, 0.5), mr.randf_range(0.9, 1.8), mr.randf_range(0.35, 0.75))

# 주인공 집: 처음엔 허름한 초가 (1장 흥부네처럼 낡고 기운 집)
func make_my_house() -> void:
	# 넓은 초가(3단계)에 붙일 옆채 자리는 처음부터 풀을 비워 둬요
	house_rects.append(Rect2(WING_POS.x - 2.0, WING_POS.z - 2.6, 4.0, 4.6))
	build_house_body()
	var door := make_spot(HOUSE_POS + Vector3(0, 0, -2.6), "door", "in", "", true)
	add_tag(door, tr("내 집"), 3.6)
	make_mat_piles()

# 단계에 맞는 집 몸채와 울타리 (집을 고치면 지우고 다시 지어요)
var house_nodes: Array = []
func build_house_body() -> void:
	var c0 := get_child_count()
	match house_stage:
		1:
			build_house_shabby()
		2:
			build_house_fixed()
		3:
			build_house_wide()
		_:
			build_house_giwa()
	house_nodes = get_children().slice(c0)

# 2단계 고친 초가: 새 이엉을 얹은 노란 지붕, 흙을 새로 바른 벽, 반듯하게 세운 싸리 울타리
func build_house_fixed() -> void:
	var h := make_house(HOUSE_POS, Vector3(4.5, 2.8, 3.5), Color(0.95, 0.91, 0.82), Color(0.86, 0.72, 0.36), "thatch")
	h.rotation.y = PI
	var fence := []
	for i in 16:
		var x := -4.6 + i * 0.55
		if x > -1.2 and x < 1.2:
			continue
		fence.append([Vector3(x, 0.5, HOUSE_POS.z - 3.6), Vector3(0.07, 1.0, 0.07), Color(0.6, 0.48, 0.32)])
	for y in [0.35, 0.75]:
		for side in [-1.0, 1.0]:
			fence.append([Vector3(side * 2.9, y, HOUSE_POS.z - 3.6), Vector3(3.4, 0.05, 0.05), Color(0.55, 0.43, 0.28)])
	add_blobs(self, fence)
	# 새 지붕 위 박 두 덩이, 마당 꽃밭과 작은 장독
	for gx in [-0.9, 0.8]:
		var g := kit_instance(self, gourd_mesh(Color(0.86, 0.92, 0.7)), HOUSE_POS + Vector3(gx, 3.05, -1.15))
		g.scale = Vector3.ONE * 0.75
	var r := RandomNumberGenerator.new()
	r.seed = 88
	make_flowers(HOUSE_POS + Vector3(-3.0, 0, -2.2), r)
	make_flowers(HOUSE_POS + Vector3(-2.2, 0, -2.6), r)
	make_flowers(HOUSE_POS + Vector3(2.6, 0, -2.4), r)
	var jars := StaticBody3D.new()
	jars.position = HOUSE_POS + Vector3(3.0, 0, 0.8)
	add_child(jars)
	make_jar(jars, Vector3.ZERO, 0.7, Color(0.42, 0.26, 0.16))
	make_jar(jars, Vector3(0.6, 0, 0.3), 0.55, Color(0.46, 0.28, 0.18))

# 3단계 넓은 초가: 몸채를 두 칸 넓히고(툇마루도 길게), 동쪽에 방 한 칸 옆채, 통나무 울타리와 사립문, 장독대
const WING_POS := Vector3(5.9, 0, 15.6)
func build_house_wide() -> void:
	var h := make_house(HOUSE_POS, Vector3(6.4, 3.0, 3.6), Color(0.96, 0.92, 0.83), Color(0.88, 0.74, 0.38), "thatch")
	h.rotation.y = PI
	var wing := make_house(WING_POS, Vector3(2.9, 2.6, 3.0), Color(0.95, 0.91, 0.82), Color(0.86, 0.72, 0.36), "thatch")
	wing.rotation.y = PI
	# 반듯한 통나무 울타리 (마당을 넓게 둘러요), 가운데 사립문 자리
	var fence := []
	var fz := HOUSE_POS.z - 4.4
	var x := -6.2
	while x <= 7.6:
		if absf(x) > 1.3:
			fence.append([Vector3(x, 0.55, fz), Vector3(0.09, 1.1, 0.09), Color(0.58, 0.45, 0.3)])
		x += 0.55
	for y in [0.4, 0.82]:
		fence.append([Vector3(-3.75, y, fz), Vector3(4.9, 0.06, 0.06), Color(0.52, 0.4, 0.26)])
		fence.append([Vector3(4.45, y, fz), Vector3(6.3, 0.06, 0.06), Color(0.52, 0.4, 0.26)])
	add_blobs(self, fence)
	# 사립문 기둥 둘 (위에 박 덩굴)
	for gx in [-1.3, 1.3]:
		add_mcyl(self, dark_wood_mat, 0.09, 0.1, 1.6, Vector3(gx, 0.8, fz))
	for gx in [-0.9, 0.9, 0.2]:
		var g := kit_instance(self, gourd_mesh(Color(0.86, 0.92, 0.7)), HOUSE_POS + Vector3(gx, 3.25, -1.1))
		g.scale = Vector3.ONE * 0.75
	var r := RandomNumberGenerator.new()
	r.seed = 89
	for fp in [Vector3(-3.4, 0, -2.4), Vector3(-2.4, 0, -2.8), Vector3(2.4, 0, -2.6), Vector3(-5.2, 0, -3.4)]:
		make_flowers(HOUSE_POS + fp, r)
	# 장독대: 돌 단 위에 크고 작은 독 다섯
	var jars := StaticBody3D.new()
	jars.position = HOUSE_POS + Vector3(-4.9, 0, 0.6)
	add_child(jars)
	add_blobs(jars, [[Vector3(0, 0.08, 0), Vector3(1.9, 0.16, 1.3), Color(0.72, 0.7, 0.66)]], stone_blob_mat, true)
	var jc := [[Vector3(-0.5, 0.16, -0.25), 0.72], [Vector3(0.25, 0.16, -0.3), 0.62], [Vector3(-0.2, 0.16, 0.3), 0.5], [Vector3(0.55, 0.16, 0.3), 0.44], [Vector3(0.75, 0.16, -0.25), 0.4]]
	for j in jc:
		make_jar(jars, j[0], j[1], Color(0.42, 0.26, 0.16))

# 4단계 기와집 (2026-12-04): 검푸른 기와지붕을 얹은 몸채와 사랑채, 기와 얹은 돌담과 대문, 디딤돌, 장독대와 꽃밭
func build_house_giwa() -> void:
	var roof := Color(0.3, 0.32, 0.37)
	var h := make_house(HOUSE_POS, Vector3(6.8, 3.5, 4.0), Color(0.97, 0.94, 0.88), roof, "tile")
	h.rotation.y = PI
	var wing := make_house(WING_POS, Vector3(3.0, 2.9, 3.0), Color(0.97, 0.94, 0.88), roof, "tile")
	wing.rotation.y = PI
	# 기와 얹은 돌담: 앞쪽 담과 양 끝에서 꺾인 짧은 담, 가운데 대문 자리
	var fz := HOUSE_POS.z - 4.4
	tile_wall(Vector2(-6.2, fz), Vector2(-1.45, fz))
	tile_wall(Vector2(1.45, fz), Vector2(7.6, fz))
	tile_wall(Vector2(-6.2, fz), Vector2(-6.2, fz + 2.0))
	tile_wall(Vector2(7.6, fz), Vector2(7.6, fz + 2.0))
	# 대문: 굵은 기둥 둘, 인방, 작은 기와지붕, 활짝 연 두 짝 문
	var gate := Node3D.new()
	gate.position = Vector3(0, 0, fz)
	add_child(gate)
	for gx in [-1.3, 1.3]:
		var post := add_mcyl(gate, dark_wood_mat, 0.12, 0.13, 2.3, Vector3(gx, 1.15, 0))
		(post.mesh as CylinderMesh).radial_segments = 14
		add_mbox(gate, stone_mat, Vector3(0.34, 0.12, 0.34), Vector3(gx, 0.06, 0))
	add_mbox(gate, dark_wood_mat, Vector3(2.9, 0.16, 0.18), Vector3(0, 2.25, 0))
	var tile_mat := make_color(roof)
	for side in [-1.0, 1.0]:
		var slab := add_mbox(gate, tile_mat, Vector3(3.5, 0.08, 0.75), Vector3(0, 2.55, side * 0.3))
		slab.rotation.x = side * 0.5
	var ridge := add_mcyl(gate, make_color(roof.darkened(0.25)), 0.08, 0.08, 3.4, Vector3(0, 2.72, 0))
	ridge.rotation.z = PI / 2.0
	add_mcyl(gate, make_color(Color(0.93, 0.92, 0.88)), 0.085, 0.085, 3.2, Vector3(0, 2.66, 0)).rotation.z = PI / 2.0
	for side2 in [-1.0, 1.0]:
		var leaf := add_mbox(gate, plank_mat, Vector3(1.2, 2.0, 0.06), Vector3(side2 * 1.25, 1.05, 0.65))
		leaf.rotation.y = side2 * -1.35
	# 대문에서 툇마루까지 디딤돌
	var steps := []
	for i in 3:
		steps.append([Vector3(0.05 * (i % 2), 0.05, fz + 0.75 + i * 0.6), Vector3(0.7, 0.1, 0.45), Color(0.7, 0.68, 0.64)])
	add_blobs(self, steps, stone_blob_mat, true)
	var r := RandomNumberGenerator.new()
	r.seed = 90
	for fp in [Vector3(-3.4, 0, -2.6), Vector3(-2.4, 0, -3.0), Vector3(2.4, 0, -2.8), Vector3(3.4, 0, -3.2), Vector3(-5.2, 0, -3.4)]:
		make_flowers(HOUSE_POS + fp, r)
	# 장독대: 돌 단 위에 크고 작은 독 일곱
	var jars := StaticBody3D.new()
	jars.position = HOUSE_POS + Vector3(-4.9, 0, 0.6)
	add_child(jars)
	add_blobs(jars, [[Vector3(0, 0.1, 0), Vector3(2.0, 0.2, 1.5), Color(0.72, 0.7, 0.66)]], stone_blob_mat, true)
	var jc := [[Vector3(-0.55, 0.2, -0.3), 0.75], [Vector3(0.2, 0.2, -0.35), 0.66], [Vector3(0.8, 0.2, -0.3), 0.5], [Vector3(-0.6, 0.2, 0.35), 0.55], [Vector3(-0.05, 0.2, 0.35), 0.48], [Vector3(0.5, 0.2, 0.35), 0.44], [Vector3(0.85, 0.2, 0.4), 0.36]]
	for j in jc:
		make_jar(jars, j[0], j[1], Color(0.42, 0.26, 0.16))

# 기와 얹은 돌담 한 줄 (블렌더로 만든 돌담 한 칸을 이어 붙여요)
func tile_wall(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var length := d.length()
	var root := StaticBody3D.new()
	root.position = Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0)
	root.rotation.y = atan2(-d.y, d.x)
	add_child(root)
	var n := maxi(1, int(round(length / 2.0)))
	var seg := length / n
	for i in n:
		var holder := Node3D.new()
		holder.position = Vector3(-length / 2.0 + (i + 0.5) * seg, 0, 0)
		root.add_child(holder)
		if not make_choga_from_model(holder, Vector3(seg, 1, 1), Color(0.92, 0.9, 0.86), Color(0.3, 0.32, 0.37), "wall_tile", Vector3(2.0, 1, 1)):
			add_mbox(holder, stone_mat, Vector3(seg, 1.2, 0.6), Vector3(0, 0.6, 0))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length + 0.1, 1.3, 0.66)
	col.shape = shape
	col.position.y = 0.65
	root.add_child(col)

func build_house_shabby() -> void:
	var h := make_house(HOUSE_POS, Vector3(4.5, 2.8, 3.5), Color(0.8, 0.74, 0.64), Color(0.6, 0.53, 0.38), "thatch")
	make_hut_shabby(h)
	h.rotation.y = PI
	# 쓰러진 싸리 울타리
	var fence := []
	for i in 9:
		var x := -4.6 + i * 0.55
		var lean := 0.0 if i % 3 != 1 else 28.0
		fence.append([Vector3(x, 0.45, HOUSE_POS.z - 3.6), Vector3(0.07, 0.9, 0.07), Color(0.52, 0.42, 0.3), Vector3(lean, 0, 0)])
	for i in 6:
		var x2 := 2.0 + i * 0.5
		fence.append([Vector3(x2, 0.12, HOUSE_POS.z - 3.9 - i * 0.05), Vector3(0.07, 0.07, 0.9), Color(0.5, 0.4, 0.28), Vector3(0, 12.0 * i, 0)])
	add_blobs(self, fence)

func make_granny_house() -> void:
	make_house(GRANNY_HOUSE, Vector3(4.5, 2.8, 3.5), Color(0.93, 0.89, 0.8), Color(0.74, 0.64, 0.42), "thatch")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	make_jangdok(GRANNY_HOUSE + Vector3(3.6, 0, 1.2), r)
	make_flowers(GRANNY_HOUSE + Vector3(-3.2, 0, 2.6), r)
	make_laundry(GRANNY_HOUSE + Vector3(-2.5, 0, 4.4), GRANNY_HOUSE + Vector3(2.0, 0, 4.6))

# 큰 정자나무: 이야기를 하나 끝낼 때마다 등불이 하나씩 켜져요 (자리 다섯)
func make_village_tree() -> void:
	make_tree(TREE_POS, "Broad0")
	var tree := get_child(get_child_count() - 1) as Node3D
	tree.scale = Vector3(1.9, 1.7, 1.9)
	make_bench(TREE_POS + Vector3(2.6, 0, 2.0), -0.4)
	var well := Node3D.new()
	well.position = TREE_POS + Vector3(-5.0, 0, 3.2)
	add_child(well)
	make_well_visual(well)
	add_solid(well.position + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8), Color(0, 0, 0, 0))
	var rope_mat := make_color(Color(0.55, 0.42, 0.28))
	var lit := tales_count()
	for i in 5:
		var a := -0.4 + i * TAU / 5.0
		var p := TREE_POS + Vector3(cos(a) * 2.7, 2.7, sin(a) * 2.7)
		add_beam(self, rope_mat, p + Vector3(0, 0.25, 0), p + Vector3(0, 1.1, 0), 0.02, 0.02)
		if i < lit:
			add_lantern(self, p - Vector3(0, 0.28, 0))
			# 낮에도 잘 보이게 더 환하고 붉은 빛으로
			var lm: StandardMaterial3D = lantern_mats[lantern_mats.size() - 1][0]
			lm.albedo_color = Color(1.0, 0.72, 0.45)
			lm.emission = Color(2.6, 1.5, 0.7)
		else:
			# 아직 꺼진 등불: 빛바랜 종이 등
			add_box(self, Color(0.3, 0.2, 0.12), Vector3(0.28, 0.06, 0.28), p)
			add_ball(self, Color(0.56, 0.52, 0.47), 0.2, p - Vector3(0, 0.28, 0))
	var spot := make_spot(TREE_POS + Vector3(1.6, 0, 1.0), "look", "tree", "", true)
	add_tag(spot, tr("정자나무"), 5.4)

# 빈 집터: 돌 기단과 팻말
func make_lots() -> void:
	for li in LOTS.size():
		var c: Vector3 = LOTS[li][0]
		var r := RandomNumberGenerator.new()
		r.seed = 50 + li
		var stones := []
		var w := LOT_SIZE.x / 2.0
		var d := LOT_SIZE.y / 2.0
		var t := -1.0
		while t <= 1.0:
			for e in [[Vector3(t * w, 0, -d)], [Vector3(t * w, 0, d)], [Vector3(-w, 0, t * d)], [Vector3(w, 0, t * d)]]:
				var p: Vector3 = c + e[0] + Vector3(r.randf_range(-0.1, 0.1), 0.12, r.randf_range(-0.1, 0.1))
				stones.append([p, Vector3(r.randf_range(0.5, 0.75), r.randf_range(0.22, 0.32), r.randf_range(0.45, 0.6)), stone_color(r)])
			t += 0.2
		# 주춧돌 네 개
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				stones.append([c + Vector3(sx * w * 0.55, 0.16, sz * d * 0.5), Vector3(0.6, 0.32, 0.6), stone_color(r)])
		add_blobs(self, stones, stone_blob_mat)
		house_rects.append(Rect2(c.x - w - 0.5, c.z - d - 0.5, LOT_SIZE.x + 1.0, LOT_SIZE.y + 1.0))
		# 팻말
		var sign := make_spot(c + Vector3(0, 0, d + 0.9), "look", "lot%d" % li, "", true)
		add_mcyl(sign, dark_wood_mat, 0.05, 0.06, 1.2, Vector3(0, 0.6, 0))
		add_mbox(sign, plank_mat, Vector3(1.1, 0.34, 0.06), Vector3(0, 1.15, 0))
		var lab := Label3D.new()
		lab.font = font
		lab.font_size = 30
		lab.modulate = Color(0.25, 0.14, 0.08)
		lab.outline_size = 0
		lab.pixel_size = 0.0034
		lab.position = Vector3(0, 1.15, 0.04)
		sign.add_child(lab)
		lot_tags.append(lab)

func lot_text(li: int) -> String:
	var tale: String = LOTS[li][1]
	if tale == "ch1" and tales.has(tale):
		return tr("흥부네 집")
	if tale == "ch2" and tales.has(tale):
		return tr("오누이네 집")
	if tale == "ch3" and tales.has(tale):
		return tr("토끼·자라네 집")
	if tale != "" and tales.has(tale):
		return tr("이사 올\n준비 중")
	return tr("빈 집터")

func update_lots() -> void:
	for li in lot_tags.size():
		(lot_tags[li] as Label3D).text = lot_text(li)

# 길 끝 이정표 세 개와 닫힌 안개 숲길
func make_roads() -> void:
	make_jangseung(Vector3(-31.0, 0, -24.0), false)
	make_jangseung(Vector3(-27.0, 0, -29.5), true)
	# 버드나무 길: 늘어진 나무를 길가에 (버드나무 모델 대신 잎이 둥근 나무)
	for p in [Vector3(-22.5, 0, -24.0), Vector3(-16.0, 0, -19.5), Vector3(-25.0, 0, -15.5), Vector3(-12.5, 0, -15.0)]:
		make_tree(p, "Broad1")
	# 갈대 나루: 갈대 덤불
	var reeds := []
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 70:
		var base := Vector3(r.randf_range(23.0, 33.0), 0, r.randf_range(-30.0, -24.0))
		if absf(base.x - 30.0) < 1.6 and base.z > -27.0:
			continue
		var hgt := r.randf_range(0.9, 1.6)
		reeds.append([base + Vector3(0, hgt * 0.5, 0), Vector3(0.05, hgt, 0.05), Color(0.6, 0.66, 0.34), Vector3(r.randf_range(-12, 12), 0, r.randf_range(-12, 12))])
		if i % 2 == 0:
			reeds.append([base + Vector3(0, hgt, 0), Vector3(0.1, 0.32, 0.1), Color(0.78, 0.7, 0.5), Vector3.ZERO])
	add_blobs(self, reeds)
	# 남쪽 안개: 길을 덮은 뽀얀 안개와 막힌 길
	var fog_mat := StandardMaterial3D.new()
	fog_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fog_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog_mat.albedo_color = Color(0.95, 0.96, 1.0, 0.55)
	var fog := []
	for i in 26:
		var p := Vector3(r.randf_range(-9.0, 9.0), r.randf_range(0.6, 2.4), r.randf_range(30.5, 34.5))
		fog.append([p, Vector3(r.randf_range(2.6, 4.2), r.randf_range(1.4, 2.4), r.randf_range(2.0, 3.0)), Color(1, 1, 1)])
	var fmi := add_blobs(self, fog, fog_mat)
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sway_items.append([fmi, fmi.position, 0, 1.3, 0.5])
	add_solid(Vector3(0, 2, 31.0), Vector3(16, 8, 1), Color(0, 0, 0, 0))
	# 길 끝: 걸어 들어가면 그 길 너머 지역으로 (안개 숲길은 닫힘)
	add_exit(EXIT_CH1, 2.0, "ch1", tr("흥부네 마을 가는 길"))
	add_exit(Vector3(0.6, 0, -32.6), 2.0, "ch2", tr("오누이 고갯길 가는 길"))
	add_exit(Vector3(30.0, 0, -26.8), 1.8, "ch3", tr("바닷가 마을 가는 길"))
	add_exit(Vector3(0.0, 0, 30.0), 1.6, "fog", tr("안개 숲길"))
	# 아직 안 열린 길에는 짙은 안개가 끼어 있어요 (이야기를 끝내면 걷혀요)
	var lock_fog := []
	for road in [["ch2", Vector3(0.6, 0, -32.0)], ["ch3", Vector3(29.5, 0, -27.0)]]:
		if road_open(road[0]):
			continue
		for i in 9:
			var fp: Vector3 = road[1] + Vector3(r.randf_range(-3.0, 3.0), r.randf_range(0.6, 2.2), r.randf_range(-2.0, 1.5))
			lock_fog.append([fp, Vector3(r.randf_range(2.0, 3.4), r.randf_range(1.2, 2.0), r.randf_range(1.6, 2.6)), Color(1, 1, 1)])
	if not lock_fog.is_empty():
		var lmi := add_blobs(self, lock_fog, fog_mat)
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sway_items.append([lmi, lmi.position, 0, 2.1, 0.5])

func make_road_sign(pos: Vector3, id: String, text: String, rot_y: float) -> void:
	var sign := make_spot(pos, "gate", id, "", true)
	sign.rotation.y = rot_y
	add_mcyl(sign, dark_wood_mat, 0.07, 0.08, 1.9, Vector3(0, 0.95, 0))
	var board := add_mbox(sign, plank_mat, Vector3(1.7, 0.5, 0.08), Vector3(0, 1.6, 0))
	board.rotation.z = -0.04
	var lab := Label3D.new()
	lab.text = text
	lab.font = font
	lab.font_size = 34
	lab.modulate = Color(0.25, 0.14, 0.08)
	lab.outline_size = 0
	lab.position = Vector3(0, 1.6, 0.05)
	lab.pixel_size = 0.0034
	sign.add_child(lab)
	var names := {"ch1": tr("흥부네 마을 가는 길"), "ch2": tr("오누이 고갯길 가는 길"), "ch3": tr("바닷가 마을 가는 길"), "fog": tr("안개 숲길")}
	add_tag(sign, names.get(id, ""), 2.6)

func make_small_pond() -> void:
	var c := POND_HOME
	flat_ellipse(c, POND_RX, POND_RZ, 0.06, water_material(1, Vector4(c.x, c.z, POND_RX, POND_RZ), Color(0.12, 0.36, 0.52), Color(0.42, 0.68, 0.72)))
	var r := RandomNumberGenerator.new()
	r.seed = 12
	# 물가 돌: 둘레를 빙 두르지 않고 몇 군데에만 무리 지어, 크기와 물에 잠긴 정도도 제각각
	var stones := []
	for cl in [0.35, 1.25, 2.3, 3.55, 4.4, 5.6]:
		var n := r.randi_range(2, 4)
		for k in n:
			var a: float = cl + r.randf_range(-0.22, 0.22)
			if sin(a) > 0.75 and absf(cos(a)) < 0.3:
				continue   # 남쪽 가운데는 뜰채 놀이 자리로 비워요
			var f := r.randf_range(0.9, 1.12)
			var big := r.randf_range(0.35, 0.85)
			stones.append([c + Vector3(cos(a) * POND_RX * f, r.randf_range(-0.04, 0.06), sin(a) * POND_RZ * f), Vector3(big, big * r.randf_range(0.45, 0.7), big * r.randf_range(0.7, 0.95)), stone_color(r), Vector3(r.randf_range(-12, 12), r.randf_range(0, 360), r.randf_range(-12, 12))])
	# 물가에 자란 풀 무더기 (돌이 없는 곳을 채워 둘레 선이 안 보이게)
	var tufts := []
	for k in 30:
		var a := r.randf() * TAU
		if sin(a) > 0.7 and absf(cos(a)) < 0.35:
			continue
		var f := r.randf_range(0.95, 1.15)
		var gp := c + Vector3(cos(a) * POND_RX * f, 0.0, sin(a) * POND_RZ * f)
		tufts.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.2)), gp))
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.use_colors = true
	tmm.mesh = make_tuft_mesh()
	tmm.instance_count = tufts.size()
	for k in tufts.size():
		tmm.set_instance_transform(k, tufts[k])
		tmm.set_instance_color(k, Color(0.4, 0.62, 0.3).lerp(Color(0.58, 0.76, 0.38), r.randf()))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tmm
	tmi.material_override = grass_material()
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tmi)
	add_blobs(self, stones, stone_blob_mat)
	add_solid(c + Vector3(0, 0.5, 0), Vector3(POND_RX * 1.65, 1.0, POND_RZ * 1.55), Color(0, 0, 0, 0))
	house_rects.append(Rect2(c.x - POND_RX - 1.0, c.z - POND_RZ - 1.0, POND_RX * 2.0 + 2.0, POND_RZ * 2.0 + 2.0))
	# 연못 물고기들 (물이 맑아 보여요) 과 뜰채 놀이 자리
	var spot := make_spot(c + Vector3(0, 0, POND_RZ + 1.0), "net", "", tr("연못 뜰채 놀이"), true)
	spot.visible = true
	for i in 6:
		var n := Node3D.new()
		add_child(n)
		pond_fish.append({"node": n, "kind": -1, "pos": c + Vector3(r.randf_range(-3.0, 3.0), 0.04, r.randf_range(-1.0, 1.0)), "to": c, "wait": 0.0, "hold": 0.0, "gone": 0.0})
	refill_pond_fish()

func make_home_border(r: RandomNumberGenerator) -> void:
	var side := HOME_HALF + 2.5
	var t := -side
	while t <= side:
		for edge in 4:
			var p := Vector3.ZERO
			match edge:
				0: p = Vector3(t, 0, -side)
				1: p = Vector3(t, 0, side)
				2: p = Vector3(-side, 0, t)
				3: p = Vector3(side, 0, t)
			p += Vector3(r.randf_range(-1.5, 1.5), 0, r.randf_range(-1.5, 1.5))
			# 길이 나가는 자리는 비워요 (북, 남)
			if (edge == 0 or edge == 1) and absf(p.x) < 4.0:
				continue
			make_tree(p)
			if r.randf() < 0.45:
				make_tree(p + Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)) + p.normalized() * 4.0)
		t += r.randf_range(5.0, 7.0)
	# 안쪽 띄엄띄엄 나무
	for p in [Vector3(-28, 0, 4), Vector3(-26, 0, 22), Vector3(-12, 0, 26), Vector3(24, 0, 24), Vector3(29, 0, 8), Vector3(14, 0, -30), Vector3(-17, 0, -30), Vector3(28, 0, -4)]:
		make_tree(p)

func make_home_decor(r: RandomNumberGenerator) -> void:
	make_flowers(Vector3(-4.5, 0, 9.0), r)
	make_flowers(Vector3(6.5, 0, -3.5), r)
	make_firewood(HOUSE_POS + Vector3(3.4, 0, 0.8))
	make_basket(TREE_POS + Vector3(4.2, 0, 3.4), 0.9, Color(0.95, 0.6, 0.25))
	for p in [Vector3(-8, 0, 3), Vector3(8, 0, 9), Vector3(-24, 0, -4), Vector3(24, 0, 2)]:
		make_rock(p, Vector3(1.2, 0.7, 1.0), r)

func make_home_grass(r: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = make_tuft_mesh()
	var keep_out := house_rects + [Rect2(-6.0, -7.0, 11.0, 9.0)]
	var spots := []
	var tries := 0
	var clump := Vector2.ZERO
	var grass_n := 600 if light_mode else 1100
	while spots.size() < grass_n and tries < grass_n * 4:
		tries += 1
		if tries % 5 == 1 or spots.is_empty():
			clump = Vector2(r.randf_range(-33, 33), r.randf_range(-33, 33))
		var p := clump + Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9))
		var ok := true
		var jag := r.randf_range(-0.7, 0.5)
		for k in keep_out:
			if (k as Rect2).grow(jag).has_point(p):
				ok = false
				break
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
	var wild := []
	var palette := [Color(1.0, 0.8, 0.85), Color(1.0, 0.97, 0.8), Color(0.85, 0.8, 1.0), Color(1.0, 0.9, 0.45), Color(1, 1, 1)]
	for i in 90:
		var p: Vector2 = spots[r.randi() % spots.size()]
		wild.append([Vector3(p.x, 0.13, p.y), Vector3(0.13, 0.1, 0.13), palette[r.randi() % palette.size()]])
	var wmi := add_blobs(self, wild)
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------- 할 일 ----------

func update_quest_text() -> void:
	var t := ""
	if not met_granny:
		t = tr("정자나무 아래 이야기꾼 할머니께 인사하기")
	elif not tales.has("ch1"):
		t = tr("서북쪽 버드나무 길 끝 빛나는 동그라미로 흥부네 마을 가기")
	elif nb_waiting() != "":
		var wid := nb_waiting_id()
		t = tr("%s 이웃 집에 들러 보기 (부탁이 기다려요)") % NB_NAMES[nb_home_of(wid)]
		if nb_night_only(wid) and not home_night:
			t += tr(" · %s는 밤에만 나와요") % NB_NAMES[wid]
	else:
		t = tr("이야기골을 둘러보기. 이야기를 끝낼 때마다 정자나무 등불이 켜져요")
	quest_label.text = tr("할 일: %s\n엽전 %d냥 | 되찾은 이야기 %d/3") % [t, shown_coins, tales_count()]

# ---------- 말 걸기와 살펴보기 ----------

func action_text(t: Dictionary) -> String:
	if t["kind"] == "look":
		return tr("살펴보기")
	if t["kind"] == "door":
		return tr("들어가기") if t["id"] == "in" else tr("나가기")
	if t["kind"] == "net":
		return tr("뜰채로 뜨기")
	if t["kind"] == "room":
		return {"bed": tr("잠자기"), "shelf": tr("이야기 책장 보기"), "chest": tr("살펴보기"), "display": tr("선반 보기")}.get(t["id"], tr("살펴보기"))
	return super.action_text(t)

func on_action() -> void:
	if current_thing.is_empty() or is_busy():
		return
	if current_thing["kind"] == "look":
		sfx("tap")
		look_at_thing(current_thing["id"])
		return
	if current_thing["kind"] == "door":
		sfx("tap")
		if current_thing["id"] == "in":
			enter_room()
		else:
			leave_room()
		return
	if current_thing["kind"] == "room":
		sfx("tap")
		use_room(current_thing["id"])
		return
	if current_thing["kind"] == "net":
		sfx("tap")
		start_net()
		return
	super.on_action()

func talk_to(id: String) -> void:
	if id == "storyteller":
		talk_granny()
	elif id == "moksu":
		talk_moksu()
	elif nb_home_of(id) != "":
		talk_neighbor(id)
	elif id == "haenyeo":
		talk_haenyeo_stall()

func talk_granny() -> void:
	var g := tr("이야기꾼 할머니")
	if not met_granny:
		say([
			[g, tr("어서 오너라. 여기는 이야기골, 잊혀 가던 옛이야기가 돌아와 쉬는 마을이란다.")],
			[g, tr("저 허름한 초가가 이제 네 집이야. 이야기를 하나 되찾을 때마다 이 정자나무에 등불이 켜지고, 빈 집터에 이웃이 이사 온단다.")],
			[g, tr("서북쪽 버드나무 길을 따라가면 흥부네 마을이야. 이 책을 들고 다녀오렴.")],
		], func():
			met_granny = true
			update_moksu()
			update_guide()
			earn(10)
			float_text(tr("이야기 책을 받았어요!"), get_viewport().get_visible_rect().size * Vector2(0.5, 0.4), Color(1.0, 0.85, 0.4))
			update_quest_text()
			save_progress())
		return
	var lines := granny_hints()
	var line: String = lines[granny_hint % lines.size()]
	granny_hint += 1
	say([[g, line]], func(): save_progress())

# 할머니가 들려주는 말: 아직 못 본 이야기와 결말 힌트
func granny_hints() -> Array:
	var out := []
	if not tales.has("ch1"):
		out.append(tr("흥부네 박은 아직 다 안 탔니? 버드나무 길 끝 장승을 지나면 바로란다."))
		out.append(tr("흥부네 마을 사람들은 일손이 늘 모자라. 품을 팔면 엽전도 모인단다."))
	# 끝낸 이야기의 못 본 결말 힌트 (도감 "엔딩" 쪽의 힌트와 같은 말)
	for t in TALE_IDS:
		if not tales.has(t):
			continue
		var seen := endings_seen(t)
		var unseen := []
		for e in ENDINGS.get(t, []):
			if not seen.has(e[0]):
				unseen.append(e)
		if unseen.is_empty():
			continue
		var pick: Array = unseen[granny_hint % unseen.size()]
		out.append(tr("%s 이야기는 끝이 하나가 아니란다. %s (엔딩 %d/%d)") % [TALE_NAMES[t], pick[3], seen.size(), ending_total(t)])
	if tales.has("ch1") and not tales.has("ch2"):
		out.append(tr("흥부 이야기를 끝냈으니 북쪽 돌고개 안개가 걷혔단다. 그 길로 가면 해와 달이 된 오누이 이야기가 있지. 호랑이를 조심하렴."))
	if tales.has("ch2") and not tales.has("ch3"):
		out.append(tr("오누이 고갯길 북쪽 끝에서 바닷가로 내려가면 별주부 이야기가 기다린단다."))
	# 이야기골 이야기 조각 귀띔
	var hf: Array = tale_flags("home")
	if not hf[0] or not hf[2]:
		out.append(tr("이 마을에도 잊힌 이야기 조각이 숨어 있단다. 할미 집 장독대 옆이랑 서쪽 빈 집터를 한번 살펴보렴."))
	if not hf[1] and tales_count() >= 1:
		out.append(tr("등불이 켜지니 정자나무 뒤편에서 뭔가 반짝이더구나. 나무가 처음 심어진 해의 이야기일지도 몰라."))
	if not hf[4] and home_book_done():
		out.append(tr("연못 식구도 마을 풀도 다 만나 보았구나. 그러고 보니 네 집 궤짝 옆 벽 틈에 뭔가 끼어 있던데..."))
	elif not hf[4] and hf[0] and hf[1] and hf[2]:
		out.append(tr("네 집에 살던 사람이 남긴 것이 있을지도 모른단다. 이 마을 연못 물고기와 풀을 다 만나 보면 알게 될 게다."))
	out.append(tr("북쪽 돌고개를 넘으면 오누이 고갯길, 동북쪽 갈대 나루에서 배를 타면 바닷가 마을이란다."))
	out.append(tr("집에 들어가 푹 쉬어 가렴. 책장에는 네가 모은 이야기들이 꽂혀 있지."))
	out.append(tr("이야기를 다 들려주고 나면, 저 빈 집터들도 북적북적해질 게다."))
	return out

func look_at_thing(id: String) -> void:
	if id == "house":
		say([["", tr("지붕은 내려앉고 벽엔 금이 갔다. 그래도 오늘부터 내 집이다.")],
			["", tr("(엽전을 모으고 이야기를 되찾으면 집을 고칠 수 있게 될 거예요. 준비 중)")]], Callable())
	elif id == "tree":
		var n := tales_count()
		if n == 0:
			say([["", tr("큰 정자나무 가지에 꺼진 종이 등 다섯 개가 매달려 있다. 이야기를 되찾으면 하나씩 켜진대요.")]], Callable())
		else:
			say([["", tr("정자나무에 등불 %d개가 환하게 켜져 있다. 되찾은 이야기 하나에 등불 하나.") % n]], Callable())
	elif id.begins_with("lot"):
		var li := int(id.substr(3))
		var tale: String = LOTS[li][1]
		var names := {"ch1": tr("흥부네 식구"), "ch2": tr("오누이"), "ch3": tr("토끼와 자라")}
		if tale == "ch1" and tales.has(tale):
			say([["", tr("흥부네 집. 지붕 위로 박 덩굴이 올라갔다. 흥부네 식구와 쌓은 정: %d") % int(nb_of("ch1")["heart"])]], Callable())
		elif tale == "ch2" and tales.has(tale):
			say([["", tr("오누이네 집. 오빠는 낮에, 누이는 밤에 집 앞에 나와 있대요. 오누이와 쌓은 정: %d") % int(nb_of("ch2")["heart"])]], Callable())
		elif tale == "ch3" and tales.has(tale):
			say([["", tr("토끼·자라네 집. 토끼는 언덕 굴에, 자라는 작은 연못에 산대요. 토끼·자라와 쌓은 정: %d") % int(nb_of("ch3")["heart"])]], Callable())
		elif tale != "" and tales.has(tale):
			say([["", tr("빈 집터. 팻말에 “%s 이사 올 자리”라고 새로 적혀 있다. (이사는 준비 중)") % names[tale]]], Callable())
		else:
			say([["", tr("돌 기단만 남은 빈 집터. 이야기를 되찾으면 누군가 이사 올 자리래요.")]], Callable())

func on_gate() -> void:
	var id: String = current_thing.get("id", "")
	if (id == "ch2" or id == "ch3") and not road_open(id):
		say([["", road_locked_text(id)]], Callable())
		return
	match id:
		"ch1":
			ask("", tr("버드나무 길을 따라 흥부네 마을로 갈까요?\n(이야기골은 저장돼요.)"), [tr("흥부네 마을로 가기"), tr("더 둘러볼래요")], func(i: int):
				if i == 0:
					go_to_chapter("ch1", road_card_text("ch1")))
		"ch2":
			ask("", tr("돌고개를 넘어 오누이 고갯길로 갈까요?\n(이야기골은 저장돼요.)"), [tr("오누이 고갯길로 가기"), tr("더 둘러볼래요")], func(i: int):
				if i == 0:
					try_go("ch2"))
		"ch3":
			ask("", tr("갈대 나루에서 배를 타고 바닷가 마을로 갈까요?\n(이야기골은 저장돼요.)"), [tr("바닷가 마을로 가기"), tr("더 둘러볼래요")], func(i: int):
				if i == 0:
					try_go("ch3"))
		_:
			say([["", tr("아직 이 길은 안개에 덮여 있어요. 언젠가 새 이야기가 열릴 곳이래요.")]], Callable())

# ---------- 내 집 방 안 ----------

func weather_sheltered() -> bool:
	return in_room()

func in_room() -> bool:
	return player != null and player.position.x > ROOM_C.x - 20.0

# ---- 방 안 소품을 곱게 만드는 도구들 ----

# 모서리가 둥근 상자 (요, 이불, 베개, 방석처럼 폭신한 것)
func rounded_box(size: Vector3, r: float, seg: int = 8) -> ArrayMesh:
	# 잘게 나눈 정육면체의 점을 안쪽 상자 + 둥근 껍질로 옮겨요
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size / 2.0
	var inner := (half - Vector3.ONE * r).max(Vector3.ZERO)
	var faces := [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP], [Vector3.UP, Vector3.RIGHT, Vector3.BACK],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD], [Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var grid := []
		for a in seg + 1:
			var row := []
			for b in seg + 1:
				var cube := nrm + u * (2.0 * a / seg - 1.0) + v * (2.0 * b / seg - 1.0)
				var full := cube * half
				var core := full.clamp(-inner, inner)
				var dir := full - core
				var n := dir.normalized() if dir.length() > 0.0001 else nrm
				row.append([core + n * r, n])
			grid.append(row)
		for a in seg:
			for b in seg:
				var q := [grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1]]
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_normal(q[k][1])
					st.add_vertex(q[k][0])
	return st.commit()

func add_round(parent: Node3D, mat: Material, size: Vector3, r: float, pos: Vector3, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rounded_box(size, r)
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi

# 장판: 누런 기름종이를 이어 붙인 바닥 (이음매가 살짝 짙어요)
func jangpan_tex() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var base := Color(0.88, 0.68, 0.36)
	for y in n:
		for x in n:
			var c := base.darkened(r.randf_range(0.0, 0.05))
			# 종이결: 가로로 은은한 줄
			c = c.lightened(0.04 * sin(y * 0.7 + sin(x * 0.05) * 2.0))
			if x % 64 < 2 or y % 64 < 2:
				c = c.darkened(0.22)
			elif x % 64 < 4 or y % 64 < 4:
				c = c.darkened(0.08)
			img.set_pixel(x, y, c)
	return tex_from(img)

# 조각보: 알록달록한 천 조각을 이어 붙인 이불 무늬
func jogakbo_tex() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	img.fill(Color(0.97, 0.94, 0.86))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var cols := [Color(0.85, 0.36, 0.4), Color(0.96, 0.78, 0.4), Color(0.45, 0.62, 0.82), Color(0.55, 0.75, 0.55), Color(0.9, 0.6, 0.7), Color(0.98, 0.92, 0.8), Color(0.62, 0.48, 0.75)]
	var rects := [Rect2i(0, 0, n, n)]
	for k in 40:
		var idx := r.randi() % rects.size()
		var rc: Rect2i = rects[idx]
		if rc.size.x < 40 and rc.size.y < 40:
			continue
		rects.remove_at(idx)
		if rc.size.x > rc.size.y:
			var cut := r.randi_range(rc.size.x / 3, rc.size.x * 2 / 3)
			rects.append(Rect2i(rc.position, Vector2i(cut, rc.size.y)))
			rects.append(Rect2i(rc.position + Vector2i(cut, 0), Vector2i(rc.size.x - cut, rc.size.y)))
		else:
			var cut2 := r.randi_range(rc.size.y / 3, rc.size.y * 2 / 3)
			rects.append(Rect2i(rc.position, Vector2i(rc.size.x, cut2)))
			rects.append(Rect2i(rc.position + Vector2i(0, cut2), Vector2i(rc.size.x, rc.size.y - cut2)))
	for rc in rects:
		var c: Color = cols[r.randi() % cols.size()]
		img.fill_rect(Rect2i(rc.position + Vector2i(2, 2), rc.size - Vector2i(4, 4)), c)
	return tex_from(img)

# 병풍 그림: 하늘, 먼 산, 소나무, 꽃
func screen_tex() -> ImageTexture:
	var w := 128
	var h := 256
	var img := Image.create(w, h, true, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var t := float(y) / h
			var c := Color(0.96, 0.92, 0.82).lerp(Color(0.92, 0.86, 0.72), t)
			# 먼 산 두 겹
			var m1 := 0.45 + 0.08 * sin(x * 0.06) + 0.05 * sin(x * 0.17 + 1.0)
			var m2 := 0.6 + 0.06 * sin(x * 0.09 + 2.0) + 0.04 * sin(x * 0.23)
			if t > m1:
				c = c.lerp(Color(0.62, 0.7, 0.66), 0.55)
			if t > m2:
				c = c.lerp(Color(0.4, 0.55, 0.42), 0.6)
			# 물결 아래
			if t > 0.85:
				c = c.lerp(Color(0.5, 0.66, 0.78), 0.5 + 0.1 * sin(x * 0.4 + y * 0.8))
			img.set_pixel(x, y, c)
	# 붉은 해
	for y in 30:
		for x in 30:
			if Vector2(x - 15, y - 15).length() < 12:
				img.set_pixel(85 + x, 40 + y, Color(0.86, 0.32, 0.28))
	return tex_from(img)

# 방을 지은 노드와 자리를 기억해 두었다가, 집을 고치면 고운 방으로 다시 지어요
var room_nodes: Array = []
var room_things: Array = []
func build_room() -> void:
	var c0 := get_child_count()
	var t0 := things.size()
	room_walls.clear()
	make_room()
	room_nodes = get_children().slice(c0)
	room_things = things.slice(t0)

func rebuild_room() -> void:
	for n in room_nodes:
		if is_instance_valid(n):
			n.queue_free()
	var keep := []
	for t in things:
		if not room_things.has(t):
			keep.append(t)
	things = keep
	build_room()

func make_room() -> void:
	var w := ROOM_SIZE.x
	var h := ROOM_SIZE.y
	var d := ROOM_SIZE.z
	# 방 밖은 어둑한 흙마당
	var outside := add_solid(ROOM_C + Vector3(0, -0.5, 0), Vector3(40, 1, 40), Color(0.22, 0.18, 0.14))
	(outside.get_parent().get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shabby := house_stage <= 1
	if shabby:
		# 맨흙 바닥 (군데군데 패이고 얼룩진)
		add_mbox(self, make_tex_material(Color(0.6, 0.48, 0.36), make_noise_tex(Color(0.7, 0.6, 0.5), Color(1, 0.95, 0.85), 0.06, 41), 0.6), Vector3(w, 0.06, d), ROOM_C + Vector3(0, 0.03, 0))
	else:
		# 장판 바닥 (반들반들)
		var floor_mat := make_tex_material(Color.WHITE, jangpan_tex(), 0.36, 0.5)
		floor_mat.roughness = 0.45
		add_mbox(self, floor_mat, Vector3(w, 0.06, d), ROOM_C + Vector3(0, 0.03, 0))
	var wall_mat := plaster_mat(Color(0.93, 0.89, 0.8) if not shabby else Color(0.7, 0.6, 0.48))
	for wd in [[Vector3(0, h / 2.0, -d / 2.0), Vector3(w + 0.3, h, 0.15), Vector3(0, 0, -1)],
			[Vector3(0, h / 2.0, d / 2.0), Vector3(w + 0.3, h, 0.15), Vector3(0, 0, 1)],
			[Vector3(-w / 2.0, h / 2.0, 0), Vector3(0.15, h, d), Vector3(-1, 0, 0)],
			[Vector3(w / 2.0, h / 2.0, 0), Vector3(0.15, h, d), Vector3(1, 0, 0)]]:
		var col := add_solid(ROOM_C + wd[0], wd[1], Color(0.86, 0.8, 0.68))
		var holder := col.get_parent() as Node3D
		var mi := holder.get_child(0) as MeshInstance3D
		mi.material_override = wall_mat
		var out_dir: Vector3 = wd[2]
		var along := Vector3(absf(out_dir.z), 0, absf(out_dir.x))
		var length: float = w if out_dir.x == 0.0 else d
		var inset := -out_dir * 0.09
		# 걸레받이, 머름(허리 높이 띠), 인방(위쪽 들보)
		for band in ([[0.09, 0.18, 0.05], [0.85, 0.07, 0.04], [h - 0.12, 0.2, 0.08]] if not shabby else [[h - 0.12, 0.16, 0.07]]):
			var size := along * length + Vector3.UP * float(band[1]) + Vector3(absf(out_dir.x), 0, absf(out_dir.z)) * float(band[2])
			add_mbox(holder, dark_wood_mat, size, inset + Vector3(0, float(band[0]) - h / 2.0, 0))
		# 기둥 (둥근 나무 기둥)
		for t in [-0.5, -0.17, 0.17, 0.5]:
			if out_dir.z != 0.0 and absf(t) < 0.3 and out_dir.z > 0.0:
				continue   # 문 자리
			var post := add_mcyl(holder, wood_mat if not shabby else dark_wood_mat, 0.085 if not shabby else 0.065, 0.095 if not shabby else 0.08, h, inset + along * length * t)
			(post.mesh as CylinderMesh).radial_segments = 20
			if shabby:
				# 비뚤어진 기둥
				post.rotation = Vector3(0.03 * t * 4.0, 0, -0.025 * t * 3.0)
		room_walls.append([holder, out_dir])
	if house_stage <= 1:
		make_room_shabby(w, h, d)
	else:
		make_room_nice(w, h, d)
	if house_stage >= 3:
		make_room_wide(w, h, d)
	if house_stage >= 4:
		make_room_giwa(w, h, d)
	# 문 (남쪽 벽 가운데, 안쪽에서 나가기)
	add_door(room_walls[1][0], Vector3(0, 0.95 - h / 2.0, -0.09), 1.0, 1.9)
	make_spot(ROOM_C + Vector3(0, 0, d / 2.0 - 0.7), "door", "out", "", true)
	var lamp := OmniLight3D.new()
	lamp.position = ROOM_C + Vector3(0.9, 1.4, -1.9)
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 1.0 if house_stage > 1 else 0.45
	lamp.omni_range = 7.0
	add_child(lamp)
	var fill := OmniLight3D.new()
	fill.position = ROOM_C + Vector3(-0.5, 2.6, 0.8)
	fill.light_color = Color(1.0, 0.92, 0.8)
	fill.light_energy = 0.5 if house_stage > 1 else 0.3
	fill.omni_range = 7.0
	add_child(fill)

func make_room_nice(w: float, h: float, d: float) -> void:
	# 창문 (북쪽, 서쪽): 한지 바른 문살
	add_lattice(room_walls[0][0], Vector3(1.6, 1.55 - h / 2.0, 0.1), 1.2, 0.9, 0.0)
	add_lattice(room_walls[2][0], Vector3(0.1, 1.55 - h / 2.0, 1.4), 0.9, 0.8, PI / 2.0)
	# 병풍 (서쪽 벽 앞, 여섯 폭이 지그재그로 접혀요)
	var paint := make_tex_material(Color.WHITE, screen_tex(), 0.9)
	paint.uv1_triplanar = false
	paint.uv1_world_triplanar = false
	for k in 6:
		var panel := Node3D.new()
		var zz := -2.25 + k * 0.42
		panel.position = ROOM_C + Vector3(-w / 2.0 + 0.32 + (0.06 if k % 2 == 0 else -0.06), 0, zz)
		panel.rotation.y = PI / 2.0 + (0.28 if k % 2 == 0 else -0.28)
		add_child(panel)
		var pm := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.38, 1.25)
		pm.mesh = qm
		pm.material_override = paint
		pm.position = Vector3(0, 0.82, 0.016)
		panel.add_child(pm)
		var back := pm.duplicate() as MeshInstance3D
		back.rotation.y = PI
		back.position.z = -0.016
		panel.add_child(back)
		for fr in [[Vector3(0, 1.47, 0), Vector3(0.44, 0.05, 0.04)], [Vector3(0, 0.17, 0), Vector3(0.44, 0.05, 0.04)], [Vector3(-0.2, 0.82, 0), Vector3(0.04, 1.36, 0.04)], [Vector3(0.2, 0.82, 0), Vector3(0.04, 1.36, 0.04)]]:
			add_mbox(panel, dark_wood_mat, fr[1], fr[0])
		add_mbox(panel, dark_wood_mat, Vector3(0.05, 0.14, 0.05), Vector3(-0.19, 0.07, 0))
	# 이부자리: 요, 조각보 이불, 베개
	var bed := make_spot(ROOM_C + Vector3(-1.9, 0, -0.6), "room", "bed", "", true)
	var cloth := func(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		return m
	add_round(bed, cloth.call(Color(0.96, 0.95, 0.9)), Vector3(1.25, 0.16, 2.1), 0.07, Vector3(0, 0.1, 0))
	var quilt_mat := make_tex_material(Color.WHITE, jogakbo_tex(), 0.8)
	quilt_mat.roughness = 0.9
	add_round(bed, quilt_mat, Vector3(1.3, 0.16, 1.45), 0.07, Vector3(0, 0.24, 0.3))
	# 접힌 이불 끝자락
	add_round(bed, quilt_mat, Vector3(1.3, 0.1, 0.32), 0.05, Vector3(0, 0.36, -0.3))
	add_round(bed, cloth.call(Color(0.42, 0.58, 0.8)), Vector3(0.62, 0.16, 0.3), 0.07, Vector3(0, 0.26, -0.78))
	for sx in [-0.31, 0.31]:
		var cap := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.075
		cy.bottom_radius = 0.075
		cy.height = 0.02
		cy.radial_segments = 20
		cap.mesh = cy
		cap.material_override = cloth.call(Color(0.9, 0.35, 0.35))
		cap.rotation.z = PI / 2.0
		cap.position = Vector3(sx, 0.26, -0.78)
		bed.add_child(cap)
	# 이야기 책장 (북동쪽): 옆판, 뒤판, 선반 넷
	var shelf := make_spot(ROOM_C + Vector3(2.5, 0, -2.2), "room", "shelf", "", true)
	for sx2 in [-0.72, 0.72]:
		add_mbox(shelf, dark_wood_mat, Vector3(0.06, 1.8, 0.42), Vector3(sx2, 0.9, 0))
	add_mbox(shelf, wood_mat, Vector3(1.44, 1.8, 0.03), Vector3(0, 0.9, -0.2))
	for row in 4:
		add_mbox(shelf, dark_wood_mat, Vector3(1.5, 0.05, 0.44), Vector3(0, 0.08 + row * 0.55, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var book_cols := [Color(0.62, 0.22, 0.2), Color(0.22, 0.36, 0.58), Color(0.82, 0.66, 0.28), Color(0.28, 0.5, 0.32), Color(0.88, 0.85, 0.76), Color(0.45, 0.3, 0.5)]
	for row in 3:
		var x := -0.66
		while x < 0.6:
			var bw := r.randf_range(0.06, 0.11)
			var bh := r.randf_range(0.32, 0.44)
			var c: Color = book_cols[r.randi() % book_cols.size()]
			var bk := add_round(shelf, cloth.call(c), Vector3(bw, bh, 0.3), 0.012, Vector3(x + bw / 2.0, 0.105 + row * 0.55 + bh / 2.0, 0.0))
			bk.rotation.z = r.randf_range(-0.04, 0.04)
			# 책등 띠
			add_mbox(bk, cloth.call(c.lightened(0.45)), Vector3(bw + 0.004, 0.02, 0.302), Vector3(0, bh * 0.3, 0))
			x += bw + 0.008
			if r.randf() < 0.12:
				x += 0.12
	# 맨 위: 두루마리와 작은 항아리
	for k2 in 3:
		var sc := add_mcyl(shelf, cloth.call(Color(0.95, 0.9, 0.78)), 0.04, 0.04, 0.5, Vector3(-0.3 + k2 * 0.02, 1.8 + k2 * 0.08, 0.0))
		sc.rotation.z = PI / 2.0
	var vase := MeshInstance3D.new()
	var vs := SphereMesh.new()
	vs.radius = 0.12
	vs.height = 0.26
	vase.mesh = vs
	vase.material_override = glossy_mat(Color(0.35, 0.55, 0.62))
	vase.position = Vector3(0.4, 1.78 + 0.13, 0)
	shelf.add_child(vase)
	# 반닫이: 나무 궤에 놋쇠 장식
	var chest := make_spot(ROOM_C + Vector3(0.6, 0, -2.25), "room", "chest", "", true)
	add_round(chest, wood_mat, Vector3(1.2, 0.62, 0.5), 0.02, Vector3(0, 0.39, 0))
	add_round(chest, dark_wood_mat, Vector3(1.26, 0.05, 0.54), 0.02, Vector3(0, 0.72, 0))
	for lx2 in [-0.55, 0.55]:
		add_mbox(chest, dark_wood_mat, Vector3(0.08, 0.1, 0.48), Vector3(lx2, 0.05, 0))
	var brass := glossy_mat(Color(0.86, 0.68, 0.3))
	brass.metallic = 0.6
	brass.roughness = 0.3
	for bx in [-0.42, 0.42]:
		for by in [0.2, 0.58]:
			var disc := add_mcyl(chest, brass, 0.06, 0.06, 0.015, Vector3(bx, by, 0.255))
			disc.rotation.x = PI / 2.0
			(disc.mesh as CylinderMesh).radial_segments = 20
	# 가운데 자물쇠 장식 (나비 모양 둘)
	for wing in [-1.0, 1.0]:
		var bw2 := add_mcyl(chest, brass, 0.08, 0.08, 0.015, Vector3(wing * 0.07, 0.48, 0.258))
		bw2.rotation.x = PI / 2.0
		bw2.scale = Vector3(1.0, 1.0, 0.7)
	add_mbox(chest, brass, Vector3(0.05, 0.16, 0.03), Vector3(0, 0.42, 0.27))
	# 호롱불 (반닫이 위, 등잔대)
	var lamp_stand := Node3D.new()
	lamp_stand.position = Vector3(0.38, 0.745, 0)
	chest.add_child(lamp_stand)
	add_mcyl(lamp_stand, dark_wood_mat, 0.07, 0.09, 0.03, Vector3(0, 0.015, 0))
	add_mcyl(lamp_stand, dark_wood_mat, 0.015, 0.02, 0.34, Vector3(0, 0.19, 0))
	add_mcyl(lamp_stand, glossy_mat(Color(0.9, 0.88, 0.82)), 0.06, 0.035, 0.05, Vector3(0, 0.38, 0))
	var flame := MeshInstance3D.new()
	var fsm := SphereMesh.new()
	fsm.radius = 0.025
	fsm.height = 0.08
	flame.mesh = fsm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.75, 0.3)
	flame.material_override = fm
	flame.position = Vector3(0, 0.44, 0)
	lamp_stand.add_child(flame)
	sway_items.append([flame, flame.position, 0, 2.0, 0.15])
	# 소반과 방석
	var table := Node3D.new()
	table.position = ROOM_C + Vector3(1.1, 0, 0.5)
	add_child(table)
	var top := add_mcyl(table, wood_mat, 0.5, 0.48, 0.05, Vector3(0, 0.36, 0))
	(top.mesh as CylinderMesh).radial_segments = 40
	var rim := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.47
	tor.outer_radius = 0.52
	tor.rings = 40
	tor.ring_segments = 8
	rim.mesh = tor
	rim.material_override = dark_wood_mat
	rim.position = Vector3(0, 0.39, 0)
	table.add_child(rim)
	for k3 in 4:
		var a := k3 * TAU / 4.0 + PI / 4.0
		add_beam(table, dark_wood_mat, Vector3(cos(a) * 0.32, 0.34, sin(a) * 0.32), Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4), 0.05, 0.05)
	var bowl := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.11
	bsm.height = 0.12
	bsm.is_hemisphere = true
	bowl.mesh = bsm
	bowl.material_override = glossy_mat(Color(0.95, 0.94, 0.9))
	bowl.rotation.x = PI
	bowl.position = Vector3(-0.1, 0.5, 0.0)
	table.add_child(bowl)
	add_blobs(table, [[Vector3(-0.1, 0.45, 0.0), Vector3(0.17, 0.05, 0.17), Color(0.98, 0.98, 0.95)]])
	add_mcyl(table, brass, 0.006, 0.006, 0.26, Vector3(0.15, 0.4, 0.1)).rotation.z = PI / 2.0
	add_round(self, cloth.call(Color(0.6, 0.28, 0.42)), Vector3(0.62, 0.1, 0.62), 0.05, ROOM_C + Vector3(0.15, 0.06, 0.95))
	# 횃대 (남쪽 벽 쪽 옷걸이 막대)에 걸린 저고리
	var rack := Node3D.new()
	rack.position = ROOM_C + Vector3(w / 2.0 - 0.3, 0, 0.9)
	rack.rotation.y = PI / 2.0
	add_child(rack)
	var pole := add_mcyl(rack, dark_wood_mat, 0.025, 0.025, 1.4, Vector3(0, 1.9, 0))
	pole.rotation.z = PI / 2.0
	for ex in [-0.68, 0.68]:
		add_beam(rack, make_color(Color(0.6, 0.5, 0.36)), Vector3(ex, 1.9, 0), Vector3(ex, h, 0), 0.015, 0.015)
	add_round(rack, cloth.call(Color(0.35, 0.55, 0.7)), Vector3(0.7, 0.55, 0.05), 0.02, Vector3(-0.25, 1.62, 0))
	add_round(rack, cloth.call(Color(0.9, 0.86, 0.75)), Vector3(0.5, 0.7, 0.05), 0.02, Vector3(0.35, 1.53, 0.02))

# ---------- 넓은 초가 방 (3단계): 건넌방 미닫이와 모은 것을 올려 두는 선반 ----------
# 선반 위: 도감 마을 칸을 다 채우면 물고기는 어탁 액자, 약초는 말리는 채반, 이야기 조각 묶음은 두루마리
const SHELF_FISH := ["ch1_pond", "ch1_creek", "ch2_pool", "ch3_rock", "home_pond"]
const SHELF_HERB := ["ch1", "ch2", "ch3", "home"]
const SHELF_TALE := ["ch1", "ch2", "ch3", "home"]
const SHELF_C := Vector3(-2.2, 0, -2.5)    # 방 북쪽 벽 왼편 기둥 사이 (ROOM_C 기준)

func shelf_has(kind: String, place: String) -> bool:
	match kind:
		"fish":
			return fish_reward if place == "ch1_pond" else book_rewards.has("fish_" + place)
		"herb":
			return herb_reward if place == "ch1" else book_rewards.has("herb_" + place)
		_:
			if place == "ch1":
				return tale_count("ch1") >= tale_list("ch1").size()
			return book_rewards.has("tale_" + place)

func shelf_count(kind: String) -> int:
	var n := 0
	for pl in {"fish": SHELF_FISH, "herb": SHELF_HERB, "tale": SHELF_TALE}[kind]:
		if shelf_has(kind, pl):
			n += 1
	return n

# 그 자리에서 가장 큰 물고기 / 첫 약초
func shelf_fish_kind(place: String) -> int:
	var best := -1
	for i in FISH.size():
		if FISH[i]["place"] == place and (best < 0 or float(FISH[i]["len"]) > float(FISH[best]["len"])):
			best = i
	return maxi(best, 0)

func shelf_herb_kind(place: String) -> int:
	for i in HERBS.size():
		if HERBS[i]["place"] == place:
			return i
	return 0

var shelf_root: Node3D
func make_room_wide(w: float, h: float, d: float) -> void:
	# 동쪽 벽: 옆채 건넌방으로 가는 미닫이 (문살 두 짝, 문틀)
	var east: Node3D = room_walls[3][0]
	# (동쪽 벽 기둥 사이 가운데, 횃대 옆)
	var dz0 := -0.12
	for dz in [-0.2, 0.2]:
		add_lattice(east, Vector3(-0.1, 1.0 - h / 2.0, dz0 + dz), 0.38, 1.8, -PI / 2.0)
	add_mbox(east, dark_wood_mat, Vector3(0.06, 0.08, 0.9), Vector3(-0.11, 1.94 - h / 2.0, dz0))
	for dz2 in [-0.43, 0.43]:
		add_mbox(east, dark_wood_mat, Vector3(0.06, 1.9, 0.06), Vector3(-0.11, 0.97 - h / 2.0, dz0 + dz2))
	# 선반: 벽에 단 긴 널판 두 단과 까치발
	var spot := make_spot(ROOM_C + SHELF_C, "room", "display", "", true)
	shelf_root = spot
	for y in [0.95, 1.45]:
		add_mbox(spot, wood_mat, Vector3(1.7, 0.05, 0.34), Vector3(0, y, 0))
		for bx in [-0.68, 0.68]:
			var br := add_mbox(spot, dark_wood_mat, Vector3(0.05, 0.26, 0.05), Vector3(bx, y - 0.12, -0.05))
			br.rotation.x = -0.6
	refresh_shelf()

# 기와집 방 (2026-12-04): 동남쪽 구석 받침 위 하얀 달항아리, 남쪽 벽 문 옆에 매화 족자
func make_room_giwa(_w: float, h: float, d: float) -> void:
	var stand := Node3D.new()
	stand.position = ROOM_C + Vector3(2.75, 0, d / 2.0 - 0.55)
	add_child(stand)
	add_mbox(stand, dark_wood_mat, Vector3(0.6, 0.06, 0.5), Vector3(0, 0.24, 0))
	for lx in [-0.24, 0.24]:
		for lz in [-0.18, 0.18]:
			add_mbox(stand, dark_wood_mat, Vector3(0.05, 0.22, 0.05), Vector3(lx, 0.11, lz))
	var st := MeshKit.begin()
	var prof := [[0.0, 0.09], [0.02, 0.13], [0.1, 0.2], [0.2, 0.24], [0.28, 0.25], [0.37, 0.22], [0.46, 0.15], [0.51, 0.11], [0.53, 0.1], [0.56, 0.11]]
	var rings := []
	for pf in prof:
		rings.append([Vector3(0, float(pf[0]), 0), float(pf[1]), float(pf[1])])
	kit_loft(st, rings, Vector3.RIGHT, Vector3.BACK, 22, func(t: float, a: float) -> Color:
		return Color(0.95, 0.94, 0.9).lerp(Color(0.86, 0.87, 0.88), 0.5 + 0.5 * sin(a * 2.0 + t * 3.0)) if t < 0.9 else Color(0.88, 0.88, 0.86))
	var jar := kit_instance(stand, MeshKit.finish(st), Vector3(0, 0.27, 0))
	jar.rotation.y = 0.4
	# 매화 족자: 한지 바탕, 위아래 나무 축, 먹 가지와 붉은 꽃, 낙관
	var sc := Node3D.new()
	sc.position = ROOM_C + Vector3(-1.75, 1.55, d / 2.0 - 0.1)
	add_child(sc)
	add_mbox(sc, make_color(Color(0.55, 0.42, 0.3)), Vector3(0.5, 1.1, 0.015), Vector3.ZERO)
	add_mbox(sc, make_color(Color(0.95, 0.92, 0.84)), Vector3(0.4, 0.92, 0.02), Vector3(0, 0, -0.004))
	for ey in [-0.57, 0.57]:
		var rod := add_mcyl(sc, dark_wood_mat, 0.02, 0.02, 0.58, Vector3(0, ey, 0))
		rod.rotation.z = PI / 2.0
	var ink := make_color(Color(0.16, 0.14, 0.14))
	var br := [[Vector3(-0.12, -0.35, -0.02), Vector3(0.02, 0.0, -0.02)], [Vector3(0.02, 0.0, -0.02), Vector3(0.12, 0.25, -0.02)], [Vector3(0.02, 0.0, -0.02), Vector3(-0.08, 0.2, -0.02)], [Vector3(0.12, 0.25, -0.02), Vector3(0.1, 0.38, -0.02)]]
	for b in br:
		add_beam(sc, ink, b[0], b[1], 0.018, 0.012)
	var plum := make_color(Color(0.86, 0.32, 0.36))
	for fp in [Vector3(-0.06, 0.07, -0.025), Vector3(0.08, 0.17, -0.025), Vector3(-0.08, 0.21, -0.025), Vector3(0.13, 0.31, -0.025), Vector3(0.05, 0.27, -0.025), Vector3(-0.03, -0.1, -0.025)]:
		var fl := add_mcyl(sc, plum, 0.025, 0.025, 0.01, fp)
		fl.rotation.x = PI / 2.0
	add_mbox(sc, make_color(Color(0.78, 0.2, 0.16)), Vector3(0.035, 0.035, 0.01), Vector3(-0.13, -0.38, -0.025))

func refresh_shelf() -> void:
	if shelf_root == null or not is_instance_valid(shelf_root):
		return
	for ch in shelf_root.get_children():
		if ch.has_meta("shelf_item"):
			ch.queue_free()
	var ink := make_color(Color(0.16, 0.15, 0.16))
	var paper := make_color(Color(0.95, 0.92, 0.84))
	# 어탁 액자: 위 벽에 나란히 (한지에 먹으로 찍은 물고기, 검은 나무 테)
	for i in SHELF_FISH.size():
		var pl: String = SHELF_FISH[i]
		if not shelf_has("fish", pl):
			continue
		var fr := Node3D.new()
		fr.set_meta("shelf_item", true)
		fr.position = Vector3(-0.68 + i * 0.34, 2.0 + (0.05 if i % 2 == 0 else -0.03), -0.12)
		shelf_root.add_child(fr)
		add_mbox(fr, paper, Vector3(0.28, 0.22, 0.02), Vector3.ZERO)
		for bd in [[Vector3(0, 0.12, 0.01), Vector3(0.32, 0.03, 0.03)], [Vector3(0, -0.12, 0.01), Vector3(0.32, 0.03, 0.03)], [Vector3(-0.145, 0, 0.01), Vector3(0.03, 0.22, 0.03)], [Vector3(0.145, 0, 0.01), Vector3(0.03, 0.22, 0.03)]]:
			add_mbox(fr, dark_wood_mat, bd[1], bd[0])
		var fish := MeshInstance3D.new()
		fish.mesh = fish_mesh(shelf_fish_kind(pl))
		fish.material_override = ink
		var fl := float(FISH[shelf_fish_kind(pl)]["len"])
		fish.scale = Vector3(1.0, 1.0, 0.08) * (0.22 / maxf(fl, 0.6))
		fish.position = Vector3(0, 0, 0.015)
		fr.add_child(fish)
		# 붉은 낙관
		add_mbox(fr, make_color(Color(0.78, 0.2, 0.16)), Vector3(0.025, 0.025, 0.01), Vector3(0.1, -0.07, 0.015))
	# 약초 채반: 윗단에 기대 세운 둥근 대오리 채반, 위에 말린 약초
	for i in SHELF_HERB.size():
		var pl2: String = SHELF_HERB[i]
		if not shelf_has("herb", pl2):
			continue
		var sv := Node3D.new()
		sv.set_meta("shelf_item", true)
		sv.position = Vector3(-0.6 + i * 0.4, 1.47 + 0.17, -0.06)
		sv.rotation.x = -0.25
		shelf_root.add_child(sv)
		var disc := add_mcyl(sv, make_color(Color(0.82, 0.68, 0.42)), 0.17, 0.17, 0.015, Vector3.ZERO)
		disc.rotation.x = PI / 2.0
		var rim := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.16
		tor.outer_radius = 0.19
		tor.rings = 24
		tor.ring_segments = 6
		rim.mesh = tor
		rim.material_override = make_color(Color(0.66, 0.5, 0.3))
		rim.rotation.x = PI / 2.0
		sv.add_child(rim)
		for k in 3:
			var hb := kit_instance(sv, herb_mesh(shelf_herb_kind(pl2)), Vector3(-0.06 + k * 0.06, -0.05 + (k % 2) * 0.05, 0.02))
			hb.rotation = Vector3(PI / 2.0, 0, 0.6 * (k - 1))
			hb.scale = Vector3.ONE * 0.3
	# 이야기 두루마리: 아랫단에 이야기마다 하나 (묶은 끈 색이 이야기마다 달라요)
	var ribbon := [Color(0.86, 0.66, 0.2), Color(0.85, 0.3, 0.25), Color(0.25, 0.5, 0.75), Color(0.35, 0.62, 0.32)]
	for i in SHELF_TALE.size():
		var pl3: String = SHELF_TALE[i]
		if not shelf_has("tale", pl3):
			continue
		var sc := Node3D.new()
		sc.set_meta("shelf_item", true)
		sc.position = Vector3(-0.6 + i * 0.4, 0.95 + 0.06, 0.02)
		shelf_root.add_child(sc)
		var roll := add_mcyl(sc, paper, 0.05, 0.05, 0.3, Vector3.ZERO)
		roll.rotation.z = PI / 2.0
		for ex in [-0.16, 0.16]:
			var knob := add_mcyl(sc, dark_wood_mat, 0.03, 0.03, 0.05, Vector3(ex, 0, 0))
			knob.rotation.z = PI / 2.0
		var band := add_mcyl(sc, make_color(ribbon[i]), 0.054, 0.054, 0.04, Vector3.ZERO)
		band.rotation.z = PI / 2.0

func shelf_text() -> String:
	return tr("선반 위: 어탁 액자 %d/%d, 약초 채반 %d/%d, 이야기 두루마리 %d/%d") % [shelf_count("fish"), SHELF_FISH.size(), shelf_count("herb"), SHELF_HERB.size(), shelf_count("tale"), SHELF_TALE.size()]

# 허름한 초가 방: 맨흙 바닥, 금 가고 구멍 난 흙벽, 찢어진 창호지, 해진 거적, 목침, 부서진 궤짝, 비 새는 자리
# 집을 고치면(house_stage 2 이상) make_room_nice 의 고운 방으로 바뀌어요
func make_room_shabby(w: float, h: float, d: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 17
	var cloth := func(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		return m
	var crack_mat := make_color(Color(0.22, 0.17, 0.12))
	# 벽: 흙을 덕지덕지 메운 자국, 금, 뚫린 구멍
	for wi in 4:
		var holder: Node3D = room_walls[wi][0]
		var out_dir: Vector3 = room_walls[wi][1]
		var along := Vector3(absf(out_dir.z), 0, absf(out_dir.x))
		var length: float = w if out_dir.x == 0.0 else d
		var face := -out_dir * 0.08
		var patches := []
		for k in 4:
			var t := r.randf_range(-0.42, 0.42)
			var y := r.randf_range(0.4, h - 0.6)
			var sz := Vector3(r.randf_range(0.3, 0.6), r.randf_range(0.2, 0.45), 0.05)
			var size := along * sz.x + Vector3.UP * sz.y + Vector3(absf(out_dir.x), 0, absf(out_dir.z)) * 0.025
			patches.append([face + along * length * t + Vector3(0, y - h / 2.0, 0), size, Color(0.5, 0.4, 0.3).lerp(Color(0.62, 0.52, 0.4), r.randf())])
		add_blobs(holder, patches)
		# 지그재그 금
		for k2 in 2:
			var at := face * 1.05 + along * length * r.randf_range(-0.4, 0.4) + Vector3(0, r.randf_range(0.6, 1.4), 0)
			for seg in 4:
				var to := at + Vector3(0, r.randf_range(0.15, 0.28), 0) + along * r.randf_range(-0.1, 0.1)
				add_beam(holder, crack_mat, at, to, 0.015, 0.015)
				at = to
	# 동쪽 벽에 뚫린 구멍 (밖이 보여요) + 쥐구멍
	add_blobs(room_walls[3][0], [[Vector3(-0.09, 0.4, -1.4), Vector3(0.05, 0.35, 0.45), Color(0.12, 0.1, 0.08)], [Vector3(-0.09, -h / 2.0 + 0.1, 0.6), Vector3(0.05, 0.12, 0.18), Color(0.08, 0.06, 0.05)]])
	# 창: 찢어진 창호지 문살
	add_lattice(room_walls[0][0], Vector3(1.6, 1.55 - h / 2.0, 0.1), 1.2, 0.9, 0.0)
	add_blobs(room_walls[0][0], [[Vector3(1.4, 1.65 - h / 2.0, 0.13), Vector3(0.22, 0.2, 0.02), Color(0.15, 0.12, 0.1)], [Vector3(1.9, 1.35 - h / 2.0, 0.13), Vector3(0.16, 0.14, 0.02), Color(0.15, 0.12, 0.1)],
		[Vector3(1.75, 1.8 - h / 2.0, 0.14), Vector3(0.2, 0.16, 0.02), Color(0.74, 0.66, 0.5)]])
	# 멍석 한 장 (끝이 해졌어요)
	add_round(self, basket_mat, Vector3(2.2, 0.03, 1.6), 0.015, ROOM_C + Vector3(-0.6, 0.075, 0.3), 0.08)
	# 거적 이부자리와 목침
	var bed := make_spot(ROOM_C + Vector3(-2.3, 0, -0.9), "room", "bed", "", true)
	add_round(bed, cloth.call(Color(0.56, 0.5, 0.42)), Vector3(1.0, 0.05, 1.9), 0.025, Vector3(0, 0.085, 0), 0.05)
	add_round(bed, cloth.call(Color(0.48, 0.44, 0.4)), Vector3(0.9, 0.06, 1.0), 0.03, Vector3(0.05, 0.13, 0.35), -0.08)
	# 기운 자국 (덧댄 천)
	add_round(bed, cloth.call(Color(0.62, 0.42, 0.34)), Vector3(0.22, 0.01, 0.2), 0.005, Vector3(0.2, 0.165, 0.5), 0.3)
	add_round(bed, cloth.call(Color(0.4, 0.46, 0.5)), Vector3(0.18, 0.01, 0.16), 0.005, Vector3(-0.2, 0.165, 0.2), -0.2)
	add_round(bed, dark_wood_mat, Vector3(0.36, 0.12, 0.14), 0.02, Vector3(0, 0.17, -0.75))
	# 이야기 책장 대신 벽에 박은 판자 하나: 할머니가 준 책과 되찾은 이야기책
	var shelf := make_spot(ROOM_C + Vector3(2.6, 0, -2.4), "room", "shelf", "", true)
	add_mbox(shelf, dark_wood_mat, Vector3(1.0, 0.04, 0.3), Vector3(0, 1.3, -0.05))
	add_beam(shelf, dark_wood_mat, Vector3(-0.4, 1.28, -0.12), Vector3(-0.4, 1.05, -0.18), 0.04, 0.04)
	add_beam(shelf, dark_wood_mat, Vector3(0.4, 1.28, -0.12), Vector3(0.4, 1.05, -0.18), 0.04, 0.04)
	var book_cols := [Color(0.55, 0.3, 0.22), Color(0.3, 0.38, 0.5), Color(0.6, 0.5, 0.3), Color(0.35, 0.45, 0.32)]
	for b in 1 + tales_count():
		var bk := add_round(shelf, cloth.call(book_cols[b % book_cols.size()]), Vector3(0.08, 0.3, 0.22), 0.012, Vector3(-0.3 + b * 0.1, 1.47, -0.05))
		bk.rotation.z = 0.12 if b == tales_count() else 0.0
	# 부서진 나무 궤짝 (판자 하나가 빠졌어요)
	var chest := make_spot(ROOM_C + Vector3(0.5, 0, -2.3), "room", "chest", "", true)
	for py in [0.1, 0.3, 0.5]:
		add_mbox(chest, dark_wood_mat, Vector3(0.9, 0.16, 0.04), Vector3(0, py, 0.22))
	add_mbox(chest, dark_wood_mat, Vector3(0.9, 0.6, 0.04), Vector3(0, 0.3, -0.22))
	for sx in [-0.43, 0.43]:
		add_mbox(chest, dark_wood_mat, Vector3(0.04, 0.6, 0.44), Vector3(sx, 0.3, 0))
	var loose := add_mbox(chest, dark_wood_mat, Vector3(0.9, 0.16, 0.04), Vector3(0.1, 0.03, 0.45))
	loose.rotation = Vector3(PI / 2.0 - 0.1, 0.3, 0)
	# 이 빠진 사발과 금 간 항아리
	var bowl := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.11
	bsm.height = 0.12
	bsm.is_hemisphere = true
	bowl.mesh = bsm
	bowl.material_override = cloth.call(Color(0.75, 0.7, 0.62))
	bowl.rotation.x = PI
	bowl.position = ROOM_C + Vector3(0.9, 0.18, 0.4)
	add_child(bowl)
	var jar := add_mcyl(self, glossy_mat(Color(0.38, 0.27, 0.2)), 0.16, 0.12, 0.42, ROOM_C + Vector3(2.9, 0.27, 1.9))
	(jar.mesh as CylinderMesh).radial_segments = 20
	add_beam(self, crack_mat, ROOM_C + Vector3(2.75, 0.45, 2.03), ROOM_C + Vector3(2.82, 0.2, 2.05), 0.012, 0.012)
	# 비 새는 자리: 받쳐 둔 바가지 (비 오는 날엔 물방울이 똑똑)
	var bucket_at := ROOM_C + Vector3(1.4, 0.06, -0.6)
	add_mcyl(self, wood_mat, 0.2, 0.16, 0.18, bucket_at + Vector3(0, 0.09, 0))
	add_mcyl(self, water_material(1, Vector4(bucket_at.x, bucket_at.z, 0.18, 0.18), Color(0.2, 0.3, 0.35), Color(0.4, 0.5, 0.55), Vector2.ZERO, 0.0), 0.17, 0.17, 0.01, bucket_at + Vector3(0, 0.14, 0))
	leak_fx = CPUParticles3D.new()
	leak_fx.position = bucket_at + Vector3(0, h - 0.1, 0)
	leak_fx.amount = 3
	leak_fx.lifetime = 0.7
	leak_fx.direction = Vector3.DOWN
	leak_fx.spread = 0.0
	leak_fx.gravity = Vector3(0, -9.8, 0)
	leak_fx.initial_velocity_min = 0.5
	leak_fx.initial_velocity_max = 0.5
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.07
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.75, 0.85, 1.0, 0.8)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = dm
	leak_fx.mesh = drop
	leak_fx.emitting = false
	add_child(leak_fx)
	# 구석의 거미줄
	var web := StandardMaterial3D.new()
	web.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	web.albedo_color = Color(0.95, 0.95, 0.95, 0.5)
	web.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for corner in [Vector3(-w / 2.0 + 0.1, h - 0.1, -d / 2.0 + 0.1), Vector3(w / 2.0 - 0.1, h - 0.1, -d / 2.0 + 0.1)]:
		var cx: Vector3 = ROOM_C + corner
		var sx2: float = -signf(corner.x)
		for k3 in 5:
			var a := k3 * 0.35
			add_beam(self, web, cx, cx + Vector3(sx2 * cos(a) * 0.6, -sin(a) * 0.6, 0.0) + Vector3(0, 0, 0.6 * sin(a * 0.5)), 0.006, 0.006)

func enter_room() -> void:
	zoom_before = cam_zoom_target
	show_card(tr("삐걱, 문을 열고 들어갔어요."), 1.0, 0.6, Callable())
	refresh_shelf()
	player.position = ROOM_C + Vector3(0, 0.3, ROOM_SIZE.z / 2.0 - 1.4)
	player.velocity = Vector3.ZERO
	cam_yaw = 0.0
	cam_yaw_target = 0.0
	cam_zoom = 0.6
	cam_zoom_target = 0.6
	save_progress()

func leave_room() -> void:
	show_card(tr("마당으로 나왔어요."), 1.0, 0.5, Callable())
	player.position = HOUSE_POS + Vector3(0, 0.3, -3.6)
	player.velocity = Vector3.ZERO
	# 마당에서 내 집을 바라보게 (뒤쪽에서 보면 카메라가 지붕에 묻혀요)
	cam_yaw = PI
	cam_yaw_target = PI
	cam_zoom = maxf(zoom_before, 0.9)
	cam_zoom_target = cam_zoom
	save_progress()

func use_room(id: String) -> void:
	match id:
		"bed":
			if house_stage <= 1:
				ask("", tr("해진 거적에 누워 한숨 잘까요?"), [tr("아침까지 자기"), tr("밤이 될 때까지 쉬기"), tr("그만두기")], func(i: int):
					if i == 0:
						show_card(tr("목침을 베고 웅크려 잤어요.\n벽 틈으로 바람이 숭숭...\n\n언젠가 이 집을 꼭 고쳐야지!"), 1.0, 2.2, func():
							set_home_night(false)
							nb_new_day())
					elif i == 1:
						show_card(tr("까무룩 잠들었다 깨어 보니\n창호지 구멍으로 달빛이 들어와요."), 1.0, 2.2, func(): set_home_night(true)))
			else:
				ask("", tr("이부자리에 누워 한숨 잘까요?"), [tr("아침까지 자기"), tr("밤이 될 때까지 쉬기"), tr("그만두기")], func(i: int):
					if i == 0:
						show_card(tr("포근한 이불 속에서\n옛이야기 꿈을 꾸었어요.\n\n개운하게 일어났어요!"), 1.0, 2.2, func():
							set_home_night(false)
							nb_new_day())
					elif i == 1:
						show_card(tr("까무룩 잠들었다 깨어 보니\n창호지 너머로 달빛이 환해요."), 1.0, 2.2, func(): set_home_night(true)))
		"shelf":
			if house_stage <= 1:
				say([["", tr("벽에 박은 판자 하나. 할머니가 준 이야기 책과 되찾은 이야기 %d권이 놓여 있다.") % tales_count()]], func(): open_book("ending"))
			else:
				say([["", tr("이야기 책장. 되찾은 이야기 %d권과 도감이 꽂혀 있다.") % tales_count()]], func(): open_book("ending"))
		"display":
			refresh_shelf()
			say([["", shelf_text()],
				["", tr("도감의 한 마을 칸(물고기·약초)을 다 채우면 어탁 액자와 약초 채반이,\n한 이야기의 조각을 다 모으면 두루마리가 이 선반에 놓여요.")]], Callable())
		_:
			if house_stage <= 1:
				say([["", tr("판자가 빠진 낡은 궤짝. 텅 비었다. (엽전을 모으고 이야기를 되찾으면 집을 고칠 수 있게 될 거예요. 준비 중)")]], Callable())
			else:
				say([["", tr("낡은 반닫이. 안에는 아직 아무것도 없다. (엽전을 모으면 집을 고칠 수 있게 될 거예요. 준비 중)")]], Callable())

# 카메라와 방 사이를 가리는 벽은 숨겨요 (부딪힘은 그대로)
func _process(delta: float) -> void:
	super._process(delta)
	_ready_pond_tick(delta)
	if cam == null or room_walls.is_empty():
		return
	var inside := in_room()
	if leak_fx != null:
		leak_fx.emitting = inside and float(current_wx().get("rain", 0.0)) > 0.3
	# 방 안에서는 바깥 안개·비 날씨가 뿌옇게 끼지 않게
	if inside:
		env_ref.fog_density = 0.0012
	elif room_was_in:
		apply_weather_look()
	room_was_in = inside
	for rw in room_walls:
		var holder: Node3D = rw[0]
		var out_dir: Vector3 = rw[1]
		var wall_pos := ROOM_C + out_dir * Vector3(ROOM_SIZE.x / 2.0, 0, ROOM_SIZE.z / 2.0)
		var show := not inside or (cam.position - wall_pos).dot(out_dir) < 0.0
		for c in holder.get_children():
			if c is GeometryInstance3D:
				(c as GeometryInstance3D).visible = show

# ---------- 밤과 낮 (잠자리에서 밤까지 쉬면 밤: 달빛 잉어가 나와요) ----------
var home_night := false

func is_night() -> bool:
	return home_night

func set_home_night(on: bool) -> void:
	home_night = on
	set_time_of_day(0.9 if on else 0.0)
	refill_pond_fish()
	nb_daynight()
	update_quest_text()
	save_progress()

# ---------- 이야기골 연못 뜰채 놀이 (collect_plan.md: 송사리·각시붕어·납자루·달빛 잉어) ----------
# 손가락으로 뜰채를 끌어 물고기를 따라가요. 뜰채 안에 잠깐 머물면 쏙! 너무 빨리 휘두르면 놀라 달아나요
var pond_fish: Array = []
const NET_R := 0.55
const NET_GOAL := 3

func refill_pond_fish() -> void:
	fish_place = "home_pond"
	for pf in pond_fish:
		var n: Node3D = pf["node"]
		for ch in n.get_children():
			ch.queue_free()
		var k := pick_fish()
		pf["kind"] = k
		make_pond_fish_body(n, k)
		n.scale = Vector3.ONE * 1.25
		n.visible = true
		pf["gone"] = 0.0

func make_pond_fish_body(n: Node3D, k: int) -> void:
	n.add_child(fish_node(k))

func pond_random_point() -> Vector3:
	var a := rng.randf() * TAU
	var d := sqrt(rng.randf()) * 0.85
	return POND_HOME + Vector3(cos(a) * POND_RX * d, 0.04, sin(a) * POND_RZ * d)

func update_pond_fish(delta: float, net_at: Vector3, net_speed: float) -> void:
	for pf in pond_fish:
		var n: Node3D = pf["node"]
		if float(pf["gone"]) > 0.0:
			pf["gone"] = float(pf["gone"]) - delta
			if float(pf["gone"]) <= 0.0:
				fish_place = "home_pond"
				var k := pick_fish()
				for ch in n.get_children():
					ch.queue_free()
				pf["kind"] = k
				make_pond_fish_body(n, k)
				pf["pos"] = pond_random_point()
				n.visible = true
			continue
		var p: Vector3 = pf["pos"]
		var to: Vector3 = pf["to"]
		var speed := 0.6 + float(FISH[int(pf["kind"])]["hard"]) * 0.8
		# 뜰채가 빠르게 다가오면 놀라 달아나요
		var flee := net_at != Vector3.INF and net_speed > 2.2 and Vector2(p.x - net_at.x, p.z - net_at.z).length() < 1.4
		if flee:
			var away := (p - net_at)
			away.y = 0
			to = p + away.normalized() * 2.0
			to.x = clampf(to.x, POND_HOME.x - POND_RX * 0.85, POND_HOME.x + POND_RX * 0.85)
			to.z = clampf(to.z, POND_HOME.z - POND_RZ * 0.85, POND_HOME.z + POND_RZ * 0.85)
			pf["to"] = to
			speed *= 3.0
		pf["wait"] = float(pf["wait"]) - delta
		if p.distance_to(to) < 0.15 or float(pf["wait"]) <= 0.0:
			pf["to"] = pond_random_point()
			pf["wait"] = rng.randf_range(1.5, 3.5)
		var dv: Vector3 = (pf["to"] as Vector3) - p
		dv.y = 0
		if dv.length() > 0.01:
			p += dv.normalized() * minf(dv.length(), speed * delta)
			n.rotation.y = atan2(-dv.z, dv.x)
		p.y = 0.04 + sin(anim_t * 3.0 + p.x) * 0.012
		pf["pos"] = p
		n.position = p
		n.rotation.x = sin(anim_t * 10.0 + p.z) * 0.12
		pf["flee"] = flee

func _ready_pond_tick(delta: float) -> void:
	if not (mg_active and mg_type == "net"):
		update_pond_fish(delta, Vector3.INF, 0.0)

func start_net() -> void:
	fish_place = "home_pond"
	start_game("net", {"world": true, "art": "world", "title": tr("뜰채를 끌어 물고기를 따라가요!\n잠깐 머물면 쏙. 휙 휘두르면 달아나요")}, net_done)
	var c := POND_HOME
	var stand := c + Vector3(0, 0, POND_RZ + 1.0)
	var nspot: Node3D = null
	for t in things:
		if t["kind"] == "net":
			nspot = t["node"]
	world_game_begin(stand, c, c + Vector3(0.0, 7.0, 5.6), c + Vector3(0, 0, 0.2), nspot)
	var net := Node3D.new()
	world_node(net)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = NET_R - 0.05
	tm.outer_radius = NET_R
	ring.mesh = tm
	ring.material_override = make_color(Color(0.55, 0.38, 0.22))
	net.add_child(ring)
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = Color(1, 1, 1, 0.25)
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = NET_R - 0.04
	dm.bottom_radius = NET_R - 0.04
	dm.height = 0.01
	disc.mesh = dm
	disc.material_override = mesh_mat
	net.add_child(disc)
	add_beam(net, make_color(Color(0.5, 0.36, 0.22)), Vector3(0, 0, NET_R), Vector3(0, 1.2, NET_R + 1.4), 0.03, 0.03)
	net.position = c + Vector3(0, 0.12, 0.8)
	w["net"] = net
	w["net_prev"] = net.position
	w["got"] = []
	w["warn_t"] = 0.0
	mg_info.text = tr("뜰채로 떠낸 물고기 %d/%d | 남은 기회 %d") % [0, NET_GOAL, mg_lives]

func update_net(delta: float) -> void:
	var net: Node3D = w["net"]
	if mg_touch and cam != null:
		var from := cam.project_ray_origin(mg_pos)
		var dir := cam.project_ray_normal(mg_pos)
		if absf(dir.y) > 0.01:
			var t := (0.12 - from.y) / dir.y
			var hit := from + dir * t
			hit.x = clampf(hit.x, POND_HOME.x - POND_RX, POND_HOME.x + POND_RX)
			hit.z = clampf(hit.z, POND_HOME.z - POND_RZ, POND_HOME.z + POND_RZ)
			# 손가락을 따라가되 한 번에 휙 날아가지는 않아요 (빠르면 물고기가 놀라요)
			var step := net.position.lerp(hit, minf(1.0, delta * 10.0)) - net.position
			net.position += step.limit_length(4.0 * delta)
	var prev: Vector3 = w["net_prev"]
	var spd := net.position.distance_to(prev) / maxf(delta, 0.001)
	w["net_prev"] = net.position
	update_pond_fish(delta, net.position, spd)
	w["warn_t"] = float(w["warn_t"]) - delta
	for pf in pond_fish:
		if float(pf["gone"]) > 0.0:
			continue
		var p: Vector3 = pf["pos"]
		if bool(pf.get("flee", false)) and float(w["warn_t"]) <= 0.0:
			w["warn_t"] = 1.2
			mg_lives -= 1
			sfx("bad")
			shake(6)
			splash3d(p)
			float_text(tr("휘익! 너무 빨라서 놀라 달아났어요"), cam.unproject_position(p), Color(1, 0.7, 0.6), 1.1)
		if Vector2(p.x - net.position.x, p.z - net.position.z).length() < NET_R - 0.08 and spd < 2.2:
			pf["hold"] = float(pf["hold"]) + delta
			if float(pf["hold"]) > 0.6:
				pf["hold"] = 0.0
				pf["gone"] = rng.randf_range(2.0, 4.0)
				(pf["node"] as Node3D).visible = false
				var k: int = pf["kind"]
				(w["got"] as Array).append(k)
				mg_count += 1
				mg_progress = float(mg_count) / NET_GOAL
				sfx("good")
				splash3d(p, true)
				float_text(tr("쏙! %s") % FISH[k]["name"], cam.unproject_position(p), Color(1, 0.95, 0.6), 1.3)
		else:
			pf["hold"] = 0.0
	mg_info.text = tr("뜰채로 떠낸 물고기 %d/%d | 남은 기회 %d") % [mg_count, NET_GOAL, mg_lives]

func net_done(ok: bool, _good: bool) -> void:
	var got: Array = w.get("got", [])
	if got.is_empty():
		say([["", tr("물고기들이 모두 물풀 사이로 숨어 버렸다. 살살 다가가 보자.")]], Callable())
		return
	fish_place = "home_pond"
	var lines := []
	var here := fish_in("home_pond").size()
	for k in got:
		var first := int(fish_caught[k]) == 0
		fish_caught[k] = int(fish_caught[k]) + 1
		earn(int(FISH[k]["pay"]))
		if first:
			lines.append(["", tr("%s를 떠냈다! 처음 보는 물고기다. (%s %d/%d)") % [FISH[k]["name"], FISH_PLACES["home_pond"], fish_kinds_found(), here]])
		else:
			lines.append(["", tr("%s를 떠냈다! (%d마리째)") % [FISH[k]["name"], fish_caught[k]]])
	if fish_kinds_found() >= here and not book_rewards.has("fish_home_pond"):
		book_rewards["fish_home_pond"] = true
		earn(30)
		lines.append([tr("이야기꾼 할머니"), tr("어머나, 연못 식구를 다 떠 보았구나! 옛날 우리 오라버니도 못 한 일이란다. 30냥 받으렴.")])
	elif not ok:
		lines.append(["", tr("물고기들이 놀라 숨어 버렸다. 그래도 몇 마리는 떠냈다!")])
	lines.append(["", tr("떠낸 물고기는 장터에 넘기고 다시 연못에 풀어 주었다.")])
	save_book()
	say(lines, Callable())

# ---------- 내 집 고치기 (2026-12-02, docs/house_plan.md) ----------
# 단계마다 필요한 것: 재료, 엽전, 모은 이야기 조각 수 (조각은 써서 없어지지 않아요)
const HOUSE_STEPS := {
	2: {"mats": {"straw": 12, "clay": 8}, "coins": 40, "pieces": 4},
	3: {"mats": {"log": 10, "stone": 6, "straw": 10}, "coins": 120, "pieces": 10},
	4: {"mats": {"mud": 12, "shell": 8, "log": 6}, "coins": 250, "pieces": 18},
}
const HOUSE_NAMES_KO := {1: "허름한 초가", 2: "고친 초가", 3: "넓은 초가", 4: "기와집"}
const MOKSU_POS := Vector3(-3.4, 0, 9.6)
const PILE_POS := Vector3(3.6, 0, 9.4)
# 지금 만들어 둔 재료 자리 (바닷가 재료는 다음 작업)
const MATS_READY := ["straw", "clay", "log", "stone", "mud", "shell"]

func apply_house_stage() -> void:
	for n in house_nodes:
		if is_instance_valid(n):
			n.queue_free()
	build_house_body()
	rebuild_room()

# 목수 영감: 할머니께 인사하면(예전 저장은 흥부와 놀부를 끝냈어도) 내 집 앞에 와 있어요 (2026-12-03 사용자 결정: 처음부터 집 고치기 목표를 알려 주게)
func update_moksu() -> void:
	if not met_granny and not tales.has("ch1"):
		return
	if npcs.has("moksu"):
		return
	make_npc("moksu", tr("목수 영감"), Color.WHITE, MOKSU_POS, 1.0, true)
	npcs["moksu"].rotation.y = PI * 0.8
	# 옆에 대패와 나무 받침
	var hb := Node3D.new()
	hb.position = MOKSU_POS + Vector3(1.0, 0, 0.4)
	add_child(hb)
	add_mbox(hb, plank_mat, Vector3(1.2, 0.12, 0.4), Vector3(0, 0.45, 0))
	for sx in [-0.45, 0.45]:
		add_mbox(hb, dark_wood_mat, Vector3(0.1, 0.45, 0.32), Vector3(sx, 0.22, 0))
	add_mbox(hb, dark_wood_mat, Vector3(0.28, 0.08, 0.1), Vector3(0.2, 0.55, 0))

func house_missing(stage: int) -> Array:
	var need: Dictionary = HOUSE_STEPS[stage]
	var out := []
	for id in need["mats"]:
		var have := mat_count(id)
		var want := int(need["mats"][id])
		if have < want:
			out.append([MATS[id], have, want])
	if coins < int(need["coins"]):
		out.append([tr("엽전"), coins, int(need["coins"])])
	var pc: int = tales_all_count()[0]
	if pc < int(need["pieces"]):
		out.append([tr("이야기 조각"), pc, int(need["pieces"])])
	return out

func talk_moksu() -> void:
	var who := tr("목수 영감")
	var next := house_stage + 1
	if not HOUSE_STEPS.has(next):
		say([[who, tr("허허, 이만하면 어디 내놔도 부끄럽지 않은 집이구먼.")]], Callable())
		return
	var need: Dictionary = HOUSE_STEPS[next]
	for id in need["mats"]:
		if not MATS_READY.has(id):
			say([[who, tr("이다음은 기와를 얹어야 하는데, 바닷가 갯흙과 굴 껍데기가 있어야 하네.")],
				[who, tr("그 길은 아직 험하니 조금만 기다려 주게. 그동안 집에서 푹 쉬게나.")]], Callable())
			return
	var miss := house_missing(next)
	var house_name := tr(HOUSE_NAMES_KO[next])
	if miss.is_empty():
		ask(who, tr("다 모였구먼! 이걸로 '%s'(으)로 고쳐 보세.\n(%s, 엽전 %d냥을 써요. 이야기 조각은 그대로 남아요)") % [house_name, need_text(need), int(need["coins"])], [tr("고쳐 주세요!"), tr("조금 있다가요")], func(i: int):
			if i == 0:
				start_house_work(next))
		return
	var lines := [[who, tr("나는 흥부네 박에서 나와 기와집을 지어 준 목수일세. 자네 집도 내가 손봐 주지.")]]
	if not tales.has("ch1"):
		lines = [[who, tr("나는 이 고을 저 고을 집을 고쳐 주는 떠돌이 목수일세. 비 새는 자네 집이 눈에 밟혀 들렀지.")],
			[who, tr("재료와 엽전, 이야기 조각을 모아 오면 내가 뚝딱 고쳐 주겠네.")]]
	var parts := []
	for m in miss:
		parts.append("%s %d/%d" % [m[0], m[1], m[2]])
	lines.append([who, tr("'%s'(으)로 고치려면 아직 이게 모자라네:\n%s") % [house_name, ", ".join(parts)]])
	if next == 2:
		lines.append([who, tr("볏짚은 흥부네 짚더미 옆 볏짚 가리에서, 진흙은 개울가 진흙밭에서 모으면 되네.\n한 번 모은 자리는 다른 마을에 다녀오면 다시 쌓여 있지.")])
	elif next == 4:
		lines.append([who, tr("갯흙은 바닷가 마을 조개 캐는 갯벌 동쪽 갯흙밭에서,\n굴 껍데기는 갯바위 낚시터 옆 굴 바위에서 모으면 되네. 통나무는 고갯길에서.")])
		lines.append([who, tr("굴 껍데기를 구워 빻아 갯흙에 섞으면 기와를 붙일 단단한 반죽이 된다네.")])
	else:
		lines.append([who, tr("통나무는 오누이 고갯길 들머리의 쓰러진 소나무에서,\n주춧돌은 첫째 고개 너머 바위 웅덩이 가에서 모으면 되네. 볏짚은 흥부네에서.")])
		lines.append([who, tr("한 번 모은 자리는 다른 마을에 다녀오면 다시 쌓여 있지.")])
	say(lines, Callable())

func need_text(need: Dictionary) -> String:
	var parts := []
	for id in need["mats"]:
		parts.append("%s %d" % [MATS[id], int(need["mats"][id])])
	return ", ".join(parts)

# 목수 놀이: 목수 영감 박자에 맞춰 뚝딱뚝딱 (새 이엉을 얹고 벽을 메워요)
func start_house_work(stage: int) -> void:
	var cfg := {"world": true, "art": "world", "title": tr("뚝딱뚝딱! 목수 영감 박자에 맞춰 톡!\n새 이엉을 얹고 벽을 메워요"), "goal": 10, "bpm": 92, "bad_ratio": 0.0, "note": tr("뚝"), "unit": tr("뚝딱")}
	if stage == 3:
		# 넓은 초가: 주춧돌 위에 기둥을 세우고(1단계) 대패로 서까래를 다듬어요(2단계)
		cfg = {"world": true, "art": "world", "title": tr("영차! 주춧돌 위에 기둥을 세워요\n목수 영감 박자에 맞춰 톡!"), "goal": 8, "bpm": 96, "bad_ratio": 0.0, "note": tr("쿵"), "unit": tr("기둥"),
			"rounds": [{"goal": 10, "bpm": 108, "round_text": tr("기둥을 다 세웠어요! 이제 대패질"), "unit": tr("대패질"), "title": tr("스윽스윽! 대패로 서까래를 다듬어요\n조금 더 빨라져요")}]}
	elif stage == 4:
		# 기와집: 기와를 지붕 위로 던져 올려 암키와를 깔고(1단계) 수키와를 덮어요(2단계)
		cfg = {"world": true, "art": "world", "title": tr("영차! 기와를 한 장씩 던져 올려요\n목수 영감 박자에 맞춰 톡!"), "goal": 12, "bpm": 100, "bad_ratio": 0.0, "note": tr("척"), "unit": tr("암키와"),
			"rounds": [{"goal": 10, "bpm": 112, "round_text": tr("암키와를 다 깔았어요! 이제 수키와"), "unit": tr("수키와"), "title": tr("착착! 수키와를 덮어 기와 골을 만들어요\n조금 더 빨라져요")}]}
	# 집 서쪽 빈터에 작은 공사판을 차리고(scene "build"), 단계가 바뀌어도 다시 차려요
	cfg["scene"] = "build"
	cfg["stage"] = stage
	cfg["lane"] = "wood"
	start_game("rhythm", cfg, func(ok: bool, _good: bool):
		house_work_done(ok, stage))

# ---------- 목수 놀이 3D 공사판 (2026-12-03 사용자 요청: 2D 같던 집짓기 놀이를 입체로) ----------
# 2단계: 볏짚을 한 단씩 엮어 이엉 두루마리를 늘려요. 3단계 [1/2]: 주춧돌 여덟 개 위에 기둥이 하나씩 쑥 서고 줄이 차면 도리가 얹혀요.
# 3단계 [2/2]: 다 세운 뼈대 앞 받침대 위 서까래를 대패로 밀면 대팻밥이 말려 날고, 셋마다 서까래가 하나씩 뼈대에 걸려요.
const BUILD_SITE := Vector3(-6.4, 0, 14.0)
const PILLAR_SPOTS := [Vector3(-1.2, 0, -0.6), Vector3(-0.4, 0, -0.6), Vector3(0.4, 0, -0.6), Vector3(1.2, 0, -0.6),
	Vector3(-1.2, 0, 0.6), Vector3(-0.4, 0, 0.6), Vector3(0.4, 0, 0.6), Vector3(1.2, 0, 0.6)]
const PILLAR_H := 2.0

func scene_setup(scene: String) -> void:
	if scene != "build":
		return
	w["scene"] = scene
	var stage := int(mg_cfg.get("stage", 2))
	var rnd := int(mg_cfg.get("_round", 0))
	var site := BUILD_SITE
	var plane := stage == 3 and rnd == 1
	var tiles := stage == 4
	w["plane"] = plane
	w["tiles"] = tiles
	var stand := site + (Vector3(0.9, 0, -1.9) if plane else Vector3(1.7, 0, -1.2))
	var cam_at := site + Vector3(-0.1, 1.25, -0.4)
	if tiles:
		# 기와집: 지붕이 잘 보이게 조금 더 높이, 주인공은 기와 더미 옆에서 위로 던져 올려요
		stand = site + Vector3(1.1, 0, -2.1)
		world_game_begin(stand, site + Vector3(0.2, 0, -0.4), site + Vector3(2.9, 3.9, -7.6), site + Vector3(-0.1, 2.3, -0.6), null)
	else:
		world_game_begin(stand, site + (Vector3(0.0, 0, -1.4) if plane else Vector3(0.4, 0, -0.3)), site + Vector3(2.3, 3.3, -6.6), cam_at, null)
	if not plane and not tiles:
		hold_tool("mallet")
	if npcs.has("moksu"):
		world_move(npcs["moksu"], site + Vector3(-1.9, 0, -1.3), site + Vector3(-1.0, 0, -0.4))
		var mal := Node3D.new()
		world_node(mal)
		add_mcyl(mal, wood_mat, 0.025, 0.03, 0.55, Vector3(0, 0.27, 0))
		var head := add_mcyl(mal, make_color(Color(0.6, 0.44, 0.27)), 0.07, 0.07, 0.2, Vector3(0, 0.55, 0))
		head.rotation.x = PI / 2.0
		w["moksu_mallet"] = mal
	# 땅에 깐 공사판 흙과 연장
	var ground := Node3D.new()
	ground.position = site
	world_node(ground)
	kit_instance(ground, mud_patch_mesh(), Vector3(0.3, 0, 0.6)).scale = Vector3(1.6, 0.4, 1.3)
	w["pieces"] = []
	if stage == 2:
		# 볏짚 단을 받침대 위에 나란히 눕혀 엮어요 (한 번 칠 때마다 한 단)
		add_mbox(ground, plank_mat, Vector3(2.8, 0.08, 0.9), Vector3(0, 0.36, 0))
		for sx in [-1.2, 1.2]:
			for sz in [-0.35, 0.35]:
				add_mbox(ground, dark_wood_mat, Vector3(0.08, 0.34, 0.08), Vector3(sx, 0.17, sz))
		w["straw_n"] = 0
		return
	if tiles:
		w["ground"] = ground
		roof_site_setup(ground, rnd)
		return
	# 주춧돌 여덟 개
	var stones := []
	for p in PILLAR_SPOTS:
		stones.append([p + Vector3(0, 0.09, 0), Vector3(0.36, 0.2, 0.36), Color(0.66, 0.64, 0.6)])
	add_rocks(ground, stones, stone_blob_mat)
	if plane:
		# 기둥과 도리는 이미 다 섰어요
		for i in PILLAR_SPOTS.size():
			build_pillar(ground, i, false)
		for row in 2:
			build_beam(ground, row, false)
		# 대패질할 서까래: 두 받침대(삼각 다리) 위 껍질 그대로인 통나무
		for sx in [-0.9, 0.9]:
			for k in [-1.0, 1.0]:
				var leg := add_mcyl(ground, dark_wood_mat, 0.03, 0.035, 0.75, Vector3(sx, 0.33, -1.5 + k * 0.12))
				leg.rotation.x = k * 0.35
		var raft := Node3D.new()
		raft.position = Vector3(0, 0.72, -1.5)
		ground.add_child(raft)
		var rm := add_mcyl(raft, make_color(Color(0.45, 0.32, 0.2)), 0.08, 0.09, 2.4, Vector3.ZERO)
		rm.rotation.z = PI / 2.0
		w["raft_mat"] = rm.material_override
		# 대패: 나무 몸통에 손잡이와 쇠 날
		var pl := Node3D.new()
		pl.position = Vector3(-0.9, 0.85, -1.5)
		ground.add_child(pl)
		add_mbox(pl, wood_mat, Vector3(0.32, 0.08, 0.1), Vector3.ZERO)
		add_mbox(pl, dark_wood_mat, Vector3(0.05, 0.08, 0.16), Vector3(-0.06, 0.06, 0))
		add_mbox(pl, make_color(Color(0.75, 0.77, 0.8)), Vector3(0.02, 0.06, 0.08), Vector3(0.02, 0.02, 0))
		w["plane_node"] = pl
		w["plane_x"] = -0.9
		w["rafters"] = 0
	w["ground"] = ground

# 기둥 하나: 둥근 나무 기둥, 아래는 주춧돌 위, 위에 장부 머리
func build_pillar(ground: Node3D, i: int, animate: bool) -> void:
	var p: Vector3 = PILLAR_SPOTS[i]
	var post := Node3D.new()
	post.position = p + Vector3(0, 0.18, 0)
	ground.add_child(post)
	var c := add_mcyl(post, wood_mat, 0.085, 0.1, PILLAR_H, Vector3(0, PILLAR_H / 2.0, 0))
	(c.mesh as CylinderMesh).radial_segments = 14
	add_mbox(post, dark_wood_mat, Vector3(0.14, 0.12, 0.14), Vector3(0, PILLAR_H + 0.04, 0))
	if animate:
		post.scale = Vector3(1, 0.05, 1)
		post.create_tween().tween_property(post, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		burst3d(ground.global_position + p + Vector3(0, 0.25, 0), Color(0.75, 0.66, 0.5), 12)

# 줄마다 기둥 넷 위에 걸치는 도리
func build_beam(ground: Node3D, row: int, animate: bool) -> void:
	var z: float = PILLAR_SPOTS[row * 4].z
	var bm := add_mcyl(ground, wood_mat, 0.09, 0.09, 2.9, Vector3(0, PILLAR_H + 0.3, z))
	bm.rotation.z = PI / 2.0
	if animate:
		var to := bm.position
		bm.position = to + Vector3(0, 1.2, 0)
		bm.create_tween().tween_property(bm, "position", to, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func cg_event(kind: String, _info: Dictionary = {}) -> void:
	if w.get("scene", "") != "build":
		return
	if kind == "whiff":
		w["swing"] = 0.5
		return
	if kind not in ["perfect", "good"]:
		return
	w["swing"] = 1.0
	cam_kick = 0.12 if kind == "perfect" else 0.06
	sfx("land", 0.75 if kind == "perfect" else 0.9)
	var stage := int(mg_cfg.get("stage", 2))
	var site := BUILD_SITE
	if stage == 2:
		var k := int(w.get("straw_n", 0))
		w["straw_n"] = k + 1
		if k < 10:
			var sh := kit_instance(self, straw_sheaf_mesh(), site + Vector3(-1.2 + k * 0.27, 0.44, 0.0))
			world_node(sh)
			sh.rotation = Vector3(PI / 2.0, 0.0, 0.0)
			pop3d(sh, true)
			burst3d(sh.global_position + Vector3(0, 0.15, 0), Color(0.92, 0.8, 0.45), 10)
		return
	var gv = w.get("ground")
	if gv == null or not is_instance_valid(gv):
		return
	var ground: Node3D = gv
	if stage == 4:
		var i4 := mg_count - 1
		if int(mg_cfg.get("_round", 0)) == 0:
			if i4 < GIWA_AM:
				throw_tile(ground, am_slot(i4), false)
		else:
			if i4 < GIWA_SU:
				throw_tile(ground, su_slot(i4), true)
			if mg_count == GIWA_SU:
				roof_ridge(ground, true)
		return
	if not bool(w.get("plane", false)):
		var i := mini(mg_count - 1, PILLAR_SPOTS.size() - 1)
		build_pillar(ground, i, true)
		if i == 3 or i == 7:
			build_beam(ground, i / 4, true)
		return
	# 대패질: 대패가 서까래를 따라 쓱 밀리고, 대팻밥이 말려 날아요
	var px := -0.9 if float(w.get("plane_x", -0.9)) > 0.0 else 0.9
	w["plane_x"] = px
	var pl: Node3D = w["plane_node"]
	pl.create_tween().tween_property(pl, "position:x", px, 0.25).set_trans(Tween.TRANS_SINE)
	for k2 in 3:
		var sv := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.03
		tor.outer_radius = 0.045
		tor.rings = 10
		tor.ring_segments = 4
		sv.mesh = tor
		sv.material_override = make_color(Color(0.96, 0.86, 0.64))
		world_node(sv)
		var from := ground.global_position + Vector3(rng.randf_range(-0.8, 0.8), 0.85, -1.5)
		sv.global_position = from
		sv.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		var tw := sv.create_tween()
		tw.tween_property(sv, "global_position", from + Vector3(rng.randf_range(-0.4, 0.4), 0.5, rng.randf_range(-0.4, 0.1)), 0.25).set_ease(Tween.EASE_OUT)
		tw.tween_property(sv, "global_position", from + Vector3(rng.randf_range(-0.6, 0.6), -0.82, rng.randf_range(-0.5, 0.2)), 0.45).set_ease(Tween.EASE_IN)
	# 깎을수록 서까래가 뽀얘지고, 셋마다 하나씩 뼈대 위에 걸려요
	var goal := float(mg_cfg.get("goal", 10))
	var mat := w.get("raft_mat") as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(0.45, 0.32, 0.2).lerp(Color(0.86, 0.72, 0.5), clampf(mg_count / goal, 0.0, 1.0))
	if mg_count % 3 == 0:
		var rn := int(w.get("rafters", 0))
		w["rafters"] = rn + 1
		var x := -1.1 + rn * 0.75
		for sz in [-1.0, 1.0]:
			var rf := add_mcyl(ground, make_color(Color(0.86, 0.72, 0.5)), 0.045, 0.05, 1.0, Vector3(x, PILLAR_H + 0.62, sz * 0.32))
			rf.rotation.x = sz * 1.05
			pop3d(rf, true)

func scene_pose() -> bool:
	if w.get("scene", "") != "build":
		return super()
	var sw: float = w.get("swing", 0.0)
	if bool(w.get("tiles", false)):
		# 두 손으로 기와를 받쳐 들었다가 지붕 위로 휙 던져 올려요
		var arm4 := Vector3(lerpf(-0.75, -2.75, sw), 0.28, lerpf(-0.55, -0.08, sw))
		pose_custom(arm4, arm4, lerpf(0.28, -0.14, sw), lerpf(0.32, 0.0, sw))
		return true
	if bool(w.get("plane", false)):
		# 두 손으로 대패를 잡고 쓱 밀어요
		var arm := Vector3(-1.05 - 0.25 * sw, 0.3, lerpf(-0.9, -0.25, sw))
		pose_custom(arm, arm, 0.35 + 0.1 * sw, 0.3)
	else:
		var arm2 := Vector3(lerpf(-2.75, -0.95, sw), lerpf(0.12, 0.28, sw), lerpf(-0.55, -0.1, sw))
		pose_custom(arm2, arm2, lerpf(-0.12, 0.34, sw), 0.18 + sw * 0.15)
		if tool_node != null:
			var sh := (bone_world("armL") + bone_world("armR")) * 0.5
			place_tool((((bone_world("handL") + bone_world("handR")) * 0.5) - sh).normalized() + Vector3(0, 0.3 * (1.0 - sw), 0))
	return true

# 목수 영감도 박자에 맞춰 메를 들었다 내려쳐요
func scene_update(delta: float) -> void:
	super(delta)
	if w.get("scene", "") != "build" or not npcs.has("moksu") or cg.is_empty():
		return
	var body := body_of(npcs["moksu"])
	if body == null:
		return
	var beat: float = cg.get("beat", 0.6)
	var ph := fposmod(float(cg.get("t", 0.0)), beat) / beat
	var up := smoothstep(0.15, 0.85, ph)
	var arm := Vector3(lerpf(-0.9, -2.6, up), 0.2, lerpf(-0.15, -0.6, up))
	pose_other(body, Vector3(-0.6, 0.35, -0.5), arm, lerpf(0.3, -0.05, up), [-0.3, 0.45, -0.1, 0.3])
	var mal: Node3D = w.get("moksu_mallet")
	if mal != null and is_instance_valid(mal) and body.has_meta("bones"):
		var skel: Skeleton3D = body.get_meta("skel")
		var bones: Dictionary = body.get_meta("bones")
		if bones.has("handR") and bones.has("foreR"):
			var hand := skel.global_transform * skel.get_bone_global_pose(int((bones["handR"] as Array)[0])).origin
			var fore := skel.global_transform * skel.get_bone_global_pose(int((bones["foreR"] as Array)[0])).origin
			var y := (hand - fore).normalized()
			var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.FORWARD).normalized()
			mal.global_transform = Transform3D(Basis(x, y, x.cross(y).normalized()), hand - y * 0.1)
	if ph < float(w.get("m_ph", 0.0)):
		burst3d(BUILD_SITE + Vector3(-1.2, 0.3, -0.6), Color(0.8, 0.7, 0.55), 5)
	w["m_ph"] = ph

# ---------- 기와 얹기 공사판 (2026-12-04, 4단계 기와집) ----------
# 주춧돌·기둥·도리 위에 맞배 서까래와 개판(지붕 널)을 미리 짜 두고, 한 번 칠 때마다 기와 한 장이 땅의 기와 더미에서
# 지붕 위로 휙 날아가 앉아요. [1/2] 처마 쪽부터 암키와 12장 → [2/2] 암키와 골 사이에 수키와 10장, 마지막에 용마루
const GIWA_AM := 12
const GIWA_SU := 10
const ROOF_RIDGE_Y := 3.05
const ROOF_EAVE_Y := 2.2
const ROOF_EAVE_Z := 1.15

# 지붕 한쪽(side -1: 공사판 앞 카메라 쪽, +1: 뒤쪽)의 비탈 방향과 바깥 법선
func roof_dirs(side: float) -> Array:
	var sl := Vector3(0, ROOF_EAVE_Y - ROOF_RIDGE_Y, side * ROOF_EAVE_Z)
	var nrm := Vector3(0, ROOF_EAVE_Z, -side * (ROOF_EAVE_Y - ROOF_RIDGE_Y)).normalized()
	return [sl.normalized(), nrm, sl.length()]

# 앞 비탈 위 자리 하나: [공사판 기준 위치, 기울기]
func roof_slot(x: float, along: float, lift: float) -> Array:
	var d := roof_dirs(-1.0)
	var sl: Vector3 = d[0]
	var nrm: Vector3 = d[1]
	var pos := Vector3(x, ROOF_RIDGE_Y, 0) + sl * along + nrm * lift
	return [pos, Basis(Vector3.RIGHT, nrm, Vector3.RIGHT.cross(nrm))]

# 암키와: 처마 쪽 줄부터 왼쪽→오른쪽 6장, 다음 윗줄 6장
func am_slot(i: int) -> Array:
	var row := 1 if i < 6 else 0
	return roof_slot(-1.25 + (i % 6) * 0.5, 0.42 + row * 0.6, 0.045)

# 수키와: 암키와 골 사이(이음매) 위에 5장씩 두 줄
func su_slot(i: int) -> Array:
	var row := 1 if i < 5 else 0
	return roof_slot(-1.0 + (i % 5) * 0.5, 0.42 + row * 0.6, 0.1)

func roof_site_setup(ground: Node3D, rnd: int) -> void:
	var stones := []
	for p in PILLAR_SPOTS:
		stones.append([p + Vector3(0, 0.09, 0), Vector3(0.36, 0.2, 0.36), Color(0.66, 0.64, 0.6)])
	add_rocks(ground, stones, stone_blob_mat)
	for i in PILLAR_SPOTS.size():
		build_pillar(ground, i, false)
	for row in 2:
		build_beam(ground, row, false)
	# 마룻대와 맞배 서까래(양쪽 다섯씩), 서까래 위 개판
	var rb := add_mcyl(ground, wood_mat, 0.08, 0.08, 3.0, Vector3(0, ROOF_RIDGE_Y - 0.08, 0))
	rb.rotation.z = PI / 2.0
	var raft_mat := make_color(Color(0.8, 0.66, 0.45))
	for side in [-1.0, 1.0]:
		var d := roof_dirs(side)
		var sl: Vector3 = d[0]
		var nrm: Vector3 = d[1]
		var ln: float = d[2]
		for k in 5:
			var x := -1.3 + k * 0.65
			var a := Vector3(x, ROOF_RIDGE_Y - 0.1, 0)
			add_beam(ground, raft_mat, a, a + sl * (ln + 0.1), 0.07, 0.07)
		var deck := add_mbox(ground, plank_mat, Vector3(3.0, 0.035, ln + 0.1), Vector3(0, ROOF_RIDGE_Y, 0) + sl * (ln + 0.1) * 0.5 + nrm * -0.01)
		deck.transform.basis = Basis(Vector3.RIGHT, nrm, Vector3.RIGHT.cross(nrm))
	# 땅에 세워 둔 기와 더미 (주인공 옆)
	var stack := Node3D.new()
	stack.position = Vector3(1.85, 0, -2.25)
	ground.add_child(stack)
	for k in 7:
		var t := kit_instance(stack, giwa_tile_mesh(k % 3 == 2), Vector3(0, 0.23, -0.3 + k * 0.1))
		t.rotation = Vector3(-PI / 2.0 + 0.25, 0, 0)
	w["tile_stack"] = stack.position + Vector3(0, 0.5, 0)
	# 2단계는 암키와를 다 깐 지붕에서 시작해요
	if rnd >= 1:
		for i in GIWA_AM:
			var sa := am_slot(i)
			var tl := kit_instance(ground, giwa_tile_mesh(false))
			tl.transform = Transform3D(sa[1], sa[0])

func throw_tile(ground: Node3D, slot: Array, convex: bool) -> void:
	var tile := kit_instance(ground, giwa_tile_mesh(convex))
	var from: Vector3 = w.get("tile_stack", Vector3(1.85, 0.5, -2.25))
	var to: Vector3 = slot[0]
	tile.transform = Transform3D(slot[1], from)
	var hop := maxf(0.8, to.y - from.y + 0.9)
	var fly := func(k: float) -> void:
		if is_instance_valid(tile):
			tile.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * hop * 0.6, 0)
	var land := func() -> void:
		if is_instance_valid(tile):
			sfx("land", 1.3)
			burst3d(tile.global_position + Vector3(0, 0.05, 0), Color(0.78, 0.76, 0.72), 6)
	var tw := tile.create_tween()
	tw.tween_method(fly, 0.0, 1.0, 0.32).set_ease(Tween.EASE_OUT)
	tw.tween_callback(land)

# 용마루: 마루 위 검은 기와 줄과 하얀 회 띠, 양 끝 치켜든 망와
func roof_ridge(ground: Node3D, animate: bool) -> void:
	var rr := Node3D.new()
	rr.position = Vector3(0, ROOF_RIDGE_Y + 0.08, 0)
	ground.add_child(rr)
	var dark := make_color(Color(0.24, 0.25, 0.3))
	add_mbox(rr, make_color(Color(0.93, 0.92, 0.88)), Vector3(3.05, 0.08, 0.2), Vector3.ZERO)
	var top := add_mcyl(rr, dark, 0.09, 0.09, 3.1, Vector3(0, 0.1, 0))
	top.rotation.z = PI / 2.0
	for ex in [-1.6, 1.6]:
		var horn := add_mbox(rr, dark, Vector3(0.1, 0.28, 0.22), Vector3(ex, 0.18, 0))
		horn.rotation.z = -signf(ex) * 0.35
	if animate:
		pop3d(rr, true)
		burst3d(ground.global_position + rr.position, Color(1.0, 0.88, 0.4), 18)

# 기와 한 장 (가로 x, 비탈 z, 위 y). 암키와: 넓고 오목하게 위가 파인 판, 수키와: 좁고 둥글게 솟은 반원통
func giwa_tile_mesh(convex: bool) -> ArrayMesh:
	var key := "giwa_su" if convex else "giwa_am"
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var r := 0.1 if convex else 0.34
	var amax := 1.45 if convex else 0.7
	var ln := 0.64
	var th := 0.022
	var seg := 10
	var top := Color(0.36, 0.38, 0.43)
	var under := Color(0.26, 0.27, 0.3)
	var outer := []
	var inner := []
	for k in seg + 1:
		var a := lerpf(-amax, amax, float(k) / seg)
		var p := Vector3(r * sin(a), r * cos(a) - r * cos(amax), 0) if convex else Vector3(r * sin(a), r * (1.0 - cos(a)), 0)
		var nrm := Vector3(sin(a), cos(a), 0) if convex else Vector3(-sin(a), cos(a), 0)
		outer.append(p)
		inner.append(p - nrm * th)
	for k in seg:
		var ca := top.lightened(0.08 * absf(sin(float(k) / seg * PI)))
		var z0 := -ln / 2.0
		var z1 := ln / 2.0
		MeshKit.quad(st, outer[k] + Vector3(0, 0, z0), outer[k + 1] + Vector3(0, 0, z0), outer[k + 1] + Vector3(0, 0, z1), outer[k] + Vector3(0, 0, z1), ca, ca, ca, ca)
		MeshKit.quad(st, inner[k] + Vector3(0, 0, z1), inner[k + 1] + Vector3(0, 0, z1), inner[k + 1] + Vector3(0, 0, z0), inner[k] + Vector3(0, 0, z0), under, under, under, under)
		# 앞뒤 마구리 (두께)
		for z in [z0, z1]:
			MeshKit.quad(st, outer[k] + Vector3(0, 0, z), inner[k] + Vector3(0, 0, z), inner[k + 1] + Vector3(0, 0, z), outer[k + 1] + Vector3(0, 0, z), under.lightened(0.1), under.lightened(0.1), under.lightened(0.1), under.lightened(0.1))
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

func house_work_done(ok: bool, stage: int) -> void:
	var who := tr("목수 영감")
	if not ok:
		say([[who, tr("허허, 박자가 좀 어긋났구먼. 숨 고르고 다시 해 보세.")]], Callable())
		return
	var need: Dictionary = HOUSE_STEPS[stage]
	for id in need["mats"]:
		mats[id] = mat_count(id) - int(need["mats"][id])
	coins -= int(need["coins"])
	shown_coins = coins
	house_stage = stage
	apply_house_stage()
	refresh_mat_piles()
	update_quest_text()
	# 새 집이 쑥: 먼지와 뚝딱 소리
	sfx("crack")
	shake(14)
	for k in 4:
		burst3d(HOUSE_POS + Vector3(randf_range(-2.0, 2.0), randf_range(0.5, 2.5), randf_range(-1.5, 1.5)), Color(0.9, 0.82, 0.6), 16)
	for n in house_nodes:
		if n is Node3D:
			pop3d(n, true)
	save_progress()
	if stage == 4:
		# 공사판(서쪽 빈터)에서 새 돌담 안에 갇히지 않게 대문 앞으로 나와 새 집을 바라봐요
		player.position = HOUSE_POS + Vector3(0.6, 0.1, -7.2)
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		cam_yaw = PI
		cam_yaw_target = PI
		say([[who, tr("다 됐네! 기와를 얹고 기와 돌담도 둘렀지. 이제 어엿한 기와집일세.")],
			[who, tr("방에도 달항아리 하나와 족자를 들여놓았네. 이건 내 마음일세.")],
			[tr("이야기꾼 할머니"), tr("아이고, 흥부네 기와집 못지않구나! 이야기골에 이런 집이 다 서는구나.")],
			["", tr("내 집이 '%s'(으)로 바뀌었어요!") % tr(HOUSE_NAMES_KO[stage])]], Callable())
		return
	if stage == 3:
		say([[who, tr("다 됐네! 몸채를 두 칸 넓히고 옆채에 방도 한 칸 들였지.")],
			[who, tr("방 북쪽 벽에 선반도 달아 두었네. 모은 것들을 올려 두면 볼만할 게야.")],
			[tr("이야기꾼 할머니"), tr("세상에, 이제 이야기골에서 제일 번듯한 집이로구나!")],
			["", tr("내 집이 '%s'(으)로 바뀌었어요!") % tr(HOUSE_NAMES_KO[stage])]], Callable())
		return
	say([[who, tr("다 됐네! 새 이엉을 얹고 벽도 말끔히 메웠지. 방도 들어가 보게나.")],
		[tr("이야기꾼 할머니"), tr("어머나, 몰라보겠구나! 이제야 사람 사는 집 같구나.")],
		["", tr("내 집이 '%s'(으)로 바뀌었어요!") % tr(HOUSE_NAMES_KO[stage])]], Callable())

# 마당 재료 더미: 모은 만큼 볏짚단이 쌓이고 진흙 무더기가 커져요
var pile_root: Node3D
func make_mat_piles() -> void:
	pile_root = Node3D.new()
	pile_root.position = PILE_POS
	add_child(pile_root)

func refresh_mat_piles() -> void:
	if pile_root == null:
		return
	for ch in pile_root.get_children():
		ch.queue_free()
	var straw := mini(mat_count("straw"), 14)
	for i in straw:
		var row := i / 5
		var col := i % 5
		var sh := kit_instance(pile_root, straw_sheaf_mesh(), Vector3(-0.6 + col * 0.3, row * 0.02, -0.4 + row * 0.3))
		sh.rotation = Vector3(0, i * 1.3, ((i % 3) - 1) * 0.1)
	var clay := mat_count("clay")
	if clay > 0:
		var heap := kit_instance(pile_root, mud_heap_mesh(), Vector3(1.3, 0, 0))
		heap.scale = Vector3.ONE * (0.8 + minf(clay, 12) * 0.12)
	# 통나무는 3-2-1 로 가지런히 쌓고, 주춧돌은 한 줄로 늘어놓아요
	var logs := mini(mat_count("log"), 10)
	var k := 0
	for row in 4:
		for i in 4 - row:
			if k >= logs:
				break
			var lg := kit_instance(pile_root, log_round_mesh(), Vector3(-2.0 + i * 0.33 + row * 0.165, 0.16 + row * 0.28, 0.0))
			lg.rotation.y = PI / 2.0
			k += 1
	var stones := mini(mat_count("stone"), 8)
	if stones > 0:
		var items := []
		for i in stones:
			items.append([Vector3(1.0 + (i % 4) * 0.5, 0.16, -0.9 - (i / 4) * 0.5), Vector3(0.36, 0.28, 0.34), Color(0.62, 0.6, 0.56).lerp(Color(0.5, 0.5, 0.47), (i % 3) * 0.4)])
		add_rocks(pile_root, items, stone_blob_mat)
	# 갯흙은 잿빛 무더기로 커지고, 굴 껍데기는 무더기가 늘어요
	var mud := mat_count("mud")
	if mud > 0:
		var heap2 := kit_instance(pile_root, mud_heap_mesh(true), Vector3(2.4, 0, 0.45))
		heap2.scale = Vector3.ONE * (0.8 + minf(mud, 12) * 0.1)
	var shells := mini(int(ceil(mat_count("shell") / 3.0)), 4)
	for i in shells:
		var sp := kit_instance(pile_root, shell_pile_mesh(), Vector3(-0.3 + i * 0.42, 0, 0.85))
		sp.rotation.y = i * 1.9

# ---------- 이사 온 이웃과 날마다 부탁 (2026-12-05, 작업 순서 C, docs/neighbor_plan.md) ----------
# 흥부와 놀부를 끝내면 흥부네 식구(흥부, 첫째, 막내)가 서쪽 빈 집터로 이사 와요. 부탁 틀은 core.gd "이사 온 이웃"
# 정이 3·6·10이 되면 이웃 집이 바뀌어요: 박 하나 더와 제비 둥지 → 마당 평상 → 처마 등불과 박 덩굴
var nb_marks := {}      # 사람 id: 머리 위 "!" 표시
var nb_decor := {}      # 이야기 id: 정 단계 꾸밈 (다시 지을 때 지워요)
var nb_house := {}      # 이야기 id: 이웃 집 몸채
var nb_talk_i := 0
const NB_LEVEL_SAY_KO := {"ch1": [
	["얘야, 네 덕에 이사 온 집이 금세 정이 들었구나.", "지붕에 박이 하나 더 열렸단다. 처마 밑엔 제비도 다시 둥지를 틀었지 뭐냐."],
	["마당에 평상을 하나 놓았단다. 오가다 쉬어 가렴.", "아이들이 너만 오면 좋아서 펄쩍펄쩍 뛴단다."],
	["얘야, 이제 너는 우리 식구나 마찬가지다.", "처마에 등불을 달고 울타리엔 박 덩굴을 올렸단다. 밤에도 길 잃지 말라고."],
], "ch2": [
	["우리 집 옆에 수수를 한 이랑 심었어.", "수숫대가 빨갛게 물들면 그날 생각이 나. 그래도 이젠 하나도 안 무서워. 네가 자주 와 주니까."],
	["마당 감나무에 동아줄을 하나 매어 뒀어. 그네처럼 타고 놀아도 돼!", "하늘에서 내려온 동아줄처럼 튼튼하게 꼬았어."],
	["처마에 등불을 달고 마당엔 멍석을 깔았어.", "밤에 멍석에 누우면 우리 집 위로 별 일곱 개가 반짝여. 밤에 놀러 와, 같이 별 찾자!"],
], "ch3": [
	["자라네 연못가에 넓적한 바위를 하나 굴려다 놨어. 자라가 거기서 등껍질을 말린대.", "연잎도 몇 장 띄웠어. 자라가 용궁 같다고 좋아하더라!"],
	["내 굴 앞에 당근밭을 일궜어! 이번엔 간 말고 당근을 키울 거야.", "다 자라면 하나 뽑아 줄게. 아니, 반 개. 헤헤."],
	["바닷가 해녀 아주머니가 가끔 우리 집 앞에 좌판을 펴신대! 자라가 용궁 소식을 듣고 싶어서 불렀거든.", "아주머니가 오시는 날엔 톳이랑 미역을 사 갈 수 있어. 처마엔 등불도 달았어!"],
]}
# 처음 인사 (이웃마다, 말 거는 사람마다)
const NB_GREET_KO := {
	"heungbu": ["아니, 네가 아니냐! 덕분에 우리 식구도 이야기골에 새 집을 얻었단다.", "흥부네 마을 집도 그대로 두고, 여기서도 오가며 살기로 했지.", "이웃끼리 서로 돕고 살자꾸나. 날마다 한 가지씩 부탁할 일이 생기면 말하마."],
	"oppa": ["어! 고갯길에서 우리를 도와준 아이다!", "고갯마루 오두막 대신 이야기골에 새 집이 생겼어. 이제 엄마 기다리며 떨지 않아도 돼.", "나는 낮에, 누이는 밤에 집 앞에 있어. 부탁할 게 생기면 말할게!"],
	"nui": ["어, 너구나! 밤인데도 놀러 와 줬네.", "우리 이야기골로 이사 왔어. 오빠는 해님이었으니까 낮에, 나는 달님이었으니까 밤에 나와.", "부탁할 게 생기면 말할게. 오빠한테도 인사해 줘!"],
	"rabbit": ["어라, 바닷가에서 본 얼굴이네! 나야 나, 간을 두고 왔다던 꾀 많은 토끼!", "자라랑 같이 이야기골로 이사 왔어. 나는 언덕에 굴을 팠고, 자라는 옆에 작은 연못을 팠지.", "이제 용궁 갈 일은 없으니 마음 편히 살 거야. 부탁할 게 생기면 깡충 달려가 말할게!"],
	"jara": ["아이고, 반가워요. 바닷가에서 도와주신 분이지요?", "토끼 선생과 이야기골에 함께 이사 왔어요. 처음엔 저 꾀돌이가 얄미웠는데, 이젠 둘도 없는 이웃이에요.", "저는 느리지만 부탁은 잊지 않고 할게요. 토끼 선생한테도 인사해 주세요."],
}
# 날씨에 따라 달라지는 이웃 말 (2026-12-11, C-3)
const NB_WX_KO := {
	"heungbu": {"rain": "비가 오는구나. 박 덩굴도 오늘은 물을 실컷 마시겠다.", "mist": "안개가 자욱하구나. 이런 날은 길을 잃기 쉬우니 천천히 다니거라.", "clear": "날이 참 좋구나! 이런 날엔 빨래가 잘 마르지."},
	"kid1": {"rain": "비 오는 날엔 연못 물고기가 숨는대. 그래도 송사리는 나와!", "clear": "해가 쨍쨍하다! 정자나무 그늘에서 놀자."},
	"kid2": {"rain": "빗소리 좋다! 초가지붕에서 똑똑 소리가 나.", "mist": "안개 속에선 술래잡기하기 딱이야!"},
	"oppa": {"rain": "비 오는 날은 해님도 쉬는 날이야. 나도 오늘은 좀 쉬어야지.", "clear": "오늘 해 쨍쨍하지? 꼭 내가 띄운 것 같아. 헤헤.", "cloudy": "구름이 해를 가렸네. 해님도 가끔은 숨고 싶대."},
	"nui": {"rain": "비 오는 밤엔 달이 안 보여서 조금 서운해.", "clear": "오늘 밤은 하늘이 맑아서 별이 잘 보이겠다!", "mist": "안개 낀 밤엔 달빛이 뽀얗게 번져서 예뻐."},
	"rabbit": {"rain": "비 오는 날은 굴 속이 최고야. 귀가 젖으면 무겁거든.", "clear": "날이 좋으니 깡충깡충 뛰고 싶다! 경주할래? 자라는 너무 느려서 안 껴 줘. 헤헤.", "mist": "안개 낀 날은 숨기 좋은 날이지. 꾀 많은 토끼는 안개를 좋아해."},
	"jara": {"rain": "비가 오면 제 연못 물이 불어나서 좋아요. 등껍질도 촉촉해지고요.", "clear": "볕이 좋네요. 연못가 바위에서 등껍질을 말려야겠어요.", "cloudy": "흐린 날은 바닷속처럼 어둑해서 마음이 편해요."},
}
# 본 결말에 따라 달라지는 이웃 말 (그 이야기에서 본 결말만)
const NB_END_KO := {
	"heungbu": {"true": "형님이 마을 사람들한테 고개 숙이던 날, 나는 그날이 제일 기뻤단다.", "greed": "보물에 눈이 멀었던 때가 있었지... 이젠 박 한 통이면 충분하단다.", "original": "형님은 지금도 가끔 담장 밖을 서성이신단다. 언젠간 대문을 활짝 열어 드려야지.", "awkward": "형님과 한집에 살아 보니 아직은 어색하구나. 그래도 조금씩 나아지겠지."},
	"oppa": {"oppa_sun": "내가 해가 되겠다고 했던 거 기억나? 누이가 밤을 무서워했으니까.", "nui_sun": "누이가 해였을 땐 너무 눈부셔서 아무도 못 쳐다봤대. 누이가 그걸 부끄러워했지.", "mom_saved": "엄마가 서낭당 뒤에서 살아 돌아오셨잖아. 지금도 고갯길에서 떡을 하셔.", "fight": "솔방울로 호랑이를 쫓아낸 밤, 너 진짜 용감했어!"},
	"nui": {"oppa_sun": "오빠가 해를 맡아 줘서 고마웠어. 덕분에 나는 밤을 좋아하게 됐어.", "nui_sun": "해였을 때 사람들이 자꾸 쳐다봐서 부끄러웠어. 이젠 달님이라 마음이 편해.", "mom_saved": "엄마가 우리를 올려다보던 날 생각나? 나 그날 많이 울었어.", "fight": "횃불 들고 호랑이 쫓던 밤, 하나도 안 무서웠어. 네가 있었으니까."},
	"rabbit": {"ginseng": "용왕님이 산삼 드시고 나으셨다며? 내 간 대신 산삼이라니, 덕분에 나도 살았지 뭐야.", "plain": "용궁에서 꾀로 빠져나온 건 내가 생각해도 대단해. 근데 용왕님은 괜찮으실까...", "late": "늦게라도 산삼이 가서 다행이야. 나 때문에 용왕님이 오래 앓으셨잖아."},
	"jara": {"ginseng": "산삼 덕분에 용왕님이 씻은 듯이 나으셨지요. 그 일은 평생 못 잊을 거예요.", "plain": "그때 토끼 선생을 놓쳐서 얼마나 속상했는지... 지금은 이웃이 되었으니 다 괜찮아요.", "late": "늦었어도 약을 구해 온 건 당신이었어요. 용왕님도 늘 고마워하세요."},
}

# 낮·밤에 따라 오누이가 집 앞에 나와요. 별 일곱 개는 정 10 꾸밈에서 밤에만 보여요
var nb_stars: Node3D
func nb_daynight() -> void:
	for home in NEIGHBORS:
		if not tales.has(home):
			continue
		for id in NEIGHBORS[home]["people"]:
			if not npcs.has(id):
				continue
			var n: Node3D = npcs[id]
			if nb_night_only(id):
				n.visible = home_night
			elif nb_day_only(id):
				n.visible = not home_night
	if nb_stars != null and is_instance_valid(nb_stars):
		nb_stars.visible = home_night
	nb_stall_refresh()

func nb_waiting_id() -> String:
	var later := ""
	for home in NEIGHBORS:
		if not tales.has(home):
			continue
		for id in NEIGHBORS[home]["people"]:
			if nb_wants(id):
				if npcs.has(id) and (npcs[id] as Node3D).visible:
					return id
				if later == "":
					later = id
	return later

func nb_home_of(id: String) -> String:
	for home in NEIGHBORS:
		if tales.has(home) and (NEIGHBORS[home]["people"] as Array).has(id):
			return home
	return ""

func make_neighbors() -> void:
	for home in NEIGHBORS:
		if tales.has(home):
			build_nb_house(home)
			nb_refresh(home)
	refresh_nb_marks()

func build_nb_house(home: String) -> void:
	var c: Vector3 = LOTS[int(NEIGHBORS[home]["lot"])][0]
	if home == "ch1":
		# 흥부네: 문이 동쪽(마을 길)을 보는 초가, 지붕 위 박
		var h := make_house(c + Vector3(-0.4, 0, 0), Vector3(4.2, 2.7, 3.3), Color(0.94, 0.89, 0.78), Color(0.82, 0.7, 0.4), "thatch")
		h.rotation.y = PI / 2.0
		nb_house[home] = h
		var g := kit_instance(h, gourd_mesh(Color(0.86, 0.92, 0.7)), Vector3(0.5, 3.45, 0.75))
		g.scale = Vector3.ONE * 0.7
		var r := RandomNumberGenerator.new()
		r.seed = 404
		var jars := StaticBody3D.new()
		jars.position = c + Vector3(-1.4, 0, 2.9)
		add_child(jars)
		make_jar(jars, Vector3.ZERO, 0.6, Color(0.44, 0.27, 0.17))
		make_jar(jars, Vector3(0.55, 0, 0.2), 0.45, Color(0.47, 0.29, 0.18))
		make_npc("heungbu", tr("흥부"), Color(0.85, 0.6, 0.35), c + Vector3(3.6, 0, -0.9), 1.0, true)
		make_npc("kid1", tr("첫째"), Color(0.95, 0.75, 0.5), c + Vector3(3.3, 0, 1.6), 0.7, true)
		make_npc("kid2", tr("막내"), Color(0.98, 0.82, 0.6), c + Vector3(4.5, 0, 0.6), 0.55, true)
		for id in ["heungbu", "kid1", "kid2"]:
			npcs[id].rotation.y = PI / 2.0
	elif home == "ch2":
		# 오누이네: 문이 남쪽(마을 길)을 보는 작은 초가, 처마 밑 짚단과 물독
		var h := make_house(c + Vector3(0, 0, -0.5), Vector3(3.8, 2.6, 3.0), Color(0.93, 0.88, 0.76), Color(0.8, 0.68, 0.38), "thatch")
		nb_house[home] = h
		var jars := StaticBody3D.new()
		jars.position = c + Vector3(2.5, 0, 1.1)
		add_child(jars)
		make_jar(jars, Vector3.ZERO, 0.5, Color(0.45, 0.28, 0.17))
		make_npc("oppa", tr("오빠"), Color.WHITE, c + Vector3(1.4, 0, 2.5), 0.72, false)
		make_npc("nui", tr("누이"), Color.WHITE, c + Vector3(-1.3, 0, 2.6), 0.66, false)
		npcs["oppa"].rotation.y = 0.25
		npcs["nui"].rotation.y = -0.25
	elif home == "ch3":
		build_nb_house_ch3(c)
	build_nb_decor(home)

# 정 단계 꾸밈
func build_nb_decor(home: String) -> void:
	if nb_decor.has(home) and is_instance_valid(nb_decor[home]):
		(nb_decor[home] as Node).queue_free()
	var lv := nb_level(home)
	var h: Node3D = nb_house[home]
	var root := Node3D.new()
	h.add_child(root)
	nb_decor[home] = root
	var c: Vector3 = LOTS[int(NEIGHBORS[home]["lot"])][0]
	if home == "ch2":
		build_nb_decor_ch2(root, lv)
		return
	if home == "ch3":
		build_nb_decor_ch3(root, lv)
		return
	if home != "ch1":
		return
	# (집 안쪽 좌표: +z 가 문 앞 동쪽)
	if lv >= 1:
		var g := kit_instance(root, gourd_mesh(Color(0.9, 0.94, 0.76)), Vector3(-0.8, 3.4, 0.8))
		g.scale = Vector3.ONE * 0.6
		var nest := Node3D.new()
		nest.position = Vector3(1.35, 2.0, 1.95)
		nest.scale = Vector3.ONE * 1.3
		root.add_child(nest)
		add_mbox(nest, dark_wood_mat, Vector3(0.7, 0.06, 0.45), Vector3(0, -0.22, 0))
		kit_instance(nest, nest_mesh())
	if lv >= 2:
		make_bench(c + Vector3(2.8, 0, -3.0), 0.2)
		var b := get_child(get_child_count() - 1)
		b.reparent(root)
	if lv >= 3:
		add_lantern(root, Vector3(-1.2, 1.95, 2.05))
		add_lantern(root, Vector3(1.0, 1.95, 2.05))
		# 집 양옆 담 밑에 박 덩굴
		for k in 4:
			var side := -1.0 if k < 2 else 1.0
			var vg := kit_instance(root, gourd_mesh(Color(0.84, 0.9, 0.66)), Vector3(side * 2.75, 0.0, -0.7 + (k % 2) * 1.3))
			vg.scale = Vector3.ONE * 0.34
			vg.rotation.y = k * 1.3

# 오누이네 정 단계: 수수 한 이랑 → 동아줄 걸린 감나무 → 처마 등불·멍석과 밤하늘 별 일곱 개 (집 안쪽 좌표: +z 가 문 앞 남쪽)
func build_nb_decor_ch2(root: Node3D, lv: int) -> void:
	if lv >= 1:
		# 집 서쪽에 수수 한 이랑: 가는 수숫대와 붉은 이삭, 길쭉한 잎
		var r := RandomNumberGenerator.new()
		r.seed = 77
		var items := []
		for k in 7:
			var p := Vector3(-2.9 + r.randf_range(-0.12, 0.12), 0, -1.4 + k * 0.5)
			var hgt := r.randf_range(1.7, 2.2)
			items.append([p + Vector3(0, hgt / 2.0, 0), Vector3(0.06, hgt, 0.06), Color(0.56, 0.6, 0.32), Vector3(r.randf_range(-5, 5), 0, r.randf_range(-5, 5))])
			items.append([p + Vector3(0, hgt + 0.14, 0), Vector3(0.17, 0.36, 0.17), Color(0.68, 0.3, 0.2).lerp(Color(0.76, 0.42, 0.24), r.randf()), Vector3(r.randf_range(-15, 15), 0, r.randf_range(-15, 15))])
			for lf in 2:
				items.append([p + Vector3((lf * 2 - 1) * 0.2, r.randf_range(0.6, 1.3), 0), Vector3(0.44, 0.03, 0.08), Color(0.48, 0.62, 0.3), Vector3(0, r.randf() * 180.0, (lf * 2 - 1) * -25.0)])
		items.append([Vector3(-2.9, 0.06, 0.1), Vector3(0.5, 0.12, 3.6), Color(0.46, 0.34, 0.22), Vector3.ZERO])
		add_blobs(root, items)
	if lv >= 2:
		# 집 동쪽 감나무에 굵은 동아줄과 그네 판자
		var c: Vector3 = LOTS[int(NEIGHBORS["ch2"]["lot"])][0]
		make_tree(c + Vector3(4.6, 0, -0.6), "Broad1")
		var t := get_child(get_child_count() - 1)
		t.reparent(root)
		var rope := Color(0.82, 0.7, 0.42)
		for sx in [-0.32, 0.32]:
			add_box(root, rope, Vector3(0.07, 2.4, 0.07), Vector3(3.9 + sx, 1.85, 0.6))
		add_mbox(root, plank_mat, Vector3(0.9, 0.08, 0.32), Vector3(3.9, 0.66, 0.6))
		var gs := []
		for k in 6:
			gs.append(Vector3(4.6 + cos(k * 1.1) * 0.95, 2.45 + (k % 3) * 0.3, -0.1 + sin(k * 1.1) * 0.85))
		var gr := RandomNumberGenerator.new()
		gr.seed = 31
		root.add_child(persimmon_cluster(gs, gr))
	if lv >= 3:
		add_lantern(root, Vector3(-1.0, 1.85, 1.75))
		add_lantern(root, Vector3(1.0, 1.85, 1.75))
		# 마당 멍석
		add_box(root, Color(0.8, 0.68, 0.42), Vector3(1.9, 0.04, 1.3), Vector3(0.0, 0.03, 3.6))
		for k in 6:
			add_box(root, Color(0.7, 0.58, 0.34), Vector3(1.9, 0.045, 0.03), Vector3(0.0, 0.035, 3.05 + k * 0.22))
		# 밤에만 보이는 별 일곱 개 (국자 모양)
		nb_stars = Node3D.new()
		root.add_child(nb_stars)
		# 반짝이는 별: 카메라를 바라보는 판에 빛나는 심과 십자 빛살, 별마다 다른 박자로 반짝여요 (2026-12-09 사용자 요청)
		var dipper := [Vector3(-3.2, 9.6, -2.0), Vector3(-2.0, 9.9, -2.2), Vector3(-0.9, 9.7, -2.1), Vector3(0.2, 9.2, -2.0), Vector3(0.5, 8.2, -2.0), Vector3(1.9, 7.9, -2.1), Vector3(2.2, 8.9, -2.2)]
		for k in dipper.size():
			add_twinkle_star(nb_stars, dipper[k], 1.9, Color(1.0, 0.93, 0.68), k * 1.7)
		# 둘레에 작고 흐린 별
		var rs := RandomNumberGenerator.new()
		rs.seed = 1107
		for k in 40:
			var p := Vector3(rs.randf_range(-7.0, 7.0), rs.randf_range(6.8, 12.5), rs.randf_range(-3.6, -2.6))
			var near := false
			for dp in dipper:
				near = near or p.distance_to(dp) < 1.0
			if near:
				continue
			add_twinkle_star(nb_stars, p, rs.randf_range(0.45, 0.8), Color(0.85, 0.9, 1.0).lerp(Color(1.0, 0.95, 0.8), rs.randf()), rs.randf() * TAU)
		nb_stars.visible = home_night

const TWINKLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 star_col : source_color = vec4(1.0, 0.93, 0.68, 1.0);
uniform float phase = 0.0;
void vertex() {
	// 늘 카메라를 바라보게 (크기는 그대로)
	float sc = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sc, INV_VIEW_MATRIX[1] * sc, INV_VIEW_MATRIX[2] * sc, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float tw = 0.5 + 0.5 * sin(TIME * 2.3 + phase) * sin(TIME * 0.9 + phase * 1.7);
	float a = 0.12 * sin(TIME * 0.35 + phase);
	mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec2 q = rot * p;
	float r = length(p);
	float core = exp(-r * r * 90.0);
	float glow = exp(-r * r * 9.0) * (0.25 + 0.2 * tw);
	float len = 2.2 + 2.8 * tw;
	float rays = exp(-abs(q.y) * 60.0) * exp(-abs(q.x) * len) + exp(-abs(q.x) * 60.0) * exp(-abs(q.y) * len);
	vec2 d = vec2(q.x + q.y, q.y - q.x) * 0.7071;
	float rays2 = (exp(-abs(d.y) * 80.0) * exp(-abs(d.x) * 7.0) + exp(-abs(d.x) * 80.0) * exp(-abs(d.y) * 7.0)) * 0.45 * tw;
	float v = core * 1.6 + glow + rays * (0.6 + 0.6 * tw) + rays2;
	v *= smoothstep(1.0, 0.7, r);
	ALBEDO = mix(star_col.rgb, vec3(1.0), clamp(core * 1.2, 0.0, 1.0)) * v;
	ALPHA = clamp(v, 0.0, 1.0);
}
"""
var twinkle_shader: Shader
func add_twinkle_star(parent: Node3D, pos: Vector3, size: float, col: Color, ph: float) -> void:
	if twinkle_shader == null:
		twinkle_shader = Shader.new()
		twinkle_shader.code = TWINKLE_SHADER
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = twinkle_shader
	m.set_shader_parameter("star_col", col)
	m.set_shader_parameter("phase", ph)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)

# 쉬던 이웃: 아침까지 잤거나 다른 마을에 다녀왔으면 새 부탁을 골라 둬요
func nb_refresh(home: String) -> void:
	var d := nb_of(home)
	if not d["met"]:
		return
	if (d["st"] == "rest" or int(d["i"]) < 0) and nb_fresh(home):
		var i := nb_pick(home)
		if i >= 0:
			d["i"] = i
			d["st"] = ""
			save_nb()

# 머리 위 "!": 새 부탁, 다 모았거나 다 전해서 돌아왔을 때, 처음 인사할 때
func nb_wants(id: String) -> bool:
	var home := nb_home_of(id)
	if home == "":
		return false
	var d := nb_of(home)
	if not d["met"]:
		return id == NEIGHBORS[home]["giver"]
	var r := nb_req(home)
	if r.is_empty() or r["who"] != id:
		return false
	return d["st"] == "" or d["st"] == "given" or (d["st"] == "asked" and nb_has_all(r))

func refresh_nb_marks() -> void:
	for home in NEIGHBORS:
		if not tales.has(home):
			continue
		for id in NEIGHBORS[home]["people"]:
			if not npcs.has(id):
				continue
			if not nb_marks.has(id):
				var lab := Label3D.new()
				lab.text = "!"
				lab.font = font
				lab.font_size = 170
				lab.modulate = Color(1.0, 0.88, 0.25)
				lab.outline_size = 22
				lab.outline_modulate = Color(0.3, 0.14, 0.04)
				lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				lab.no_depth_test = true
				# 아이는 작게 만든 몸이라 표시 크기와 높이를 되돌려요
				var sc: float = npcs[id].scale.x
				lab.scale = Vector3.ONE / sc
				lab.position.y = 2.6 + 0.95 / sc
				npcs[id].add_child(lab)
				nb_marks[id] = lab
			(nb_marks[id] as Label3D).visible = nb_wants(id)

func nb_new_day() -> void:
	nb_day += 1
	save_nb()
	nb_stall_refresh()
	for home in NEIGHBORS:
		if tales.has(home):
			nb_refresh(home)
	refresh_nb_marks()
	update_quest_text()

# 기다리는 부탁이 있는 이웃 (할 일 글에)
func nb_waiting() -> String:
	for home in NEIGHBORS:
		if not tales.has(home):
			continue
		for id in NEIGHBORS[home]["people"]:
			if nb_wants(id):
				return home
	return ""

func nb_small_talk(id: String) -> String:
	var lines := []
	match id:
		"heungbu":
			lines = [tr("올봄에도 제비가 돌아왔단다. 착하게 살면 복이 온다는 말, 맞는 말이지?"),
				tr("흥부네 마을 집은 형님이 가끔 들여다봐 주신단다. 형님도 많이 달라지셨지."),
				tr("이야기골은 참 조용하고 좋구나. 할머니 이야기 듣는 재미도 있고.")]
		"kid1":
			lines = [tr("이야기골 연못엔 달빛 잉어가 산대! 밤에만 나온대."),
				tr("아빠가 그러는데, 너는 책 속에서 온 아이래. 진짜야?"),
				tr("나도 크면 아빠처럼 짚신을 잘 삼을 거야.")]
		"oppa":
			lines = [tr("해님 노릇은 이제 그만! 마당에서 햇볕 쬐는 게 훨씬 좋아."),
				tr("고갯길 호랑이 이야기는 이제 웃으면서 할 수 있어."),
				tr("누이는 밤이 되면 나와. 원래 달님이었거든.")]
		"nui":
			lines = [tr("밤하늘 참 예쁘지? 나는 원래 밤이 무서웠는데, 이젠 하나도 안 무서워."),
				tr("오빠는 낮에만 나와. 해님이었으니까. 히히."),
				tr("연못에 달이 비치면 꼭 달빛 잉어가 헤엄치는 것 같아.")]
			if nb_level("ch2") >= 3:
				lines.append(tr("우리 집 위에 국자 모양 별 일곱 개 보여? 북두칠성이야! 내가 제일 좋아하는 별이야."))
		"rabbit":
			lines = [tr("자라는 느려도 한번 한 약속은 꼭 지켜. 그래서 좋아."),
				tr("굴은 입구가 세 개야. 꾀 많은 토끼는 도망갈 길을 늘 마련해 두거든!"),
				tr("용궁 구경은 한 번이면 충분해. 바다보다 풀밭이 좋아.")]
			if nb_level("ch3") >= 2:
				lines.append(tr("당근밭 봤어? 하루에 한 번씩 물 주고 있어. 아직 하나도 안 뽑아 먹었다니까!"))
		"jara":
			lines = [tr("저는 느리지만, 느리니까 길가 꽃을 더 오래 볼 수 있어요."),
				tr("토끼 선생이 밤마다 굴에서 코를 골아요. 연못까지 들린다니까요."),
				tr("이야기골 연못 물은 짜지 않아서 처음엔 낯설었어요. 이젠 좋아요.")]
		_:
			lines = [tr("정자나무에 등불이 켜지면 너무 예뻐!"),
				tr("배불러! 이사 오고부터는 밥을 세 그릇씩 먹어."),
				tr("목수 할아버지가 네 집도 고쳐 준대? 좋겠다!")]
	# 날씨와 본 결말에 따라 달라지는 말 (2026-12-11)
	var home := nb_home_of(id)
	if home != "":
		for e in endings_seen(home):
			if NB_END_KO.has(id) and NB_END_KO[id].has(e):
				lines.append(tr(NB_END_KO[id][e]))
	if NB_WX_KO.has(id) and NB_WX_KO[id].has(weather):
		lines.append(tr(NB_WX_KO[id][weather]))
	nb_talk_i += 1
	return lines[nb_talk_i % lines.size()]

func talk_neighbor(id: String) -> void:
	var home := nb_home_of(id)
	var d := nb_of(home)
	var name: String = NB_NAMES[id]
	var giver: String = NEIGHBORS[home]["giver"]
	var lines := []
	if not d["met"]:
		if not NB_GREET_KO.has(id):
			say([[name, tr("아빠한테 먼저 가 봐! 너 오면 할 말이 있대.")]], Callable())
			return
		for l in NB_GREET_KO[id]:
			lines.append([name, tr(l)])
		d["met"] = true
		nb_refresh(home)
	nb_refresh(home)
	var r := nb_req(home)
	if r.is_empty():
		lines.append([name, nb_small_talk(id)])
		if id == giver or NEIGHBORS[home].has("night_only"):
			lines.append(["", tr("(오늘 부탁은 다 들어줬어요. 내 집 잠자리에서 아침까지 자거나 다른 마을에 다녀오면 새 부탁이 생겨요)")])
		say(lines, func(): save_nb())
		return
	if r["who"] != id:
		lines.append([name, nb_small_talk(id)])
		lines.append(["", tr("(%s의 부탁이 기다리고 있어요)") % NB_NAMES[r["who"]] + nb_when_text(r["who"])])
		say(lines, func(): save_nb())
		return
	var t: Dictionary = NB_TEXT[r["id"]]
	match String(d["st"]):
		"":
			for l in t["ask"]:
				lines.append([name, l])
			d["st"] = "carry" if r.has("deliver") else "asked"
			lines.append(["", tr("부탁을 받았어요: %s\n(도감 \"부탁\" 쪽에서 볼 수 있어요)") % nb_need_text(r)])
			save_nb()
			say(lines, func():
				sfx("good")
				refresh_nb_marks()
				update_quest_text())
		"asked":
			if nb_has_all(r):
				if not lines.is_empty():
					say(lines, func(): talk_neighbor(id))
					return
				ask(name, tr("(부탁받은 것을 모두 가지고 있어요: %s)") % nb_need_text(r), [tr("드리기"), tr("다음에")], func(i: int):
					if i == 0:
						nb_finish(home, r))
			else:
				lines.append([name, tr("부탁한 것 잊지 않았지? 천천히 구해 오렴.")])
				lines.append(["", nb_need_text(r) + "\n" + nb_where_text(r)])
				say(lines, Callable())
		"carry":
			lines.append([name, tr("부탁한 것 잊지 않았지? 천천히 다녀오렴.")])
			lines.append(["", nb_need_text(r)])
			say(lines, Callable())
		"given":
			if not lines.is_empty():
				say(lines, func(): nb_finish(home, r))
			else:
				nb_finish(home, r)

func nb_finish(home: String, r: Dictionary) -> void:
	var d := nb_of(home)
	for n in r.get("need", []):
		var key: String = n[0] + "." + n[1]
		req_given[key] = int(req_given.get(key, 0)) + int(n[2])
	save_requests()
	var lv0 := nb_level(home)
	d["heart"] = int(d["heart"]) + 1
	d["st"] = "rest"
	d["last"] = int(d["i"])
	d["trip"] = trips
	d["day"] = nb_day
	var lv := nb_level(home)
	save_nb()
	var t: Dictionary = NB_TEXT[r["id"]]
	var who: String = NB_NAMES[r["who"]]
	var lines := []
	for l in t["thanks"]:
		lines.append([who, l])
	var bonus := 0
	lines.append(["", tr("%s 이웃과 정이 들었어요! (정 %d)") % [NB_NAMES[home], int(d["heart"])]])
	if lv > lv0:
		var giver: String = NB_NAMES[NEIGHBORS[home]["giver"]]
		if NEIGHBORS[home].has("night_only"):
			giver = NB_NAMES[r["who"]]
		for l in NB_LEVEL_SAY_KO[home][lv - 1]:
			lines.append([giver, tr(l)])
		bonus = int(NB_LEVEL_COINS[lv - 1])
		lines.append(["", tr("이웃 집이 달라졌어요! 정 %d단계 (덤 엽전 %d냥)") % [lv, bonus]])
	elif lv < NB_LEVELS.size():
		lines.append(["", tr("정이 %d이 되면 이웃 집이 달라져요.") % int(NB_LEVELS[lv])])
	say(lines, func():
		earn(int(r["coins"]) + bonus)
		sfx("good")
		burst(get_viewport().get_visible_rect().size * Vector2(0.5, 0.45), Color(1.0, 0.6, 0.6), 16)
		if lv > lv0:
			build_nb_decor(home)
		refresh_nb_marks()
		update_quest_text()
		save_progress())

# ---------- 토끼·자라네 (2026-12-11, 작업 순서 C-3) ----------
# 별주부전을 끝내면 토끼와 자라가 동북 빈 집터로 이사 와요. 토끼는 풀 언덕 굴에, 자라는 그 옆 작은 연못에.
# 정 3 연못가 넓적 바위와 연잎 → 정 6 굴 앞 당근밭 → 정 10 처마 등불과 해녀 좌판(가끔 와서 톳·미역을 팔아요)
const C3_MOUND := Vector3(1.3, 0, -0.5)     # 집터 가운데에서 토끼 언덕까지
const C3_POND := Vector3(-1.6, 0, 0.3)      # 자라 연못
const C3_POND_R := Vector2(1.25, 0.95)
const C3_STALL := Vector3(4.6, 0, 2.5)      # 해녀 좌판 (집터 동남쪽)
var nb_stall: Node3D
var nb_stall_goods: Node3D

func build_nb_house_ch3(c: Vector3) -> void:
	var h := Node3D.new()
	h.position = c
	add_child(h)
	nb_house["ch3"] = h
	# 토끼 언덕: 풀이 덮인 둔덕과 남쪽으로 난 굴, 굴 앞에 파낸 흙
	kit_instance(h, burrow_mesh(), C3_MOUND)
	add_solid(c + C3_MOUND + Vector3(0, 0.5, -0.1), Vector3(2.6, 1.0, 2.3), Color(0, 0, 0, 0))
	# 자라 연못: 작은 물웅덩이, 물가 돌 몇 개
	var pc := c + C3_POND
	flat_ellipse(pc, C3_POND_R.x, C3_POND_R.y, 0.05, water_material(1, Vector4(pc.x, pc.z, C3_POND_R.x, C3_POND_R.y), Color(0.14, 0.38, 0.46), Color(0.45, 0.7, 0.66)))
	var r := RandomNumberGenerator.new()
	r.seed = 303
	var stones := []
	for a in [0.4, 1.1, 2.6, 3.3, 4.3, 5.5]:
		var f := r.randf_range(1.0, 1.12)
		var big := r.randf_range(0.25, 0.42)
		stones.append([pc + Vector3(cos(a) * C3_POND_R.x * f, 0.02, sin(a) * C3_POND_R.y * f), Vector3(big, big * r.randf_range(0.45, 0.65), big * 0.8), stone_color(r), Vector3(r.randf_range(-10, 10), r.randf() * 360.0, 0)])
	add_blobs(self, stones, stone_blob_mat)
	add_solid(pc + Vector3(0, 0.5, 0), Vector3(C3_POND_R.x * 1.7, 1.0, C3_POND_R.y * 1.6), Color(0, 0, 0, 0))
	# 물가 갈대 몇 포기
	var st := MeshKit.begin()
	for k in 6:
		var a := 3.6 + k * 0.32
		kit_reed(st, Vector3(-1.6 + cos(a) * 1.3, 0, 0.3 + sin(a) * 1.0), r.randf_range(0.7, 1.1), r)
	kit_instance(h, MeshKit.finish(st))
	make_npc("rabbit", tr("토끼"), Color.WHITE, c + Vector3(1.9, 0, 2.6), 0.62, true)
	make_npc("jara", tr("자라"), Color.WHITE, c + Vector3(-1.4, 0, 2.3), 0.62, true)
	npcs["rabbit"].rotation.y = -0.3
	npcs["jara"].rotation.y = 0.3

# 토끼·자라네 정 단계 (집터 안쪽 좌표: +z 가 남쪽 마을 길)
func build_nb_decor_ch3(root: Node3D, lv: int) -> void:
	if lv >= 1:
		# 연못 가운데 넓적 바위(자라가 등껍질을 말려요)와 연잎·연꽃
		var r := RandomNumberGenerator.new()
		r.seed = 311
		add_blobs(root, [[C3_POND + Vector3(0.25, 0.08, -0.15), Vector3(0.75, 0.2, 0.55), Color(0.5, 0.48, 0.44), Vector3(0, 20, 4)],
			[C3_POND + Vector3(-0.2, 0.06, -0.35), Vector3(0.35, 0.14, 0.3), Color(0.44, 0.43, 0.4), Vector3(0, 50, 0)]], stone_blob_mat)
		var st := MeshKit.begin()
		var pads := [[-0.6, 0.35, 0.22], [0.55, 0.45, 0.18], [-0.75, -0.25, 0.16], [0.85, -0.1, 0.14]]
		for pd in pads:
			kit_lotus_pad(st, C3_POND + Vector3(pd[0], 0.04, pd[1]), pd[2], r.randf() * TAU, Color(0.3, 0.55, 0.26))
		kit_lotus_flower(st, C3_POND + Vector3(-0.6, 0.07, 0.35), 1.0)
		kit_instance(root, MeshKit.finish(st))
	if lv >= 2:
		# 굴 동쪽 당근밭: 북돋운 두둑 세 줄에 당근 어깨와 깃털 같은 잎, 뽑아 둔 당근 몇 개
		var field := Vector3(4.6, 0, -0.9)
		for row in 3:
			var rz := field.z - 1.0 + row * 1.0
			kit_instance(root, ridge_mesh(), Vector3(field.x, 0, rz))
			for k in 5:
				var cm := kit_instance(root, carrot_mesh(false), Vector3(field.x - 0.9 + k * 0.45 + (row % 2) * 0.12, 0.1, rz))
				cm.rotation.y = k * 1.7 + row
				cm.scale = Vector3.ONE * 1.35
		var r2 := RandomNumberGenerator.new()
		r2.seed = 77
		for k in 3:
			var pm := kit_instance(root, carrot_mesh(true), field + Vector3(-1.45 + k * 0.08, 0.02, 1.55 + k * 0.16))
			pm.rotation.y = 0.4 + k * 0.5
			pm.scale = Vector3.ONE * 1.4
		add_solid(get_nb_center("ch3") + field + Vector3(0, 0.3, 0), Vector3(2.4, 0.6, 2.8), Color(0, 0, 0, 0))
	if lv >= 3:
		# 굴 언덕 앞 처마 대신 장대 등불 둘
		for x in [0.25, 2.35]:
			add_mcyl(root, dark_wood_mat, 0.04, 0.05, 1.9, Vector3(x, 0.95, 0.75))
			add_mbox(root, dark_wood_mat, Vector3(0.36, 0.05, 0.05), Vector3(x, 1.88, 0.75))
			add_lantern(root, Vector3(x + (0.12 if x > 1.3 else -0.12), 1.62, 0.75))
		build_nb_stall(root)
	nb_stall_refresh()

func get_nb_center(home: String) -> Vector3:
	return LOTS[int(NEIGHBORS[home]["lot"])][0]

# 해녀 좌판: 나무 평상 위에 소쿠리(톳·미역, 생선), 굴 껍데기 더미, 물동이
func build_nb_stall(root: Node3D) -> void:
	nb_stall = Node3D.new()
	nb_stall.position = C3_STALL
	root.add_child(nb_stall)
	for sx in [-0.55, 0.55]:
		for sz in [-0.3, 0.3]:
			add_mbox(nb_stall, dark_wood_mat, Vector3(0.08, 0.42, 0.08), Vector3(sx, 0.21, sz))
	add_mbox(nb_stall, plank_mat, Vector3(1.3, 0.06, 0.75), Vector3(0, 0.44, 0))
	nb_stall_goods = Node3D.new()
	nb_stall.add_child(nb_stall_goods)
	var g1 := kit_instance(nb_stall_goods, fruit_basket_mesh("greens"), Vector3(-0.35, 0.47, 0.0))
	g1.scale = Vector3.ONE * 0.75
	var g2 := kit_instance(nb_stall_goods, fruit_basket_mesh("fish"), Vector3(0.35, 0.47, 0.05))
	g2.scale = Vector3.ONE * 0.75
	var sp := kit_instance(nb_stall_goods, shell_pile_mesh(), Vector3(0.95, 0.0, 0.35))
	sp.scale = Vector3.ONE * 0.6
	var body := StaticBody3D.new()
	nb_stall.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 0.9, 0.75)
	cs.shape = bs
	cs.position.y = 0.45
	body.add_child(cs)
	if not npcs.has("haenyeo"):
		var at := get_nb_center("ch3") + C3_STALL + Vector3(0, 0, -0.8)
		make_npc("haenyeo", tr("해녀 아주머니"), Color.WHITE, at, 0.95, true)

# 해녀는 정 10이 되면 낮에 가끔(이틀에 한 번꼴: 아침까지 자거나 다른 마을에 다녀오면 바뀌어요) 좌판을 펴요
func nb_haenyeo_here() -> bool:
	return tales.has("ch3") and nb_level("ch3") >= 3 and not home_night and (nb_day + trips) % 2 == 0

func nb_stall_refresh() -> void:
	var here := nb_haenyeo_here()
	if npcs.has("haenyeo"):
		(npcs["haenyeo"] as Node3D).visible = here
	if nb_stall_goods != null and is_instance_valid(nb_stall_goods):
		nb_stall_goods.visible = here

const STALL_GOODS := [["tot", 2, 10], ["miyeok", 2, 12]]
func talk_haenyeo_stall() -> void:
	var name := tr("해녀 아주머니")
	var d := nb_of("ch3")
	var key := nb_day * 1000 + trips
	if int(d.get("sold", -1)) == key:
		say([[name, tr("오늘 가져온 건 다 팔았단다. 다음에 또 오마. 토끼랑 자라가 하도 불러 대서 말이야.")]], Callable())
		return
	var opts := []
	for g in STALL_GOODS:
		opts.append(tr("%s %d줌 (%d냥)") % [item_name("herb", g[0]), g[1], g[2]])
	opts.append(tr("다음에"))
	say([[name, tr("오늘은 이야기골에 좌판을 폈단다. 자라가 용궁 소식을 듣고 싶다고 하도 불러서 말이야.")],
		[name, tr("갓 따 온 톳이랑 미역이 있단다. 이웃 부탁에 쓰렴. 하루에 한 가지만 팔 수 있어.")]], func():
		ask(name, tr("무엇을 살까요? (가진 엽전 %d냥)") % coins, opts, func(i: int):
			if i < 0 or i >= STALL_GOODS.size():
				return
			var g: Array = STALL_GOODS[i]
			if coins < int(g[2]):
				say([[name, tr("엽전이 조금 모자라는구나. 다음에 또 오렴.")]], Callable())
				return
			coins -= int(g[2])
			var k := "herb." + String(g[0])
			req_bought[k] = int(req_bought.get(k, 0)) + int(g[1])
			d["sold"] = key
			save_requests()
			save_nb()
			save_progress()
			sfx("coin")
			say([[name, tr("자, 여기 있다. 바다 냄새 맡으며 맛있게 쓰렴.")],
				["", tr("%s %d줌을 샀어요. 이웃 부탁에 쓸 수 있어요. (도감에는 직접 딴 것만 올라가요)") % [item_name("herb", g[0]), int(g[1])]]], func():
				refresh_nb_marks()
				update_quest_text())))

# 토끼 언덕: 풀 덮인 둔덕(지름 약 3.4, 높이 약 1.1), 남쪽 비탈에 굴 입구와 흙 테두리, 굴 앞에 파낸 흙 (땅 y=0)
func burrow_hill_h(x: float, z: float) -> float:
	var blobs := [[0.0, -0.25, 0.95, 1.05], [0.6, 0.1, 0.6, 0.55], [-0.55, 0.05, 0.62, 0.5]]
	var h := 0.0
	for b in blobs:
		var dx := x - float(b[0])
		var dz := z - float(b[1])
		h = maxf(h, float(b[3]) * exp(-(dx * dx + dz * dz) / (float(b[2]) * float(b[2]))))
	var a := atan2(z, x)
	var edge := 1.75 * (1.0 + 0.08 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0))
	var t := clampf(Vector2(x, z).length() / edge, 0.0, 1.0)
	return h * (1.0 - pow(t, 3.0)) + 0.025 * sin(x * 9.0 + z * 4.0) * sin(z * 7.0 - x * 3.0) * (1.0 - t)

func burrow_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("burrow"):
		return prop_mesh_cache["burrow"]
	var st := MeshKit.begin()
	var nr := 14
	var na := 44
	var rows := []
	for ri in nr + 1:
		var t := float(ri) / nr
		var row := []
		for ai in na:
			var a := TAU * ai / na
			var edge := 1.75 * (1.0 + 0.08 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0))
			var x := cos(a) * edge * t
			var z := sin(a) * edge * t
			row.append(Vector3(x, burrow_hill_h(x, z) + 0.005, z))
		rows.append(row)
	var grass := Color(0.38, 0.58, 0.27)
	var grass2 := Color(0.5, 0.66, 0.32)
	var earth := Color(0.46, 0.34, 0.22)
	var colf := func(q: Vector3) -> Color:
		var k := clampf(q.y / 1.05, 0.0, 1.0)
		var nz := sin(q.x * 13.0 + q.z * 7.0) * sin(q.z * 11.0 - q.x * 5.0)
		var c0 := grass.lerp(grass2, 0.5 + 0.5 * nz)
		# 아래 둘레는 흙이 드러나고, 위는 볕에 바랜 풀빛
		c0 = earth.lerp(c0, smoothstep(0.0, 0.06, q.y))
		return c0.lightened(k * 0.12)
	for ri in nr:
		for ai in na:
			var a1 := (ai + 1) % na
			var p00: Vector3 = rows[ri][ai]
			var p01: Vector3 = rows[ri][a1]
			var p10: Vector3 = rows[ri + 1][ai]
			var p11: Vector3 = rows[ri + 1][a1]
			MeshKit.quad(st, p00, p10, p11, p01, colf.call(p00), colf.call(p10), colf.call(p11), colf.call(p01))
	# 굴 입구: 남쪽 비탈의 높이 0.3 쯤 되는 곳
	var hz := 0.0
	while hz < 1.6 and burrow_hill_h(0.0, hz) > 0.3:
		hz += 0.01
	var p := Vector3(0.0, burrow_hill_h(0.0, hz), hz)
	var e := 0.02
	var n := Vector3(-(burrow_hill_h(e, hz) - burrow_hill_h(-e, hz)) / (2.0 * e), 1.0, -(burrow_hill_h(0.0, hz + e) - burrow_hill_h(0.0, hz - e)) / (2.0 * e)).normalized()
	var u := Vector3(1, 0, 0)
	var v := n.cross(u).normalized()
	if v.y < 0.0:
		v = -v
	# 드러난 흙 테두리 → 굴 안쪽은 깊어질수록 새까맣게
	var dirt := Color(0.5, 0.37, 0.24)
	var rim := []
	var hole := []
	for i in 21:
		var a := TAU * i / 20.0
		var w := 1.0 + 0.06 * sin(a * 5.0)
		rim.append(p + n * 0.012 + u * cos(a) * 0.46 * w + v * sin(a) * 0.38 * w)
		hole.append(p + n * 0.02 + u * cos(a) * 0.3 * w + v * sin(a) * 0.25 * w)
	MeshKit.fan(st, p + n * 0.012, rim, dirt, dirt.darkened(0.1))
	MeshKit.fan(st, p + n * 0.02 - v * 0.03, hole, Color(0.03, 0.02, 0.015), Color(0.16, 0.1, 0.06))
	# 위쪽 테두리: 흙이 둥글게 솟은 입술
	for i in 11:
		var a0 := PI * 0.05 + PI * 0.9 * i / 11.0
		var a1 := PI * 0.05 + PI * 0.9 * (i + 1) / 11.0
		MeshKit.tube(st, p + n * 0.03 + u * cos(a0) * 0.33 + v * sin(a0) * 0.28, p + n * 0.03 + u * cos(a1) * 0.33 + v * sin(a1) * 0.28, 0.05, 0.05, dirt.darkened(0.05), 5)
	# 굴 앞에 파낸 흙 한 무더기와 흙 부스러기
	var clod := func(k: float, _q: Vector3) -> Color:
		return Color(0.42, 0.31, 0.2).lerp(Color(0.56, 0.43, 0.29), k)
	kit_mound(st, Vector3(0.05, 0.0, hz + 0.5), 0.42, [[0.0, 0.0, 0.22, 0.12], [0.15, 0.1, 0.14, 0.08]], 9, clod, 6, 24)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for k in 7:
		var cp := Vector3(r.randf_range(-0.6, 0.6), 0.02, hz + r.randf_range(0.3, 0.95))
		MeshKit.ball(st, cp, Vector3(0.04, 0.025, 0.035) * r.randf_range(0.7, 1.3), Color(0.45, 0.33, 0.22), 5, 3)
	# 꼭대기와 비탈의 풀포기
	for k in 26:
		var a := r.randf() * TAU
		var rr := r.randf_range(0.2, 1.4)
		var gx := cos(a) * rr
		var gz := sin(a) * rr
		if absf(gx) < 0.5 and gz > hz - 0.45 and gz < hz + 0.4:
			continue
		var gp := Vector3(gx, burrow_hill_h(gx, gz), gz)
		for b in 3:
			var ba := r.randf() * TAU
			MeshKit.leaf(st, gp, Vector3(cos(ba) * 0.3, 1.0, sin(ba) * 0.3), Vector3(-sin(ba), 0, cos(ba)), r.randf_range(0.14, 0.24), 0.03, grass.darkened(0.08).lerp(grass2, r.randf()), 0.3, "long")
	var m := MeshKit.finish(st)
	prop_mesh_cache["burrow"] = m
	return m

# 북돋운 두둑 한 줄 (길이 2.2, 폭 0.6, 땅 y=0)
func ridge_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("ridge"):
		return prop_mesh_cache["ridge"]
	var st := MeshKit.begin()
	var nx := 16
	var nz := 6
	for i in nx:
		for k in nz:
			var pts := []
			var cols := []
			for q in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var x := -1.1 + 2.2 * float(q[0]) / nx
				var zf := float(q[1]) / nz * 2.0 - 1.0
				var y := 0.13 * (1.0 - zf * zf) * (1.0 - pow(absf(x) / 1.1, 6.0)) + 0.01 * sin(x * 23.0 + zf * 5.0)
				pts.append(Vector3(x, maxf(y, 0.0) + 0.005, zf * 0.32))
				cols.append(Color(0.4, 0.29, 0.19).lerp(Color(0.52, 0.39, 0.26), 0.5 + 0.5 * sin(x * 17.0 + zf * 9.0)))
			MeshKit.quad(st, pts[0], pts[1], pts[2], pts[3], cols[0], cols[1], cols[2], cols[3])
	var m := MeshKit.finish(st)
	prop_mesh_cache["ridge"] = m
	return m

# 당근: 흙 위로 솟은 주황 어깨(가로 주름)와 깃털처럼 갈라진 잎. pulled 면 뽑아서 눕힌 뾰족한 당근 한 개 (땅 y=0)
func carrot_mesh(pulled: bool) -> ArrayMesh:
	var key := "carrot_pulled" if pulled else "carrot"
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var orange := Color(0.95, 0.5, 0.12)
	var ctrl := []
	if pulled:
		ctrl = [[0.0, 0.0, 0.006, 0.006], [0.06, 0.0, 0.02, 0.02], [0.16, 0.0, 0.035, 0.035], [0.25, 0.0, 0.045, 0.045], [0.3, 0.0, 0.042, 0.042], [0.315, 0.0, 0.02, 0.02]]
	else:
		ctrl = [[-0.04, 0.0, 0.04, 0.04], [0.02, 0.0, 0.048, 0.048], [0.06, 0.0, 0.044, 0.044], [0.075, 0.0, 0.02, 0.02]]
	var rings := []
	for rg in smooth_rings(ctrl, 3, true):
		var c: Vector3 = rg[0]
		rings.append([Vector3(0, c.z, 0), rg[1], rg[2]])
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 12, func(t: float, a: float) -> Color:
		var k := orange.lerp(Color(1.0, 0.6, 0.2), 0.3 * sin(a * 3.0))
		if fmod(t * 9.0, 1.0) < 0.14:
			k = k.darkened(0.18)
		if t > 0.9:
			k = k.lerp(Color(0.55, 0.55, 0.22), 0.6)
		return k)
	var top := Vector3(0, 0.315 if pulled else 0.075, 0)
	var r := RandomNumberGenerator.new()
	r.seed = 61 if pulled else 62
	for i in 6:
		var a := TAU * i / 6.0 + r.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45).normalized()
		var stem_len := r.randf_range(0.26, 0.38)
		var tip := top + d * stem_len
		MeshKit.tube(st, top, tip, 0.006, 0.004, Color(0.36, 0.56, 0.22), 4)
		var side := Vector3(-sin(a), 0, cos(a))
		for j in 3:
			var bp := top + d * stem_len * (0.45 + j * 0.25)
			for sg in [-1.0, 1.0]:
				MeshKit.leaf(st, bp, (d + side * sg * 0.9).normalized(), d, 0.1 - j * 0.015, 0.045, Color(0.3, 0.55, 0.2).lerp(Color(0.42, 0.64, 0.26), r.randf()), 0.2, "tooth")
		MeshKit.leaf(st, tip - d * 0.02, d, side, 0.06, 0.03, Color(0.34, 0.58, 0.22), 0.2, "tooth")
	var m := MeshKit.finish(st)
	if pulled:
		# 눕히기: 뿌리가 옆으로 (만든 축 y → x)
		var st2 := MeshKit.begin()
		kit_append(st2, m, Transform3D(Basis(Vector3(0, 0, 1), -PI / 2.0 + 0.12), Vector3(-0.15, 0.045, 0)))
		m = MeshKit.finish(st2)
	prop_mesh_cache[key] = m
	return m
