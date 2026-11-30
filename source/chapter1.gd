extends "res://core.gd"

# 1장: 흥부와 놀부. 맵 배치, 이야기 진행, 1장 미니게임.

var treasure_pos: Array = []   # 박을 탄 자리 (쌀, 비단, 금은보화 순서)

func chapter_id() -> String:
	return "ch1"

# 다른 마을 부탁을 말할 때 (흥부: 이야기를 끝낸 뒤, 강태공: 낚시를 배운 뒤)
func request_open(id: String) -> bool:
	match id:
		"heungbu_miyeok":
			return tales_done_list().has("ch1")
		"fisher_doldom":
			return fisher_met
	return false

func chapter_state() -> Dictionary:
	var vis := []
	for t in things:
		vis.append((t["node"] as Node3D).visible)
	return {
		"quest": quest, "herbs_found": herbs_found, "gourds_done": gourds_done, "pieces_found": pieces_found,
		"mischief": mischief, "mischief_done": mischief_done, "laundry_found": laundry_found,
		"hide_state": hide_state, "hiders_found": hiders_found, "axe_done": axe_done, "axe_lied": axe_lied,
		"helped_nolbu": helped_nolbu, "ending_id": ending_id, "treasure_pos": treasure_pos,
		"things_vis": vis, "jobs": job_counts, "park_dug": park_dug,
	}

func restore_chapter_state(d: Dictionary) -> void:
	quest = d.get("quest", Q_NOLBU)
	herbs_found = d.get("herbs_found", 0)
	gourds_done = d.get("gourds_done", 0)
	pieces_found = d.get("pieces_found", 0)
	mischief = d.get("mischief", {})
	mischief_done = d.get("mischief_done", 0)
	laundry_found = d.get("laundry_found", 0)
	hide_state = d.get("hide_state", 0)
	hiders_found = d.get("hiders_found", 0)
	axe_done = d.get("axe_done", false)
	axe_lied = d.get("axe_lied", false)
	helped_nolbu = d.get("helped_nolbu", false)
	ending_id = d.get("ending_id", "")
	job_counts = (d.get("jobs", {}) as Dictionary).duplicate()
	# 줍거나 나타난 물건들 (조각, 약초, 박, 빨래, 숨은 동생, 덤불)
	var vis: Array = d.get("things_vis", [])
	if vis.size() == things.size():
		for i in things.size():
			var t: Dictionary = things[i]
			var node: Node3D = t["node"]
			node.visible = vis[i]
			if t["kind"] == "bush" and not node.visible and bush_col != null:
				bush_col.disabled = true
	# 이야기에 따라 바뀐 마을 모습
	if quest == Q_RICE:
		(npcs["heungbu"] as Node3D).position = Vector3(12.2, 0, 9.8)
	if nolbu_gourd != null:
		nolbu_gourd.visible = quest == Q_NOLBU2
	(npcs["dokkaebi"] as Node3D).visible = quest >= Q_DOKKAEBI
	(npcs["sansin"] as Node3D).visible = axe_done
	if mischief.get("ong", 0) == 2:
		for c in ong_cracks:
			(c as Node3D).visible = false
	park_dug = d.get("park_dug", false)
	update_ditch_spot()
	var tp: Array = d.get("treasure_pos", [])
	treasure_pos = []
	for i in tp.size():
		treasure_pos.append(tp[i])
		spawn_treasure(i, tp[i])
	# 계절이 바뀌는 사이에 멈췄다면 박이 열린 뒤로 이어가요
	if quest == Q_SEASON or quest == Q_SEED:
		after_seed()

func build_chapter() -> void:
	load_south()
	make_world()
	make_village()
	make_forest()
	make_decor()

func after_ui() -> void:
	scatter_items()

func start_chapter() -> void:
	# 다시 올 때는 마을 이름만 짧게, 처음 올 때는 이야기 제목 카드
	if resumed:
		show_card(tr("흥부네 마을\n이어서 걸어요..."), 0.6, 1.6, Callable())
		return
	show_card(tr("흥부네 마을\n흥부와 놀부\n\n책장을 넘기자\n박꽃 핀 초가 마을이 펼쳐졌어요."), 1.0, 4.0, func():
		if not walk_hint_seen:
			show_walk_hint())
# 박: 골 진 둥근 박, 꼭지, 땅에 깔린 덩굴과 잎, 하얀 박꽃 (core.gd gourd_mesh, 한 덩어리)
func make_gourd_visual(g: Node3D, c: Color, radius: float) -> void:
	var mi := kit_instance(g, gourd_mesh(c))
	mi.scale = Vector3.ONE * radius
	mi.rotation.y = fmod(g.position.x * 1.7 + g.position.z * 0.9, TAU)

# 처마 밑 제비 둥지: 진흙 덩이로 쌓은 사발 + 입 벌린 아기 제비 셋 (core.gd nest_mesh, 한 덩어리)
func make_nest_visual(n: Node3D) -> void:
	var root := Node3D.new()
	# 흥부네 처마 밑, 앞쪽 왼편 기둥에 붙어 있어요
	root.position = Vector3(0.12, 1.98, -0.5)
	root.scale = Vector3(1.45, 1.45, 1.45)
	n.add_child(root)
	add_mbox(root, dark_wood_mat, Vector3(0.7, 0.06, 0.45), Vector3(0, -0.22, 0))
	kit_instance(root, nest_mesh())

# 약초: 가는 줄기, 톱니 잎, 보랏빛 도라지꽃
func make_herb_visual(h: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(h.position.x * 7.0 + h.position.z)
	var items := leaf_items(Vector3.ZERO, 6, 0.28, r, Color(0.26, 0.52, 0.24))
	var stem := make_color(Color(0.3, 0.5, 0.22))
	for i in 4:
		var a := i * TAU / 4.0 + r.randf() * 0.5
		var top := Vector3(cos(a) * 0.18, r.randf_range(0.55, 0.85), sin(a) * 0.18)
		add_beam(h, stem, Vector3(0, 0.02, 0), top, 0.035, 0.035)
		items.append([top * 0.55, Vector3(0.18, 0.04, 0.1), Color(0.34, 0.6, 0.28), Vector3(0, -rad_to_deg(a), 25)])
		var fc := Color(0.66, 0.45, 0.92) if i % 2 == 0 else Color(0.95, 0.5, 0.75)
		for k in 5:
			var b := k * TAU / 5.0
			items.append([top + Vector3(cos(b) * 0.07, 0.02, sin(b) * 0.07), Vector3(0.09, 0.05, 0.09), fc])
		items.append([top + Vector3(0, 0.04, 0), Vector3(0.05, 0.05, 0.05), Color(1.0, 0.95, 0.6)])
	add_blobs(h, items)
	# 뿌리 쪽 흙더미
	add_blobs(h, [[Vector3(0, 0.02, 0), Vector3(0.6, 0.12, 0.6), Color(0.45, 0.33, 0.22)]], null, true)

# 놀부가 흩뜨려 놓은 빨래: 구겨진 천 더미 + 저고리 한 벌
func make_laundry_pile(n: Node3D) -> void:
	var mi := kit_instance(n, laundry_pile_mesh(int(absf(n.position.x * 3.0 + n.position.z))))
	mi.rotation.y = fmod(n.position.x * 1.3, TAU)

# 김 서방네 호박: 골 깊은 늙은 호박 + 각진 꼭지 + 바닥 잎과 덩굴 (core.gd pumpkin_mesh, 한 덩어리)
func make_pumpkin(pos: Vector3, s: float, r: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * s
	root.rotation.y = r.randf() * TAU
	add_child(root)
	kit_instance(root, pumpkin_mesh())

# 박 첨지네 논: 논두렁 + 찰랑이는 물 + 줄 맞춘 모
func make_paddy(center: Vector3, w: float, d: float) -> void:
	# 모서리가 둥근 흙 논두렁 (풀이 자란 둑, 동쪽 물꼬 자리는 끊김)
	kit_instance(self, paddy_bank_mesh(w / 2.0, d / 2.0), center)
	var mud := add_mbox(self, make_color(Color(0.62, 0.52, 0.38)), Vector3(w - 0.3, 0.04, d - 0.3), center + Vector3(0, 0.02, 0))
	mud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paddy_mud = mud
	# 물이 끊겨 쩍쩍 갈라진 논바닥
	var cst := MeshKit.begin()
	var cr := RandomNumberGenerator.new()
	cr.seed = 9
	for k in 26:
		var p := Vector3(cr.randf_range(-w / 2.0 + 0.3, w / 2.0 - 0.3), 0.043, cr.randf_range(-d / 2.0 + 0.3, d / 2.0 - 0.3))
		var ang := cr.randf() * TAU
		for q in 4:
			ang += cr.randf_range(-0.9, 0.9)
			var p2 := p + Vector3(cos(ang), 0, sin(ang)) * cr.randf_range(0.25, 0.5)
			p2.x = clampf(p2.x, -w / 2.0 + 0.2, w / 2.0 - 0.2)
			p2.z = clampf(p2.z, -d / 2.0 + 0.2, d / 2.0 - 0.2)
			var sd := (p2 - p).normalized().cross(Vector3.UP) * 0.012
			var cc := Color(0.36, 0.28, 0.19)
			MeshKit.quad(cst, p - sd, p + sd, p2 + sd * 0.5, p2 - sd * 0.5, cc, cc, cc, cc)
			p = p2
	paddy_cracks = kit_instance(self, MeshKit.finish(cst), center)
	paddy_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wtr := add_mbox(self, water_material(2, Vector4(center.x, center.z, w / 2.0 - 0.2, d / 2.0 - 0.2), Color(0.36, 0.44, 0.36), Color(0.52, 0.6, 0.48), Vector2.ZERO, 0.25), Vector3(w - 0.3, 0.02, d - 0.3), center + Vector3(0, 0.08, 0))
	wtr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paddy_water = wtr
	paddy_area = Vector4(center.x, center.z, w / 2.0 - 0.15, d / 2.0 - 0.15)
	# 줄 맞춰 심은 푸른 벼 포기 (잎 한 장 한 장 입체, 모양 세 가지를 멀티메시로 가볍게)
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var nx := 9
	var spots := [[], [], []]
	for ix in nx:
		for iz in nx:
			var p := center + Vector3(-w / 2.0 + 0.55 + ix * (w - 1.1) / (nx - 1), 0.08, -d / 2.0 + 0.55 + iz * (d - 1.1) / (nx - 1))
			p += Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(-0.05, 0.05))
			spots[(ix + iz * 2) % 3].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.85, 1.1)), p))
	for v in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rice_mesh(1, v)
		mm.instance_count = spots[v].size()
		for k in spots[v].size():
			mm.set_instance_transform(k, spots[v][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = kit_material()
		add_child(mmi)
	house_rects.append(Rect2(center.x - w / 2.0 - 0.3, center.z - d / 2.0 - 0.3, w + 0.6, d + 0.6))
	make_ditch_spot(center, w / 2.0)

func spawn_rice(pile: Node3D) -> void:
	for i in 3:
		var p := Vector3((i - 1) * 0.85, 0, rng.randf_range(-0.2, 0.2))
		var sack := kit_instance(pile, gamani_mesh(), p)
		sack.rotation.y = rng.randf_range(-0.25, 0.25)
	kit_instance(pile, rice_heap_mesh(), Vector3(0, 0, 0.75))

func spawn_silk(pile: Node3D) -> void:
	var silk := [Color(0.85, 0.2, 0.3), Color(0.2, 0.4, 0.8), Color(0.95, 0.75, 0.2), Color(0.3, 0.65, 0.4), Color(0.75, 0.45, 0.85)]
	var y := 0.2
	for i in 5:
		var roll := add_mcyl(pile, glossy_mat(silk[i]), 0.2, 0.2, 1.3, Vector3(-0.42 + (i % 2) * 0.42 + (0.21 if i >= 2 else 0.0), y + (i / 2) * 0.38, 0))
		roll.rotation.z = PI / 2.0
		add_mcyl(pile, glossy_mat(Color(0.95, 0.8, 0.3)), 0.205, 0.205, 0.08, roll.position).rotation.z = PI / 2.0

func spawn_gold(pile: Node3D) -> void:
	var gold := glossy_mat(Color(1.0, 0.78, 0.2))
	gold.metallic = 0.7
	gold.roughness = 0.25
	# 열린 궤짝
	add_mbox(pile, dark_wood_mat, Vector3(1.2, 0.6, 0.8), Vector3(0, 0.3, 0))
	var lid := add_mbox(pile, make_color(Color(0.65, 0.18, 0.15)), Vector3(1.2, 0.08, 0.8), Vector3(0, 0.85, -0.55))
	lid.rotation.x = -1.1
	for sx in [-0.55, 0.55]:
		add_mbox(pile, gold, Vector3(0.06, 0.62, 0.82), Vector3(sx, 0.31, 0))
	# 궤짝에 수북한 엽전·보석 더미
	kit_instance(pile, treasure_heap_mesh(), Vector3(0, 0.58, 0)).material_override = treasure_material()
	# 말굽 은덩이와 엽전 꾸러미
	for i in 3:
		var ing := kit_instance(pile, ingot_mesh(Color(0.86, 0.88, 0.92) if i % 2 == 0 else Color(1.0, 0.8, 0.3)), Vector3(-0.9 + i * 0.27, 0, 0.75))
		ing.material_override = treasure_material()
		ing.rotation.y = 0.3 * (i - 1)
	for i in 3:
		for k in 5:
			add_mcyl(pile, gold, 0.12, 0.12, 0.035, Vector3(0.75 + i * 0.28, 0.02 + k * 0.04, 0.7 - i * 0.1))

func make_signpost(pos: Vector3) -> void:
	var sign := make_spot(pos, "gate", "", "", true)
	add_mcyl(sign, dark_wood_mat, 0.07, 0.08, 1.9, Vector3(0, 0.95, 0))
	var board := add_mbox(sign, plank_mat, Vector3(1.7, 0.42, 0.08), Vector3(0, 1.62, 0))
	board.rotation.z = -0.05
	var lab := Label3D.new()
	lab.text = tr("남쪽 갈림길\n이야기골(집 마을)\n오누이 고갯길")
	lab.font = font
	lab.font_size = 34
	lab.modulate = Color(0.25, 0.14, 0.08)
	lab.outline_size = 0
	lab.position = Vector3(0, 1.62, 0.05)
	lab.pixel_size = 0.0034
	lab.double_sided = false
	sign.add_child(lab)
	# 뒤쪽(마을 쪽)에서도 글이 바로 읽히게 한 장 더
	var lab2 := lab.duplicate() as Label3D
	lab2.rotation.y = PI
	lab2.position.z = -0.05
	sign.add_child(lab2)
	add_tag(sign, tr("이야기골, 오누이 고갯길 가는 길"), 2.4)

func make_border(r: RandomNumberGenerator) -> void:
	# 보이지 않는 벽 바깥에 나무와 덤불을 둘러 심어, 마을이 숲에 감싸인 것처럼
	var side := MAP_HALF + 2.5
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
			if edge == 1 and absf(p.x + 2.0) < 4.5:
				continue
			make_tree(p)
			if r.randf() < 0.5:
				make_tree(p + Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)) + p.normalized() * 4.0)
		t += r.randf_range(4.5, 6.5)
	# 다음 이야기로 가는 남쪽 길목
	make_jangseung(Vector3(-4.7, 0, 37.5), false)
	make_jangseung(Vector3(0.7, 0, 37.5), true)
	# 남쪽 길 끝(두 장승 사이 빛나는 동그라미): 걸어 들어가면 버드나무 길 따라 이야기골로
	add_exit(Vector3(-2.0, 0, 37.7), 1.9, "home", tr("이야기골 가는 길"))

func make_paths() -> void:
	make_dirt_path([Vector2(-2.0, -13.6), Vector2(-2.3, -8.0), Vector2(-1.6, -2.5), Vector2(-2.3, 3.5), Vector2(-1.8, 8.0), Vector2(-2.4, 12.5), Vector2(-2.0, 18.0), Vector2(-2.7, 25.0), Vector2(-1.7, 32.0), Vector2(-2.2, 39.0), Vector2(-2.0, 48.0)], 2.5, 1.0)
	# 남쪽 갈림길: 왼쪽은 연못 낚시터, 오른쪽은 최 영감네 논
	make_dirt_path([Vector2(-2.3, 30.0), Vector2(-6.0, 31.2), Vector2(-10.5, 30.6), Vector2(-15.4, 31.0)], 1.8, 7.0)
	make_dirt_path([Vector2(-1.8, 29.0), Vector2(3.5, 30.0), Vector2(9.5, 29.4), Vector2(15.0, 30.4), Vector2(19.0, 31.0)], 1.8, 9.0)
	make_dirt_path([Vector2(-12.2, 6.4), Vector2(-7.5, 8.4), Vector2(-2.0, 8.0), Vector2(4.0, 7.5), Vector2(9.5, 8.4), Vector2(14.5, 8.0), Vector2(19.6, 8.6), Vector2(20.4, 13.5), Vector2(19.8, 17.6)], 2.3, 4.0)

func make_creek() -> void:
	var line := []
	var x := -45.0
	while x <= 45.0:
		line.append(Vector2(x, creek_z(x)))
		x += 0.8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var ha := creek_half(a.x)
		var hb := creek_half(b.x)
		var quad := [[Vector3(a.x, 0.03, a.y - ha), Vector2((a.x + 45.0) / 90.0, 0)], [Vector3(a.x, 0.03, a.y + ha), Vector2((a.x + 45.0) / 90.0, 1)], [Vector3(b.x, 0.03, b.y - hb), Vector2((b.x + 45.0) / 90.0, 0)], [Vector3(b.x, 0.03, b.y + hb), Vector2((b.x + 45.0) / 90.0, 1)]]
		for k in [0, 2, 1, 1, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = water_material(0, Vector4(0, 0, 1, 1), Color(0.13, 0.4, 0.6), Color(0.42, 0.72, 0.82), Vector2(0.06, 0.0), 0.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func make_gourd_at(pos: Vector3, c: Color, radius: float) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	add_child(g)
	make_gourd_visual(g, c, radius)
	g.set_meta("radius", radius)
	add_tag(g, tr("박"), radius * 2.0 + 0.7)
	g.visible = false
	return g

func make_world() -> void:
	make_surface_materials()
	make_light_and_sky()

	var full := MAP_HALF * 2.0
	var none := Color(0, 0, 0, 0)
	var ground_col := add_solid(Vector3(0, -0.5, 0), Vector3(full, 1, full), Color(0.45, 0.7, 0.35))
	(ground_col.get_parent().get_child(0) as MeshInstance3D).material_override = ground_mat
	add_solid(Vector3(0, 2, -MAP_HALF), Vector3(full, 8, 1), none)
	add_solid(Vector3(0, 2, MAP_HALF), Vector3(full, 8, 1), none)
	add_solid(Vector3(-MAP_HALF, 2, 0), Vector3(1, 8, full), none)
	add_solid(Vector3(MAP_HALF, 2, 0), Vector3(1, 8, full), none)

	# 숲 바닥, 개울, 다리, 길
	make_creek()
	make_creek_spot()
	add_box(self, Color(0.55, 0.4, 0.25), Vector3(3, 0.2, 4), Vector3(-2, 0.1, -15.5)).material_override = plank_mat
	# 개울은 다리로만 건널 수 있어요 (점프로도 못 넘는 보이지 않는 벽, 다리 자리만 비워 둠)
	var creek_left_len := (-3.5) - (-MAP_HALF)
	var creek_right_len := MAP_HALF - (-0.5)
	add_solid(Vector3(-MAP_HALF + creek_left_len / 2.0, 2, -15.5), Vector3(creek_left_len, 5, 3), none)
	add_solid(Vector3(-0.5 + creek_right_len / 2.0, 2, -15.5), Vector3(creek_right_len, 5, 3), none)
	make_paths()

func make_village() -> void:
	# 놀부네
	make_house(Vector3(14, 0, 2), Vector3(9, 4, 6), Color(0.95, 0.93, 0.86), Color(0.28, 0.3, 0.36), "tile")
	make_npc("nolbu", tr("놀부"), Color(0.6, 0.2, 0.45), Vector3(14, 0, 7.5), 1.15, true)
	make_npc("wife", tr("놀부 마누라"), Color(0.75, 0.3, 0.3), Vector3(10.5, 0, 7.8), 1.0, true)
	nolbu_gourd = make_gourd_at(Vector3(19, 0, 8.5), Color(0.6, 0.68, 0.4), 1.7)
	make_npc("dokkaebi", tr("도깨비"), Color(0.2, 0.55, 0.6), Vector3(19, 0, 8.5), 1.3, false).visible = false

	# 흥부네
	hut = make_house(Vector3(-13, 0, -2), Vector3(4.5, 2.8, 3.5), Color(0.8, 0.74, 0.64), Color(0.6, 0.53, 0.38), "thatch")
	make_hut_shabby(hut)
	make_npc("heungbu", tr("흥부"), Color(0.85, 0.6, 0.35), Vector3(-12, 0, 2.5), 1.0, true)
	make_npc("kid1", tr("첫째"), Color(0.95, 0.75, 0.5), Vector3(-16.5, 0, 4), 0.7, true)
	make_npc("kid2", tr("막내"), Color(0.98, 0.82, 0.6), Vector3(-9, 0, 5), 0.55, true)
	var nest := make_spot(Vector3(-15.2, 0, 0.7), "nest", "", "", true)
	add_tag(nest, tr("제비 둥지"), 3.4)
	make_nest_visual(nest)
	for pos in [Vector3(-6.5, 0, -3), Vector3(-5, 0, 0), Vector3(-6.5, 0, 3)]:
		add_thing(make_gourd_at(pos, Color(0.82, 0.9, 0.62), 1.2), "gourd", "")

	# 장터
	add_solid(Vector3(20, 1, 19.2), Vector3(4, 2, 1.2), Color(0, 0, 0, 0))
	make_stall(Vector3(20, 0, 19.2))
	make_npc("merchant", tr("장터 상인"), Color(0.3, 0.5, 0.35), Vector3(20, 0, 21.2), 1.0, true)

	# 놀부 심술에 당한 마을 사람들
	make_npc("dori", tr("돌이"), Color(0.9, 0.8, 0.45), Vector3(9, 0, 19), 0.6, true)
	make_npc("suni", tr("순이 엄마"), Color(0.55, 0.65, 0.85), Vector3(-9, 0, -12), 1.0, true)
	make_npc("kim", tr("김 서방"), Color(0.5, 0.45, 0.3), Vector3(-24, 0, 15), 1.0, true)
	make_npc("ong", tr("옹기 할멈"), Color(0.6, 0.5, 0.55), Vector3(27, 0, -9), 0.9, true)
	make_npc("park", tr("박 첨지"), Color(0.4, 0.5, 0.55), Vector3(-31, 0, -5), 1.0, true)
	var pr := RandomNumberGenerator.new()
	pr.seed = 15
	for pos in [Vector3(-26.5, 0, 16.8), Vector3(-22.3, 0, 17), Vector3(-25, 0, 18.5)]:
		make_pumpkin(pos, 1.25, pr)
	var ong_jars := StaticBody3D.new()
	add_child(ong_jars)
	var crack := make_color(Color(0.15, 0.1, 0.08))
	for pos in [Vector3(29, 0, -10), Vector3(29.8, 0, -8.6), Vector3(28.6, 0, -7.6)]:
		make_jar(ong_jars, pos, 1.05, Color(0.42, 0.25, 0.15))
		# 놀부가 차서 생긴 금
		var c0: Vector3 = pos + Vector3(-0.1, 0.85, 0.5)
		ong_cracks.append(add_beam(self, crack, c0, c0 + Vector3(0.12, -0.2, 0.02), 0.025, 0.02))
		ong_cracks.append(add_beam(self, crack, c0 + Vector3(0.12, -0.2, 0.02), c0 + Vector3(0.02, -0.4, 0.04), 0.025, 0.02))
	make_paddy(Vector3(-34.5, 0, -3), 6.0, 6.0)
	for pos in [Vector3(-14, 0, -13.2), Vector3(-21, 0, -17.6), Vector3(5, 0, -13.2)]:
		var cloth := make_spot(pos, "laundry", "", tr("빨래"), false)
		make_laundry_pile(cloth)

	# 품팔이 터
	var well := make_spot(Vector3(4, 0, -3), "job", "water", tr("우물"), true)
	make_well_visual(well)
	add_solid(Vector3(4, 0.45, -3), Vector3(1.4, 0.9, 1.4), Color(0, 0, 0, 0))
	var straw := make_spot(Vector3(-17.5, 0, 8.5), "job", "shoes", tr("짚더미"), true)
	make_haystack_visual(straw)
	add_solid(Vector3(-17.5, 0.4, 8.5), Vector3(1.6, 0.8, 1.2), Color(0, 0, 0, 0))
	var stump := make_spot(Vector3(15, 0, -19.5), "job", "wood", tr("나무터"), true)
	make_spot(Vector3(3, 0, 5.4), "job", "gam", tr("감나무"), true)
	make_stump_visual(stump)
	add_solid(Vector3(15, 0.35, -19.5), Vector3(1.0, 0.7, 1.0), Color(0, 0, 0, 0))

	# 숨바꼭질하는 흥부네 동생들
	for pos in [Vector3(18.6, 0, -2.6), Vector3(-23.4, 0, 6.6), Vector3(5.2, 0, 12.4), Vector3(-4.4, 0, -13)]:
		var kid := make_spot(pos, "hider", "", "", false)
		make_person(kid, "kid", Color(0.98, 0.78, 0.5), false)
		kid.scale = Vector3(0.5, 0.5, 0.5)

	# 마을 나무
	for pos in [Vector3(5, 0, 14), Vector3(-22, 0, 8), Vector3(24, 0, -6), Vector3(-26, 0, 22), Vector3(30, 0, 18), Vector3(8, 0, -8), Vector3(-20, 0, -9)]:
		make_tree(pos)

	# 바위 (점프해서 올라가요)
	add_solid(Vector3(29, 0.55, 7.5), Vector3(1.8, 1.1, 1.8), Color(0, 0, 0, 0))
	add_solid(Vector3(30.8, 1.1, 5.6), Vector3(2.4, 2.2, 2.4), Color(0, 0, 0, 0))
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	make_rock(Vector3(29, 0.45, 7.5), Vector3(2.0, 1.25, 2.0), rr)
	make_rock(Vector3(30.8, 1.0, 5.6), Vector3(2.6, 2.4, 2.6), rr)

	# 이웃 초가집들과 살림살이
	make_house(Vector3(-28, 0, 10), Vector3(4.6, 2.4, 3.4), Color(0.94, 0.9, 0.82), Color(0.8, 0.66, 0.3), "thatch")
	make_house(Vector3(30, 0, -3), Vector3(4.4, 2.3, 3.4), Color(0.93, 0.89, 0.8), Color(0.8, 0.66, 0.3), "thatch")
	make_house(Vector3(-10, 0, 22), Vector3(4.8, 2.4, 3.5), Color(0.95, 0.91, 0.83), Color(0.8, 0.66, 0.3), "thatch")
	make_jangdok(Vector3(7.8, 0, -2.7), rr)
	make_laundry(Vector3(-19.4, 0, 0.9), Vector3(-17.0, 0, 0.9))
	make_laundry(Vector3(-13.2, 0, 25.0), Vector3(-6.8, 0, 25.0))
	make_basket(Vector3(-10.3, 0, 0.9), 1.0, Color(0.95, 0.55, 0.15))
	make_basket(Vector3(-25.2, 0, 13.0), 0.9, Color(0.4, 0.7, 0.3))
	make_basket(Vector3(-7.1, 0, 25.5), 1.1, Color(0, 0, 0, 0))
	make_sieve(Vector3(-11.6, 0, -4.15), PI)
	make_sieve(Vector3(27.6, 0, -1.25), 0.3)
	make_bench(Vector3(8.6, 0, 11.6), 0.2)
	make_trellis(Vector3(-10.0, 0, 11.9), Vector3(-7.0, 0, 11.9), rr)

	# 숨은 이야기 조각
	var piece_pos := [Vector3(14, 0, -6.5), Vector3(-31, 0, -12), Vector3(-9, 0, -36), Vector3(-27.5, 0, 23.5), Vector3(35, 0, 33), Vector3(30.8, 2.2, 5.6)]
	for i in piece_pos.size():
		var p := make_spot(piece_pos[i], "piece", str(i), "", true)
		make_piece_visual(p)
	make_south()
	make_wild_spots("ch1")


# ---------- 약초 도감 (6종, 종류마다 3번, 캐면 3분 뒤 다시 자라요) ----------
func wild_keep_clear() -> Array:
	var out := []
	for h in HERBS:
		if h["place"] == "ch1":
			out += h["spots"]
	return out

func laundry_spot(seg: int) -> Vector3:
	var ranges := [[-35.0, -15.0], [-13.0, 12.0], [14.0, 35.0]]
	var rg: Array = ranges[seg % 3]
	for i in 40:
		var x := rng.randf_range(rg[0], rg[1])
		if absf(x + 2.0) < 3.0:
			continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := Vector3(x, 0, creek_z(x) + side * (creek_half(x) + rng.randf_range(1.2, 2.2)))
		if ground_ok(p):
			return p
	return Vector3(rng.randf_range(rg[0], rg[1]), 0, -13.0)

func scatter_items() -> void:
	# 물리 세상이 준비될 때까지 잠깐 기다려요
	await get_tree().physics_frame
	await get_tree().physics_frame
	rng.randomize()
	for t in things:
		var node: Node3D = t["node"]
		var kind: String = t["kind"]
		var radius := 0.0
		if kind == "piece" and node.position.y < 0.5:
			radius = SCATTER_PIECE
		elif kind == "herb":
			radius = SCATTER_HERB
		elif kind == "wild" and node.position.x < 36.0:
			radius = SCATTER_HERB
		if kind == "laundry":
			node.position = laundry_spot(laundry_seg)
			laundry_seg += 1
		if radius > 0.0:
			if not node.has_meta("anchor"):
				node.set_meta("anchor", node.position)
			node.position = random_near(node.get_meta("anchor"), radius)


# ---------- 이야기 조각 7개: 놀부는 왜 놀부가 되었을까 ----------
func get_piece_id(id: int, extra: String) -> void:
	pieces_found += 1
	update_quest_text()
	var first: bool = not story_read[id]
	story_read[id] = true
	save_south()
	var st: Dictionary = STORY[id]
	var found := []
	if extra != "":
		found.append(["", extra])
	found.append([tr("이야기 조각 “%s”") % st["title"], st["text"]])
	if first:
		found.append(["", tr("새 이야기 조각을 찾았어요! 도감의 '이야기'에서 다시 읽을 수 있어요. (%d/%d)") % [story_count(), STORY.size()]])
	if pieces_found >= PIECE_TOTAL:
		found.append([tr("이야기 조각"), tr("일곱 조각이 하나로 이어졌어요.\n놀부의 욕심 뒤에는, 동생들을 지키고 싶었던 겁 많은 형이 있었어요.")])
	say(found, Callable())


# ---------- 마을 안에서 하는 3D 미니게임 (우물, 나무하기, 낚시) ----------
func world_pose(delta: float) -> void:
	if scene_pose():
		return
	match mg_type:
		"wood3d":
			var t: float = w.get("chop", 0.0)
			var arm := Vector3(lerpf(-2.75, -0.85, t), lerpf(0.12, 0.28, t), lerpf(-0.55, -0.08, t))
			pose_custom(arm, arm, lerpf(-0.14, 0.32, t), 0.18 + t * 0.15)
			var sh := (bone_world("armL") + bone_world("armR")) * 0.5
			place_tool((((bone_world("handL") + bone_world("handR")) * 0.5) - sh).normalized() + Vector3(0, 0.25 * (1.0 - t), 0))
		"well3d":
			var ph: float = w.get("pull_anim", 0.0)
			var reach := -1.35 - 0.35 * sin(ph)
			var reach2 := -1.35 + 0.35 * sin(ph)
			pose_custom(Vector3(reach, 0.25, -0.7), Vector3(reach2, 0.25, -0.7), 0.15, 0.15)
		"fish":
			var jerk: float = w.get("jerk", 0.0)
			var fight := 0.0
			if mg_step >= 2:
				fight = sin(anim_t * 18.0) * 0.06
			pose_custom(Vector3(-0.5, 0.45, -0.3), Vector3(-1.05 - jerk * 0.6 + fight, 0.3, -0.85 + jerk * 0.3), 0.06 - jerk * 0.1, 0.12)
			var fwd := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
			place_tool((fwd * 0.75 + Vector3(0, 0.62 + jerk * 0.5, 0)).normalized())

# --- 효과 ---

func chips3d(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.09, 0.03, 0.05)
	mesh.material = make_color(Color(0.9, 0.74, 0.5))
	p.mesh = mesh
	p.amount = 22
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12, 0)
	p.angular_velocity_min = -720
	p.angular_velocity_max = 720
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# ---------- 나무하기: 타이밍 맞춰 도끼로 쩍! ----------
func start_wood3d() -> void:
	var stump := job_spot("wood")
	var s := stump.position
	start_game("wood3d", {"world": true, "art": "world", "title": tr("막대가 초록 칸에 왔을 때 눌러서\n도끼로 장작을 쪼개요!"), "goal": 6}, job_done)
	world_game_begin(s + Vector3(0, 0, 1.15), s, s + Vector3(2.5, 2.1, 2.8), s + Vector3(0, 0.75, 0.35), stump)
	if stump.has_meta("axe"):
		world_hide(stump.get_meta("axe"))
	hold_tool("axe")
	w["chop"] = 0.0
	w["busy"] = false
	w["stump"] = s
	wood_new_log()

func job_spot(id: String) -> Node3D:
	for t in things:
		if t["kind"] == "job" and t["id"] == id:
			return t["node"]
	return self

func wood_new_log() -> void:
	# 게임이 끝난 뒤 늦게 불리면 아무것도 안 해요
	if not mg_active or mg_type != "wood3d" or not w.has("stump"):
		return
	var s: Vector3 = w["stump"]
	var lg := Node3D.new()
	lg.position = s + Vector3(0, 0.72, 0)
	world_node(lg)
	var body := add_mcyl(lg, dark_wood_mat, 0.2, 0.21, 0.52, Vector3(0, 0.26, 0))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var cap := add_mcyl(lg, endgrain_mat(), 0.195, 0.195, 0.01, Vector3(0, 0.525, 0))
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w["log"] = lg
	pop3d(lg, true)

func wood_marker() -> float:
	return sin(mg_phase)

func wood_zone() -> float:
	return maxf(0.08, 0.2 - mg_count * 0.018)

func update_wood3d(delta: float) -> void:
	if not w.get("busy", false):
		mg_phase += delta * (2.0 + mg_count * 0.32)
	mg_progress = float(mg_count) / float(mg_cfg["goal"])
	mg_info.text = tr("장작 %d/%d | 남은 기회 %d") % [mg_count, mg_cfg["goal"], mg_lives]

func wood_strike() -> void:
	if w.get("busy", false) or not mg_active:
		return
	w["busy"] = true
	var hit := absf(wood_marker()) < wood_zone()
	var tw := create_tween()
	tw.tween_method(func(v): w["chop"] = v, 0.0, 1.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): wood_impact(hit))
	tw.tween_interval(0.18)
	tw.tween_method(func(v): w["chop"] = v, 1.0, 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		w["busy"] = false
		if hit and mg_active:
			wood_new_log())

func wood_impact(hit: bool) -> void:
	var lg: Node3D = w.get("log")
	if lg == null or not is_instance_valid(lg):
		return
	var top := lg.global_position + Vector3(0, 0.5, 0)
	if hit:
		mg_count += 1
		sfx("crack", rng.randf_range(0.95, 1.1))
		sfx("saw", 1.4)
		hit_stop(0.07)
		shake(12)
		cam_kick = 0.35
		chips3d(top)
		flash(Color(1, 0.95, 0.8))
		var at := cam.unproject_position(top)
		float_text([tr("쩍!"), tr("탁!"), tr("쩌억!")][mg_count % 3], at, Color(1, 0.95, 0.75), 1.5)
		burst(at, Color(1, 0.85, 0.4), 10)
		# 통나무가 반으로 갈라져 양쪽으로 날아가요
		lg.visible = false
		for sx in [-1.0, 1.0]:
			var half := Node3D.new()
			half.position = lg.global_position + Vector3(sx * 0.1, 0, 0)
			add_child(half)
			var hm := add_mcyl(half, dark_wood_mat, 0.2, 0.21, 0.52, Vector3(0, 0.26, 0))
			hm.scale = Vector3(0.5, 1, 1)
			add_mbox(half, endgrain_mat(), Vector3(0.01, 0.5, 0.38), Vector3(-sx * 0.0, 0.26, 0))
			var dest := half.position + Vector3(sx * rng.randf_range(0.7, 1.0), -0.6, rng.randf_range(-0.3, 0.3))
			var tw := half.create_tween()
			tw.tween_property(half, "position", half.position + Vector3(sx * 0.4, 0.55, 0), 0.18).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(half, "rotation", Vector3(0, 0, -sx * 1.4), 0.5)
			tw.tween_property(half, "position", dest, 0.3).set_ease(Tween.EASE_IN)
			tw.tween_property(half, "scale", Vector3(0.01, 0.01, 0.01), 0.35)
			tw.tween_callback(half.queue_free)
		lg.queue_free()
	else:
		mg_lives -= 1
		mg_perfect = false
		sfx("bad")
		sfx("tick", 0.6)
		shake(6)
		var at2 := cam.unproject_position(top)
		float_text(tr("빗나갔어요!"), at2, Color(1, 0.6, 0.5), 1.1)
		var tw2 := lg.create_tween()
		tw2.tween_property(lg, "rotation:z", 0.25, 0.06)
		tw2.tween_property(lg, "rotation:z", -0.18, 0.08)
		tw2.tween_property(lg, "rotation:z", 0.0, 0.12)


# ---------- 우물: 두레박을 당겨 물 길어 올리기 ----------
func start_well3d() -> void:
	var well := job_spot("water")
	var p := well.position
	start_game("well3d", {"world": true, "art": "world", "title": tr("손가락으로 위로 살살, 여러 번 쓸어 줄을 당겨요\n홱 잡아채면 물이 쏟아져요!")}, job_done)
	world_game_begin(p + Vector3(0, 0, 1.3), p, p + Vector3(-2.2, 2.4, 3.0), p + Vector3(0, 0.8, 0), well)
	for k in ["bucket", "rope"]:
		if well.has_meta(k):
			world_hide(well.get_meta(k))
	var bk := Node3D.new()
	bk.position = p + Vector3(0.2, WELL_TOP, 0)
	world_node(bk)
	add_mcyl(bk, wood_mat, 0.17, 0.14, 0.26, Vector3(0, -0.13, 0))
	add_mcyl(bk, make_color(Color(0.3, 0.22, 0.14)), 0.175, 0.175, 0.03, Vector3(0, -0.02, 0))
	var wtr := add_mcyl(bk, water_material(1, Vector4(0, 0, 0.15, 0.15), Color(0.2, 0.45, 0.6), Color(0.45, 0.7, 0.8), Vector2.ZERO, 0.0), 0.15, 0.15, 0.01, Vector3(0, -0.24, 0))
	w["bucket"] = bk
	w["water_disc"] = wtr
	var rope := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.025, 1.0, 0.025)
	rope.mesh = rb
	rope.material_override = make_color(Color(0.75, 0.62, 0.4))
	world_node(rope)
	w["rope"] = rope
	w["pulley"] = p + Vector3(0.2, 1.75, 0)
	w["well"] = well
	w["y"] = WELL_TOP
	w["water"] = 0.0
	w["sway"] = 0.0
	w["state"] = "lower"
	w["timer"] = 0.0
	w["fill"] = 0.0
	w["pull_anim"] = 0.0
	w["last_y"] = -1.0
	w["target"] = WELL_TOP

func update_well3d(delta: float) -> void:
	var st: String = w["state"]
	var y: float = w["y"]
	w["timer"] = float(w["timer"]) + delta
	w["sway"] = maxf(0.0, float(w["sway"]) - delta * 0.9)
	if st == "lower":
		y = move_toward(y, WELL_WATER, delta * 0.9)
		if y <= WELL_WATER + 0.001:
			sfx("splash")
			splash3d((w["pulley"] as Vector3) * Vector3(1, 0, 1) + Vector3(0, 0.62, 0))
			w["state"] = "fill"
			w["timer"] = 0.0
		mg_info.text = tr("두레박을 내려요...")
	elif st == "fill":
		w["water"] = minf(1.0, float(w["timer"]) / 0.6)
		if float(w["timer"]) > 0.7:
			w["state"] = "pull"
			w["target"] = y
		mg_info.text = tr("물이 차오르고 있어요")
	elif st == "pull":
		# 두레박은 손가락을 그대로 따라오지 않고, 당긴 만큼을 일정한 빠르기로 천천히 따라 올라와요
		# (한 번에 휙 쓸어 올려도 바로 올라오지 않아요)
		y = move_toward(y, float(w["target"]), delta * WELL_PULL_SPEED)
		var sway: float = w["sway"]
		if sway > 0.5:
			# 너무 흔들리면 물이 쏟아져요
			var spill := (sway - 0.5) * delta * 3.0
			w["water"] = maxf(0.0, float(w["water"]) - spill)
			if rng.randf() < delta * 8.0:
				var bkn: Node3D = w["bucket"]
				burst3d(bkn.global_position, Color(0.7, 0.88, 1.0), 4)
		if y >= WELL_TOP - 0.001:
			var got: float = w["water"]
			if got < 0.3:
				mg_lives -= 1
				mg_perfect = false
				sfx("bad")
				float_text(tr("물이 다 쏟아졌어요!"), cam.unproject_position((w["bucket"] as Node3D).global_position), Color(1, 0.6, 0.5), 1.1)
			else:
				if got < 0.85:
					mg_perfect = false
				w["fill"] = float(w["fill"]) + got * 0.36
				sfx("splash", 1.2)
				sfx("good")
				shake(4)
				var bp := (w["bucket"] as Node3D).global_position
				splash3d(bp + Vector3(0.4, -0.3, 0.5))
				float_text(tr("물 한 동이!") if got >= 0.85 else tr("조금 쏟았어요"), cam.unproject_position(bp), Color(0.8, 0.95, 1.0), 1.2)
			w["water"] = 0.0
			w["state"] = "lower"
		var sw_txt := tr("흔들려요! 살살~") if sway > 0.5 else tr("위로 쓸어 올려요")
		mg_info.text = tr("%s | 항아리 %d%% | 남은 기회 %d") % [sw_txt, int(minf(float(w["fill"]), 1.0) * 100.0), mg_lives]
	w["y"] = y
	mg_progress = minf(float(w["fill"]), 1.0)
	# 3D 위치 갱신
	var bk: Node3D = w["bucket"]
	var pul: Vector3 = w["pulley"]
	var swing := sin(anim_t * 9.0) * minf(float(w["sway"]), 1.2) * 0.35
	bk.global_position = Vector3(pul.x + sin(swing) * 0.15, (w["well"] as Node3D).position.y + y, pul.z)
	bk.rotation.z = swing
	(w["water_disc"] as Node3D).visible = float(w["water"]) > 0.02
	(w["water_disc"] as Node3D).position.y = -0.24 + float(w["water"]) * 0.2
	var rope: MeshInstance3D = w["rope"]
	var top := pul
	var bot := bk.global_position
	rope.global_position = (top + bot) * 0.5
	rope.scale = Vector3(1, maxf(0.05, top.distance_to(bot)), 1)
	rope.rotation = Vector3(0, 0, -swing * 0.3)

const WELL_PULL_SPEED := 0.16   # 두레박이 올라오는 가장 빠른 빠르기 (한 동이에 2.5초쯤)
const WELL_PULL_GAIN := 0.32    # 화면을 한 번 끝까지 쓸어도 우물 깊이의 4분의 3쯤만 당겨요
const WELL_CALM := 0.45         # 이보다 빨리 당기면 두레박이 흔들려요

func well_drag(dy: float, dt_ms: float) -> void:
	if w.get("state", "") != "pull":
		return
	var h := mg_overlay.size.y
	var rise := dy / h * WELL_PULL_GAIN
	if rise <= 0.0:
		return
	# 이미 당겨 둔 줄이 많이 남아 있으면 더 당겨도 줄이 느슨하게 쌓일 뿐이에요
	var target: float = w.get("target", float(w["y"]))
	w["target"] = minf(WELL_TOP, minf(target + rise, float(w["y"]) + 0.18))
	w["pull_anim"] = float(w["pull_anim"]) + rise * 14.0
	var speed := rise / maxf(dt_ms / 1000.0, 0.008)
	if speed > WELL_CALM:
		w["sway"] = minf(1.6, float(w["sway"]) + (speed - WELL_CALM) * 0.6)
		# 홱 잡아채면 그 자리에서 물이 출렁 쏟아져요
		if speed > WELL_CALM * 2.0:
			w["water"] = maxf(0.0, float(w["water"]) - (speed - WELL_CALM * 2.0) * 0.12)
	if rng.randf() < 0.3:
		sfx("tick", rng.randf_range(0.7, 0.9))


# ---------- 낚시 (3D): 연못 위 찌, 물고기 그림자, 튀어 오르는 물고기 ----------
func start_fishing3d() -> void:
	fish_place = "ch1_pond"
	start_game("fish", {"world": true, "art": "world", "title": tr("찌가 쏙 들어가면 눌러서 채요!\n걸리면 손가락을 위아래로 끌어 초록 칸을 물고기에")}, fish_done)
	var stand := POND_C + Vector3(4.1, 0.0, 0.0)
	var fspot: Node3D = null
	for t in things:
		if t["kind"] == "fish" and t["id"] == "":
			fspot = t["node"]
	world_game_begin(stand, POND_C, POND_C + Vector3(7.4, 3.3, 3.8), POND_C + Vector3(1.6, 0.3, 0.0), fspot)
	for d in pond_deco:
		world_hide(d)
	hold_tool("rod")
	var bob := Node3D.new()
	world_node(bob)
	add_bobber(bob).scale = Vector3.ONE * 1.3
	w["bobber"] = bob
	w["bob_at"] = POND_C + Vector3(1.0, 0.09, 0.4)
	w["fight_c"] = POND_C + Vector3(1.0, 0.07, 0.0)
	make_fish_world_parts()

# 찌 그림자, 느낌표, 낚싯줄 (연못과 개울이 같이 써요)
# ---------- 개울 여울 흘림 낚시 (collect_plan.md: 버들치, 갈겨니, 꺽지, 쉬리) ----------
# 찌가 물살을 따라 흘러가요. 바위 옆 소용돌이를 지날 때만 물고기가 물어요. 끝까지 흘러가면 다시 던져요
const CREEK_X := -16.0

func creek_eddy() -> Vector3:
	return Vector3(CREEK_X + 0.9, 0.06, creek_z(CREEK_X + 0.9) - 0.3)

func make_creek_spot() -> void:
	var zc := creek_z(CREEK_X)
	var bank := zc + creek_half(CREEK_X) + 0.9
	var spot := make_spot(Vector3(CREEK_X, 0, bank), "fish", "creek", tr("여울 낚시터"), true)
	spot.visible = true
	# 물가 넓적 바위 (서는 자리)와 소용돌이 옆 큰 바위
	add_blobs(self, [
		[Vector3(CREEK_X, 0.06, bank - 0.3), Vector3(1.4, 0.16, 0.9), Color(0.55, 0.53, 0.5)],
		[Vector3(CREEK_X + 0.5, 0.1, bank - 0.5), Vector3(0.6, 0.18, 0.5), Color(0.6, 0.58, 0.54)],
	], stone_blob_mat, true)
	var e := creek_eddy()
	add_blobs(self, [
		[e + Vector3(0.45, 0.12, -0.25), Vector3(0.9, 0.55, 0.7), Color(0.5, 0.49, 0.46)],
		[e + Vector3(0.9, 0.05, 0.1), Vector3(0.5, 0.3, 0.45), Color(0.56, 0.54, 0.5)],
	], stone_blob_mat, true)
	make_basket(Vector3(CREEK_X - 1.1, 0, bank + 0.3), 0.7, Color(0.62, 0.68, 0.74))

func start_creek_fishing() -> void:
	fish_place = "ch1_creek"
	start_game("fish", {"world": true, "art": "world", "title": tr("찌가 물살을 따라 흘러가요!\n바위 옆 소용돌이에서 쏙 들어가면 눌러요")}, fish_done)
	var zc := creek_z(CREEK_X)
	var stand := Vector3(CREEK_X, 0, zc + creek_half(CREEK_X) + 0.9)
	var fspot: Node3D = null
	for t in things:
		if t["kind"] == "fish" and t["id"] == "creek":
			fspot = t["node"]
	world_game_begin(stand, Vector3(CREEK_X, 0, zc), stand + Vector3(2.2, 2.9, 3.4), Vector3(CREEK_X + 1.0, 0.0, zc - 0.2))
	if fspot != null:
		world_hide(fspot)
	hold_tool("rod")
	var bob := Node3D.new()
	world_node(bob)
	add_bobber(bob).scale = Vector3.ONE * 1.3
	w["bobber"] = bob
	w["drift"] = 0.0
	w["eddy_done"] = false
	w["eddy_fx"] = 0.0
	w["bob_at"] = creek_drift_pos(0.0)
	w["fight_c"] = creek_eddy()
	make_fish_world_parts()
	mg_timer = 999.0

# 찌가 흐르는 길: 낚시터 왼쪽 위에서 오른쪽 아래로
func creek_drift_pos(t: float) -> Vector3:
	var x := lerpf(CREEK_X - 2.4, CREEK_X + 3.0, t)
	var z := creek_z(x) + lerpf(0.35, -0.1, t) + sin(t * 9.0) * 0.06
	return Vector3(x, 0.09, z)

func update_creek_drift(delta: float) -> void:
	var d: float = w["drift"]
	var speed := 1.0 / 4.2
	if mg_step == 1:
		speed *= 0.25
	d += delta * speed
	var e := creek_eddy()
	w["eddy_fx"] = float(w["eddy_fx"]) - delta
	if float(w["eddy_fx"]) <= 0.0:
		w["eddy_fx"] = 0.55
		ripple3d(e, 0.6)
	if mg_step == 0:
		mg_timer = 999.0
		# 소용돌이를 지날 때 물고기가 물 수도 있어요
		if d > 0.5 and d < 0.7 and not bool(w["eddy_done"]):
			w["eddy_done"] = true
			if rng.randf() < 0.72:
				fish_kind = pick_fish()
				mg_step = 1
				mg_timer = lerpf(0.95, 0.6, FISH[fish_kind]["hard"])
				sfx("pop", 0.7)
				shake(4)
		if d >= 1.0:
			# 끝까지 흘러갔으면 다시 던져요
			d = 0.0
			w["eddy_done"] = false
			sfx("splash", 1.3)
			splash3d(creek_drift_pos(0.0))
	w["drift"] = minf(d, 1.0)
	w["bob_at"] = creek_drift_pos(w["drift"])

# 낚아 올린 물고기가 물에서 튀어 올라 품으로 와요
# 오른쪽 힘겨루기 칸 (낚시)
func scene_setup(scene: String) -> void:
	w["scene"] = scene
	w["seen"] = {}
	w["count0"] = mg_count
	w["lives0"] = mg_lives
	match scene:
		"heal":
			var nest := Vector3(-15.2, 0, 0.7)
			var stand := Vector3(-13.6, 0, 3.4)
			var table := stand + Vector3(-0.15, 0, -0.75)
			world_game_begin(stand, table, table + Vector3(1.0, 1.25, -1.15), table + Vector3(-0.05, 0.6, 0.35))
			# 소반 위에 다친 제비
			var tb := Node3D.new()
			tb.position = table
			world_node(tb)
			add_mcyl(tb, wood_mat, 0.42, 0.42, 0.05, Vector3(0, 0.42, 0))
			for k in 4:
				var a := k * TAU / 4.0 + 0.4
				add_mcyl(tb, dark_wood_mat, 0.035, 0.03, 0.4, Vector3(cos(a) * 0.3, 0.2, sin(a) * 0.3))
			var bird := Node3D.new()
			bird.position = table + Vector3(0, 0.5, 0)
			bird.rotation.y = 0.6
			world_node(bird)
			kit_instance(bird, swallow_mesh(), Vector3(0, 0.1, 0)).scale = Vector3.ONE * 1.3
			var wl := Node3D.new()
			wl.position = Vector3(0.055, 0.16, 0.05)
			bird.add_child(wl)
			kit_instance(wl, swallow_wing_mesh(1.0)).scale = Vector3.ONE * 1.3
			var wr := Node3D.new()
			wr.position = Vector3(-0.055, 0.16, 0.05)
			bird.add_child(wr)
			kit_instance(wr, swallow_wing_mesh(-1.0)).scale = Vector3.ONE * 1.3
			# 다친 다리 + 부목
			add_beam(bird, make_color(Color(0.85, 0.55, 0.35)), Vector3(0.05, 0.03, 0.02), Vector3(0.12, -0.02, 0.1), 0.02, 0.02)
			add_beam(bird, wood_mat, Vector3(0.07, 0.04, 0.0), Vector3(0.15, -0.01, 0.13), 0.035, 0.012)
			w["bird"] = bird
			w["wings"] = [wl, wr]
			w["threads"] = []
		"straw":
			var hay := job_spot("shoes").position
			var stand := hay + Vector3(0.6, 0, 1.6)
			var mat_at := stand + Vector3(-0.1, 0, -0.65)
			world_game_begin(stand, mat_at, mat_at + Vector3(2.7, 1.9, 1.3), mat_at + Vector3(-0.1, 0.5, 0.3), job_spot("shoes"))
			var sandal := Node3D.new()
			sandal.position = mat_at + Vector3(0, 0.36, 0)
			world_node(sandal)
			# 짚신 삼는 신틀 (나무 받침 + 엮은 짚 깔개 + 날 거는 기둥), 땅까지 다리가 닿아요
			kit_instance(sandal, sintle_mesh(), Vector3(0, -0.33, 0))
			var sole := Node3D.new()
			sandal.add_child(sole)
			kit_instance(sole, jipsin_mesh()).scale = Vector3(1.15, 1.15, 1.0)
			w["sole"] = sole
			var twist := Node3D.new()
			twist.position = Vector3(0, 0.12, 0.25)
			sandal.add_child(twist)
			kit_instance(twist, straw_rope_mesh(0.3))
			w["twist"] = twist
		"ong":
			var jar := Vector3(29, 0, -10)
			var stand := jar + Vector3(-1.05, 0, 0.95)
			world_game_begin(stand, jar + Vector3(0, 0, 0.4), jar + Vector3(0.9, 1.5, 2.9), jar + Vector3(-0.3, 0.75, 0.4))
			for c in ong_cracks:
				world_hide(c)
			var patch := Node3D.new()
			world_node(patch)
			kit_instance(patch, clay_patch_mesh(), Vector3(0, 0, -0.012))
			patch.position = jar + Vector3(-0.05, 0.66, 0.52)
			patch.scale = Vector3(0.05, 0.05, 1)
			w["patch"] = patch
			w["crack_on"] = []
			var cr := make_color(Color(0.15, 0.1, 0.08))
			var c0 := jar + Vector3(-0.1, 0.85, 0.53)
			w["crack_on"].append(world_node(add_beam(self, cr, c0, c0 + Vector3(0.12, -0.2, 0.02), 0.025, 0.02)))
			w["crack_on"].append(world_node(add_beam(self, cr, c0 + Vector3(0.12, -0.2, 0.02), c0 + Vector3(0.02, -0.4, 0.04), 0.025, 0.02)))
			var trowel := Node3D.new()
			world_node(trowel)
			kit_instance(trowel, trowel_mesh())
			w["trowel"] = trowel
			w["jar_c"] = jar + Vector3(-0.05, 0.66, 0.58)
		"saw":
			var g: Node3D = saw_thing["node"]
			var gp := g.position
			# 박의 실제 높이를 재서 톱을 꼭대기에 올려요
			var top_y := 0.0
			for mi in g.find_children("*", "GeometryInstance3D", true, false):
				if mi is Label3D:
					continue
				var gi := mi as GeometryInstance3D
				var bb := gi.get_aabb()
				var tr: Transform3D = g.global_transform.affine_inverse() * gi.global_transform
				top_y = maxf(top_y, (tr * (bb.position + bb.size)).y)
			var rad: float = maxf(0.5, top_y / 2.0) if top_y > 0.1 else g.get_meta("radius", 1.2)
			w["rad"] = rad
			var stand := gp + Vector3(rad + 0.75, 0, 0.0)
			world_game_begin(stand, gp, gp + Vector3(0.4, rad * 2.0 + 1.6, rad * 2.0 + 4.6), gp + Vector3(0.0, rad * 1.1, 0.0))
			if npcs.has("heungbu"):
				world_move(npcs["heungbu"], gp + Vector3(-rad - 0.75, 0, 0.0), gp)
			var saw := Node3D.new()
			saw.position = gp + Vector3(0, rad * 2.0, 0.0)
			world_node(saw)
			add_mbox(saw, make_color(Color(0.42, 0.44, 0.5)), Vector3(rad * 2.0 + 1.4, 0.3, 0.04), Vector3(0, 0, 0))
			add_mbox(saw, make_color(Color(0.8, 0.82, 0.86)), Vector3(rad * 2.0 + 1.4, 0.05, 0.05), Vector3(0, -0.15, 0))
			for sx in [-(rad + 0.7), rad + 0.7]:
				add_mcyl(saw, wood_mat, 0.04, 0.04, 0.35, Vector3(sx, 0.1, 0))
			w["saw"] = saw
			w["gp"] = gp
			var cut := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.9, 1.0, 0.05)
			cut.mesh = cb
			cut.material_override = make_color(Color(0.95, 0.95, 0.85))
			world_node(cut)
			w["cut"] = cut
			w["dir_last"] = 1.0
		"ditch":
			var pd := Vector3(-34.5, 0, -3)
			var gap := pd + Vector3(3.0, 0, DITCH_GAP_Z)
			var dig := gap + Vector3(1.1, 0, 0)
			# 도랑 북쪽에 서서 카메라 쪽(남쪽)으로 흙을 퍼요. 도랑이 화면을 가로질러 잘 보여요
			var stand := dig + Vector3(0.2, 0, -0.95)
			world_game_begin(stand, dig + Vector3(0.2, 0, 0), dig + Vector3(0.6, 2.3, 3.1), dig + Vector3(-0.45, 0.35, -0.35))
			if npcs.has("park"):
				world_move(npcs["park"], dig + Vector3(-1.0, 0, -1.05), dig + Vector3(-1.0, 0, 0))
			hold_tool("shovel")
			world_hide(ditch_plug)
			world_hide(ditch_open)
			# 놀부가 막아 둔 흙: 파낼수록 낮아져요
			var plug := Node3D.new()
			world_node(plug)
			plug.global_position = gap
			kit_instance(plug, dirt_pile_mesh(), Vector3(0, -0.02, 0)).scale = Vector3(0.85, 1.0, 1.15)
			w["plug"] = plug
			# 파는 도랑 (깊이에 따라 다시 지어요)
			var trench := Node3D.new()
			world_node(trench)
			trench.global_position = gap
			w["trench"] = trench
			w["trench_mi"] = kit_instance(trench, ditch_trench_mesh(0.0))
			w["trench_d"] = 0.0
			var pile := Node3D.new()
			world_node(pile)
			kit_instance(pile, dirt_pile_mesh(), Vector3(0, -0.04, 0))
			pile.position = dig + Vector3(1.05, 0.0, -1.15)
			pile.scale = Vector3(0.2, 0.2, 0.2)
			w["pile"] = pile
			w["dig"] = dig
			w["pd"] = pd
		"lift":
			var piv := yongdure.global_position
			# 통 손잡이 옆(남동쪽)에 서고, 카메라는 남서쪽 위에서 통·둠벙·도랑을 함께 봐요
			var stand := piv + Vector3(0.3, 0, 1.1)
			stand.y = 0.0
			world_game_begin(stand, Vector3(piv.x + 0.1, 0, piv.z), piv + Vector3(-2.3, 3.1, 4.4), piv + Vector3(-0.55, -0.4, -0.25))
			if npcs.has("park"):
				var dc := dumbeong_center()
				world_move(npcs["park"], dc + Vector3(1.5, 0, -0.6), dc)
			world_hide(ditch_open_water)
			var cont := Node3D.new()
			world_node(cont)
			cont.global_position = Vector3(-34.5, 0, -3) + Vector3(3.0, 0, DITCH_GAP_Z)
			var lw := ditch_water_node(cont)
			lw.visible = false
			w["lift_water"] = lw
			w["front"] = 0.0
		"snake":
			var nest := Vector3(-15.08, 2.0, 0.2)
			var stand := Vector3(-12.5, 0, 1.3)
			world_game_begin(stand, nest * Vector3(1, 0, 1), Vector3(-11.2, 2.7, 5.4), Vector3(-14.7, 0.9, 0.9))
			if npcs.has("heungbu"):
				world_move(npcs["heungbu"], Vector3(-10.6, 0, -0.6), nest * Vector3(1, 0, 1))
			hold_tool("stick")
			w["nest"] = nest
		"kim":
			var pumps := [Vector3(-26.5, 0, 16.8), Vector3(-22.3, 0, 17), Vector3(-25, 0, 18.5)]
			var mid: Vector3 = (pumps[0] + pumps[1] + pumps[2]) / 3.0
			var stand := mid + Vector3(2.4, 0, 0.6)
			world_game_begin(stand, mid, mid + Vector3(6.6, 4.8, 2.0), mid + Vector3(0.3, 0.2, 0.2))
			w["pumps"] = pumps
		"sparrow":
			var stand := FARM_C + Vector3(-5.2, 0, 1.6)
			world_game_begin(stand, FARM_C, FARM_C + Vector3(-8.4, 5.6, 5.4), FARM_C + Vector3(-1.2, 0.3, 0.6))
			for s2 in sparrows:
				world_hide(s2[0])
		"rice":
			var wife: Node3D = npcs["wife"]
			var wp := wife.position
			for lb in wife.find_children("*", "Label3D", true, false):
				world_hide(lb)
			var stand := wp + Vector3(0, 0, 2.6)
			world_game_begin(stand, wp, wp + Vector3(0.0, 2.3, 7.4), wp + Vector3(0, 2.9, 1.4))
			var bowl := blob_node([[Vector3.ZERO, Vector3(0.6, 0.22, 0.6), Color(0.86, 0.76, 0.5)], [Vector3(0, 0.08, 0), Vector3(0.48, 0.08, 0.48), Color(0.98, 0.97, 0.92)]], thatch_blob_mat)
			w["bowl"] = bowl
			w["items"] = {}
			w["center"] = stand
			w["depth"] = cam_depth_of(stand + Vector3(0, 2.4, 0), wp + Vector3(0.0, 2.3, 7.4))
		"plant":
			var stand := FARM_C + Vector3(-3.0, 0, 1.2)
			world_game_begin(stand, stand + Vector3(1, 0, -0.9), stand + Vector3(5.6, 3.4, -0.9), stand + Vector3(1.2, 0.3, -0.9))
			var line := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(0.02, 0.02, 2.6)
			line.mesh = lb
			line.material_override = make_color(Color(0.95, 0.9, 0.75))
			world_node(line)
			w["rope"] = line
			var marks := []
			for k in 4:
				var mk := blob_node([[Vector3.ZERO, Vector3(0.07, 0.07, 0.07), Color(0.9, 0.2, 0.15)]])
				marks.append(mk)
			w["marks"] = marks
			# 손에 든 모 한 움큼: 어린 모 세 포기를 짚으로 묶은 다발
			var bundle := Node3D.new()
			world_node(bundle)
			for k in 3:
				var bm := MeshInstance3D.new()
				bm.mesh = rice_mesh(0, k)
				bm.material_override = kit_material()
				bm.position = Vector3((k - 1) * 0.025, -0.08, 0)
				bm.rotation.y = k * 2.1
				bm.scale = Vector3.ONE * 1.1
				bundle.add_child(bm)
			add_mcyl(bundle, make_color(Color(0.85, 0.74, 0.46)), 0.045, 0.045, 0.035, Vector3(0, -0.02, 0))
			w["bundle"] = bundle
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.2
			tm.outer_radius = 0.3
			tm.rings = 32
			ring.mesh = tm
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.albedo_color = Color(1.0, 0.85, 0.15)
			rmat.no_depth_test = true
			rmat.render_priority = 5
			ring.material_override = rmat
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world_node(ring)
			w["ring"] = ring
			w["planted"] = []
			w["base"] = stand + Vector3(0.9, 0, -1.0)
			farm_stages_hidden_for_plant()
			if has_node("Scarecrow"):
				world_hide(get_node("Scarecrow"))

func farm_stages_hidden_for_plant() -> void:
	for st in farm_stages:
		world_hide(st)

func plant_world_pos(row: int, col: int) -> Vector3:
	var base: Vector3 = w["base"]
	return base + Vector3(row * 0.75, 0.12, (1.5 - col) * 0.55)


# ---------- 남쪽 들판: 연못 낚시터와 최 영감네 논 ----------
func make_south() -> void:
	make_fishing_pond()
	make_farm()

func make_fishing_pond() -> void:
	var c := POND_C
	var rx := 5.6
	var rz := 4.0
	var r := RandomNumberGenerator.new()
	r.seed = 33
	var none := Color(0, 0, 0, 0)
	flat_ellipse(c, rx, rz, 0.06, water_material(1, Vector4(c.x, c.z, rx, rz), Color(0.12, 0.36, 0.52), Color(0.42, 0.68, 0.72)))
	# 물가 돌 (나루터 쪽은 비워요)
	# 둘레를 빙 두르지 않고 몇 군데에만 무리 지어, 크기와 물에 잠긴 정도도 제각각
	var stones := []
	for cl in [0.9, 1.7, 2.9, 4.1, 4.8, 5.6]:
		for k in r.randi_range(2, 4):
			var a: float = cl + r.randf_range(-0.2, 0.2)
			if absf(wrapf(a, -PI, PI)) < 0.3:
				continue
			var f := r.randf_range(0.92, 1.14)
			var big := r.randf_range(0.4, 0.95)
			stones.append([c + Vector3(cos(a) * rx * f, r.randf_range(-0.04, 0.07), sin(a) * rz * f), Vector3(big, big * r.randf_range(0.45, 0.7), big * r.randf_range(0.7, 0.95)), stone_color(r), Vector3(r.randf_range(-12, 12), r.randf_range(0, 360), r.randf_range(-12, 12))])
	add_blobs(self, stones, stone_blob_mat)
	# 갈대와 부들, 연잎과 연꽃 (한 덩어리 입체, 연못 가운데를 원점으로)
	var st := MeshKit.begin()
	for ang in [2.2, 2.55, 3.5, 3.9, 1.3, 4.9, 5.4]:
		var base := Vector3(cos(ang) * rx * 0.93, 0, sin(ang) * rz * 0.93)
		for i in 7:
			var p := base + Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.4, 0.4))
			var hgt := r.randf_range(0.9, 1.5)
			if i % 2 == 0:
				kit_cattail(st, p, hgt, r)
			else:
				kit_reed(st, p, hgt * 1.1, r)
	for i in 9:
		var pa := r.randf_range(0.5, TAU - 0.5)
		var pr := r.randf_range(0.35, 0.8)
		var p := Vector3(cos(pa) * rx * pr, 0.085, sin(pa) * rz * pr)
		kit_lotus_pad(st, p, r.randf_range(0.28, 0.42), r.randf() * TAU, Color(0.3, 0.56, 0.26).lerp(Color(0.44, 0.66, 0.3), r.randf()))
		if i % 3 == 0:
			kit_lotus_flower(st, p + Vector3(0.12, 0.1, 0.02), 1.0)
		elif i % 3 == 1:
			# 오므린 꽃봉오리
			var bp := p + Vector3(-0.1, 0.0, 0.1)
			MeshKit.tube(st, bp, bp + Vector3(0.02, 0.32, 0), 0.012, 0.012, Color(0.36, 0.55, 0.28), 4)
			for k in 5:
				var a := TAU * k / 5.0
				MeshKit.leaf(st, bp + Vector3(0.02, 0.3, 0), Vector3(cos(a) * 0.25, 1.0, sin(a) * 0.25), Vector3(-sin(a), 0, cos(a)), 0.16, 0.08, Color(0.95, 0.58, 0.72), 0.15, "oval")
	var plants := kit_instance(self, MeshKit.finish(st), c)
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 나루터 (나무 발판)
	for i in 8:
		var plank := add_mbox(self, plank_mat, Vector3(0.42, 0.08, 1.45 + r.randf_range(-0.08, 0.08)), Vector3(c.x + rx + 0.3 - i * 0.48, 0.12, c.z + r.randf_range(-0.04, 0.04)))
		plank.rotation.y = r.randf_range(-0.04, 0.04)
	for px in [c.x + rx - 3.0, c.x + rx - 1.4]:
		for pz in [-0.72, 0.72]:
			add_mcyl(self, dark_wood_mat, 0.07, 0.08, 0.7, Vector3(px, 0.1, c.z + pz))
	# 꽂아 둔 낚싯대와 동동 뜬 찌
	var tip := Vector3(c.x + rx - 4.6, 1.9, c.z + 1.3)
	pond_deco.append(add_beam(self, make_color(Color(0.55, 0.42, 0.22)), Vector3(c.x + rx - 2.8, 0.2, c.z + 0.6), tip, 0.04, 0.04))
	var bob_pos := Vector3(c.x + rx - 5.4, 0.1, c.z + 1.6)
	pond_deco.append(add_beam(self, make_color(Color(0.95, 0.95, 0.95)), tip, bob_pos, 0.012, 0.012))
	var bob := Node3D.new()
	bob.position = bob_pos
	add_child(bob)
	add_bobber(bob).scale = Vector3.ONE * 1.3
	sway_items.append([bob, bob_pos, 0, 1.3, 0.0])
	pond_deco.append(bob)
	# 물이 막아요 (나루터 자리는 열어 둬요)
	add_solid(Vector3(c.x - 0.8, 1, c.z), Vector3(8.0, 2, 6.0), none)
	add_solid(Vector3(c.x - 5.2, 1, c.z), Vector3(0.8, 2, 3.4), none)
	add_solid(Vector3(c.x + 4.2, 1, c.z - 1.67), Vector3(2.0, 2, 1.85), none)
	add_solid(Vector3(c.x + 4.2, 1, c.z + 1.68), Vector3(2.0, 2, 1.85), none)
	var spot := make_spot(Vector3(c.x + rx - 2.0, 0, c.z), "fish", "", tr("낚시터"), true)
	spot.visible = true
	make_basket(Vector3(c.x + rx + 0.9, 0, c.z - 1.3), 0.9, Color(0.62, 0.68, 0.74))
	make_npc("fisher", tr("강태공"), Color(0.5, 0.6, 0.66), Vector3(c.x + rx + 1.6, 0, c.z + 2.0), 1.0, true)
	make_tree(Vector3(c.x - 5.8, 0, c.z - 4.8), "Willow0")
	make_tree(Vector3(c.x - 6.3, 0, c.z + 4.6), "Willow0")
	house_rects.append(Rect2(c.x - rx - 0.4, c.z - rz - 0.4, rx * 2.0 + 0.8, rz * 2.0 + 0.8))

func make_farm() -> void:
	var c := FARM_C
	var w := 9.0
	var d := 7.0
	var r := RandomNumberGenerator.new()
	r.seed = 44
	var earth := make_tex_material(Color(0.5, 0.42, 0.3), plaster_tex, 0.4)
	add_mbox(self, earth, Vector3(w + 0.5, 0.25, 0.5), c + Vector3(0, 0.12, d / 2.0))
	add_mbox(self, earth, Vector3(w + 0.5, 0.25, 0.5), c + Vector3(0, 0.12, -d / 2.0))
	add_mbox(self, earth, Vector3(0.5, 0.25, d), c + Vector3(w / 2.0, 0.12, 0))
	add_mbox(self, earth, Vector3(0.5, 0.25, d), c + Vector3(-w / 2.0, 0.12, 0))
	add_mbox(self, earth, Vector3(0.4, 0.2, d), c + Vector3(0, 0.1, 0))
	add_mbox(self, make_color(Color(0.42, 0.34, 0.24)), Vector3(w - 0.4, 0.04, d - 0.4), c + Vector3(0, 0.02, 0))
	var pmat := water_material(2, Vector4(c.x, c.z, w / 2.0 - 0.2, d / 2.0 - 0.2), Color(0.3, 0.3, 0.2), Color(0.46, 0.42, 0.3), Vector2.ZERO, 0.12)
	pmat.set_shader_parameter("spec", 0.25)
	pmat.set_shader_parameter("rough", 0.3)
	pmat.set_shader_parameter("mud", 1.0)
	var wtr := add_mbox(self, pmat, Vector3(w - 0.4, 0.02, d - 0.4), c + Vector3(0, 0.08, 0))
	wtr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 자라는 단계마다 벼 포기를 따로 만들어 두고 바꿔 보여 줘요 (잎 한 장 한 장 입체로, 멀티메시라 가벼워요)
	var spots := []
	var nx := 12
	var nz := 8
	for ix in nx:
		for iz in nz:
			var p := c + Vector3(-w / 2.0 + 0.55 + ix * (w - 1.1) / (nx - 1), 0, -d / 2.0 + 0.55 + iz * (d - 1.1) / (nz - 1))
			if absf(p.x - c.x) < 0.4 or (absf(p.x - c.x - 1.5) < 0.55 and absf(p.z - c.z) < 0.55):
				continue
			p += Vector3(r.randf_range(-0.05, 0.05), 0.08, r.randf_range(-0.05, 0.05))
			spots.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.88, 1.12)), p))
	farm_stages = []
	for stage in 3:
		var holder := Node3D.new()
		add_child(holder)
		# 포기 모양 세 가지를 번갈아 써서 똑같아 보이지 않게
		for v in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = rice_mesh(stage, v)
			var mine := []
			for k in spots.size():
				if k % 3 == v:
					mine.append(spots[k])
			mm.instance_count = mine.size()
			for k in mine.size():
				mm.set_instance_transform(k, mine[k])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = kit_material()
			holder.add_child(mmi)
		farm_stages.append(holder)
	# 논두렁에 난 풀
	var bank_mm := MultiMesh.new()
	bank_mm.transform_format = MultiMesh.TRANSFORM_3D
	bank_mm.use_colors = true
	bank_mm.mesh = make_tuft_mesh()
	var tufts := []
	for k in 70:
		var side := k % 5
		var t := r.randf_range(-0.5, 0.5)
		var q := Vector3.ZERO
		match side:
			0: q = Vector3(t * w, 0.25, d / 2.0 + r.randf_range(-0.15, 0.15))
			1: q = Vector3(t * w, 0.25, -d / 2.0 + r.randf_range(-0.15, 0.15))
			2: q = Vector3(w / 2.0 + r.randf_range(-0.15, 0.15), 0.25, t * d)
			3: q = Vector3(-w / 2.0 + r.randf_range(-0.15, 0.15), 0.25, t * d)
			_: q = Vector3(r.randf_range(-0.12, 0.12), 0.2, t * d)
		tufts.append(c + q)
	bank_mm.instance_count = tufts.size()
	for k in tufts.size():
		var bs := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.5, 0.9))
		bank_mm.set_instance_transform(k, Transform3D(bs, tufts[k]))
		bank_mm.set_instance_color(k, Color(0.42, 0.66, 0.32).lerp(Color(0.62, 0.82, 0.42), r.randf()))
	var bank_mi := MultiMeshInstance3D.new()
	bank_mi.multimesh = bank_mm
	bank_mi.material_override = grass_material()
	bank_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bank_mi)
	# 허수아비
	var sc := Node3D.new()
	sc.name = "Scarecrow"
	sc.position = c + Vector3(1.5, 0, 0)
	sc.rotation.y = -0.4
	add_child(sc)
	kit_instance(sc, scarecrow_mesh())
	sway_items.append([sc, sc.position, 1, 2.0, 0.025])
	# 참새 (참새 떼가 몰려오면 보여요)
	for i in 6:
		var sp := Node3D.new()
		var pos := c + Vector3(r.randf_range(-3.6, 3.6), 0.95, r.randf_range(-2.8, 2.8))
		sp.position = pos
		sp.rotation.y = r.randf() * TAU
		add_child(sp)
		kit_instance(sp, sparrow_mesh()).scale = Vector3.ONE * 1.25
		sp.visible = false
		sparrows.append([sp, pos])
	# 논 앞 팻말, 논 주인, 볏짚단
	make_spot(Vector3(c.x - w / 2.0 - 0.9, 0, c.z), "farm", "", tr("최 영감네 논"), true)
	make_npc("choi", tr("최 영감"), Color(0.62, 0.55, 0.42), Vector3(c.x - w / 2.0 - 1.8, 0, c.z - 3.4), 1.0, true)
	var stack := Node3D.new()
	stack.position = c + Vector3(w / 2.0 + 1.8, 0, -2.2)
	add_child(stack)
	make_haystack_visual(stack)
	add_solid(stack.position + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 1.2), Color(0, 0, 0, 0))
	house_rects.append(Rect2(c.x - w / 2.0 - 0.4, c.z - d / 2.0 - 0.4, w + 0.8, d + 0.8))
	farm_visual()

func farm_visual() -> void:
	if farm_stages.size() < 3:
		return
	var stage := -1
	if farm_state == 1 or farm_state == 2:
		stage = 0
	elif farm_state == 3:
		stage = 1
	elif farm_state == 4:
		stage = 2
	for i in 3:
		(farm_stages[i] as Node3D).visible = (i == stage)
	for s in sparrows:
		(s[0] as Node3D).visible = farm_state == 2

func update_south(delta: float) -> void:
	if farm_state == 1 or farm_state == 3:
		farm_timer -= delta
		if farm_timer <= 0.0:
			farm_state += 1
			farm_visual()
			if farm_state == 2:
				float_text(tr("참새 떼가 논에 몰려왔어요!"), Vector2(short_side * 0.5, 300), Color(1, 0.9, 0.6), 1.0)
			else:
				float_text(tr("최 영감네 벼가 누렇게 익었어요!"), Vector2(short_side * 0.5, 300), Color(1, 0.9, 0.4), 1.0)
	if farm_state == 2:
		for i in sparrows.size():
			var node: Node3D = sparrows[i][0]
			var base: Vector3 = sparrows[i][1]
			var hop := absf(sin(anim_t * 5.0 + i * 1.7))
			node.position = base + Vector3(0, hop * 0.18, 0)
			node.rotation.x = 0.5 * maxf(0.0, sin(anim_t * 9.0 + i))

func farm_action_text() -> String:
	match farm_state:
		-1: return tr("논 살펴보기")
		0: return tr("모내기")
		2: return tr("참새 쫓기")
		4: return tr("벼 베기")
	return tr("벼 살펴보기")

# --- 저장 (도감은 다음에 와도 남아 있어요) ---

func load_south() -> void:
	# 도감은 모든 지역이 함께 써요 ([common] book, core.gd load_world 가 읽어 둠)
	pass

func save_south() -> void:
	save_book()

# --- 낚시 ---

func fish_book() -> String:
	var parts := []
	var pond := fish_in("ch1_pond")
	for i in pond:
		if int(fish_caught[i]) > 0:
			parts.append(tr("%s %d마리") % [FISH[i]["name"], fish_caught[i]])
		else:
			parts.append("???")
	return tr("물고기 도감 %d/%d\n%s") % [fish_found_in("ch1_pond"), pond.size(), ", ".join(parts)]

func fish_how() -> Array:
	return [
		[tr("강태공"), tr("찌가 쏙 들어가면 바로 화면을 눌러 낚싯대를 채거라. 너무 일찍 채면 물고기가 놀라 도망간단다.")],
		[tr("강태공"), tr("물고기가 걸리면 화면을 누른 채 손가락을 위아래로 끌어 초록 칸을 물고기에 맞추거라. 손을 떼면 초록 칸은 그 자리에 멈춘단다.")],
	]

func talk_fisher() -> void:
	if not fisher_met:
		fisher_met = true
		say([[tr("강태공"), tr("허허, 세월을 낚는 중이란다. 너도 한번 해 보겠느냐? 나루터 끝의 낚싯대를 쓰거라.")]] + fish_how() + [[tr("강태공"), tr("물고기는 모두 여섯 가지. 금빛 잉어는 나도 평생 두 번밖에 못 봤단다.")]], Callable())
		return
	var lines := [[tr("강태공"), fish_book()]]
	if fish_found_in("ch1_creek") < fish_in("ch1_creek").size():
		lines.append([tr("강태공"), tr("개울 징검다리 서쪽 여울에 가 보거라. 찌를 물살에 흘려 낚는 물고기가 따로 산단다. 바위 옆 소용돌이를 잘 보거라.")])
	if fish_found_in("ch1_pond") >= fish_in("ch1_pond").size():
		lines.append([tr("강태공"), tr("허허, 이 연못 물고기를 다 낚아 보다니! 네가 진짜 강태공이로구나.")])
	else:
		lines.append([tr("강태공"), tr("물고기마다 힘이 달라. 큰 놈일수록 초록 칸에 붙잡아 두기 어렵단다.")])
	say(lines, Callable())

func start_fishing() -> void:
	if current_thing.get("id", "") == "creek":
		start_creek_fishing()
		return
	if not fisher_met:
		fisher_met = true
		say([[tr("강태공"), tr("낚시는 처음이냐? 내 알려 주마.")]] + fish_how(), start_fishing)
		return
	start_fishing3d()

# 지금 낚시하는 곳(fish_place)의 물고기 중에서 골라요. 날씨에 따라 잘 나오는 종류가 달라요
func draw_pond_scene(ci: CanvasItem) -> void:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var pc := Vector2(w * 0.42, h * 0.6)
	var rx := w * 0.38
	var ry := h * 0.17
	d_ell(ci, pc, rx + 14, ry + 12, Color(0.56, 0.46, 0.32), 0.0, 0.0)
	d_ell(ci, pc, rx, ry, Color(0.42, 0.7, 0.9), 0.0, 4.0)
	d_ell(ci, pc + Vector2(0, ry * 0.15), rx * 0.6, ry * 0.5, Color(0.36, 0.62, 0.84), 0.0, 0.0)
	# 물결 반짝이
	for k in 5:
		var gx := pc.x + sin(anim_t * 0.6 + k * 1.9) * rx * 0.6
		var gy := pc.y + cos(k * 2.3) * ry * 0.6
		d_line(ci, Vector2(gx - 16, gy), Vector2(gx + 16, gy), Color(1, 1, 1, 0.45), 3)
	# 연잎
	for lp in [[-0.7, -0.3], [-0.55, 0.45], [0.65, 0.5], [0.72, -0.4]]:
		var lc := pc + Vector2(rx * lp[0], ry * lp[1])
		d_ell(ci, lc, 30, 16, Color(0.4, 0.66, 0.32), 0.0, 3.0)
		d_line(ci, lc, lc + Vector2(26, -6), Color(0.42, 0.7, 0.9), 4)
	ci.draw_circle(pc + Vector2(rx * 0.72, -ry * 0.4) + Vector2(-6, -8), 9, Color(1, 0.72, 0.82))
	# 갈대
	for rd in [-0.95, -0.88, -0.8, 0.86, 0.93]:
		var base := pc + Vector2(rx * rd, ry * 0.55)
		var top := base + Vector2(sin(anim_t * 1.3 + rd * 5.0) * 6.0, -h * 0.12)
		d_line(ci, base, top, Color(0.38, 0.58, 0.26), 5)
		d_ell(ci, top + Vector2(0, 14), 7, 20, Color(0.5, 0.32, 0.18), 0.0, 2.0)
	# 낚싯대와 줄
	var hold := Vector2(w * 0.06, h * 0.86)
	var bend := 0.0
	if mg_step >= 2:
		bend = 0.12 + sin(anim_t * 14.0) * 0.03
	var tip := hold + Vector2(w * 0.34, -h * 0.34).rotated(bend)
	var mid := hold.lerp(tip, 0.5) + Vector2(0, 20 + bend * 200.0)
	ci.draw_polyline(PackedVector2Array([hold, mid, tip]), Color(0.55, 0.38, 0.2), 9, true)
	d_ell(ci, hold + Vector2(10, -10), 16, 26, Color(0.6, 0.45, 0.25), -0.7, 3.0)
	var bob := pc + Vector2(0, -ry * 0.1)
	if mg_step == 0:
		var nibble := 0.0
		if fmod(mg_phase, 1.7) < 0.15:
			nibble = 5.0
		bob.y += sin(mg_phase * 2.2) * 4.0 + nibble
		d_line(ci, tip, bob + Vector2(0, -18), Color(1, 1, 1, 0.85), 2)
		draw_bobber(ci, bob, 18)
		ci.draw_polyline(ell_pts(bob + Vector2(0, 8), 30 + sin(mg_phase * 2.2) * 4.0, 8), Color(1, 1, 1, 0.5), 2, true)
	elif mg_step == 1:
		bob.y += 16
		d_line(ci, tip, bob + Vector2(0, -6), Color(1, 1, 1, 0.85), 2)
		d_line(ci, bob + Vector2(0, -6), bob + Vector2(0, -18), Color(0.95, 0.4, 0.3), 4)
		for k in 3:
			var rr := 20.0 + fmod(mg_phase * 70.0 + k * 22.0, 66.0)
			ci.draw_polyline(ell_pts(bob, rr, rr * 0.3), Color(1, 1, 1, 0.8 - rr / 90.0), 3, true)
		ci.draw_string(font, bob + Vector2(-16, -40), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 2.0), Color(0.95, 0.25, 0.2))
	else:
		# 물고기가 이리저리 버둥대요 (그림자만 보여요)
		var fx := pc.x + (mg_trail - 0.5) * rx * 1.3
		var fpos := Vector2(fx, pc.y + sin(mg_phase * 3.0) * ry * 0.25)
		var dirv := signf(mg_dir - mg_trail)
		if dirv == 0.0:
			dirv = 1.0
		draw_fish2d(ci, fpos, 34, fish_kind, 0.0 if dirv > 0.0 else PI, true)
		d_line(ci, tip, fpos, Color(1, 1, 1, 0.9), 2)
		for k in 2:
			var rr := 26.0 + fmod(mg_phase * 60.0 + k * 30.0, 60.0)
			ci.draw_polyline(ell_pts(fpos, rr, rr * 0.3), Color(1, 1, 1, 0.6 - rr / 120.0), 3, true)
		# 오른쪽 힘겨루기 칸
		var mx := w * 0.88
		var y0 := h * 0.4
		var y1 := h * 0.82
		var span := y1 - y0
		d_box(ci, Vector2(mx, (y0 + y1) / 2.0), Vector2(54, span + 20), 0.0, Color(0.62, 0.45, 0.28), 4)
		d_box(ci, Vector2(mx, (y0 + y1) / 2.0), Vector2(38, span), 0.0, Color(0.3, 0.5, 0.66), 0.0)
		var hard: float = FISH[fish_kind]["hard"]
		var half := lerpf(0.16, 0.1, hard)
		var zone_c := y1 - mg_off * span
		var inside := mg_step == 2
		var z_top := maxf(zone_c - half * span, y0)
		var z_bot := minf(zone_c + half * span, y1)
		d_box(ci, Vector2(mx, (z_top + z_bot) / 2.0), Vector2(40, z_bot - z_top), 0.0, Color(0.45, 0.9, 0.45, 0.85) if inside else Color(0.6, 0.85, 0.5, 0.6), 3)
		draw_fish2d(ci, Vector2(mx, y1 - mg_trail * span), 17, fish_kind, -PI / 2.0 + sin(anim_t * 10.0) * 0.3, true)

# --- 모내기 ---

func plant_slot(row: int, col: int) -> Vector2:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var sc := 1.0 - row * 0.12
	return Vector2(w * 0.5 + (col - 1.5) * w * 0.2 * sc, h * (0.76 - row * 0.12))

func plant_cursor_x() -> float:
	var w := mg_overlay.size.x
	var row := mini(mg_count / 4, 2)
	var sc := 1.0 - row * 0.12
	return w * 0.5 + w * 0.36 * sc * sin(mg_phase)

func plant_tap() -> void:
	if mg_count >= 12:
		return
	var row := mg_count / 4
	var col := mg_count % 4
	var target := plant_slot(row, col)
	var cx := plant_cursor_x()
	if absf(cx - target.x) < mg_overlay.size.x * 0.05:
		mg_items.append([row, col, cx - target.x])
		mg_count += 1
		sfx("pop", 1.0 + mg_count * 0.04)
		shake(3)
		burst(target, Color(0.6, 0.9, 0.5), 7)
		float_text([tr("쏙!"), tr("착!"), tr("꾹!")][mg_count % 3], target + Vector2(0, -40), Color(1, 1, 1), 1.0)
	else:
		mg_lives -= 1
		mg_perfect = false
		sfx("bad")
		shake(10)
		flash(Color(1, 0.3, 0.3))
		float_text(tr("삐뚤빼뚤!"), Vector2(cx, target.y - 40), Color(1, 0.6, 0.5), 1.1)

func update_plant(delta: float) -> void:
	var row := mini(mg_count / 4, 2)
	mg_phase += delta * (1.7 + row * 0.45)
	mg_progress = float(mg_count) / 12.0
	mg_info.text = tr("모 %d/12 | 남은 기회 %d") % [mg_count, mg_lives]

func draw_seedling(ci: CanvasItem, c: Vector2, s: float, lean: float) -> void:
	for k in 5:
		var a := -0.5 + k * 0.25 + lean
		d_line(ci, c, c + Vector2(0, -s).rotated(a), Color(0.42, 0.7, 0.3).lerp(Color(0.6, 0.82, 0.38), k / 4.0), 5)

func draw_plant_scene(ci: CanvasItem) -> void:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	var top := h * 0.44
	var bot := h * 0.83
	var field := PackedVector2Array([Vector2(w * 0.16, top), Vector2(w * 0.84, top), Vector2(w * 0.98, bot), Vector2(w * 0.02, bot)])
	d_poly(ci, PackedVector2Array([field[0] + Vector2(-14, -12), field[1] + Vector2(14, -12), field[2] + Vector2(14, 12), field[3] + Vector2(-14, 12)]), Color(0.62, 0.5, 0.34), 3.0)
	d_poly(ci, field, Color(0.5, 0.62, 0.66), 3.0)
	for k in 4:
		var gy := lerpf(top, bot, 0.15 + k * 0.23)
		var gx := w * 0.5 + sin(anim_t * 0.5 + k * 2.0) * w * 0.25
		d_line(ci, Vector2(gx - 20, gy), Vector2(gx + 20, gy), Color(1, 1, 1, 0.4), 3)
	var row := mini(mg_count / 4, 2)
	# 못줄: 지금 심는 줄에 빨간 눈금
	if mg_count < 12:
		var a := plant_slot(row, 0) + Vector2(-w * 0.12 * (1.0 - row * 0.12), 0)
		var b := plant_slot(row, 3) + Vector2(w * 0.12 * (1.0 - row * 0.12), 0)
		d_line(ci, a, b, Color(0.95, 0.9, 0.75), 3)
		for col in 4:
			var p := plant_slot(row, col)
			if col == mg_count % 4:
				var pulse := 1.0 + sin(anim_t * 8.0) * 0.15
				ci.draw_polyline(ell_pts(p, 26 * pulse, 12 * pulse), Color(1, 0.9, 0.3), 4, true)
			ci.draw_circle(p, 6, Color(0.9, 0.25, 0.2))
	for it in mg_items:
		var p := plant_slot(it[0], it[1]) + Vector2(it[2], 0)
		draw_seedling(ci, p, 46 * (1.0 - it[0] * 0.12), float(it[2]) * 0.01)
	# 모 한 움큼을 든 손
	if mg_count < 12:
		var cx := plant_cursor_x()
		var target := plant_slot(row, mg_count % 4)
		var near := absf(cx - target.x) < w * 0.05
		var hp := Vector2(cx, target.y - 60)
		draw_seedling(ci, hp + Vector2(0, 30), 50, 0.0)
		d_ell(ci, hp + Vector2(0, 34), 24, 18, Color(0.99, 0.83, 0.69), 0.0, 3.0)
		d_box(ci, hp + Vector2(0, 62), Vector2(30, 26), 0.0, Color(0.85, 0.78, 0.6), 3.0)
		if near:
			ci.draw_polyline(ell_pts(hp + Vector2(0, 34), 36, 30), Color(0.5, 1.0, 0.5), 4, true)

# --- 참새 쫓기 ---

func draw_sparrow2d(ci: CanvasItem, c: Vector2, s: float, danger: float, flap: float) -> void:
	var brown := Color(0.62, 0.42, 0.26).lerp(Color(0.85, 0.35, 0.25), danger * 0.5)
	d_poly(ci, PackedVector2Array([c + Vector2(-s * 0.5, 0), c + Vector2(-s * 1.0, -s * 0.25), c + Vector2(-s * 0.95, s * 0.15)]), brown.darkened(0.2), 3)
	d_ell(ci, c, s * 0.62, s * 0.45, brown, 0.0, 3.0)
	d_ell(ci, c + Vector2(-s * 0.05, s * 0.15), s * 0.4, s * 0.25, Color(0.96, 0.92, 0.84), 0.0, 0.0)
	var peck := sin(anim_t * (6.0 + danger * 14.0)) * 0.25 * (0.5 + danger)
	var head := c + Vector2(s * 0.5, -s * 0.3) + Vector2(0, peck * s)
	d_ell(ci, head, s * 0.32, s * 0.3, Color(0.5, 0.3, 0.2), 0.0, 3.0)
	ci.draw_circle(head + Vector2(-s * 0.02, s * 0.12), s * 0.14, Color(0.98, 0.96, 0.92))
	ci.draw_circle(head + Vector2(s * 0.12, -s * 0.05), s * 0.06, Color(0.1, 0.08, 0.08))
	d_poly(ci, PackedVector2Array([head + Vector2(s * 0.28, -s * 0.04), head + Vector2(s * 0.5, s * 0.04), head + Vector2(s * 0.28, s * 0.1)]), Color(0.35, 0.28, 0.2), 0.0)
	d_ell(ci, c + Vector2(-s * 0.1, -s * 0.12), s * 0.38, s * 0.2, brown.darkened(0.15), -0.3 + flap, 2.0)

func draw_scarecrow2d(ci: CanvasItem, c: Vector2, s: float) -> void:
	var wood := Color(0.55, 0.4, 0.24)
	d_line(ci, c + Vector2(0, -s * 0.6), c + Vector2(0, s * 1.2), wood, s * 0.1)
	d_line(ci, c + Vector2(-s * 1.0, -s * 0.2), c + Vector2(s * 1.0, -s * 0.2), wood, s * 0.08)
	d_box(ci, c + Vector2(0, s * 0.15), Vector2(s * 0.8, s * 0.8), 0.0, Color(0.8, 0.68, 0.5), 4.0)
	d_box(ci, c + Vector2(s * 0.15, s * 0.3), Vector2(s * 0.25, s * 0.22), 0.2, Color(0.55, 0.62, 0.8), 3.0)
	d_box(ci, c + Vector2(0, -s * 0.2), Vector2(s * 1.6, s * 0.24), 0.0, Color(0.8, 0.68, 0.5), 4.0)
	for sx in [-1.0, 1.0]:
		for k in 3:
			d_line(ci, c + Vector2(sx * s * 0.8, -s * 0.2), c + Vector2(sx * s * 1.05, -s * 0.3 + k * s * 0.1), Color(0.95, 0.85, 0.55), 5)
	d_ell(ci, c + Vector2(0, -s * 0.62), s * 0.36, s * 0.34, Color(0.96, 0.88, 0.62), 0.0, 4.0)
	for ex in [-0.13, 0.13]:
		ci.draw_circle(c + Vector2(ex * s, -s * 0.66), s * 0.05, Color(0.15, 0.1, 0.08))
		ci.draw_circle(c + Vector2(ex * s * 1.7, -s * 0.56), s * 0.06, Color(1, 0.55, 0.55, 0.8))
	d_line(ci, c + Vector2(-s * 0.1, -s * 0.52), c + Vector2(s * 0.1, -s * 0.52), Color(0.5, 0.2, 0.15), 3)
	d_ell(ci, c + Vector2(0, -s * 0.9), s * 0.62, s * 0.1, Color(0.85, 0.72, 0.42), 0.0, 3.0)
	d_poly(ci, PackedVector2Array([c + Vector2(-s * 0.26, -s * 0.92), c + Vector2(-s * 0.16, -s * 1.15), c + Vector2(s * 0.16, -s * 1.15), c + Vector2(s * 0.26, -s * 0.92)]), Color(0.85, 0.72, 0.42), 3.0)

func draw_rice_field(ci: CanvasItem) -> void:
	var w := mg_overlay.size.x
	var h := mg_overlay.size.y
	d_box(ci, Vector2(w * 0.5, h * 0.62), Vector2(w * 1.1, h * 0.46), 0.0, Color(0.5, 0.66, 0.42), 0.0)
	var rr := RandomNumberGenerator.new()
	rr.seed = 9
	for k in 70:
		var x := rr.randf_range(0.0, w)
		var y := rr.randf_range(h * 0.4, h * 0.85)
		var sway := sin(anim_t * 1.5 + x * 0.02) * 0.12
		draw_seedling(ci, Vector2(x, y), 30.0 + (y - h * 0.4) * 0.08, sway)

# --- 최 영감네 논 ---

func talk_choi() -> void:
	if farm_state == -1:
		farm_state = 0
		say([
			[tr("최 영감"), tr("아이고 허리야... 올해는 모내기를 못 하겠구나.")],
			[tr("최 영감"), tr("얘야, 나 대신 모를 심어 주겠니? 벼를 거두면 쌀을 팔아 엽전을 나눠 주마.")],
			[tr("최 영감"), tr("논 앞 팻말에서 '모내기'를 누르면 된단다. 못줄 눈금에 맞춰 반듯하게 심어야 한다!")],
		], Callable())
		return
	match farm_state:
		0:
			say([[tr("최 영감"), tr("모내기를 부탁하마. 반듯하게 심어야 벼가 잘 자란단다.")]], Callable())
		1, 3:
			say([[tr("최 영감"), tr("벼가 쑥쑥 자라는 중이란다. 마을 일을 보고 오너라.")]], Callable())
		2:
			say([[tr("최 영감"), tr("참새 떼가 몰려왔다! 허수아비만으로는 안 되겠어. 어서 쫓아 다오!")]], Callable())
		4:
			say([[tr("최 영감"), tr("누렇게 잘 익었구나! 벼를 베어 다오.")]], Callable())

func farm_action() -> void:
	match farm_state:
		-1:
			say([["", tr("물이 찰랑이는 빈 논이다. 옆에 있는 최 영감에게 먼저 말을 걸어 보자.")]], Callable())
		0:
			farm_perfect = true
			start_game("plant", {"art": "world", "world": true, "scene": "plant", "title": tr("손이 노란 동그라미에 왔을 때 눌러서\n못줄 눈금에 맞춰 모를 심어요")}, plant_done)
		1, 3:
			say([["", tr("벼가 자라고 있다. (약 %d초 남았어요)") % int(ceil(farm_timer))]], Callable())
		2:
			start_game("tap", {"art": "world", "world": true, "scene": "sparrow", "title": tr("참새가 벼를 쪼아 먹어요!\n눌러서 훠이 쫓아요"), "goal": 10, "interval": 0.75, "life": 1.6, "target": tr("참새"), "center": tr("허수아비"), "color": Color(0.85, 0.72, 0.45)}, sparrow_done)
		4:
			harvest_rice()

func plant_done(ok: bool, good: bool) -> void:
	if not ok:
		say([[tr("최 영감"), tr("허허, 모가 삐뚤빼뚤하구나. 다시 심어 보자.")]], Callable())
		return
	farm_perfect = good
	farm_state = 1
	farm_timer = FARM_GROW
	farm_visual()
	say([[tr("최 영감"), tr("반듯하게 잘 심었구나! 이제 벼가 자라기를 기다리자.")]], Callable())

func sparrow_done(ok: bool, good: bool) -> void:
	if not ok:
		say([[tr("최 영감"), tr("아이쿠, 참새들이 아직 남았구나. 다시 쫓아 다오!")]], Callable())
		return
	farm_perfect = farm_perfect and good
	farm_state = 3
	farm_timer = FARM_GROW
	farm_visual()
	say([[tr("최 영감"), tr("훠이훠이! 참새들이 다 날아갔구나. 이제 이삭이 여물 차례란다.")]], Callable())

func harvest_rice() -> void:
	farm_state = 0
	farm_visual()
	harvests += 1
	save_south()
	sfx("good")
	shake(6)
	burst3d(FARM_C + Vector3(0, 1, 0), Color(1, 0.85, 0.35), 30)
	var pay := 25
	var lines := [["", tr("누렇게 익은 벼를 쓱싹쓱싹 베었다!")]]
	if farm_perfect:
		pay = 30
		lines.append([tr("최 영감"), tr("모도 반듯하고 참새도 말끔히 쫓았으니 올해 쌀이 최고로구나! 덤까지 얹어 주마.")])
	else:
		lines.append([tr("최 영감"), tr("수고했다! 쌀을 판 돈이다.")])
	earn(pay)
	lines.append(["", tr("엽전 %d냥을 받았다! (수확 %d번째) 빈 논에 다시 모를 심을 수 있어요.") % [pay, harvests]])
	say(lines, Callable())

func make_decor() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 21
	# 돌담 (앞쪽은 열어 두었어요)
	make_stone_wall(Vector2(-20, -7), Vector2(-8.2, -7), r)
	make_stone_wall(Vector2(-20, -7), Vector2(-20, 2), r)
	make_stone_wall(Vector2(-8.2, -7), Vector2(-8.2, -1.5), r)
	make_stone_wall(Vector2(5.5, -4.5), Vector2(22.5, -4.5), r)
	make_stone_wall(Vector2(5.5, -4.5), Vector2(5.5, 1.5), r)
	make_stone_wall(Vector2(22.5, -4.5), Vector2(22.5, 1.5), r)
	# 마을 한가운데
	make_persimmon(Vector3(3, 0, 2.5), r)
	# 텃밭, 장작
	make_garden(Vector3(-17.6, 0, -4.6), 3.2, 1.8, r)
	make_garden(Vector3(-8.5, 0, 13), 3.0, 1.6, r)
	make_firewood(Vector3(-9.6, 0, -2.6))
	# 꽃덤불
	for pos in [Vector3(-18.6, 0, 2.4), Vector3(-8.9, 0, 2.2), Vector3(6.4, 0, 2.6), Vector3(21.6, 0, 2.6), Vector3(-4.4, 0, -7), Vector3(0.7, 0, -9), Vector3(-4.4, 0, 13), Vector3(0.7, 0, 18), Vector3(-5.6, 0, -12.5), Vector3(1.8, 0, -12.5), Vector3(7.4, 0, 5.8), Vector3(-11.5, 0, 7.2)]:
		make_flowers(pos, r)
	# 징검돌 (집 앞에서 큰길까지)
	var steps := []
	for z in [1.9, 2.9, 3.9, 4.9, 5.9]:
		steps.append([Vector3(-12 + r.randf_range(-0.25, 0.25), 0.05, z + r.randf_range(-0.1, 0.1)), Vector3(0.85, 0.12, 0.65), stone_color(r)])
	for z in [6.0, 7.0]:
		steps.append([Vector3(14 + r.randf_range(-0.25, 0.25), 0.05, z + r.randf_range(-0.1, 0.1)), Vector3(0.9, 0.12, 0.7), stone_color(r)])
	for x in [-9.0, -8.0, -7.0]:
		steps.append([Vector3(x, 0.05, 3.2 + r.randf_range(-0.2, 0.2)), Vector3(0.8, 0.12, 0.6), stone_color(r)])
	add_blobs(self, steps, stone_blob_mat, true)
	# 시냇가 돌과 물빛, 다리 난간
	for side in [1.0, -1.0]:
		var bank := []
		var x := -38.0
		while x < 38.0:
			x += r.randf_range(2.5, 7.0)
			for k in r.randi_range(1, 3):
				var xx := x + r.randf_range(-0.9, 0.9)
				if absf(xx + 2.0) < 2.3:
					continue
				var zb: float = creek_z(xx) + side * (creek_half(xx) + r.randf_range(-0.25, 0.5))
				var big := r.randf_range(0.4, 1.0)
				bank.append([Vector3(xx, r.randf_range(0.0, 0.08), zb), Vector3(big, big * r.randf_range(0.45, 0.65), big * r.randf_range(0.65, 0.9)), stone_color(r), Vector3(r.randf_range(-10, 10), r.randf_range(0, 360), r.randf_range(-10, 10))])
		add_blobs(self, bank, stone_blob_mat)
	var foam := []
	for i in 22:
		foam.append([Vector3(r.randf_range(-38, 38), 0.07, r.randf_range(-0.9, 0.9)), Vector3(r.randf_range(0.6, 1.4), 0.04, 0.12), Color(0.85, 0.95, 1.0)])
	var foam_mi := add_blobs(self, foam)
	foam_mm = foam_mi.multimesh
	for f in foam:
		foam_data.append([f[0].x, f[0].z, f[1].x, f[2]])
	var rail := Color(0.55, 0.38, 0.22)
	for sx in [-3.45, -0.55]:
		for pz in [-17.3, -15.5, -13.7]:
			add_mbox(self, dark_wood_mat, Vector3(0.16, 0.95, 0.16), Vector3(sx, 0.55, pz))
			add_ball(self, Color(0.72, 0.7, 0.66), 0.14, Vector3(sx, 1.05, pz))
		add_mbox(self, wood_mat, Vector3(0.12, 0.1, 3.9), Vector3(sx, 0.92, -15.5))
		add_mbox(self, wood_mat, Vector3(0.1, 0.08, 3.9), Vector3(sx, 0.55, -15.5))
	# 멀리 보이는 둥근 언덕
	make_butterflies(r)
	make_clouds(r)
	make_grass(r)
	add_box(self, Color(0.42, 0.66, 0.38), Vector3(600, 1, 600), Vector3(0, -0.502, 0)).material_override = ground_mat
	make_border(r)
	# 멀리 겹겹이 보이는 부드러운 산 능선 (가까운 초록 언덕, 먼 푸른 산)
	add_ridge_ring(84.0, 26.0, 9.0, 22.0, Color(0.28, 0.48, 0.24), Color(0.4, 0.58, 0.34), 11)
	add_ridge_ring(128.0, 40.0, 22.0, 46.0, Color(0.34, 0.48, 0.5), Color(0.46, 0.58, 0.64), 23)

func make_butterflies(r: RandomNumberGenerator) -> void:
	var spots := [Vector3(-8.9, 0, 2.2), Vector3(6.4, 0, 2.6), Vector3(-4.4, 0, -7), Vector3(0.7, 0, 18), Vector3(-5.6, 0, -12.5), Vector3(21.6, 0, 2.6), Vector3(-18.6, 0, 2.4)]
	var cols := [Color(1.0, 0.82, 0.25), Color(0.98, 0.98, 1.0), Color(1.0, 0.58, 0.78), Color(0.55, 0.78, 1.0)]
	var body_mat := make_color(Color(0.22, 0.16, 0.12))
	for i in spots.size():
		var root := Node3D.new()
		add_child(root)
		var c: Color = cols[i % cols.size()]
		var wing := butterfly_wing_mesh(c)
		var wmat := StandardMaterial3D.new()
		wmat.vertex_color_use_as_albedo = true
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var left := Node3D.new()
		var right := Node3D.new()
		root.add_child(left)
		root.add_child(right)
		for side in [[left, -1.0], [right, 1.0]]:
			var mi := MeshInstance3D.new()
			mi.mesh = wing
			mi.material_override = wmat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.scale = Vector3(side[1], 1, 1)
			(side[0] as Node3D).add_child(mi)
		# 몸통과 더듬이
		var bd := add_mcyl(root, body_mat, 0.018, 0.012, 0.16, Vector3.ZERO)
		bd.rotation.x = PI / 2.0
		add_ball(root, Color(0.22, 0.16, 0.12), 0.026, Vector3(0, 0.005, 0.085))
		for sx in [-1.0, 1.0]:
			var an := add_mcyl(root, body_mat, 0.004, 0.004, 0.11, Vector3(sx * 0.022, 0.03, 0.13))
			an.rotation = Vector3(PI / 2.0 - 0.5, 0, -sx * 0.35)
			add_ball(root, Color(0.22, 0.16, 0.12), 0.011, Vector3(sx * 0.04, 0.06, 0.175))
		root.scale = Vector3.ONE * 1.25
		butterflies.append([root, left, right, spots[i], r.randf_range(1.2, 2.2), r.randf_range(0.5, 0.9), r.randf_range(0, TAU)])

# 산신령 연못: 이끼 낀 돌 테두리, 뒤쪽 갈대, 연잎과 연꽃, 큰 바위
func make_sansin_pond(c: Vector3) -> void:
	var rad := 3.2
	var r := RandomNumberGenerator.new()
	r.seed = 77
	flat_ellipse(c + Vector3(0, -0.01, 0), rad, rad, 0.06, water_material(1, Vector4(c.x, c.z, rad, rad), Color(0.1, 0.32, 0.46), Color(0.38, 0.64, 0.68)))
	var stones := []
	var a := 0.0
	while a < TAU:
		a += r.randf_range(0.2, 0.32)
		# 나무꾼이 서는 쪽은 낮은 조약돌만
		var front := absf(wrapf(a - 2.53, -PI, PI)) < 0.45
		var k := r.randf_range(0.0, 0.3)
		var sz := Vector3(r.randf_range(0.5, 0.95), r.randf_range(0.3, 0.55), r.randf_range(0.45, 0.8))
		if front:
			sz = Vector3(0.35, 0.12, 0.3)
		stones.append([c + Vector3(cos(a) * (rad + 0.25 + k), 0.06, sin(a) * (rad + 0.25 + k)), sz, stone_color(r)])
		if not front and r.randf() < 0.4:
			stones.append([c + Vector3(cos(a) * (rad + 0.3 + k), sz.y * 0.45, sin(a) * (rad + 0.3 + k)), sz * Vector3(0.7, 0.25, 0.7), Color(0.36, 0.5, 0.26)])
	# 뒤편의 큰 이끼 바위
	stones.append([c + Vector3(1.6, 0.5, -3.3), Vector3(1.8, 1.3, 1.4), Color(0.56, 0.56, 0.54)])
	stones.append([c + Vector3(1.6, 1.1, -3.3), Vector3(1.4, 0.3, 1.1), Color(0.38, 0.52, 0.28)])
	stones.append([c + Vector3(2.6, 0.3, -2.6), Vector3(0.9, 0.7, 0.8), Color(0.6, 0.59, 0.56)])
	add_blobs(self, stones, stone_blob_mat)
	# 갈대·부들, 연잎·연꽃 (흥부네 연못과 같은 한 덩어리 입체, 연못 가운데를 원점으로)
	var st := MeshKit.begin()
	for ang in [-1.2, -0.7, -0.2, 0.4, 0.9]:
		var base := Vector3(cos(ang) * rad * 0.95, 0, sin(ang) * rad * 0.95)
		for i in 6:
			var p := base + Vector3(r.randf_range(-0.4, 0.4), 0, r.randf_range(-0.4, 0.4))
			var hgt := r.randf_range(0.9, 1.5)
			if i % 2 == 0:
				kit_cattail(st, p, hgt, r)
			else:
				kit_reed(st, p, hgt * 1.1, r)
	for i in 7:
		var pa := r.randf_range(-1.6, 1.4)
		var pr := r.randf_range(0.45, 0.85)
		var p := Vector3(cos(pa) * rad * pr, 0.075, sin(pa) * rad * pr)
		kit_lotus_pad(st, p, r.randf_range(0.3, 0.42), r.randf() * TAU, Color(0.36, 0.62, 0.3).lerp(Color(0.48, 0.7, 0.34), r.randf()))
		if i % 2 == 0:
			kit_lotus_flower(st, p + Vector3(0.1, 0.1, 0), 1.0)
	var plants := kit_instance(self, MeshKit.finish(st), c)
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	make_tree(c + Vector3(-1.2, 0, -4.6), "Willow0")

func make_forest() -> void:
	var herb_spots := [Vector3(-24, 0, -25), Vector3(5, 0, -32), Vector3(27, 0, -22)]
	for pos in herb_spots:
		var h := make_spot(pos, "herb", "", tr("약초"), false)
		make_herb_visual(h)

	# 가시덤불로 막힌 연못 (금도끼 은도끼)
	var none := Color(0, 0, 0, 0)
	for hd in [[Vector3(23, 1.1, -37.5), Vector3(1, 2.2, 4)], [Vector3(23, 1.1, -31.25), Vector3(1, 2.2, 2.5)], [Vector3(31.25, 1.1, -30), Vector3(17.5, 2.2, 1)]]:
		var hc := add_solid(hd[0], hd[1], none)
		make_thorn_shrubs(hc.get_parent(), hd[1], Color(0.2, 0.42, 0.22))
	bush_col = add_solid(Vector3(23, 1.0, -34), Vector3(1, 2.0, 3), none)
	make_thorn_shrubs(bush_col.get_parent(), Vector3(1, 2.0, 3), Color(0.36, 0.46, 0.2))
	var bush: Node3D = bush_col.get_parent()
	add_tag(bush, tr("가시덤불"), 1.6)
	add_thing(bush, "bush", "")
	make_sansin_pond(Vector3(33.5, 0, -35.5))
	make_npc("woodman", tr("나무꾼"), Color(0.55, 0.42, 0.3), Vector3(28, 0, -33), 1.0, true)
	make_npc("sansin", tr("산신령"), Color(0.95, 0.95, 1.0), Vector3(31.5, 0, -35), 1.2, false).visible = false

	var keep_clear := herb_spots + wild_keep_clear() + [Vector3(-9, 0, -36), Vector3(-2, 0, -19), Vector3(15, 0, -19.5)]
	var planted := 0
	var tries := 0
	while planted < 30 and tries < 500:
		tries += 1
		var pos := Vector3(rng.randf_range(-37, 37), 0, rng.randf_range(-37.5, -19))
		var ok := not (pos.x > 20.0 and pos.z < -27.5)
		for c in keep_clear:
			if pos.distance_to(c) < 3.0:
				ok = false
		if ok:
			make_tree(pos)
			keep_clear.append(pos)
			planted += 1

func update_quest_text() -> void:
	var t := ""
	if quest == Q_NOLBU:
		t = tr("큰 기와집에 가서 여기가 어딘지 물어보기 (길 따라 오른쪽)")
	elif quest == Q_MEET:
		t = tr("길 건너 초가집의 흥부 만나기 (왼쪽)")
	elif quest == Q_RICE:
		t = tr("흥부와 함께 놀부 마누라에게 쌀 부탁하기")
	elif quest == Q_VILLAGE:
		if mischief_done >= MISCHIEF_NEED:
			t = tr("흥부에게 돌아가기")
		else:
			t = tr("놀부 심술에 당한 마을 사람 돕기 (%d/%d) | 마을 곳곳을 돌아다녀 보세요") % [mischief_done, MISCHIEF_NEED]
	elif quest == Q_SNAKE:
		t = tr("흥부네 처마 밑 제비 둥지 지키기")
	elif quest == Q_HERB:
		t = tr("개울 건너 숲에서 약초 찾기 (%d/%d)") % [herbs_found, HERB_TOTAL]
	elif quest == Q_GIVE:
		t = tr("흥부에게 약초 가져다주기")
	elif quest == Q_GOURD:
		t = tr("흥부네 마당에서 박 타기 (%d/3)") % gourds_done
	elif quest == Q_NOLBU2:
		t = tr("시끌시끌한 놀부네에 가 보기")
	elif quest == Q_RETURN:
		t = tr("흥부에게 돌아가 소식 전하기")
	elif quest == Q_END:
		t = tr("흥부와 놀부 이야기 끝! 마을을 둘러보고, 흥부에게 말을 걸면 엔딩을 다시 고를 수 있어요")
	quest_label.text = tr("할 일: %s\n엽전 %d냥 | 조각 %d/%d | 심술 수습 %d/5") % [t, shown_coins, pieces_found, PIECE_TOTAL, mischief_done]

func talk_to(id: String) -> void:
	if id == "nolbu":
		talk_nolbu()
	elif id == "wife":
		talk_wife()
	elif id == "heungbu":
		talk_heungbu()
	elif id == "kid1":
		talk_kid1()
	elif id == "kid2":
		if gourds_done >= 1:
			say([[tr("막내"), tr("쌀밥 세 그릇이나 먹었어! 배가 뽈록해.")]], Callable())
		else:
			say([[tr("막내"), tr("배고파... 그래도 제비가 빨리 나았으면 좋겠어.")]], Callable())
	elif id == "dokkaebi":
		say([[tr("도깨비"), tr("껄껄, 책 밖에서 온 아이로구나. 너는 착하니 겁낼 것 없다.")]], Callable())
	elif id == "merchant":
		shop()
	elif id == "woodman":
		talk_woodman()
	elif id == "fisher":
		talk_fisher()
	elif id == "choi":
		talk_choi()
	elif id == "sansin":
		say([[tr("산신령"), tr("정직한 마음을 잊지 말거라. 그것이 금도끼보다 귀하니라.")]], Callable())
	else:
		talk_villager(id)


# ---------- 놀부네 ----------
func talk_nolbu() -> void:
	if quest == Q_NOLBU:
		say([
			[tr("놀부"), tr("뭐냐, 웬 꼬마가 남의 집 앞에서 얼쩡거려?")],
			[tr("놀부"), tr("옷차림은 또 그게 뭐냐? 저고리도 아니고, 신발은 왜 그 모양이야?")],
			[tr("놀부"), tr("길을 잃었다고? 내 알 바 아니다! 책 속에서 왔다니, 별 실없는 소리를 다 듣겠네.")],
			[tr("놀부"), tr("밥? 흥! 물 한 모금도 아깝다. 길 건너 내 아우 흥부한테나 가 보든지.")],
		], func(): set_quest(Q_MEET))
	elif quest == Q_NOLBU2:
		say([
			[tr("놀부"), tr("흥부 놈이 제비 덕에 부자가 됐다지? 그깟 거 나도 한다!")],
			[tr("놀부"), tr("그래서 내가 제비 다리를 똑 부러뜨린 다음 고쳐 줬지. 으하하!")],
			[tr("놀부"), tr("자, 봐라. 내 박은 흥부네 것보다 훨씬 크지? 슬근슬근 톱질하세...")],
			[tr("놀부"), tr("어? 어어? 박 속에서 뭐가 나온다!")],
		], after_nolbu_boast)
	elif quest == Q_DOKKAEBI:
		ask(tr("놀부"), tr("얘야... 염치없다만, 흥부한테 내 얘기 좀 잘 해 주겠느냐?"), [tr("도와준다"), tr("모른 척한다")], on_nolbu_choice)
	elif quest >= Q_RETURN:
		if helped_nolbu:
			say([[tr("놀부"), tr("네가 내 편을 들어 주다니... 박대해서 미안했다, 얘야. 이제 심술은 안 부리마.")]], Callable())
		else:
			say([[tr("놀부"), tr("내가 욕심이 과했다... 다 내 탓이지, 누굴 원망하겠느냐.")]], Callable())
	else:
		say([[tr("놀부"), tr("아직도 안 갔느냐? 내 마당 흙 닳는다, 썩 가거라!")]], Callable())

func talk_wife() -> void:
	if quest == Q_RICE:
		say([
			[tr("흥부"), tr("형수님, 아이들이 굶고 있습니다. 쌀 한 되만 꾸어 주십시오.")],
			[tr("놀부 마누라"), tr("뭐야? 남 줄 쌀이 어디 있어! 이 밥주걱 맛이나 봐라!")],
			[tr("흥부"), tr("아이고! ...어? 뺨에 밥풀이 붙었네. 형수님, 이쪽 뺨도 마저 때려 주십시오!")],
			[tr("흥부"), tr("얘야, 바가지를 들고 튀는 밥풀을 받아 다오. 주걱은 피하고!")],
		], start_rice)
	elif quest >= Q_RETURN:
		say([[tr("놀부 마누라"), tr("아이고, 내 팔자야... 주걱으로 때린 벌을 받나 보다.")]], Callable())
	else:
		say([[tr("놀부 마누라"), tr("뭘 봐? 우리 집엔 남 줄 쌀 한 톨 없어!")]], Callable())

func start_rice() -> void:
	start_game("catch", {"world": true, "scene": "rice", "title": tr("놀부 마누라의 밥주걱은 피하고\n튀는 밥풀만 바가지로 받으세요"), "goal": 8, "interval": 0.6, "speed": 0.42, "bad_ratio": 0.35, "good": tr("밥풀"), "bad": tr("주걱"), "basket": tr("바가지"), "art": "world", "rounds": [{"goal": 8, "interval": 0.5, "bad_ratio": 0.45, "round_text": tr("놀부 마누라가 약이 올랐어요! 주걱이 더 자주 날아와요"), "title": tr("주걱이 더 자주 날아와요!\n밥풀만 골라 받으세요")}, {"goal": 10, "interval": 0.42, "speed": 0.5, "bad_ratio": 0.3, "round_text": tr("밥솥이 넘쳐요! 밥풀이 우수수 쏟아져요"), "title": tr("마지막! 밥풀이 우수수\n주걱은 그래도 조심!")}]}, rice_done)

func rice_done(ok: bool, _good: bool) -> void:
	if not ok:
		say([[tr("흥부"), tr("아이쿠, 주걱에 너무 많이 맞았다... 형수님께 다시 부탁해 보자꾸나.")]], Callable())
		return
	var heungbu: Node3D = npcs["heungbu"]
	heungbu.position = Vector3(-12, 0, 2.5)
	say([
		[tr("흥부"), tr("허허, 밥풀이 한 줌은 되는구나. 아이들 죽이라도 끓여 주겠다.")],
		[tr("놀부 마누라"), tr("저, 저런 못난이들! 썩 꺼져!")],
		[tr("흥부"), tr("나는 품을 팔러 가야겠다. 형님 심술에 마을 사람들이 고생이 많은데, 네가 좀 도와주겠느냐?")],
	], func(): set_quest(Q_VILLAGE))

func after_nolbu_boast() -> void:
	nolbu_gourd.visible = false
	var dok: Node3D = npcs["dokkaebi"]
	dok.visible = true
	pop3d(dok, true)
	sfx("crack")
	shake(22)
	hit_stop(0.08)
	flash(Color(1, 1, 1))
	burst3d(dok.position + Vector3(0, 1.5, 0), Color(0.6, 0.68, 0.4), 30)
	set_quest(Q_DOKKAEBI)
	say([
		[tr("도깨비"), tr("이놈 놀부야! 멀쩡한 제비 다리를 일부러 부러뜨려?")],
		[tr("놀부"), tr("아이고, 도깨비님! 잘못했습니다, 살려 주십시오!")],
		[tr("도깨비"), tr("욕심으로 얻은 재물은 내가 몽땅 가져가마. 뚝딱!")],
		[tr("놀부"), tr("아이고, 내 재산... 내 기와집... 흑흑.")],
	], func(): ask(tr("놀부"), tr("얘야... 염치없다만, 흥부한테 내 얘기 좀 잘 해 주겠느냐?"), [tr("도와준다"), tr("모른 척한다")], on_nolbu_choice))

func on_nolbu_choice(i: int) -> void:
	helped_nolbu = i == 0
	if helped_nolbu:
		say([[tr("놀부"), tr("고, 고맙다... 박대한 나를 도와주다니. 내가 부끄럽구나.")]], func(): set_quest(Q_RETURN))
	else:
		say([[tr("놀부"), tr("그래, 내가 한 짓이 있는데 무슨 낯으로... 흑흑.")]], func(): set_quest(Q_RETURN))


# ---------- 흥부네 ----------
func talk_heungbu() -> void:
	if quest == Q_NOLBU:
		say([[tr("흥부"), tr("어서 오너라. 처음 보는 옷이로구나. 길을 잃었으면 저기 큰 기와집 형님께 먼저 여쭤 보렴.")]], Callable())
	elif quest == Q_MEET:
		say([
			[tr("흥부"), tr("아이고, 형님 댁에서 그냥 쫓겨났다고? 저런, 많이 놀랐겠구나.")],
			[tr("흥부"), tr("옛이야기 책을 펼쳤더니 여기였다고? 허허, 신기한 일도 다 있구나. 그 책 좀 보자.")],
			[tr("흥부"), tr("이런, 책장이 텅 비었구나. 이야기가 채워져야 돌아갈 길이 열리려나 보다.")],
			[tr("흥부"), tr("밥이라도 먹이고 싶다만... 실은 쌀이 똑 떨어졌단다.")],
			[tr("흥부"), tr("형님 댁에 쌀을 꾸러 가려던 참인데, 같이 가 주겠느냐?")],
		], after_meet)
	elif quest == Q_RICE:
		say([[tr("흥부"), tr("형수님께 같이 부탁드려 보자꾸나. 바로 옆에 계신다.")]], Callable())
	elif quest == Q_VILLAGE:
		if mischief_done >= MISCHIEF_NEED:
			say([
				[tr("흥부"), tr("마을 사람들을 도와줬다고? 장하구나!")],
				[tr("흥부"), tr("그런데 큰일이다! 처마 밑 제비 둥지에 구렁이가 나타났어!")],
			], func(): set_quest(Q_SNAKE))
		else:
			say([[tr("흥부"), tr("형님 심술에 당한 사람이 마을에 다섯이나 된단다. 셋만 도와줘도 큰 힘이 될 게다.")]], Callable())
	elif quest == Q_SNAKE:
		say([[tr("흥부"), tr("어서 둥지를 지켜 다오! 우리 집 처마 밑이다.")]], Callable())
	elif quest == Q_HERB:
		say([[tr("흥부"), tr("약초는 개울 건너 뒷산 숲에 있단다. 나무 사이를 잘 살펴보렴.")]], Callable())
	elif quest == Q_GIVE:
		say([
			[tr("흥부"), tr("오오, 세 포기나! 정말 고맙구나.")],
			[tr("흥부"), tr("약초를 바르고 실로 다리를 감아 줘야 한단다.")],
			[tr("흥부"), tr("내 손은 거칠어서... 네가 살살 감아 주겠느냐?")],
		], start_heal)
	elif quest == Q_GOURD:
		say([[tr("흥부"), tr("박은 마당에 있단다. 하나씩 같이 타 보자꾸나.")]], Callable())
	elif quest == Q_NOLBU2:
		say([[tr("흥부"), tr("형님 댁이 시끌시끌하구나. 무슨 일인지 가 보겠느냐?")]], Callable())
	elif quest == Q_RETURN:
		var lines := [[tr("흥부"), tr("형님이 도깨비한테 혼쭐이 나셨다고? 저런...")]]
		if helped_nolbu:
			lines.append([tr("흥부"), tr("네가 형님 편을 들어 주었구나. 고맙다. 우리 새 집에서 함께 지내시라 해야겠다.")])
		else:
			lines.append([tr("흥부"), tr("미워도 내 형님이다. 우리 새 집에서 함께 지내시라 해야겠구나.")])
		lines.append([tr("흥부"), tr("얘야, 네 책 좀 보렴. 빈 책장에 우리 이야기가 거의 채워졌구나. 마지막 한 줄만 비어 있다.")])
		lines.append([tr("흥부"), tr("그 한 줄은 네가 정해 다오. 네 덕에 제비도 살고 우리 식구도 살았으니.")])
		say(lines, ask_final)
	else:
		ask(tr("흥부"), tr("집으로 돌아가는 길, 꼭 찾기를 바란다. 이야기의 마지막 한 줄을 다시 고르겠느냐?"), [tr("다시 고를래요"), tr("이대로 둘래요")], on_replay_choice)

func after_meet() -> void:
	var heungbu: Node3D = npcs["heungbu"]
	heungbu.position = Vector3(12.2, 0, 9.8)
	set_quest(Q_RICE)

func talk_kid1() -> void:
	if hide_state == 0:
		hide_state = 1
		for t in things:
			if t["kind"] == "hider":
				var node: Node3D = t["node"]
				node.visible = true
		say([[tr("첫째"), tr("그 옷 어디서 났어? 처음 봐! 참, 심심한데 숨바꼭질 하자.")], [tr("첫째"), tr("동생 넷이 마을 어딘가에 숨었어. 다 찾으면 내 보물을 줄게!")]], Callable())
	elif hide_state == 1:
		if hiders_found >= 4:
			hide_state = 2
			earn(20)
			say([[tr("첫째"), tr("벌써 다 찾았어? 대단하다! 약속한 보물이야.")], ["", tr("엽전 20냥을 받았다!")]], Callable())
		else:
			say([[tr("첫째"), tr("아직 %d명 남았어. 집 뒤, 나무 뒤, 다리 밑을 잘 봐!") % (4 - hiders_found)]], Callable())
	elif gourds_done >= 2:
		say([[tr("첫째"), tr("나도 새 옷 입었어! 다음엔 어느 이야기로 가? 나도 따라가고 싶다.")]], Callable())
	else:
		say([[tr("첫째"), tr("우리 아버지는 세상에서 제일 착해. 가난해도 제비까지 돌봐 준다니까!")]], Callable())

# 구렁이 쫓기
func start_snake() -> void:
	start_game("tap", {"world": true, "scene": "snake", "title": tr("구렁이가 제비 둥지로 기어와요!\n닿기 전에 눌러서 쫓아내세요"), "goal": 8, "interval": 0.75, "life": 1.6, "target": tr("구렁이"), "center": tr("둥지"), "color": Color(0.5, 0.38, 0.25), "art": "world", "rounds": [{"goal": 8, "interval": 0.65, "life": 1.3, "round_text": tr("구렁이가 약이 올라 더 빨리 기어와요"), "title": tr("구렁이가 더 빨라졌어요!\n재빨리 눌러 쫓아내세요")}, {"goal": 8, "interval": 0.55, "life": 1.1, "round_text": tr("마지막 힘을 내요! 새끼 제비들이 떨고 있어요"), "title": tr("마지막! 둥지를 끝까지 지켜요")}]}, snake_done)

func snake_done(ok: bool, _good: bool) -> void:
	if not ok:
		say([[tr("흥부"), tr("구렁이가 둥지에 닿았다! 얼른 다시 쫓아 다오!")]], Callable())
		return
	for t in things:
		if t["kind"] == "herb":
			var node: Node3D = t["node"]
			node.visible = true
	say([
		["", tr("구렁이는 달아났지만, 놀란 새끼 제비 한 마리가 떨어져 다리를 다쳤다.")],
		[tr("흥부"), tr("저런, 가엾어라! 뒷산 숲에서 약초를 세 포기만 구해다 주겠느냐? 분홍빛 나는 풀이란다.")],
	], func(): set_quest(Q_HERB))

# 제비 치료
func start_heal() -> void:
	start_game("circle", {"world": true, "scene": "heal", "art": "world", "trail": Color(1, 1, 1), "title": tr("다친 제비 다리에 부목을 대고\n둘레를 천천히 돌며 실을 감아요"), "label": tr("제비"), "turns": 4.0, "max_speed": 11.0, "warn": tr("너무 빨라요! 제비가 아파해요"), "color": Color(0.2, 0.22, 0.35), "rounds": [{"turns": 4.0, "max_speed": 9.0, "round_text": tr("부목을 댔어요! 이번엔 더 살살, 실을 단단히 감아요"), "title": tr("실을 단단히 감아요\n더 천천히, 살살 돌려요")}]}, heal_done)

func heal_done(ok: bool, good: bool) -> void:
	if not ok:
		say([[tr("흥부"), tr("제비가 놀라서 푸드덕거리는구나. 숨을 고르고 다시 살살 감아 보자.")]], start_heal)
		return
	var lines := [[tr("제비"), tr("짹짹!")]]
	if good:
		lines.append([tr("흥부"), tr("허허, 아주 꼼꼼하게 감았구나. 제비가 하나도 안 아파하는구나.")])
	else:
		lines.append([tr("흥부"), tr("조금 놀랐나 보다만, 그래도 잘 감아 주었구나.")])
	lines.append([tr("흥부"), tr("어라, 네 책에 제비 그림이 생겼구나! 이야기가 채워지고 있나 보다.")])
	lines.append([tr("흥부"), tr("다 나으면 강남으로 날아가겠지. 고맙다, 얘야.")])
	say(lines, after_heal_talk)

func after_heal_talk() -> void:
	set_quest(Q_SEASON)
	show_card(tr("제비는 따뜻한 강남으로 날아갔어요.\n\n계절이 바뀌고,\n이듬해 봄..."), 0.0, 3.0, after_season)

func after_season() -> void:
	set_quest(Q_SEED)
	say([
		[tr("제비"), tr("짹짹! 짹짹!")],
		[tr("흥부"), tr("아니, 작년 그 제비가 아니냐! 입에 문 건... 박씨로구나.")],
		[tr("흥부"), tr("마당에 심었더니 어느새 커다란 박이 세 통이나 열렸단다.")],
		[tr("흥부"), tr("얘야, 나와 같이 박을 타 보지 않겠느냐? 박자가 너무 어긋나면 톱이 끼니 조심하고.")],
	], after_seed)

func after_seed() -> void:
	for t in things:
		if t["kind"] == "gourd":
			var node: Node3D = t["node"]
			node.visible = true
	set_quest(Q_GOURD)

# 박 타기
func start_saw() -> void:
	start_game("follow", {"world": true, "scene": "saw", "art": "world", "title": tr("슬근슬근 톱질하세! (%d번째 박)\n아래 손잡이를 흥부와 같이 좌우로") % (gourds_done + 1), "slow": 2.4 - gourds_done * 0.35, "tol": 0.42 - gourds_done * 0.04, "goal": 6.0, "patience": 4.0 - gourds_done * 0.5, "color": Color(0.82, 0.9, 0.62)}, saw_done)

func saw_done(ok: bool, _good: bool) -> void:
	if not ok:
		say([[tr("흥부"), tr("아이쿠, 박자가 어긋나 톱이 박에 끼었구나. 숨 한번 돌리고 다시 타 보자.")]], Callable())
		return
	var g: Node3D = saw_thing["node"]
	g.visible = false
	sfx("crack")
	shake(22)
	hit_stop(0.08)
	flash(Color(1, 1, 1))
	burst3d(g.position + Vector3(0, 1.2, 0), PAPER, 30)
	spawn_treasure(gourds_done, g.position)
	treasure_pos.append(g.position)
	var all_lines := [
		[
			[tr("흥부"), tr("아이고, 쌀이다! 하얀 쌀이 끝도 없이 쏟아지는구나!")],
			[tr("막내"), tr("쌀밥이다! 아버지, 오늘은 배불리 먹어요?")],
			[tr("흥부"), tr("그럼, 그럼. 네 몫으로 엽전도 나왔구나. 자, 다음 박도 타 보자.")],
		],
		[
			[tr("흥부"), tr("이번엔 비단이로구나! 고운 비단이 필필이 나온다!")],
			[tr("첫째"), tr("우와, 우리도 새 옷 입는 거예요?")],
			[tr("흥부"), tr("허허, 마지막 박이 남았구나. 톱질이 점점 빨라지니 잘 따라오너라.")],
		],
		[
			[tr("흥부"), tr("아니, 이번엔 목수들이 우르르 나오는구나!")],
			[tr("흥부"), tr("뚝딱뚝딱, 눈 깜짝할 사이에 새 집을 지어 주었구나!")],
			[tr("흥부"), tr("착한 일을 하면 복이 온다더니... 이 은혜는 잊지 않으마.")],
			[tr("흥부"), tr("그런데 형님 댁이 왜 저리 시끄러울꼬? 한번 가 보겠느냐?")],
		],
	]
	var lines: Array = all_lines[gourds_done]
	gourds_done += 1
	earn(15)
	say(lines, after_gourd_talk)

func after_gourd_talk() -> void:
	if gourds_done >= 3:
		nolbu_gourd.visible = true
		set_quest(Q_NOLBU2)
	else:
		update_quest_text()

func spawn_treasure(order: int, pos: Vector3) -> void:
	var pile := Node3D.new()
	pile.position = pos
	add_child(pile)
	if order == 0:
		spawn_rice(pile)
		add_tag(pile, tr("쌀"), 2.0)
	elif order == 1:
		spawn_silk(pile)
		add_tag(pile, tr("비단"), 2.0)
	else:
		spawn_gold(pile)
		add_tag(pile, tr("금은보화"), 1.6)
		hut.visible = false
		pop3d(make_house(hut.position, Vector3(7, 3.4, 4.5), Color(0.96, 0.94, 0.88), Color(0.2, 0.35, 0.5), "tile"), true)
	pop3d(pile, true)


# ---------- 1장 엔딩 ----------
func ask_final() -> void:
	var opts := [tr("형님도 우리 집에서 함께 지내요"), tr("형님은 벌 받은 대로 두어요")]
	if coins >= RICH_COINS:
		opts.append(tr("보물로 땅을 더 사서 불려요"))
	ask(tr("흥부"), tr("이야기의 마지막 한 줄이다. 형님을 어찌하면 좋을꼬?"), opts, on_final_choice)

func on_replay_choice(i: int) -> void:
	if i == 0:
		say([[tr("흥부"), tr("그래, 마지막 한 줄은 몇 번이고 다시 쓸 수 있지.")]], ask_final)

func on_final_choice(i: int) -> void:
	var id := "original"
	if i == 0:
		if helped_nolbu and mischief_done >= 5:
			id = "true"
		else:
			id = "awkward"
	elif i == 2:
		id = "greed"
	finish_chapter(id)

func ending_data(id: String) -> Array:
	match id:
		"true":
			return [tr("함께 사는 집"), tr("놀부는 마을 사람들을 하나하나 찾아가 고개를 숙였어요.\n처음엔 닫혀 있던 대문들이 하나둘 열렸고,\n흥부네 처마 밑 제비집은 둘로 늘었답니다.\n\n책의 첫 장이 환하게 채워졌어요.")]
		"awkward":
			return [tr("아직은 어색한 화해"), tr("흥부는 형님을 새 집에 모셨어요.\n하지만 놀부에게 상처받은 마을 사람들은\n아직 대문을 활짝 열지 못했어요.\n\n용서는 한 사람만의 일이라서\n시간이 더 필요한가 봐요.\n\n책의 첫 장이 반쯤 채워졌어요.")]
		"greed":
			return [tr("작은 놀부"), tr("보물로 땅을 사고 또 사던 흥부네 대문은\n해마다 높아지고 굳게 닫혔어요.\n처마 밑 제비는 다른 집으로 떠났고,\n마을 사람들은 흥부를 '작은 놀부'라 불렀어요.\n\n책장의 글씨가 흐릿하게 번졌어요.\n욕심은 누구의 마음에든 찾아오나 봐요.")]
	return [tr("권선징악"), tr("놀부는 도깨비에게 모든 것을 잃고\n흥부네 담장 밖을 오래 서성였어요.\n\n착한 마음에는 복이, 욕심에는 화가 따른다지만\n담장 밖 뒷모습이 자꾸 마음에 걸렸어요.\n\n책의 첫 장이 채워졌어요.")]

# 모은 엔딩을 기억해요 ([common] endings). 지금까지 모은 개수를 돌려줘요
func save_ending(id: String) -> int:
	return record_ending("ch1", id)

func finish_chapter(id: String) -> void:
	ending_id = id
	var seen := save_ending(id)
	set_quest(Q_END)
	var d := ending_data(id)
	show_card(tr("%s\n\n엔딩 “%s” (모은 엔딩 %d/%d)\n흥부와 놀부  끝") % [d[1], d[0], seen, ENDING_COUNT], 0.0, 5.0, Callable())


# ---------- 마을 사람 돕기 ----------
func talk_villager(id: String) -> void:
	var v: Dictionary = villagers[id]
	var who: String = v["name"]
	var state: int = mischief.get(id, 0)
	if state == 2:
		say([[who, tr("네 덕에 한시름 놓았다. 고맙다!")]], Callable())
	elif id == "park" and park_dug:
		say([[who, tr("도랑은 다 팠으니 이제 용두레로 물만 퍼 올리면 돼!")]], start_park_lift)
	elif id == "park":
		var cfg1: Dictionary = (v["cfg"] as Dictionary).duplicate()
		cfg1["title"] = tr("[%d/%d] %s") % [1, 2, cfg1["title"]]
		say(v["ask"], func(): start_game(v["game"], cfg1, villager_game_done.bind(id)))
	elif v.has("game"):
		say(v["ask"], func(): start_game(v["game"], v["cfg"], villager_game_done.bind(id)))
	elif state == 0:
		mischief[id] = 1
		if id == "suni":
			for t in things:
				if t["kind"] == "laundry":
					var node: Node3D = t["node"]
					node.visible = true
		say(v["ask"], Callable())
	elif (id == "dori" and has_yeot) or (id == "suni" and laundry_found >= 3):
		if id == "dori":
			has_yeot = false
		finish_mischief(id)
	else:
		say([[who, v["wait"]]], Callable())

func villager_game_done(ok: bool, _good: bool, id: String) -> void:
	var v: Dictionary = villagers[id]
	if ok and id == "ong":
		# 진흙을 발라 금이 사라졌어요
		for c in ong_cracks:
			(c as Node3D).visible = false
	if ok and id == "park":
		# 1단계 도랑 파기 성공 → 2단계 용두레
		park_dug = true
		update_ditch_spot()
		start_park_lift()
		mg_hold = 2.4
		sfx("good")
		round_banner(tr("%d단계 성공!") % 1, tr("도랑을 다 팠어요! 그런데 둠벙 물이 낮아서 안 넘어와요.\n용두레로 물을 퍼 올려요"), mg_hold)
		return
	if ok:
		finish_mischief(id)
		update_ditch_spot()
	else:
		say([[v["name"], v["fail"]]], Callable())

func finish_mischief(id: String) -> void:
	var v: Dictionary = villagers[id]
	mischief[id] = 2
	mischief_done += 1
	earn(10)
	say([[v["name"], v["done"]], ["", tr("엽전 10냥을 받았다! (놀부 심술 수습 %d/5)") % mischief_done]], Callable())


# ---------- 품팔이와 장터 ----------
# 품팔이 단골: 같은 일을 여러 번 하면 단골 → 솜씨꾼 → 장인. 품삯이 오르고, 오를 때마다 마을 사람이 칭찬하며 덤을 줘요
# (2026-11-28 미니게임 늘리기: 같은 일을 되풀이할 이유와 목표. 나중에 집 고치기 재료와도 이어요)
const JOB_LEVELS := [3, 7, 12]
const JOB_BONUS := [0, 3, 6, 10]
const JOB_GIFT := [10, 20, 40]
const JOB_TITLES_KO := {
	"water": ["물 긷는 단골", "샘물지기", "우물 장인"],
	"wood": ["나무하는 단골", "도끼 솜씨꾼", "나무꾼 장인"],
	"gam": ["감 따는 단골", "장대 솜씨꾼", "까치밥 지킴이"],
	"shoes": ["짚신 단골", "짚신 솜씨꾼", "짚신 장인"],
}
var JOB_TITLES: Dictionary = trd(JOB_TITLES_KO)
const JOB_PRAISE_KO := {
	"water": "우물가 아낙",
	"wood": "나무터 영감",
	"gam": "감나무집 할아버지",
	"shoes": "짚신 할아범",
}
var JOB_PRAISE: Dictionary = trd(JOB_PRAISE_KO)
var job_counts := {}
var cur_job := ""

func job_level(id: String) -> int:
	var n := int(job_counts.get(id, 0))
	var lv := 0
	for th in JOB_LEVELS:
		if n >= th:
			lv += 1
	return lv

func job_badge(id: String) -> String:
	var n := int(job_counts.get(id, 0))
	var lv := job_level(id)
	if lv >= JOB_LEVELS.size():
		return " ★"
	return " (%d/%d)" % [n, JOB_LEVELS[lv]]

func start_job(id: String) -> void:
	cur_job = id
	if id == "water":
		start_well3d()
		return
	if id == "water_2d":
		start_game("catch", {"art": "water", "title": tr("두레박을 좌우로 움직여 물방울만 받아요\n돌멩이는 피해요"), "goal": 10, "interval": 0.55, "speed": 0.5, "bad_ratio": 0.3, "good": tr("물"), "bad": tr("돌"), "basket": tr("두레박")}, job_done)
	elif id == "wood":
		start_wood3d()
	elif id == "gam":
		start_gam3d()
	elif id == "wood_2d":
		start_game("tap", {"art": "wood", "title": tr("통나무가 올라오면\n눌러서 쩍! 장작을 패요"), "goal": 10, "interval": 0.7, "life": 1.3, "target": tr("장작"), "center": tr("나무"), "color": Color(0.5, 0.35, 0.2)}, job_done)
	else:
		start_game("circle", {"world": true, "scene": "straw", "art": "world", "trail": Color(0.9, 0.78, 0.42), "title": tr("짚을 빙글빙글 꼬아 짚신을 삼아요\n너무 빠르면 짚이 끊어져요"), "label": tr("짚신"), "turns": 5.0, "max_speed": 12.0, "warn": tr("짚이 끊어질 것 같아요!"), "color": Color(0.8, 0.68, 0.35)}, job_done)

func job_done(ok: bool, good: bool) -> void:
	if not ok:
		say([["", tr("일을 망쳐서 품삯을 받지 못했다. 다시 해 보자.")]], Callable())
		return
	var id := cur_job if cur_job != "" else "shoes"
	var lv0 := job_level(id)
	job_counts[id] = int(job_counts.get(id, 0)) + 1
	var lv := job_level(id)
	var pay := 10 + int(JOB_BONUS[lv0])
	if good:
		pay += 5
	earn(pay)
	var lines := []
	if good:
		lines.append(["", tr("솜씨가 좋다고 덤까지 받았다. 엽전 %d냥!") % pay])
	else:
		lines.append(["", tr("품삯으로 엽전 %d냥을 받았다.") % pay])
	if lv > lv0:
		var title: String = JOB_TITLES[id][lv - 1]
		var gift: int = JOB_GIFT[lv - 1]
		earn(gift)
		sfx("good")
		lines.append([JOB_PRAISE[id], tr("허허, 이제 보니 \"%s\"(이)로구나! 앞으로 품삯을 더 쳐주마.") % title])
		lines.append(["", tr("칭호 \"%s\"! 덤으로 엽전 %d냥, 다음부터 품삯 +%d냥.") % [title, gift, int(JOB_BONUS[lv])]])
		if lv < JOB_LEVELS.size():
			lines.append(["", tr("(%d번 더 하면 다음 칭호)") % (int(JOB_LEVELS[lv]) - int(job_counts[id]))])
	save_progress()
	say(lines, Callable())

func shop() -> void:
	ask(tr("장터 상인"), tr("어서 오너라! 무엇을 줄까? (가진 엽전 %d냥)") % coins, [tr("엿 5냥"), tr("짚신 20냥 (발이 빨라져요)"), tr("낫 15냥 (덤불을 베요)"), tr("한복 40냥 (옷 갈아입기)"), tr("그만 볼래요")], on_shop)

func on_shop(i: int) -> void:
	if i >= 4:
		return
	var prices := [5, 20, 15, 40]
	var owned := (i == 0 and has_yeot) or (i == 1 and has_shoes) or (i == 2 and has_sickle) or (i == 3 and has_hanbok)
	if owned:
		say([[tr("장터 상인"), tr("그건 이미 가지고 있잖니.")]], shop)
		return
	if coins < prices[i]:
		say([[tr("장터 상인"), tr("엽전이 모자라는구나. 우물, 나무터, 짚더미, 감나무에서 품을 팔거나 남쪽 연못에서 낚시를 하고, 최 영감네 논일을 도우면 엽전을 벌 수 있단다.")]], Callable())
		return
	coins -= prices[i]
	if i == 0:
		has_yeot = true
	elif i == 1:
		has_shoes = true
	elif i == 2:
		has_sickle = true
	else:
		has_hanbok = true
		recolor_outfit(player_body, Color(0.45, 0.78, 0.72))
		pop3d(player)
		burst3d(player.position + Vector3(0, 1, 0), Color(0.45, 0.78, 0.72), 20)
	sfx("coin")
	update_quest_text()
	say([[tr("장터 상인"), tr("옜다, 잘 쓰거라!")]], shop)


# ---------- 숨은 이야기: 금도끼 은도끼 ----------
func talk_woodman() -> void:
	if axe_done:
		say([[tr("나무꾼"), tr("네 정직함 덕분에 어머니를 잘 모시게 됐어. 고마워!")]], Callable())
		return
	var sansin: Node3D = npcs["sansin"]
	sansin.visible = true
	pop3d(sansin, true)
	burst3d(sansin.position + Vector3(0, 1, 0), Color(0.6, 0.8, 1.0), 20)
	say([
		[tr("나무꾼"), tr("엉엉... 하나뿐인 쇠도끼를 연못에 빠뜨렸어. 나무를 해야 어머니를 모시는데...")],
		[tr("산신령"), tr("어흠. 나는 이 연못의 산신령이니라.")],
		[tr("산신령"), tr("책 밖에서 온 아이야, 네가 대신 시험을 받아 보아라.")],
		[tr("산신령"), tr("내가 연못에서 도끼를 하나씩 들어 올리마. 나무꾼의 낡은 쇠도끼일 때만 눌러 받거라.")],
		[tr("산신령"), tr("번쩍이는 금도끼, 은도끼에 손을 대면... 욕심으로 알겠느니라!")],
	], start_axe_game)

func start_axe_game() -> void:
	start_game("axe", {"world": true, "art": "world", "title": tr("산신령이 도끼를 들어 올려요\n낡은 쇠도끼일 때만 눌러서 받아요!")}, axe_game_done)
	var sansin: Node3D = npcs["sansin"]
	var sp := sansin.position
	var stand := Vector3(29.3, 0, -32.6)
	var dir := (stand - sp) * Vector3(1, 0, 1)
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	world_game_begin(stand, sp, Vector3(26.4, 1.9, -31.4), sp + Vector3(0, 0.75, 0))
	world_move(sansin, sp, stand)
	if npcs.has("woodman"):
		var wm: Node3D = npcs["woodman"]
		world_move(wm, stand + Vector3(0.9, 0, 0.9), sp)
		for lb2 in wm.find_children("*", "Label3D", true, false):
			world_hide(lb2)
	for lb in sansin.find_children("*", "Label3D", true, false):
		world_hide(lb)
	var axes := {}
	for kind in ["gold", "silver", "iron"]:
		var ax := make_axe_model(kind)
		ax.visible = false
		axes[kind] = ax
	w["axes"] = axes
	w["sansin"] = sp
	# 도끼 머리가 위쪽 안내판에 가리지 않게 낮게, 산신령 앞쪽으로 들어 올려요
	w["top"] = sp + dir * 0.8 + side * 0.55 + Vector3(0, 0.65, 0)
	w["state"] = "gap"
	w["timer"] = 1.0
	w["cur"] = ""
	w["since_iron"] = 0
	axe_info()

# 도끼 머리: 둥글게 휜 날, 날 쪽으로 얇아지는 두께, 반짝이는 날끝 (코드로 만든 고운 모양)
func axe_head_mesh(edge_col: Color, body_col: Color) -> ArrayMesh:
	# 옆에서 본 모양 (x: 날 쪽, y: 위). 자루 구멍(눈)은 x=0 근처
	var outline := PackedVector2Array()
	outline.append(Vector2(-0.075, 0.30))
	outline.append(Vector2(0.0, 0.295))
	for i in 7:
		var t := i / 6.0
		# 아래쪽 턱: 날 쪽으로 갈수록 아래로 휘어 내려가요
		outline.append(Vector2(0.03 + t * 0.22, 0.29 - t * t * 0.11))
	for i in 13:
		var t := -1.0 + i / 6.0
		# 날끝: 바깥으로 둥글게 부풀어요
		outline.append(Vector2(0.265 + 0.045 * (1.0 - t * t), 0.365 + t * 0.19))
	for i in 7:
		var t := 1.0 - i / 6.0
		outline.append(Vector2(0.03 + t * 0.22, 0.43 + t * t * 0.125))
	outline.append(Vector2(0.0, 0.425))
	outline.append(Vector2(-0.075, 0.42))
	var tris := Geometry2D.triangulate_polygon(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 두께: 눈 쪽 두껍고 날 쪽 얇게
	var thick := func(x: float) -> float:
		return lerpf(0.075, 0.012, clampf((x + 0.02) / 0.32, 0.0, 1.0))
	var col_at := func(p: Vector2) -> Color:
		var edge := clampf((p.x - 0.22) / 0.08, 0.0, 1.0)
		return body_col.lerp(edge_col, edge)
	for side in [1.0, -1.0]:
		for k in range(0, tris.size(), 3):
			var ids := [tris[k], tris[k + 1], tris[k + 2]]
			if side < 0.0:
				ids = [tris[k], tris[k + 2], tris[k + 1]]
			for id in ids:
				var p: Vector2 = outline[id]
				st.set_color(col_at.call(p))
				st.add_vertex(Vector3(p.x, p.y, side * thick.call(p.x) * 0.5))
	# 둘레 띠
	var n := outline.size()
	for i in n:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % n]
		var ta: float = thick.call(a.x) * 0.5
		var tb: float = thick.call(b.x) * 0.5
		var ca: Color = col_at.call(a)
		var cb: Color = col_at.call(b)
		var q := [[Vector3(a.x, a.y, ta), ca], [Vector3(b.x, b.y, tb), cb], [Vector3(b.x, b.y, -tb), cb], [Vector3(a.x, a.y, -ta), ca]]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_color(q[idx][1])
			st.add_vertex(q[idx][0])
	st.generate_normals()
	return st.commit()

func make_axe_model(kind: String) -> Node3D:
	var n := Node3D.new()
	world_node(n)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	var body := Color.WHITE
	var edge := Color.WHITE
	match kind:
		"gold":
			body = Color(0.95, 0.68, 0.16)
			edge = Color(1.0, 0.93, 0.62)
			metal.metallic = 0.75
			metal.roughness = 0.22
			metal.emission_enabled = true
			metal.emission = Color(1.0, 0.68, 0.2)
			metal.emission_energy_multiplier = 0.3
		"silver":
			# 산신령의 흰 옷 앞에서도 보이게 푸른빛 도는 은색
			body = Color(0.55, 0.62, 0.74)
			edge = Color(0.95, 0.98, 1.0)
			metal.metallic = 0.7
			metal.roughness = 0.2
			metal.emission_enabled = true
			metal.emission = Color(0.45, 0.62, 0.95)
			metal.emission_energy_multiplier = 0.35
		_:
			body = Color(0.3, 0.29, 0.28)
			edge = Color(0.62, 0.6, 0.58)
			metal.metallic = 0.35
			metal.roughness = 0.75
	var head := MeshInstance3D.new()
	head.mesh = axe_head_mesh(edge, body)
	head.material_override = metal
	n.add_child(head)
	# 자루: 아래로 살짝 굵어지고 끝에 둥근 꼭지
	var plain := StandardMaterial3D.new()
	plain.metallic = metal.metallic
	plain.roughness = metal.roughness + 0.1
	plain.albedo_color = body
	if metal.emission_enabled:
		plain.emission_enabled = true
		plain.emission = metal.emission
		plain.emission_energy_multiplier = metal.emission_energy_multiplier
	var handle: Material = plain if kind != "iron" else wood_mat
	var hc := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.028
	cy.bottom_radius = 0.036
	cy.height = 0.98
	cy.radial_segments = 24
	cy.rings = 4
	hc.mesh = cy
	hc.material_override = handle
	hc.position = Vector3(0, 0.0, 0)
	n.add_child(hc)
	var knob := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.045
	sp.height = 0.07
	sp.radial_segments = 20
	sp.rings = 10
	knob.mesh = sp
	knob.material_override = handle
	knob.position = Vector3(0, -0.5, 0)
	n.add_child(knob)
	# 자루 꼭대기와 손잡이 띠 (금·은은 무늬 띠, 쇠도끼는 감은 끈)
	var band_mat: Material = metal if kind != "iron" else make_color(Color(0.55, 0.42, 0.28))
	var band_y := [0.47, -0.22, -0.3, -0.38] if kind != "iron" else [-0.24, -0.29, -0.34, -0.39]
	for by in band_y:
		var bm := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.03
		tor.outer_radius = 0.042
		tor.rings = 20
		tor.ring_segments = 8
		bm.mesh = tor
		bm.material_override = band_mat
		bm.position = Vector3(0, by, 0)
		n.add_child(bm)
	if kind == "iron":
		# 녹슨 자국과 이 빠진 날
		# 날 표면에 얇게 번진 녹 (납작한 얼룩)
		kit_instance(n, axe_rust_mesh())
	else:
		# 날에 박힌 보석 한 알
		var gem := MeshInstance3D.new()
		var gs := SphereMesh.new()
		gs.radius = 0.022
		gs.height = 0.03
		gem.mesh = gs
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.85, 0.15, 0.2) if kind == "gold" else Color(0.2, 0.45, 0.9)
		gm.emission_enabled = true
		gm.emission = gm.albedo_color
		gm.emission_energy_multiplier = 0.5
		gm.roughness = 0.1
		gem.material_override = gm
		for z in [0.034, -0.034]:
			var g2 := gem.duplicate() as MeshInstance3D
			g2.position = Vector3(0.05, 0.36, z)
			n.add_child(g2)
	n.scale = Vector3.ONE * 1.5
	return n

func axe_info() -> void:
	mg_progress = float(mg_count) / AXE_GOAL
	mg_info.text = tr("쇠도끼 %d/%d | 남은 기회 %d") % [mg_count, AXE_GOAL, mg_lives]

func axe_pick_next() -> String:
	# 쇠도끼가 너무 오래 안 나오지 않게 해요
	var since: int = w["since_iron"]
	if since >= 3 or rng.randf() < 0.3:
		w["since_iron"] = 0
		return "iron"
	w["since_iron"] = since + 1
	return "gold" if rng.randf() < 0.55 else "silver"

func update_axe(delta: float) -> void:
	var axes: Dictionary = w["axes"]
	var sp: Vector3 = w["sansin"]
	var top: Vector3 = w["top"]
	w["timer"] = float(w["timer"]) - delta
	var st: String = w["state"]
	var cur: String = w["cur"]
	var show_time := 1.25 - mg_count * 0.15
	if st == "gap":
		if float(w["timer"]) <= 0.0:
			cur = axe_pick_next()
			w["cur"] = cur
			w["state"] = "rise"
			w["timer"] = 0.35
			var ax: Node3D = axes[cur]
			ax.visible = true
			ax.global_position = sp + Vector3(0, 0.1, 0)
			splash3d(sp + Vector3(0, 0.05, 0))
			sfx("splash", 1.2)
	elif st == "rise":
		var ax2: Node3D = axes[cur]
		var k := 1.0 - clampf(float(w["timer"]) / 0.35, 0.0, 1.0)
		ax2.global_position = (sp + Vector3(0, 0.1, 0)).lerp(top, ease(k, 0.4))
		ax2.rotation = Vector3(0, axe_face_yaw(ax2.global_position) + (1.0 - k) * TAU, 0.2)
		if float(w["timer"]) <= 0.0:
			w["state"] = "show"
			w["timer"] = show_time
			if cur != "iron":
				burst3d(top + Vector3(0, 0.3, 0), Color(1.0, 0.85, 0.3) if cur == "gold" else Color(0.85, 0.9, 1.0), 12)
				sfx("coin", 1.3 if cur == "gold" else 1.6)
	elif st == "show":
		var ax3: Node3D = axes[cur]
		ax3.global_position = top + Vector3(0, sin(anim_t * 4.0) * 0.05, 0)
		# 날의 넓은 면이 카메라를 보게 (옆에서 보면 얇은 막대로만 보여요)
		ax3.rotation = Vector3(0, axe_face_yaw(ax3.global_position) + sin(anim_t * 2.5) * 0.3, 0.2)
		if float(w["timer"]) <= 0.0:
			if cur == "iron":
				# 쇠도끼를 놓쳤어요
				mg_lives -= 1
				mg_perfect = false
				sfx("bad")
				shake(10)
				float_text(tr("쇠도끼를 놓쳤어요!"), cam.unproject_position(top), Color(1, 0.55, 0.45), 1.1)
				axe_info()
			axe_sink()
	elif st == "sink":
		var ax4: Node3D = axes[cur]
		var k2 := 1.0 - clampf(float(w["timer"]) / 0.3, 0.0, 1.0)
		ax4.global_position = top.lerp(sp + Vector3(0, -0.3, 0), k2)
		if float(w["timer"]) <= 0.0:
			ax4.visible = false
			w["state"] = "gap"
			w["timer"] = rng.randf_range(0.35, 0.7)
	elif st == "fly":
		var ax5: Node3D = axes[cur]
		var k3 := 1.0 - clampf(float(w["timer"]) / 0.35, 0.0, 1.0)
		ax5.global_position = (w["fly_from"] as Vector3).lerp(player.global_position + Vector3(0, 1.2, 0), k3 * k3)
		ax5.rotation = Vector3(0, k3 * TAU, 0.2)
		ax5.scale = Vector3.ONE * 1.5 * (1.0 - k3 * 0.6)
		if float(w["timer"]) <= 0.0:
			ax5.visible = false
			ax5.scale = Vector3.ONE * 1.5
			w["state"] = "gap"
			w["timer"] = 0.6
	var sansin: Node3D = npcs["sansin"]
	sansin.position.y = sin(anim_t * 1.8) * 0.06 + 0.1

func axe_face_yaw(at: Vector3) -> float:
	return atan2(cam.global_position.x - at.x, cam.global_position.z - at.z)

func axe_sink() -> void:
	w["state"] = "sink"
	w["timer"] = 0.3
	splash3d((w["sansin"] as Vector3) + Vector3(0, 0.05, 0))

func axe_tap() -> void:
	var st: String = w.get("state", "")
	if st != "show" and st != "rise":
		return
	var cur: String = w["cur"]
	var ax: Node3D = w["axes"][cur]
	var at := ax.global_position
	if cur == "iron":
		mg_count += 1
		sfx("good")
		shake(6)
		hit_stop(0.05)
		cam_kick = 0.15
		burst3d(at, Color(0.6, 0.9, 1.0), 16)
		float_text([tr("정직하구나!"), tr("옳지!"), tr("바로 그거다!")][mg_count % 3], cam.unproject_position(at), Color(1, 0.95, 0.7), 1.3)
		# 도끼가 내 손으로 날아와요
		w["state"] = "fly"
		w["timer"] = 0.35
		w["fly_from"] = at
	else:
		mg_lives -= 1
		mg_perfect = false
		sfx("bad")
		shake(14)
		flash(Color(1, 0.3, 0.3))
		float_text(tr("욕심이로구나!"), cam.unproject_position(at), Color(1, 0.5, 0.4), 1.3)
		axe_sink()
	axe_info()

func axe_game_done(ok: bool, _good: bool) -> void:
	if not ok:
		axe_lie()
		return
	axe_done = true
	earn(30)
	say([
		[tr("산신령"), tr("참으로 정직하구나! 쇠도끼는 물론이고, 금도끼와 은도끼도 모두 주마.")],
		[tr("나무꾼"), tr("고맙다, 얘야! 네 덕분이야. 이건 내 마음이니 받아 줘.")],
		["", tr("엽전 30냥을 받았다!")],
	], func(): get_piece_id(6, tr("산신령이 책에 이야기 한 조각을 새겨 주었다.")))

func axe_lie() -> void:
	axe_lied = true
	var sansin: Node3D = npcs["sansin"]
	sansin.visible = false
	sfx("bad")
	shake(8)
	say([
		[tr("산신령"), tr("허허, 욕심에 눈이 흐려졌구나. 정직하지 못한 자에겐 아무것도 줄 수 없다.")],
		["", tr("산신령이 연못 속으로 사라졌다. 나무꾼에게 다시 말을 걸어 보자.")],
	], Callable())


# ---------- 감나무: 장대로 감 따기 (꼭대기 까치밥은 남겨요) ----------
func start_gam3d() -> void:
	start_game("gam", {"world": true, "art": "world", "title": tr("빨갛게 익은 감을 눌러 장대로 톡!\n초록 감과 꼭대기 까치밥은 남겨요")}, job_done)
	var c := persimmon_ctr
	var stand := Vector3(c.x + 1.9, 0, c.z + 3.0)
	world_game_begin(stand, Vector3(c.x, 0, c.z), Vector3(c.x + 0.6, 1.3, c.z + 8.0), Vector3(c.x + 0.5, c.y + 0.15, c.z), job_spot("gam"))
	if persimmon_fruit_mi != null:
		world_hide(persimmon_fruit_mi)
	hold_tool("pole")
	w["scene"] = "gam"
	w["swing"] = 0.0
	# 감이 달릴 자리: 카메라 쪽으로 보이는 나무 앞쪽
	var slots := []
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var tries := 0
	while slots.size() < 11 and tries < 400:
		tries += 1
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 0.35), r.randf_range(0.6, 1)).normalized()
		var p := c + d * persimmon_rad * Vector3(1.35, 0.85, 1.45)
		var ok := true
		for q in slots:
			if (q as Vector3).distance_to(p) < 0.75:
				ok = false
				break
		if ok:
			slots.append(p)
	var fruits := []
	for p in slots:
		var f := gam_fruit_node(gam_ripe_color(0.0))
		f.rotation.y = r.randf() * TAU
		f.global_position = p
		f.visible = false
		fruits.append({"node": f, "pos": p, "state": "empty", "t": r.randf_range(0.3, 6.0), "dur": 0.0})
	w["fruits"] = fruits
	# 꼭대기 까치밥 세 알과 까치
	var top := c + Vector3(0.2, persimmon_rad * 0.75, 0.5)
	var kk := []
	for k in 3:
		var kp := top + Vector3((k - 1) * 0.42, absf(k - 1) * -0.18, 0.1)
		var kf := gam_fruit_node(Color(0.92, 0.3, 0.06))
		kf.scale = Vector3.ONE * 0.78
		kf.global_position = kp
		kk.append(kf)
	w["kkachi"] = kk
	var bird := Node3D.new()
	world_node(bird)
	kit_instance(bird, magpie_mesh(), Vector3(0, 0.05, 0))
	bird.global_position = top + Vector3(0.85, 0.12, 0.0)
	bird.rotation.y = -0.6
	w["bird"] = bird
	# 땅에 놓인 바구니
	var basket := Node3D.new()
	world_node(basket)
	basket.global_position = stand + Vector3(-0.8, 0, 0.4)
	kit_instance(basket, basket_mesh())
	w["basket"] = basket
	w["in_basket"] = 0
	gam_info()

func gam_info() -> void:
	mg_progress = float(mg_count) / GAM_GOAL
	mg_info.text = tr("감 %d/%d | 남은 기회 %d") % [mg_count, GAM_GOAL, mg_lives]

func gam_ripe_color(k: float) -> Color:
	return Color(0.45, 0.65, 0.2).lerp(Color(0.98, 0.62, 0.12), clampf(k * 1.4, 0, 1)).lerp(Color(0.94, 0.32, 0.05), clampf(k * 1.4 - 0.4, 0, 1))

func update_gam(delta: float) -> void:
	var fruits: Array = w["fruits"]
	var speed := 1.0 + mg_count * 0.04
	var growing := 0
	for f in fruits:
		if f["state"] != "empty":
			growing += 1
	for f in fruits:
		var n: Node3D = f["node"]
		f["t"] = float(f["t"]) - delta * speed
		match f["state"]:
			"empty":
				if float(f["t"]) <= 0.0 and growing < 4:
					f["state"] = "green"
					f["dur"] = 0.0
					f["t"] = rng.randf_range(3.2, 5.0)
					n.visible = true
					n.scale = Vector3.ONE * 0.01
					n.global_position = f["pos"]
					gam_color(n, 0.0)
					growing += 1
			"green":
				f["dur"] = float(f["dur"]) + delta * speed
				var k := clampf(float(f["dur"]) / (float(f["dur"]) + maxf(float(f["t"]), 0.001)), 0, 1)
				n.scale = Vector3.ONE * minf(1.0, float(f["dur"]) * 4.0)
				gam_color(n, k * 0.75)
				n.global_position = (f["pos"] as Vector3) + Vector3(0, sin(anim_t * 2.0 + n.position.x) * 0.02, 0)
				if float(f["t"]) <= 0.0:
					f["state"] = "ripe"
					f["t"] = 3.0
					gam_color(n, 1.0)
					add_target_marker(n)
					pop3d(n)
			"ripe":
				var left := clampf(float(f["t"]) / 3.0, 0, 1)
				n.scale = Vector3.ONE * (1.0 + sin(anim_t * 9.0) * 0.06)
				update_target_marker(n, f["pos"], 1.0 - left)
				if float(f["t"]) <= 0.0:
					# 너무 익어서 툭 떨어졌어요
					hide_target_marker(n)
					f["state"] = "drop"
					f["vy"] = 0.0
					mg_lives -= 1
					mg_perfect = false
					sfx("bad")
					shake(8)
					float_text(tr("홍시가 떨어졌어요!"), cam.unproject_position(f["pos"]), Color(1, 0.55, 0.45), 1.0)
					gam_info()
			"drop":
				f["vy"] = float(f["vy"]) - 12.0 * delta
				n.global_position.y += float(f["vy"]) * delta
				if n.global_position.y <= 0.4:
					splash_gam(n.global_position)
					gam_reset(f)
			"pick":
				# 장대에 맞아 포물선을 그리며 바구니로
				var u := clampf(float(f["dur"]) + delta * 2.4, 0, 1)
				f["dur"] = u
				var a: Vector3 = f["from"]
				var b: Vector3 = (w["basket"] as Node3D).global_position + Vector3(0, 0.35, 0)
				n.global_position = a.lerp(b, u) + Vector3(0, sin(u * PI) * 0.8, 0)
				n.rotation.x += delta * 9.0
				if u >= 1.0:
					sfx("coin", 1.0 + mg_count * 0.05)
					w["in_basket"] = int(w["in_basket"]) + 1
					var bk: Node3D = w["basket"]
					var heap := gam_fruit_node(Color(0.94, 0.38, 0.06))
					heap.scale = Vector3.ONE * 0.55
					var ib: int = w["in_basket"]
					heap.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
					heap.global_position = bk.global_position + Vector3(cos(ib * 2.4) * minf(0.2, 0.06 + ib * 0.02), 0.12 + minf(ib, 12) * 0.018, sin(ib * 2.4) * minf(0.2, 0.06 + ib * 0.02))
					pop3d(bk)
					gam_reset(f)
	var bird: Node3D = w["bird"]
	bird.rotation.x = -0.4 * maxf(0.0, sin(anim_t * 5.0))
	gam_info()

func gam_color(n: Node3D, k: float) -> void:
	if n.has_meta("tint"):
		(n.get_meta("tint") as StandardMaterial3D).albedo_color = gam_ripe_color(k)

func gam_reset(f: Dictionary) -> void:
	var n: Node3D = f["node"]
	n.visible = false
	n.rotation = Vector3.ZERO
	f["state"] = "empty"
	f["t"] = rng.randf_range(1.5, 3.0)

func splash_gam(at: Vector3) -> void:
	burst3d(at, Color(0.95, 0.4, 0.1), 12)
	sfx("pop", 0.6)

func gam_tap(pos: Vector2) -> void:
	var best := -1
	var best_d := short_side * 0.12
	var fruits: Array = w["fruits"]
	for i in fruits.size():
		var f: Dictionary = fruits[i]
		if f["state"] != "green" and f["state"] != "ripe":
			continue
		var sp := cam.unproject_position(f["pos"])
		var d := sp.distance_to(pos)
		if d < best_d:
			best_d = d
			best = i
	var kk: Array = w["kkachi"]
	for k in kk.size():
		var kn: Node3D = kk[k]
		if not kn.visible:
			continue
		var d2 := cam.unproject_position(kn.global_position).distance_to(pos)
		if d2 < best_d:
			best_d = d2
			best = 100 + k
	if best >= 100:
		var kn2: Node3D = kk[best - 100]
		mg_lives -= 1
		mg_perfect = false
		sfx("bad")
		shake(10)
		w["swing"] = 1.0
		float_text(tr("까치밥은 남겨 둬야지!"), cam.unproject_position(kn2.global_position), Color(1, 0.5, 0.4), 1.2)
		var bird: Node3D = w["bird"]
		pop3d(bird)
		sfx("chirp", 0.8)
		gam_info()
		return
	if best >= 0:
		gam_pick(best)

func gam_pick(i: int) -> void:
	var f: Dictionary = w["fruits"][i]
	var n: Node3D = f["node"]
	w["swing"] = 1.0
	if f["state"] == "green":
		mg_lives -= 1
		mg_perfect = false
		sfx("bad")
		shake(8)
		float_text(tr("아직 떫어요!"), cam.unproject_position(f["pos"]), Color(1, 0.55, 0.45), 1.1)
		pop3d(n)
		gam_info()
		return
	if f["state"] != "ripe":
		return
	hide_target_marker(n)
	mg_count += 1
	sfx("crack", 1.5)
	shake(4)
	hit_stop(0.04)
	cam_kick = 0.1
	burst3d(n.global_position, Color(1.0, 0.7, 0.2), 10)
	float_text([tr("톡!"), tr("쏙!"), tr("잘 익었다!")][mg_count % 3], cam.unproject_position(n.global_position), Color(1, 0.95, 0.7), 1.2)
	f["state"] = "pick"
	f["dur"] = 0.0
	f["from"] = n.global_position
	gam_info()

# ---------- 1장 땅 얼룩: 흙길, 마당, 개울가 진흙 ----------

func paint_ground_splat() -> void:
	# 흙길
	for pl in path_lines:
		var line: Array = pl[0]
		var w: float = pl[1]
		for i in line.size():
			var p: Vector2 = line[i]
			splat_stamp(splat_r, p.x, p.y, w * 0.2, w * 0.72)
	# 집 마당 (흥부네, 놀부네)은 흙이 드러나요
	for yard in [Rect2(-17.5, -5.2, 9.0, 8.0), Rect2(7.0, -3.0, 14.0, 9.5)]:
		var y := 0.0
		while y <= yard.size.y:
			var x := 0.0
			while x <= yard.size.x:
				splat_stamp(splat_r, yard.position.x + x, yard.position.y + y, 0.6, 2.2, 0.62)
				x += 1.2
			y += 1.2
	# 개울가 진흙
	var cx := -50.0
	while cx <= 50.0:
		var jag := sin(cx * 0.83) * 0.35 + sin(cx * 2.1 + 1.0) * 0.25
		splat_stamp(splat_g, cx, creek_z(cx), creek_half(cx) + 0.1, creek_half(cx) + 1.1 + jag, 0.75 + 0.25 * sin(cx * 1.3))
		cx += 0.6
	# 연못 둘레
	var mr := RandomNumberGenerator.new()
	mr.seed = 57
	for i in 30:
		var a := mr.randf() * TAU
		var f := mr.randf_range(0.88, 1.12)
		splat_stamp(splat_g, POND_C.x + cos(a) * 5.6 * f, POND_C.z + sin(a) * 4.0 * f, mr.randf_range(0.1, 0.5), mr.randf_range(1.0, 2.0), mr.randf_range(0.35, 0.8))
	# 논두렁 둘레
	for fc in [[FARM_C, 9.0, 7.0], [Vector3(-34.5, 0, -3), 6.0, 6.0]]:
		var c: Vector3 = fc[0]
		var w2: float = fc[1] / 2.0 + 0.5
		var d2: float = fc[2] / 2.0 + 0.5
		var t := -1.0
		while t <= 1.0:
			splat_stamp(splat_g, c.x + t * w2, c.z - d2, 0.3, 1.1, 0.8)
			splat_stamp(splat_g, c.x + t * w2, c.z + d2, 0.3, 1.1, 0.8)
			splat_stamp(splat_g, c.x - w2, c.z + t * d2, 0.3, 1.1, 0.8)
			splat_stamp(splat_g, c.x + w2, c.z + t * d2, 0.3, 1.1, 0.8)
			t += 0.12

# 개울 건너 숲 바닥은 살짝 짙게
func splat_forest(_x: float, z: float) -> float:
	return clampf((-17.5 - z) / 4.0, 0.0, 1.0)

# 남쪽 이정표: 2장으로, 또는 버드나무 길 따라 집 마을(이야기골)로 가요
func on_gate() -> void:
	ask("", tr("“이 길을 따라가면 해와 달이 된 오누이 이야기”\n이정표 아래 작은 팻말: “버드나무 길: 이야기골(집 마을)”\n(흥부네 마을 이야기는 저장돼요. 돌아오면 이어서 할 수 있어요.)"), [tr("오누이 고갯길로 가기"), tr("이야기골(집 마을)로 가기"), tr("다음에 갈게요")], func(i: int):
		if i == 0:
			try_go("ch2")
		elif i == 1:
			go_to_chapter("home", road_card_text("home")))

# 집 마을에서 버드나무 길로 돌아오면 남쪽 이정표 안쪽에서 북쪽을 보고 서요
func arrive_from(from: String) -> void:
	if from == "home":
		player.position = Vector3(-2.0, 0.3, 29.0)
		cam_yaw = 0.0
		cam_yaw_target = 0.0

# ---------- 동그라미 고치기 흥부네 2 (2026-12-01): 감·까치·바구니, 흙 반죽·흙손, 물꼬 흙더미, 쌀가마니·금은보화, 도끼 녹 ----------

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

# 감 한 알 노드: 몸통 재질 색을 바꿔 풋감 → 홍시로 익어 가요 (meta "tint")
func gam_fruit_node(tint: Color) -> Node3D:
	var n := Node3D.new()
	world_node(n)
	var body := MeshInstance3D.new()
	body.mesh = persimmon_body_mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint
	mat.roughness = 0.32
	mat.metallic_specular = 0.6
	body.material_override = mat
	n.add_child(body)
	kit_instance(n, persimmon_cap_mesh())
	n.set_meta("tint", mat)
	return n

# 까치: 검은 머리와 등, 흰 배와 어깨 흰 띠, 푸른 윤기 도는 날개, 긴 꽁지 (머리가 +z, 몸 가운데 원점)
func magpie_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("magpie"):
		return prop_mesh_cache["magpie"]
	var st := MeshKit.begin()
	var ctrl := [
		[-0.17, 0.0, 0.025, 0.02],
		[-0.14, 0.0, 0.07, 0.06],
		[-0.06, -0.012, 0.118, 0.112],
		[0.03, -0.004, 0.128, 0.12],
		[0.1, 0.035, 0.1, 0.098],
		[0.14, 0.088, 0.078, 0.08],
		[0.185, 0.118, 0.08, 0.076],
		[0.23, 0.122, 0.06, 0.056],
		[0.258, 0.118, 0.018, 0.018],
	]
	var rings := smooth_rings(ctrl, 4, true)
	var black := Color(0.06, 0.06, 0.08)
	var white := Color(0.95, 0.95, 0.93)
	var blue := Color(0.1, 0.16, 0.34)
	var colf := func(t: float, a: float) -> Color:
		var z := lerpf(-0.17, 0.258, t)
		var up := sin(a)
		var side := absf(cos(a))
		if z > 0.1:
			return black
		# 어깨의 흰 띠
		if side > 0.55 and up > 0.05 and up < 0.62 and z > -0.07 and z < 0.06:
			return white
		# 접힌 날개: 푸른 윤기
		if side > 0.5 and up > -0.25 and z <= -0.07:
			return blue.lerp(black, 0.3 + 0.3 * sin(z * 90.0))
		if up < -0.15 and z > -0.13:
			return white
		return black.lerp(blue, 0.15 * maxf(0.0, up))
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 1, 0), 22, colf)
	for sx in [-1.0, 1.0]:
		var ep := Vector3(sx * 0.064, 0.135, 0.205)
		MeshKit.ball(st, ep, Vector3(0.012, 0.013, 0.013), Color(0.02, 0.02, 0.03), 8, 5)
		MeshKit.ball(st, ep + Vector3(sx * 0.008, 0.005, 0.004), Vector3(0.004, 0.004, 0.004), Color(1, 1, 1), 4, 3)
		# 날개 끝 칼깃 (꽁지 쪽으로 겹쳐서)
		for k in 3:
			MeshKit.leaf(st, Vector3(sx * (0.105 - k * 0.012), 0.02 + k * 0.012, -0.08 - k * 0.01), Vector3(sx * 0.08, 0.05, -1.0), Vector3(0, 1, 0), 0.16, 0.04, blue.darkened(0.2 * k), 0.03, "long")
		# 다리와 발가락
		MeshKit.tube(st, Vector3(sx * 0.04, -0.09, 0.02), Vector3(sx * 0.042, -0.17, 0.03), 0.011, 0.009, Color(0.12, 0.12, 0.14), 4)
		for tt in [-0.45, 0.0, 0.45]:
			MeshKit.tube(st, Vector3(sx * 0.042, -0.17, 0.03), Vector3(sx * 0.042 + sin(tt) * 0.045, -0.172, 0.03 + cos(tt) * 0.045), 0.006, 0.005, Color(0.12, 0.12, 0.14), 3)
		MeshKit.tube(st, Vector3(sx * 0.042, -0.17, 0.03), Vector3(sx * 0.042, -0.172, -0.012), 0.006, 0.005, Color(0.12, 0.12, 0.14), 3)
	# 굵고 뾰족한 검은 부리
	MeshKit.tube(st, Vector3(0, 0.122, 0.245), Vector3(0, 0.108, 0.318), 0.022, 0.002, Color(0.1, 0.1, 0.11), 8)
	# 긴 꽁지 (가운데가 가장 길고 초록·남색 윤기)
	for k in 3:
		var sx2 := (k - 1) * 0.022
		var len2 := 0.44 - absf(k - 1) * 0.06
		MeshKit.leaf(st, Vector3(sx2, 0.01, -0.15), Vector3(sx2 * 2.0, 0.14, -1.0), Vector3(1, 0, 0), len2, 0.07, Color(0.06, 0.2, 0.22).lerp(blue, 0.5 * absf(k - 1)), 0.05, "long")
	var m := MeshKit.finish(st)
	prop_mesh_cache["magpie"] = m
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

# 흙손: 끝이 둥근 얇은 쇠 날, 휘어 올라간 목, 날과 나란한 나무 손잡이 (날은 xz 평면, 가운데 원점)
func trowel_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("trowel"):
		return prop_mesh_cache["trowel"]
	var st := MeshKit.begin()
	var steel := Color(0.6, 0.62, 0.66)
	var edge := Color(0.82, 0.84, 0.88)
	var top_pts := []
	var bot_pts := []
	var n := 32
	for i in n + 1:
		var a := TAU * i / n
		# 앞(+z)은 둥글게 뾰족, 뒤는 넓고 둥근 날
		var front := clampf(sin(a), 0.0, 1.0)
		var rx := 0.08 * (1.0 - 0.35 * front)
		var rz := 0.12 + 0.02 * front
		var p := Vector3(cos(a) * rx, 0.0, sin(a) * rz)
		top_pts.append(p + Vector3(0, 0.004, 0))
		bot_pts.append(p - Vector3(0, 0.004, 0))
	MeshKit.fan(st, Vector3(0, 0.005, 0), top_pts, steel.lightened(0.1), edge)
	MeshKit.fan(st, Vector3(0, -0.005, 0), bot_pts, steel.darkened(0.1), edge)
	for i in n:
		MeshKit.quad(st, top_pts[i], bot_pts[i], bot_pts[i + 1], top_pts[i + 1], edge, edge, edge, edge)
	# 날 밑면에 묻은 흙
	MeshKit.ball(st, Vector3(0.01, -0.006, 0.05), Vector3(0.05, 0.006, 0.06), Color(0.55, 0.4, 0.27), 8, 3)
	# 목과 손잡이
	var neck0 := Vector3(0, 0.004, -0.02)
	var neck1 := Vector3(0, 0.05, -0.04)
	var neck2 := Vector3(0, 0.062, -0.07)
	MeshKit.tube(st, neck0, neck1, 0.008, 0.008, steel.darkened(0.2), 6)
	MeshKit.tube(st, neck1, neck2, 0.008, 0.008, steel.darkened(0.2), 6)
	MeshKit.tube(st, neck2, neck2 + Vector3(0, 0, -0.025), 0.02, 0.02, Color(0.45, 0.44, 0.42), 8)
	MeshKit.tube(st, neck2 + Vector3(0, 0, -0.025), neck2 + Vector3(0, 0.004, -0.17), 0.022, 0.026, Color(0.55, 0.38, 0.22), 10, Color(0.42, 0.28, 0.16))
	MeshKit.ball(st, neck2 + Vector3(0, 0.004, -0.17), Vector3(0.026, 0.026, 0.01), Color(0.42, 0.28, 0.16), 8, 4)
	var m := MeshKit.finish(st)
	prop_mesh_cache["trowel"] = m
	return m

# 물꼬 흙더미: 삽으로 떠 쌓은 젖은 흙 둔덕(가로 0.76, 높이 0.26), 삽날 자국, 흙덩이와 뜯긴 풀뿌리
func dirt_pile_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("dirt_pile"):
		return prop_mesh_cache["dirt_pile"]
	var st := MeshKit.begin()
	var dry := Color(0.52, 0.4, 0.27)
	var wet := Color(0.33, 0.24, 0.16)
	var seg := 30
	var nr := 7
	var pts := []
	var cols := []
	for j in nr + 1:
		var s := float(j) / nr
		var row := []
		var crow := []
		for i in seg + 1:
			var a := TAU * i / seg
			var edge := 1.0 + 0.1 * sin(a * 3.0 + 0.5) + 0.06 * sin(a * 7.0)
			var x := cos(a) * 0.38 * edge * s
			var z := sin(a) * 0.32 * edge * s
			# 삽으로 떠 엎은 자리마다 판판한 면이 생겨요
			var spade := absf(sin(a * 2.5 + s * 2.0))
			var y := 0.26 * pow(maxf(0.0, 1.0 - s * s), 0.8) * (1.0 + 0.08 * spade - 0.04 * sin(a * 5.0 + 1.0)) - 0.01 * s
			row.append(Vector3(x, y, z))
			var k := dry.lerp(wet, clampf(s * 1.1 - 0.15, 0.0, 1.0))
			k = k.darkened(0.12 * (1.0 - spade) * (1.0 - s))
			crow.append(k)
		pts.append(row)
		cols.append(crow)
	for j in nr:
		for i in seg:
			MeshKit.quad(st, pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i], cols[j][i], cols[j][i + 1], cols[j + 1][i + 1], cols[j + 1][i])
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for k in 10:
		var a := r.randf() * TAU
		var d := r.randf_range(0.25, 0.95)
		var x := cos(a) * 0.38 * d
		var z := sin(a) * 0.32 * d
		var y := 0.26 * pow(maxf(0.0, 1.0 - d * d), 0.8)
		var sz := r.randf_range(0.035, 0.07)
		var bs := Basis.from_euler(Vector3(r.randf() * 2.0, r.randf() * TAU, r.randf() * 2.0))
		MeshKit.ball(st, Vector3(x, y, z), Vector3(sz, sz * 0.7, sz * 0.85), wet.lerp(dry, r.randf()), 5, 3, bs)
		# 흙덩이에 붙은 풀
		if k % 3 == 0:
			for q in 3:
				var la := r.randf() * TAU
				MeshKit.leaf(st, Vector3(x, y + sz * 0.5, z), Vector3(cos(la) * 0.5, 1.0, sin(la) * 0.5), Vector3(-sin(la), 0, cos(la)), 0.09, 0.012, Color(0.38, 0.55, 0.24), 0.3, "long")
	var m := MeshKit.finish(st)
	prop_mesh_cache["dirt_pile"] = m
	return m

# 쌀가마니: 볏짚으로 촘촘히 엮은 네모진 자루, 새끼줄 두 줄, 꼭대기를 접어 묶고 삐져나온 짚 (바닥 y=0, 높이 약 1.05)
func gamani_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("gamani"):
		return prop_mesh_cache["gamani"]
	var st := MeshKit.begin()
	var straw := Color(0.86, 0.73, 0.46)
	var straw_dk := Color(0.7, 0.56, 0.32)
	var ctrl := [
		[0.0, 0.0, 0.26, 0.18],
		[0.05, 0.0, 0.36, 0.27],
		[0.4, 0.0, 0.4, 0.3],
		[0.72, 0.0, 0.38, 0.28],
		[0.9, 0.0, 0.31, 0.22],
		[0.99, 0.0, 0.17, 0.1],
		[1.02, 0.0, 0.03, 0.02],
	]
	var rings := smooth_rings(ctrl, 5, false)
	var sq := func(a: float) -> float:
		# 네모에 가까운 단면
		return 1.0 / pow(pow(absf(cos(a)), 4.0) + pow(absf(sin(a)), 4.0), 0.25)
	var colf := func(t: float, a: float) -> Color:
		var weave := 0.5 + 0.5 * sin(a * 60.0)
		var row := 0.5 + 0.5 * sin(t * 90.0)
		var k := straw.lerp(straw_dk, weave * 0.35 + row * 0.2)
		return k.darkened(0.18 * clampf(0.15 - t, 0.0, 0.15) / 0.15)
	var radf := func(t: float, a: float) -> float:
		return float(sq.call(a)) * (1.0 + 0.015 * sin(a * 60.0)) * (1.0 + 0.03 * sin(a * 2.0 + t * 7.0))
	kit_loft(st, rings, Vector3(1, 0, 0), Vector3(0, 0, 1), 64, colf, radf)
	# 허리에 감은 새끼줄 두 줄 (단면을 따라)
	var rope := Color(0.62, 0.47, 0.25)
	for band in [[0.32, 0.405, 0.305], [0.7, 0.39, 0.29]]:
		var y: float = band[0]
		var m2 := 40
		for i in m2:
			var a0 := TAU * i / m2
			var a1 := TAU * (i + 1) / m2
			var p0 := Vector3(cos(a0) * float(band[1]), y, sin(a0) * float(band[2])) * Vector3(float(sq.call(a0)), 1, float(sq.call(a0))) * Vector3(1.02, 1, 1.03)
			var p1 := Vector3(cos(a1) * float(band[1]), y, sin(a1) * float(band[2])) * Vector3(float(sq.call(a1)), 1, float(sq.call(a1))) * Vector3(1.02, 1, 1.03)
			MeshKit.tube(st, p0 + Vector3(0, 0.008 * sin(i * 2.0), 0), p1 + Vector3(0, 0.008 * sin(i * 2.0 + 2.0), 0), 0.022, 0.022, rope if i % 2 == 0 else rope.lightened(0.12), 5)
	# 꼭대기에 삐져나온 짚과 매듭
	var r := RandomNumberGenerator.new()
	r.seed = 33
	for k in 22:
		var a := r.randf() * TAU
		var p := Vector3(cos(a) * r.randf_range(0.02, 0.14), 0.99, sin(a) * r.randf_range(0.02, 0.08))
		var d := Vector3(cos(a) * r.randf_range(0.3, 1.0), r.randf_range(0.4, 1.0), sin(a) * r.randf_range(0.3, 1.0)).normalized()
		MeshKit.tube(st, p, p + d * r.randf_range(0.08, 0.18), 0.006, 0.003, straw.lightened(r.randf() * 0.15), 3)
	MeshKit.tube(st, Vector3(-0.08, 1.0, 0), Vector3(0.08, 1.0, 0), 0.03, 0.03, rope, 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["gamani"] = m
	return m

# 쏟아진 흰쌀 무더기: 낮은 산처럼 쌓이고 가장자리에 흩어진 쌀알 (가운데 원점, 가로 1.3)
func rice_heap_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("rice_heap"):
		return prop_mesh_cache["rice_heap"]
	var st := MeshKit.begin()
	var white := Color(0.98, 0.97, 0.92)
	var seg := 32
	var nr := 7
	var pts := []
	var cols := []
	for j in nr + 1:
		var s := float(j) / nr
		var row := []
		var crow := []
		for i in seg + 1:
			var a := TAU * i / seg
			var edge := 1.0 + 0.08 * sin(a * 4.0 + 1.3) + 0.05 * sin(a * 9.0)
			var x := cos(a) * 0.65 * edge * s
			var z := sin(a) * 0.45 * edge * s
			var y := 0.36 * pow(maxf(0.0, 1.0 - s), 1.2)
			row.append(Vector3(x, y, z))
			var speck := 0.5 + 0.5 * sin(x * 97.0) * sin(z * 83.0)
			crow.append(white.darkened(0.04 * speck + 0.06 * s))
		pts.append(row)
		cols.append(crow)
	for j in nr:
		for i in seg:
			MeshKit.quad(st, pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i], cols[j][i], cols[j][i + 1], cols[j + 1][i + 1], cols[j + 1][i])
	var r := RandomNumberGenerator.new()
	r.seed = 41
	for k in 40:
		var a := r.randf() * TAU
		var d := r.randf_range(0.95, 1.4)
		var p := Vector3(cos(a) * 0.65 * d, 0.012, sin(a) * 0.45 * d)
		var bs := Basis.from_euler(Vector3(0, r.randf() * TAU, 0))
		MeshKit.ball(st, p, Vector3(0.018, 0.011, 0.011), white, 5, 3, bs)
	var m := MeshKit.finish(st)
	prop_mesh_cache["rice_heap"] = m
	return m

# 깎은 보석: 위아래로 뾰족한 여덟 면 (가운데 원점, 반지름 s)
func gem_into(st: SurfaceTool, c: Vector3, s: float, col: Color) -> void:
	var n := 6
	var top := c + Vector3(0, s * 0.75, 0)
	var bot := c + Vector3(0, -s * 1.1, 0)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + Vector3(cos(a0) * s, 0, sin(a0) * s)
		var p1 := c + Vector3(cos(a1) * s, 0, sin(a1) * s)
		var shade := 0.18 * (i % 2)
		MeshKit.tri(st, top, p1, p0, col.lightened(0.35), col.lightened(shade), col.lightened(shade))
		MeshKit.tri(st, bot, p0, p1, col.darkened(0.3), col.darkened(shade), col.darkened(shade))

# 엽전 한 닢: 납작한 동전 테두리와 가운데 네모 구멍 (구멍은 짙은 색으로)
func coin_into(st: SurfaceTool, c: Vector3, nrm: Vector3, r: float, col: Color) -> void:
	var b := Basis(Quaternion(Vector3.UP, nrm.normalized()))
	var th := r * 0.12
	var pts := []
	var low := []
	for i in 13:
		var a := TAU * i / 12.0
		pts.append(c + b * Vector3(cos(a) * r, th, sin(a) * r))
		low.append(c + b * Vector3(cos(a) * r, -th, sin(a) * r))
	MeshKit.fan(st, c + b * Vector3(0, th, 0), pts, col.lightened(0.15), col)
	MeshKit.fan(st, c + b * Vector3(0, -th, 0), low, col.darkened(0.1), col.darkened(0.1))
	for i in 12:
		MeshKit.quad(st, pts[i], low[i], low[i + 1], pts[i + 1], col.darkened(0.2), col.darkened(0.2), col.darkened(0.2), col.darkened(0.2))
	var h := r * 0.32
	var hc := col.darkened(0.55)
	MeshKit.quad(st, c + b * Vector3(-h, th * 1.2, -h), c + b * Vector3(h, th * 1.2, -h), c + b * Vector3(h, th * 1.2, h), c + b * Vector3(-h, th * 1.2, h), hc, hc, hc, hc)

# 궤짝 속 금은보화: 수북한 엽전 더미, 비스듬히 꽂힌 엽전, 깎은 보석, 말굽 모양 은덩이 (더미 바닥 y=0)
func treasure_heap_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("treasure"):
		return prop_mesh_cache["treasure"]
	var st := MeshKit.begin()
	var gold := Color(1.0, 0.8, 0.28)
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
			var x := cos(a) * 0.56 * s
			var z := sin(a) * 0.36 * s
			var y := 0.24 * (1.0 - s * s) + 0.015 * sin(a * 5.0 + s * 9.0)
			row.append(Vector3(x, y, z))
			var glint := 0.5 + 0.5 * sin(x * 60.0 + z * 40.0)
			crow.append(gold.darkened(0.25 * (1.0 - glint)))
		pts.append(row)
		cols.append(crow)
	for j in nr:
		for i in seg:
			MeshKit.quad(st, pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i], cols[j][i], cols[j][i + 1], cols[j + 1][i + 1], cols[j + 1][i])
	var r := RandomNumberGenerator.new()
	r.seed = 17
	for k in 30:
		var a := r.randf() * TAU
		var d := r.randf_range(0.0, 0.95)
		var p := Vector3(cos(a) * 0.56 * d, 0.24 * (1.0 - d * d) + 0.01, sin(a) * 0.36 * d)
		var nrm := Vector3(r.randf_range(-0.6, 0.6), 1.0, r.randf_range(-0.6, 0.6))
		coin_into(st, p, nrm, r.randf_range(0.05, 0.065), gold.lerp(Color(0.95, 0.7, 0.2), r.randf()))
	var jewels := [Color(0.9, 0.12, 0.22), Color(0.15, 0.72, 0.45), Color(0.25, 0.4, 0.95), Color(0.75, 0.3, 0.85)]
	for k in 6:
		var a := r.randf() * TAU
		var d := r.randf_range(0.1, 0.7)
		var p := Vector3(cos(a) * 0.56 * d, 0.24 * (1.0 - d * d) + 0.05, sin(a) * 0.36 * d)
		gem_into(st, p, 0.06, jewels[k % 4])
	var m := MeshKit.finish(st)
	prop_mesh_cache["treasure"] = m
	return m

# 말굽 모양 은덩이: 가운데가 움푹하고 양 끝이 귀처럼 올라간 배 모양 (바닥 y=0, 길이 0.36)
func ingot_mesh(col: Color) -> ArrayMesh:
	var key := "ingot_%s" % col.to_html()
	if prop_mesh_cache.has(key):
		return prop_mesh_cache[key]
	var st := MeshKit.begin()
	var rings := []
	var n := 12
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(-0.18, 0.18, t)
		var e := absf(x) / 0.18
		var rz := 0.1 * (1.0 - 0.35 * e * e) + 0.005
		var ry := 0.05 + 0.05 * e * e
		rings.append([Vector3(x, ry, 0), rz, ry])
	var colf := func(t: float, a: float) -> Color:
		return col.lightened(0.2 * maxf(0.0, sin(a))).darkened(0.15 * maxf(0.0, -sin(a)))
	var radf := func(t: float, a: float) -> float:
		# 윗면 가운데가 움푹 들어가요
		var mid := 1.0 - absf(t - 0.5) * 2.0
		return 1.0 - 0.45 * mid * maxf(0.0, sin(a)) * maxf(0.0, sin(a))
	kit_loft(st, rings, Vector3(0, 0, 1), Vector3(0, 1, 0), 20, colf, radf)
	var m := MeshKit.finish(st)
	prop_mesh_cache[key] = m
	return m

var treasure_mat: StandardMaterial3D = null
func treasure_material() -> StandardMaterial3D:
	if treasure_mat == null:
		treasure_mat = StandardMaterial3D.new()
		treasure_mat.vertex_color_use_as_albedo = true
		treasure_mat.metallic = 0.6
		treasure_mat.roughness = 0.28
		treasure_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return treasure_mat

# 쇠도끼 날에 번진 녹: 얇게 눌어붙은 불규칙한 얼룩 (날 양면)
func axe_rust_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("axe_rust"):
		return prop_mesh_cache["axe_rust"]
	var st := MeshKit.begin()
	var spots := [[Vector3(0.12, 0.4, 0.024), 0.035, 0.022, Color(0.55, 0.32, 0.18)], [Vector3(0.06, 0.33, 0.03), 0.025, 0.015, Color(0.5, 0.3, 0.18)], [Vector3(0.17, 0.32, -0.019), 0.03, 0.02, Color(0.48, 0.28, 0.16)]]
	for sp in spots:
		var c: Vector3 = sp[0]
		var pts := []
		for i in 13:
			var a := TAU * i / 12.0
			var e := 1.0 + 0.3 * sin(a * 3.0 + c.x * 40.0)
			pts.append(c + Vector3(cos(a) * float(sp[1]) * e, sin(a) * float(sp[2]) * e, 0))
		var col: Color = sp[3]
		MeshKit.fan(st, c, pts, col, col.lightened(0.12))
	var m := MeshKit.finish(st)
	prop_mesh_cache["axe_rust"] = m
	return m

# ---------- 박 첨지 논 물꼬 (2026-12-01 사용자 요청): 둥근 논두렁, 삽, 파이는 도랑 ----------
const DITCH_GAP_Z := 1.2      # 논 가운데에서 본 동쪽 두렁 물꼬 자리 (z)
var ditch_plug: Node3D = null  # 놀부가 막아 둔 흙더미
var ditch_open: Node3D = null  # 다 판 도랑과 흐르는 물

# 논두렁: 모서리가 둥근 네모를 따라 흙을 둥글게 돋운 둑, 위에는 풀. 동쪽 물꼬 자리는 끊겨 있어요 (논 가운데 원점)
func paddy_bank_mesh(hx: float, hz: float) -> ArrayMesh:
	var st := MeshKit.begin()
	var cr := 0.55
	var loop := []
	# 둥근 네모를 시계 반대 방향으로 0.1 간격 점으로
	var corners := [Vector2(hx - cr, hz - cr), Vector2(-hx + cr, hz - cr), Vector2(-hx + cr, -hz + cr), Vector2(hx - cr, -hz + cr)]
	for ci in 4:
		var c: Vector2 = corners[ci]
		var a0 := PI * 0.5 * ci
		for k in 8:
			var a := a0 + PI * 0.5 * k / 8.0
			loop.append(Vector3(c.x + cos(a) * cr, 0, c.y + sin(a) * cr))
		var nc: Vector2 = corners[(ci + 1) % 4]
		var e := c + Vector2(cos(a0 + PI * 0.5), sin(a0 + PI * 0.5)) * cr
		var e2 := nc + Vector2(cos(a0 + PI * 0.5), sin(a0 + PI * 0.5)) * cr
		var n := int(e.distance_to(e2) / 0.12)
		for k in n:
			var q := e.lerp(e2, float(k) / n)
			loop.append(Vector3(q.x, 0, q.y))
	# 물꼬 자리 (동쪽 변, z = DITCH_GAP_Z) 를 빼고 그 바로 뒤에서 시작하는 열린 길로
	var gap := []
	for i in loop.size():
		var p: Vector3 = loop[i]
		gap.append(p.x > hx - 0.05 and absf(p.z - DITCH_GAP_Z) < 0.38)
	var start := 0
	for i in loop.size():
		if gap[i] and not gap[(i + 1) % loop.size()]:
			start = (i + 1) % loop.size()
	var path := []
	for k in loop.size():
		var i := (start + k) % loop.size()
		if gap[i]:
			break
		path.append(loop[i])
	var earth := Color(0.55, 0.43, 0.29)
	var grass := Color(0.42, 0.56, 0.25)
	var hw := 0.3
	var h := 0.24
	var prof := 10
	var rows := []
	var crows := []
	for i in path.size():
		var p: Vector3 = path[i]
		var t := ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := t.cross(Vector3.UP).normalized()
		# 물꼬 쪽 두 끝은 둥글게 내려앉아요
		var endk := clampf(minf(float(i), float(path.size() - 1 - i)) / 3.0, 0.0, 1.0)
		var hh := h * (0.35 + 0.65 * sqrt(endk)) * (1.0 + 0.08 * sin(i * 0.7))
		var row := []
		var crow := []
		for k in prof + 1:
			var a := PI * k / prof
			var wob := 1.0 + 0.06 * sin(i * 1.3 + k)
			row.append(p + side * cos(a) * hw * wob * (1.25 - 0.25 * endk) + Vector3.UP * sin(a) * hh)
			var top := sin(a)
			var g := clampf((top - 0.55) * 3.0 + 0.3 * sin(i * 2.1 + k * 0.9), 0.0, 1.0)
			crow.append(earth.darkened(0.12 * (1.0 - top)).lerp(grass.lerp(grass.lightened(0.1), 0.5 + 0.5 * sin(i * 1.7)), g))
		rows.append(row)
		crows.append(crow)
	for i in rows.size() - 1:
		for k in prof:
			MeshKit.quad(st, rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1], crows[i][k], crows[i + 1][k], crows[i + 1][k + 1], crows[i][k + 1])
	# 두렁 위 풀 포기
	var r := RandomNumberGenerator.new()
	r.seed = 61
	for i in range(2, path.size() - 2, 3):
		var p: Vector3 = path[i] + Vector3(r.randf_range(-0.12, 0.12), h * 0.9, r.randf_range(-0.12, 0.12))
		for q in 4:
			var la := r.randf() * TAU
			MeshKit.leaf(st, p, Vector3(cos(la) * 0.45, 1.0, sin(la) * 0.45), Vector3(-sin(la), 0, cos(la)), r.randf_range(0.14, 0.26), 0.02, grass.lerp(Color(0.55, 0.62, 0.3), r.randf()), 0.3, "long")
	return MeshKit.finish(st)

# 파고 있는 도랑: 젖은 흙바닥, 깎인 벽, 양옆에 퍼 올린 흙두둑. depth 0~1 (파인 정도), x 0 → DITCH_LEN (서쪽 물꼬 → 동쪽)
func ditch_trench_mesh(depth: float) -> ArrayMesh:
	var st := MeshKit.begin()
	var wet := Color(0.26, 0.19, 0.13)
	var cut := Color(0.4, 0.3, 0.2)
	var dry := Color(0.52, 0.41, 0.28)
	var nx := 24
	var zs := [-0.62, -0.48, -0.36, -0.27, -0.2, -0.12, 0.0, 0.12, 0.2, 0.27, 0.36, 0.48, 0.62]
	var grid := []
	var cols := []
	for i in nx + 1:
		var x := DITCH_LEN * i / nx
		# 동쪽 끝은 아직 덜 파여 얕게 끝나요
		var endk := clampf((DITCH_LEN - x) / 0.5, 0.0, 1.0)
		var dd := depth * endk
		var row := []
		var crow := []
		for z in zs:
			var az := absf(float(z))
			var y := 0.0
			var col := dry
			if az <= 0.2:
				# 바닥: 가운데가 가장 낮고 젖은 빛
				y = 0.012 + 0.02 * (az / 0.2)
				col = cut.lerp(wet, dd * (1.0 - az / 0.25))
			elif az <= 0.27:
				# 깎인 벽
				var k := (az - 0.2) / 0.07
				y = 0.032 + (0.06 + 0.12 * dd) * k
				col = cut.lerp(dry, k * 0.4)
			else:
				# 퍼 올린 흙두둑: 파일수록 높고 넓어져요
				var k2 := clampf((az - 0.27) / (0.35 * (0.5 + 0.5 * dd)), 0.0, 1.0)
				y = (0.06 + 0.12 * dd) * cos(k2 * PI * 0.5) * (1.0 + 0.12 * sin(x * 9.0 + float(z) * 20.0))
				col = dry.lerp(cut, 0.3 * sin(x * 13.0 + float(z) * 7.0))
			row.append(Vector3(x, y + 0.004, float(z) * (1.0 if az <= 0.27 else (0.5 + 0.5 * dd) + 0.5 * (1.0 - (0.5 + 0.5 * dd)))))
			crow.append(col)
		grid.append(row)
		cols.append(crow)
	for i in nx:
		for k in zs.size() - 1:
			MeshKit.quad(st, grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k], cols[i][k], cols[i][k + 1], cols[i + 1][k + 1], cols[i + 1][k])
	# 두둑 위 흙덩이
	var r := RandomNumberGenerator.new()
	r.seed = 88
	var n := int(4 + depth * 14)
	for q in n:
		var x := r.randf_range(0.1, DITCH_LEN - 0.3)
		var z := (0.33 + r.randf() * 0.12) * (1.0 if q % 2 == 0 else -1.0)
		var sz := r.randf_range(0.03, 0.06)
		MeshKit.ball(st, Vector3(x, 0.05 + 0.12 * depth, z), Vector3(sz, sz * 0.7, sz * 0.8), dry.lerp(wet, r.randf() * 0.5), 5, 3, Basis.from_euler(Vector3(r.randf(), r.randf() * TAU, r.randf())))
	return MeshKit.finish(st)

# 도랑 안을 흐르는 물: 너비 0.34, 길이 1 (x 방향으로 늘려 써요)
func ditch_water_node(parent: Node3D) -> MeshInstance3D:
	var ch := MeshInstance3D.new()
	var chm := BoxMesh.new()
	chm.size = Vector3(1, 0.02, 0.34)
	ch.mesh = chm
	ch.material_override = water_material(2, Vector4(0, 0, 0.5, 0.17), Color(0.3, 0.42, 0.4), Color(0.45, 0.58, 0.5), Vector2(-0.3, 0.0), 0.3)
	ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ch)
	return ch

# 물꼬 자리의 흙더미(놀부가 막아 둔 것)와 다 판 도랑. 도랑을 파면 흙더미가 없어지고,
# 용두레로 물을 퍼 올리면 도랑과 논에 물이 차요
var ditch_open_water: MeshInstance3D = null
var park_dug := false          # 1단계(도랑 파기)를 끝냈는지
var paddy_water: MeshInstance3D = null
var paddy_mud: MeshInstance3D = null
var paddy_cracks: MeshInstance3D = null
var paddy_area := Vector4.ZERO
var yongdure: Node3D = null    # 둠벙 가의 용두레 (흔들리는 통은 meta "trough")
const DUMBEONG_R := Vector2(0.95, 0.78)

func dumbeong_center() -> Vector3:
	return Vector3(-34.5, 0, -3) + Vector3(3.0 + DITCH_LEN + DUMBEONG_R.x - 0.05, 0, DITCH_GAP_Z)

func make_ditch_spot(pd: Vector3, hx: float) -> void:
	var gap := pd + Vector3(hx, 0, DITCH_GAP_Z)
	ditch_plug = Node3D.new()
	add_child(ditch_plug)
	ditch_plug.position = gap
	var pm := kit_instance(ditch_plug, dirt_pile_mesh(), Vector3(0, -0.02, 0))
	pm.scale = Vector3(0.85, 1.0, 1.15)
	ditch_open = Node3D.new()
	add_child(ditch_open)
	ditch_open.position = gap
	kit_instance(ditch_open, ditch_trench_mesh(1.0))
	ditch_open_water = ditch_water_node(ditch_open)
	ditch_open_water.position = Vector3(DITCH_LEN * 0.5 - 0.15, 0.04, 0)
	ditch_open_water.scale = Vector3(DITCH_LEN + 0.3, 1, 1)
	(ditch_open_water.material_override as ShaderMaterial).set_shader_parameter("area", Vector4(gap.x + ditch_open_water.position.x, gap.z, (DITCH_LEN + 0.3) / 2.0, 0.17))
	make_botdorang()
	update_ditch_spot()

func update_ditch_spot() -> void:
	if ditch_plug == null:
		return
	var done: bool = mischief.get("park", 0) == 2
	var dug: bool = done or park_dug
	ditch_plug.visible = not dug
	ditch_open.visible = dug
	ditch_open_water.visible = done
	if paddy_water != null:
		paddy_water.visible = done
		paddy_cracks.visible = not done
		(paddy_mud.material_override as StandardMaterial3D).albedo_color = Color(0.42, 0.34, 0.24) if done else Color(0.62, 0.52, 0.38)
	if yongdure != null:
		(yongdure.get_meta("trough") as Node3D).rotation.z = 0.0

# 논물이 물꼬 쪽(동쪽)에서부터 번져 들어와 논 전체에 차요
func paddy_fill_anim() -> void:
	if paddy_water == null:
		return
	paddy_water.visible = true
	paddy_cracks.visible = false
	var full := paddy_water.scale
	var east := paddy_area.x + paddy_area.z
	var mud_mat := paddy_mud.material_override as StandardMaterial3D
	var tw := create_tween()
	tw.tween_method(func(u: float):
		var hw := paddy_area.z * maxf(u, 0.02)
		paddy_water.scale = Vector3(maxf(u, 0.02), 1, 1) * full
		paddy_water.position.x = east - hw
		(paddy_water.material_override as ShaderMaterial).set_shader_parameter("area", Vector4(east - hw, paddy_area.y, hw, paddy_area.w))
		mud_mat.albedo_color = Color(0.62, 0.52, 0.38).lerp(Color(0.42, 0.34, 0.24), u), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE)

# 개울에서 둠벙까지 물을 끌어오는 봇도랑: 개울가의 돌 보, 흙 둑 사이로 흐르는 좁은 물길, 둠벙(작은 웅덩이)과 용두레
func make_botdorang() -> void:
	var dc := dumbeong_center()
	var top_z := creek_z(dc.x) + creek_half(dc.x) - 0.35
	var path := []
	var z := top_z
	var end_z := dc.z - DUMBEONG_R.y + 0.2
	while z < end_z:
		path.append(Vector3(dc.x + 0.28 * sin((z - top_z) * 0.45), 0, z))
		z += 0.35
	path.append(Vector3(dc.x, 0, end_z))
	var st := MeshKit.begin()
	kit_channel(st, path, 0.85)
	# 둠벙 둘레의 흙 둑과 풀, 돌 몇 개
	var dry := Color(0.5, 0.4, 0.27)
	var grass := Color(0.42, 0.56, 0.25)
	var n := 40
	var prof := 6
	var rows := []
	for k in n + 1:
		var a := TAU * k / n
		var row := []
		for q in prof + 1:
			var t := float(q) / prof
			var rr := 1.0 + 0.32 * t
			var h := 0.14 * sin(t * PI) * (1.0 + 0.15 * sin(a * 5.0))
			row.append(dc + Vector3(cos(a) * DUMBEONG_R.x * rr, h + 0.005, sin(a) * DUMBEONG_R.y * rr))
		rows.append(row)
	for k in n:
		var a := TAU * k / n
		# 봇도랑이 들어오는 북쪽과 도랑으로 나가는 서쪽은 둑을 터요
		if absf(wrapf(a - (-PI / 2.0), -PI, PI)) < 0.32 or absf(wrapf(a - PI, -PI, PI)) < 0.3:
			continue
		for q in prof:
			var t := float(q) / prof
			var c0 := dry.darkened(0.25 * (1.0 - t)).lerp(grass, clampf((t - 0.45) * 2.5, 0.0, 1.0))
			var c1 := dry.darkened(0.25 * (1.0 - t - 1.0 / prof)).lerp(grass, clampf((t + 1.0 / prof - 0.45) * 2.5, 0.0, 1.0))
			MeshKit.quad(st, rows[k][q], rows[k][q + 1], rows[k + 1][q + 1], rows[k + 1][q], c0, c1, c1, c0)
	# 둠벙 바닥 (젖은 흙)
	var bed := []
	for k in n + 1:
		var a := TAU * k / n
		bed.append(dc + Vector3(cos(a) * DUMBEONG_R.x * 1.02, 0.012, sin(a) * DUMBEONG_R.y * 1.02))
	MeshKit.fan(st, dc + Vector3(0, 0.008, 0), bed, Color(0.22, 0.17, 0.12), Color(0.3, 0.23, 0.15))
	var r := RandomNumberGenerator.new()
	r.seed = 72
	for k in 7:
		var a := r.randf_range(0.3, 2.6)
		var p := dc + Vector3(cos(a) * DUMBEONG_R.x * 1.25, 0.05, sin(a) * DUMBEONG_R.y * 1.25)
		MeshKit.ball(st, p, Vector3(0.12, 0.07, 0.1) * r.randf_range(0.7, 1.3), Color(0.55, 0.54, 0.5), 6, 4, Basis.from_euler(Vector3(0, r.randf() * TAU, 0)))
	var ground := kit_instance(self, MeshKit.finish(st))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 봇도랑 물 (개울 쪽에서 둠벙 쪽으로 흘러요) 과 둠벙 물
	var wm := water_material(0, Vector4.ZERO, Color(0.2, 0.38, 0.42), Color(0.42, 0.62, 0.6), Vector2(0.0, -0.12), 0.4)
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var side := (b - a).normalized().cross(Vector3.UP).normalized()
		var side2 := side
		if i + 2 < path.size():
			side2 = ((path[i + 2] as Vector3) - a).normalized().cross(Vector3.UP).normalized()
		var hw := 0.2
		var q := [[a - side * hw, Vector2(0, 0)], [a + side * hw, Vector2(0, 1)], [b - side2 * hw, Vector2(1, 0)], [b + side2 * hw, Vector2(1, 1)]]
		for k in [0, 2, 1, 1, 2, 3]:
			ws.set_normal(Vector3.UP)
			ws.set_uv(q[k][1])
			ws.add_vertex((q[k][0] as Vector3) + Vector3(0, 0.045, 0))
	var wmi := MeshInstance3D.new()
	wmi.mesh = ws.commit()
	wmi.material_override = wm
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wmi)
	flat_ellipse(dc + Vector3(0, 0.0, 0), DUMBEONG_R.x * 1.04, DUMBEONG_R.y * 1.04, 0.05, water_material(1, Vector4(dc.x, dc.z, DUMBEONG_R.x * 1.04, DUMBEONG_R.y * 1.04), Color(0.14, 0.3, 0.34), Color(0.38, 0.58, 0.56)))
	# 개울가의 돌 보: 물길 어귀에서 개울 안쪽으로 비스듬히 돌을 쌓아 물을 봇도랑으로 돌려요
	var stones := []
	var mouth := Vector3(dc.x, 0, creek_z(dc.x))
	for k in 9:
		var t := float(k) / 8.0
		var p := mouth + Vector3(0.2 + t * 2.2, 0.05, 0.9 - t * 1.6)
		var big := r.randf_range(0.4, 0.6)
		stones.append([p, Vector3(big, big * 0.55, big * 0.8), stone_color(r), Vector3(r.randf_range(-10, 10), r.randf_range(0, 360), r.randf_range(-10, 10))])
	add_blobs(self, stones, stone_blob_mat)
	make_yongdure()

# 흙 둑 사이로 판 좁은 물길 (path 를 따라, 둑 높이 bank)
func kit_channel(st: SurfaceTool, path: Array, bank: float) -> void:
	var wet := Color(0.26, 0.19, 0.13)
	var cut := Color(0.4, 0.3, 0.2)
	var dry := Color(0.52, 0.41, 0.28)
	var grass := Color(0.42, 0.56, 0.25)
	var zs := [-0.6, -0.44, -0.32, -0.25, -0.18, -0.1, 0.0, 0.1, 0.18, 0.25, 0.32, 0.44, 0.6]
	var grid := []
	var cols := []
	for i in path.size():
		var p: Vector3 = path[i]
		var t := ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := t.cross(Vector3.UP).normalized()
		var row := []
		var crow := []
		for z in zs:
			var az := absf(float(z))
			var y := 0.0
			var col := dry
			if az <= 0.18:
				y = 0.012 + 0.015 * (az / 0.18)
				col = wet
			elif az <= 0.25:
				var k := (az - 0.18) / 0.07
				y = 0.027 + 0.13 * bank * k
				col = cut.lerp(dry, k * 0.4)
			else:
				var k2 := (az - 0.25) / 0.35
				y = 0.16 * bank * cos(k2 * PI * 0.5) * (1.0 + 0.1 * sin(i * 1.7 + float(z) * 9.0))
				col = dry.lerp(grass, clampf(0.9 - k2 * 0.4 + 0.3 * sin(i * 2.3 + float(z) * 5.0), 0.0, 1.0) * (1.0 if az < 0.5 else 0.6))
			row.append(p + side * float(z) + Vector3(0, y + 0.004, 0))
			crow.append(col)
		grid.append(row)
		cols.append(crow)
	for i in path.size() - 1:
		for k in zs.size() - 1:
			MeshKit.quad(st, grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k], cols[i][k], cols[i][k + 1], cols[i + 1][k + 1], cols[i + 1][k])
	var r := RandomNumberGenerator.new()
	r.seed = 19
	for i in range(1, path.size() - 1, 2):
		var p: Vector3 = path[i]
		var t := ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		var side := t.cross(Vector3.UP).normalized()
		for sgn in [-1.0, 1.0]:
			var b: Vector3 = p + side * sgn * r.randf_range(0.3, 0.45) + Vector3(0, 0.12 * bank, 0)
			for q in 3:
				var la := r.randf() * TAU
				MeshKit.leaf(st, b, Vector3(cos(la) * 0.45, 1.0, sin(la) * 0.45), Vector3(-sin(la), 0, cos(la)), r.randf_range(0.12, 0.22), 0.018, grass.lerp(Color(0.55, 0.62, 0.3), r.randf()), 0.3, "long")

# 용두레: 둠벙 가에 세운 세 다리 나무 걸대에 길쭉한 나무 통을 매달아, 둠벙 물을 떠서 도랑으로 넘겨요.
# 통은 가운데를 축으로 흔들려요 (rotation.z: + 면 동쪽 끝이 물에 잠기고, - 면 서쪽 끝으로 물이 쏟아져요)
const TROUGH_DIP := 0.62
const TROUGH_POUR := -0.5
func make_yongdure() -> void:
	var dc := dumbeong_center()
	yongdure = Node3D.new()
	add_child(yongdure)
	var piv := dc + Vector3(-0.55, 0.55, 0)
	yongdure.position = piv
	var st := MeshKit.begin()
	var wood := Color(0.5, 0.36, 0.22)
	var apex := Vector3(0, 1.45, 0)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var foot := Vector3(cos(a) * 0.85, -0.55, sin(a) * 0.75)
		MeshKit.tube(st, foot, apex + Vector3(cos(a) * 0.04, 0.12, sin(a) * 0.04), 0.035, 0.028, wood.lerp(wood.lightened(0.15), k * 0.4), 7)
	# 걸대 꼭대기를 묶은 새끼줄과 통을 매단 줄
	for k in 4:
		MeshKit.tube(st, apex + Vector3(-0.05, 0.02 * k - 0.02, -0.05), apex + Vector3(0.05, 0.02 * k - 0.02, 0.05), 0.04, 0.04, Color(0.7, 0.56, 0.32), 6)
	kit_instance(yongdure, MeshKit.finish(st))
	var trough := Node3D.new()
	yongdure.add_child(trough)
	kit_instance(trough, trough_mesh())
	# 통 속 물 (퍼 담은 만큼 차올라요)
	var wst := MeshKit.begin()
	var wc := Color(0.3, 0.5, 0.55)
	var pts := []
	for i in 21:
		var a := TAU * i / 20.0
		pts.append(Vector3(0.36 + cos(a) * 0.3, 0.0, sin(a) * 0.1))
	MeshKit.fan(wst, Vector3(0.36, 0.0, 0), pts, wc.lightened(0.1), wc)
	var water := kit_instance(trough, MeshKit.finish(wst))
	water.position = Vector3(0, -0.05, 0)
	water.visible = false
	trough.set_meta("water", water)
	# 줄: 걸대 꼭대기에서 통 가운데로 (통이 기울어도 줄은 곧게 보이게 걸대 쪽에 붙여요)
	var rope := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.012
	rm.bottom_radius = 0.012
	rm.height = 1.3
	rope.mesh = rm
	rope.material_override = make_color(Color(0.7, 0.56, 0.32))
	rope.position = Vector3(0, 0.75, 0)
	yongdure.add_child(rope)
	yongdure.set_meta("trough", trough)

# 용두레 통: 통나무를 길게 파낸 배 모양 (x -0.85 ~ 0.85), 동쪽 끝은 넓은 바가지, 서쪽 끝은 좁은 물 나가는 부리, 손잡이 하나
func trough_mesh() -> ArrayMesh:
	if prop_mesh_cache.has("trough"):
		return prop_mesh_cache["trough"]
	var st := MeshKit.begin()
	var wood := Color(0.58, 0.42, 0.26)
	var inner := Color(0.42, 0.3, 0.18)
	var nx := 18
	var na := 10
	var outer := []
	var inn := []
	for i in nx + 1:
		var t := float(i) / nx
		var x := lerpf(-0.85, 0.85, t)
		# 동쪽(+x)은 넓고 깊은 바가지, 서쪽은 좁은 부리
		var wdt := lerpf(0.06, 0.17, smoothstep(0.0, 0.7, t)) * (1.0 - 0.6 * pow(maxf(0.0, t - 0.9) / 0.1, 2.0))
		var dep := lerpf(0.05, 0.14, smoothstep(0.0, 0.6, t)) * (1.0 - 0.7 * pow(maxf(0.0, t - 0.9) / 0.1, 2.0))
		var row := []
		var irow := []
		for k in na + 1:
			var a := PI * k / na
			row.append(Vector3(x, -sin(a) * dep, cos(a) * wdt))
			irow.append(Vector3(x, -sin(a) * dep * 0.8 + 0.008, cos(a) * wdt * 0.82))
		outer.append(row)
		inn.append(irow)
	for i in nx:
		for k in na:
			var g := 0.06 * sin(i * 1.3 + k)
			MeshKit.quad(st, outer[i][k], outer[i + 1][k], outer[i + 1][k + 1], outer[i][k + 1], wood.lightened(g), wood.lightened(g), wood.lightened(g), wood.lightened(g))
			MeshKit.quad(st, inn[i][k], inn[i][k + 1], inn[i + 1][k + 1], inn[i + 1][k], inner, inner, inner, inner)
		# 위 가장자리 (두께)
		for k in [0, na]:
			MeshKit.quad(st, outer[i][k], inn[i][k], inn[i + 1][k], outer[i + 1][k], wood.lightened(0.1), wood.lightened(0.1), wood.lightened(0.1), wood.lightened(0.1))
	# 동쪽 끝은 막혀 있어요
	MeshKit.fan(st, Vector3(0.85, -0.02, 0), outer[nx], wood.darkened(0.1), wood.darkened(0.1))
	# 손잡이: 통 가운데에서 남쪽으로 비스듬히 솟은 막대
	MeshKit.tube(st, Vector3(0.15, 0.0, 0.1), Vector3(0.3, 0.35, 0.55), 0.022, 0.02, Color(0.62, 0.46, 0.28), 6)
	var m := MeshKit.finish(st)
	prop_mesh_cache["trough"] = m
	return m

# 2단계: 용두레로 둠벙 물 퍼 올리기
func start_park_lift() -> void:
	var cfg := {"world": true, "art": "world", "scene": "lift", "goal": 6, "unit": tr("물"),
		"title": tr("[%d/%d] %s") % [2, 2, tr("용두레로 둠벙 물을 퍼 올려요!\n누르고 있다가 초록 칸에서 떼요")]}
	start_game("lift", cfg, park_lift_done)

func park_lift_done(ok: bool, _good: bool) -> void:
	var v: Dictionary = villagers["park"]
	if ok:
		finish_mischief("park")
		update_ditch_spot()
		ditch_open_water.visible = true
		paddy_water.visible = false
		paddy_fill_anim()
	else:
		say([[v["name"], tr("에구, 통이 휘청했구나. 도랑은 다 팠으니 물만 다시 퍼 보자.")]], Callable())

# 삽질 한 번마다 흙덩이 하나가 포물선을 그리며 흙더미로 날아가요
func ditch_toss() -> void:
	var dig: Vector3 = w["dig"]
	var pile: Node3D = w["pile"]
	var clod := Node3D.new()
	world_node(clod)
	var st := MeshKit.begin()
	MeshKit.ball(st, Vector3.ZERO, Vector3(0.09, 0.06, 0.08), Color(0.36, 0.26, 0.17), 6, 4)
	MeshKit.ball(st, Vector3(0.05, 0.03, 0.02), Vector3(0.05, 0.04, 0.05), Color(0.42, 0.31, 0.2), 5, 3)
	kit_instance(clod, MeshKit.finish(st))
	var a := dig + Vector3(rng.randf_range(-0.3, 0.3), 0.15, 0)
	var b := pile.global_position + Vector3(rng.randf_range(-0.15, 0.15), 0.2, rng.randf_range(-0.1, 0.1))
	clod.global_position = a
	var tw := create_tween()
	tw.tween_method(func(u: float):
		if is_instance_valid(clod):
			clod.global_position = a.lerp(b, u) + Vector3(0, sin(u * PI) * 0.7, 0)
			clod.rotation = Vector3(u * 6.0, u * 3.0, 0), 0.0, 1.0, 0.45)
	tw.tween_callback(func():
		if is_instance_valid(clod):
			clod.visible = false)

# ---------- 용두레 놀이: 누르고 있으면 통이 둠벙에 잠겨 물이 차고, 초록 칸에서 떼면 도랑으로 철썩 ----------
func lift_new_scoop() -> void:
	var wide := maxf(0.13, 0.26 - mg_count * 0.022)
	var mid := rng.randf_range(0.55, 0.8)
	cg["z0"] = mid - wide / 2.0
	cg["z1"] = minf(0.95, mid + wide / 2.0)
	cg["rate"] = rng.randf_range(0.55, 0.9) * (1.0 + mg_count * 0.06)
	cg["fill"] = 0.0
	cg["phase"] = "ready"

func update_lift(delta: float) -> void:
	if not cg.has("phase"):
		lift_new_scoop()
		cg["ang"] = 0.0
	var phase: String = cg["phase"]
	var target := 0.0
	if float(cg["t"]) >= 0.0:
		match phase:
			"dip":
				var rate: float = cg["rate"]
				# 반쯤 퍼 올린 뒤로는 둠벙 물이 출렁여 차오르는 빠르기가 들쭉날쭉해요
				if mg_count >= 3:
					if not cg.get("wobble_said", false):
						cg["wobble_said"] = true
						cg_say(tr("둠벙 물이 출렁여요! 차오르는 빠르기가 들쭉날쭉"), Color(0.75, 0.92, 1.0))
					rate *= 1.0 + 0.6 * sin(float(cg["t"]) * 5.5)
				cg["fill"] = float(cg["fill"]) + delta * rate
				target = TROUGH_DIP
				if float(cg["fill"]) > 1.08:
					cg_lose(tr("너무 오래 담가서 통이 휘청!"))
					burst3d(lift_tip(true), Color(0.6, 0.8, 0.92), 14)
					cg["phase"] = "pour"
					cg["pour_t"] = 0.0
					cg["poured"] = 0.0
			"pour":
				target = TROUGH_POUR
				cg["pour_t"] = float(cg["pour_t"]) + delta
				if float(cg["pour_t"]) > 0.28 and not cg.get("splashed", false):
					cg["splashed"] = true
					if float(cg["poured"]) > 0.0:
						burst3d(lift_tip(false), Color(0.55, 0.78, 0.92), int(6 + float(cg["poured"]) * 12))
						sfx("pop", 0.7)
				if float(cg["pour_t"]) > 0.85:
					cg["splashed"] = false
					lift_new_scoop()
	cg["ang"] = lerpf(float(cg["ang"]), target, minf(1.0, delta * (7.0 if phase == "pour" else 4.0)))
	lift_visual(delta)

func lift_tip(east: bool) -> Vector3:
	var tr3: Node3D = yongdure.get_meta("trough")
	return tr3.global_transform * Vector3(0.8 if east else -0.85, 0.0, 0.0)

func lift_visual(delta: float) -> void:
	var trough: Node3D = yongdure.get_meta("trough")
	trough.rotation.z = float(cg.get("ang", 0.0))
	w["lift_k"] = clampf(float(cg.get("ang", 0.0)) / TROUGH_DIP, 0.0, 1.0)
	var water: MeshInstance3D = trough.get_meta("water")
	var fill: float = cg.get("fill", 0.0)
	var phase: String = cg.get("phase", "ready")
	if phase == "pour":
		fill = float(cg.get("poured", 0.0)) * clampf(1.0 - float(cg.get("pour_t", 0.0)) / 0.6, 0.0, 1.0)
	water.visible = fill > 0.02
	water.scale = Vector3(1.0, 1.0, clampf(fill, 0.2, 1.0))
	water.position = Vector3(0, -0.12 + 0.1 * clampf(fill, 0.0, 1.0), 0)
	# 도랑 물: 동쪽 끝(용두레 아래)에서 물꼬 쪽으로 차츰 차 들어와요
	var goal := float(mg_cfg.get("goal", 6))
	w["front"] = lerpf(float(w.get("front", 0.0)), clampf(float(mg_count) / goal, 0.0, 1.0), minf(1.0, delta * 2.0))
	var lw: MeshInstance3D = w["lift_water"]
	var fr: float = w["front"]
	lw.visible = fr > 0.01
	var len := maxf(0.05, fr * (DITCH_LEN + 0.3))
	lw.position = Vector3(DITCH_LEN + 0.1 - len / 2.0, 0.04, 0)
	lw.scale = Vector3(len, 1, 1)
	var wc := lw.global_position
	(lw.material_override as ShaderMaterial).set_shader_parameter("area", Vector4(wc.x, wc.z, len / 2.0, 0.17))

func lift_press() -> void:
	if cg.get("phase", "") == "ready":
		cg["phase"] = "dip"
		cg["fill"] = 0.0
		sfx("tick", 0.8)

func lift_release() -> void:
	if cg.get("phase", "") != "dip":
		return
	var f: float = cg["fill"]
	var z0: float = cg["z0"]
	var z1: float = cg["z1"]
	if f >= z0 and f <= z1:
		mg_count += 1
		cg_combo_up()
		sfx("good")
		shake(5)
		cg_judge(tr("철썩! 한 통 가득!"), Color(0.7, 0.95, 1.0), true)
	elif f < z0:
		cg_combo_break()
		cg_judge(tr("찔끔! 조금 더 오래 담가요"), Color(1, 0.9, 0.7), false)
	else:
		cg_combo_break()
		cg_judge(tr("넘쳐서 반쯤 쏟았어요"), Color(1, 0.8, 0.6), false)
	cg["phase"] = "pour"
	cg["pour_t"] = 0.0
	cg["poured"] = f

func lift_draw(ci: Control, W: float, H: float) -> void:
	var paper := Color(1.0, 0.97, 0.88)
	var gw := font_size * 1.5
	var gh := H * 0.3
	var gx := W * 0.84 - gw / 2.0
	var gy := H * 0.42
	ci.draw_rect(Rect2(gx - 4, gy - 4, gw + 8, gh + 8), Color(0.25, 0.17, 0.1, 0.85))
	ci.draw_rect(Rect2(gx, gy, gw, gh), Color(0.12, 0.1, 0.08, 0.85))
	if cg.has("z0"):
		var z0: float = cg["z0"]
		var z1: float = cg["z1"]
		ci.draw_rect(Rect2(gx, gy + gh * (1.0 - z1), gw, gh * (z1 - z0)), Color(0.45, 0.9, 0.45, 0.55))
		var f := clampf(float(cg.get("fill", 0.0)), 0.0, 1.0)
		if cg.get("phase", "") != "pour":
			var col := Color(0.45, 0.75, 1.0) if f <= z1 else Color(1.0, 0.55, 0.4)
			ci.draw_rect(Rect2(gx + 4, gy + gh * (1.0 - f), gw - 8, gh * f), col)
	ci.draw_string(font, Vector2(gx - font_size * 1.5, gy - font_size * 0.5), tr("통 속 물"), HORIZONTAL_ALIGNMENT_CENTER, gw + font_size * 3.0, int(font_size * 0.8), paper)
	var hint := tr("화면을 누르고 있다가 초록 칸에서 손을 떼요") if is_touch_device() else tr("마우스를 누르고 있다가 초록 칸에서 떼요")
	ci.draw_string(font, Vector2(0, H * 0.8), hint, HORIZONTAL_ALIGNMENT_CENTER, W, int(font_size * 0.8), paper)
