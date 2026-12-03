extends Node
# 내 집 고치기 3단위 (2026-12-04, docs/house_plan.md 6-3): 바닷가 재료 자리(갯흙밭·굴 바위),
# 목수 영감 3단계 박자 놀이(암키와 던져 올리기 → 수키와 + 용마루) 뒤 기와집(기와 돌담·대문), 방의 달항아리와 족자, 다시 켜도 그대로
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func load_scene(path: String) -> Node:
	var m = load(path).instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.5).timeout
	return m
func all_things_valid(m) -> bool:
	for t in m.things:
		if not is_instance_valid(t["node"]):
			return false
	return true
func find_mat(m, id: String) -> Dictionary:
	for t in m.things:
		if t["kind"] == "mat" and t["id"] == id:
			return t
	return {}
func _ready() -> void:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	cf.save(sp)
	# 1) 바닷가 마을: 갯흙밭, 굴 바위
	var m = await load_scene("res://chapter3.tscn")
	if m.in_card:
		m.end_card()
	var md := find_mat(m, "mud")
	var sh := find_mat(m, "shell")
	check(not md.is_empty() and not sh.is_empty(), "ch3 has mud and shell spots")
	check(m.action_text(md).find(m.MATS["mud"]) >= 0, "mud spot shows gather text")
	var mn: Node3D = md["node"]
	check(absf(mn.position.y - m.height_at(mn.position.x, mn.position.z)) < 0.05 and mn.position.z > m.SHORE_Z, "mud spot sits on the beach")
	var sn: Node3D = sh["node"]
	check(sn.position.z > m.SHORE_Z and (sn.get_meta("full") as Node3D).visible, "oysters show on the rock")
	m.set_weather("clear", true)
	m.mat_action(md)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_type == "mash" and m.mg_cfg.get("mat", "") == "mud", "mud game started")
	check(m.tool_kind == "shovel", "shovel in hand")
	m.mg_count = 2
	await get_tree().create_timer(0.3).timeout
	check((m.w["mat_pile"] as Node3D).get_child_count() == 2, "mud heaps pile up during game")
	m.end_game(true)
	await get_tree().create_timer(1.0).timeout
	check(m.mat_count("mud") == 3, "got 3 mud (%d)" % m.mat_count("mud"))
	check(not m.mat_ready("mud") and not (mn.get_meta("full") as Node3D).visible, "mud spot empty after gathering")
	m.talking = false
	m.set_weather("rain", true)
	m.mat_action(sh)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_cfg.get("mat", "") == "shell" and m.tool_kind == "joseh", "oyster game started with joseh")
	m.mg_count = 2
	await get_tree().create_timer(0.3).timeout
	check((m.w["mat_pile"] as Node3D).get_child_count() == 2, "shell piles appear")
	m.end_game(true)
	await get_tree().create_timer(1.0).timeout
	check(m.mat_count("shell") == 3, "rain gives no bonus for shells (%d)" % m.mat_count("shell"))
	m.talking = false
	m.save_progress()
	m.queue_free()
	await get_tree().process_frame
	# 2) 이야기골: 넓은 초가 → 기와집
	cf = ConfigFile.new()
	cf.load(sp)
	check(int((cf.get_value("common", "mats", {}) as Dictionary).get("shell", 0)) == 3, "shells saved in common")
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "coins", 100)
	cf.set_value("common", "tales_done", ["ch1", "ch2", "ch3"])
	cf.set_value("common", "mats", {"mud": 12, "shell": 9, "log": 6, "straw": 2})
	var book: Dictionary = cf.get_value("common", "book", {})
	book["story"] = {"ch1": [true, true, true, true, true, true, true], "ch2": [true, true, true, true, true], "ch3": [true, true, true, true, true], "home": [true, false, false, false, false]}
	cf.set_value("common", "book", book)
	cf.set_value("home", "data", {"met": true, "stage": 3})
	cf.save(sp)
	m = await load_scene("res://home.tscn")
	if m.in_card:
		m.end_card()
	check(m.house_stage == 3, "starts as stage 3")
	check(m.house_missing(4).size() == 1, "only coins missing for stage 4 (%s)" % str(m.house_missing(4)))
	m.talk_moksu()
	await get_tree().create_timer(0.3).timeout
	check(m.talking and not m.mg_active, "carpenter tells what is missing")
	m.talking = false
	m.coins = 262
	check(m.house_missing(4).is_empty(), "everything ready for stage 4")
	check(m.pile_root.get_child_count() >= 8, "yard shows mud heap and shell piles (%d)" % m.pile_root.get_child_count())
	m.start_house_work(4)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_type == "rhythm" and m.mg_round_total == 2, "two-round tile game")
	check(m.mg_world and m.w.get("scene", "") == "build" and bool(m.w.get("tiles", false)) and m.tool_kind == "", "3D roof site, hands free to throw")
	var g0: int = (m.w["ground"] as Node3D).get_child_count()
	m.mg_count = 1
	m.cg_event("perfect")
	await get_tree().create_timer(0.6).timeout
	var gr: Node3D = m.w["ground"]
	check(gr.get_child_count() == g0 + 1, "a tile flies onto the roof on a hit")
	var last: Node3D = gr.get_child(gr.get_child_count() - 1)
	var s0: Array = m.am_slot(0)
	check(last.position.distance_to(s0[0]) < 0.05, "tile lands in the first eave slot")
	m.end_game(true)
	await get_tree().create_timer(2.5).timeout
	check(m.mg_active and m.mg_world and int(m.mg_cfg.get("_round", 0)) == 1, "round 2 started")
	var g1: int = (m.w["ground"] as Node3D).get_child_count()
	check(g1 >= g0 + 12, "round 2 roof already has the 12 under tiles (%d vs %d)" % [g1, g0])
	var gr2: Node3D = m.w["ground"]
	m.mg_count = 10
	m.cg_event("good")
	check(gr2.get_child_count() == g1 + 2, "last cover tile and the ridge go up")
	await get_tree().create_timer(0.6).timeout
	if m.mg_active:
		m.end_game(true)
		await get_tree().create_timer(1.0).timeout
	check(m.house_stage == 4, "house is now stage 4 (giwa)")
	check(m.mat_count("mud") == 0 and m.mat_count("shell") == 1 and m.mat_count("log") == 0 and m.mat_count("straw") == 2 and m.coins >= 12 and m.coins <= 25, "materials and coins used (%d %d %d %d)" % [m.mat_count("mud"), m.mat_count("shell"), m.mat_count("log"), m.coins])
	var walls := 0
	for n in m.house_nodes:
		if is_instance_valid(n) and n is StaticBody3D:
			walls += 1
	check(walls >= 7, "giwa house, wing, four walls and jars are built (%d)" % walls)
	check(all_things_valid(m), "room rebuilt cleanly")
	m.talking = false
	m.talk_moksu()
	await get_tree().create_timer(0.3).timeout
	check(m.talking and not m.mg_active, "carpenter is proud of the finished house")
	m.talking = false
	m.save_progress()
	m.queue_free()
	await get_tree().process_frame
	m = await load_scene("res://home.tscn")
	check(m.house_stage == 4 and all_things_valid(m), "stage 4 kept after reload")
	print("DONE fails=%d" % fails)
	get_tree().quit()
