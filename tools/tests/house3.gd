extends Node
# 내 집 고치기 2단위 (2026-12-03, docs/house_plan.md 6-2): 고갯길 재료 자리(통나무·주춧돌),
# 목수 영감 2단계 박자 놀이(기둥 세우기 → 대패질) 뒤 넓은 초가(옆채), 방의 건넌방 미닫이와 선반(어탁·채반·두루마리), 다시 켜도 그대로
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
	# 1) 오누이 고갯길: 쓰러진 소나무, 웅덩이 가 둥근 돌
	var m = await load_scene("res://chapter2.tscn")
	if m.in_card:
		m.end_card()
	var lg := find_mat(m, "log")
	var st := find_mat(m, "stone")
	check(not lg.is_empty() and not st.is_empty(), "ch2 has log and stone spots")
	check(m.action_text(lg).find(m.MATS["log"]) >= 0, "log spot shows gather text")
	var ln: Node3D = lg["node"]
	check(absf(ln.position.y - m.height_at(ln.position.x, ln.position.z)) < 0.05, "log spot sits on the slope")
	m.set_weather("clear", true)
	m.mat_action(lg)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_type == "mash" and m.mg_cfg.get("mat", "") == "log", "log sawing game started")
	check(m.tool_kind == "saw", "saw in hand")
	m.mg_count = 2
	await get_tree().create_timer(0.3).timeout
	check((m.w["mat_pile"] as Node3D).get_child_count() == 2, "log rounds pile up during game")
	m.end_game(true)
	await get_tree().create_timer(1.0).timeout
	check(m.mat_count("log") == 3, "got 3 logs (%d)" % m.mat_count("log"))
	check(not m.mat_ready("log") and not (ln.get_meta("full") as Node3D).visible, "log spot empty after gathering")
	m.talking = false
	m.mat_action(st)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_cfg.get("mat", "") == "stone", "stone game started")
	m.mg_count = 1
	await get_tree().create_timer(0.3).timeout
	check((m.w["mat_pile"] as Node3D).get_child_count() == 1, "stone appears by the cart")
	m.end_game(false)
	await get_tree().create_timer(1.0).timeout
	check(m.mat_count("stone") == 1, "partial game still gives what was gathered (%d)" % m.mat_count("stone"))
	m.talking = false
	m.save_progress()
	m.queue_free()
	await get_tree().process_frame
	# 2) 이야기골: 고친 초가 → 넓은 초가
	cf = ConfigFile.new()
	cf.load(sp)
	check(int((cf.get_value("common", "mats", {}) as Dictionary).get("log", 0)) == 3, "logs saved in common")
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "coins", 100)
	cf.set_value("common", "tales_done", ["ch1"])
	cf.set_value("common", "mats", {"straw": 11, "log": 10, "stone": 6})
	var book: Dictionary = cf.get_value("common", "book", {})
	book["story"] = {"ch1": [true, true, true, true, true, true, true], "ch2": [true, true, true, false, false]}
	book["rewards"] = {"fish_ch2_pool": true, "herb_ch2": true}
	cf.set_value("common", "book", book)
	cf.set_value("home", "data", {"met": true, "stage": 2})
	cf.save(sp)
	m = await load_scene("res://home.tscn")
	if m.in_card:
		m.end_card()
	check(m.house_stage == 2, "starts as stage 2")
	check(m.house_missing(3).size() == 1, "only coins missing for stage 3 (%s)" % str(m.house_missing(3)))
	m.talk_moksu()
	await get_tree().create_timer(0.3).timeout
	check(m.talking and not m.mg_active, "carpenter tells what is missing")
	m.talking = false
	m.coins = 130
	check(m.house_missing(3).is_empty(), "everything ready for stage 3")
	check(m.pile_root.get_child_count() >= 20, "yard shows logs, stones, straw (%d)" % m.pile_root.get_child_count())
	var room_n: int = m.room_things.size()
	m.start_house_work(3)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_type == "rhythm" and m.mg_round_total == 2, "two-round carpenter game")
	check(m.mg_world and m.w.get("scene", "") == "build" and m.tool_kind == "mallet", "3D build site with mallet")
	var g0: int = (m.w["ground"] as Node3D).get_child_count()
	m.mg_count = 1
	m.cg_event("perfect")
	await get_tree().create_timer(0.5).timeout
	check((m.w["ground"] as Node3D).get_child_count() == g0 + 1, "a pillar rises on a hit")
	m.end_game(true)
	await get_tree().create_timer(2.5).timeout
	check(m.mg_active and m.mg_world and bool(m.w.get("plane", false)), "round 2 is planing at the build site")
	m.mg_count = 3
	m.cg_event("good")
	await get_tree().create_timer(0.5).timeout
	check(int(m.w.get("rafters", 0)) == 1, "every third stroke hangs a rafter")
	if m.mg_active:
		m.end_game(true)
		await get_tree().create_timer(1.0).timeout
	check(m.house_stage == 3, "house is now stage 3")
	check(m.mat_count("log") == 0 and m.mat_count("stone") == 0 and m.mat_count("straw") == 1 and m.coins >= 10 and m.coins <= 20, "materials and coins used (%d %d %d %d)" % [m.mat_count("log"), m.mat_count("stone"), m.mat_count("straw"), m.coins])
	check(m.room_things.size() == room_n + 1 and all_things_valid(m), "room rebuilt with shelf spot (%d -> %d)" % [room_n, m.room_things.size()])
	check(m.shelf_count("fish") == 1 and m.shelf_count("herb") == 1 and m.shelf_count("tale") == 1, "shelf shows pool fish print, herb sieve, Heungbu scroll")
	var items := 0
	for ch in m.shelf_root.get_children():
		if ch.has_meta("shelf_item") and not ch.is_queued_for_deletion():
			items += 1
	check(items == 3, "three things on the shelf (%d)" % items)
	m.talking = false
	m.book_rewards["herb_ch3"] = true
	m.enter_room()
	await get_tree().create_timer(0.3).timeout
	check(m.shelf_count("herb") == 2, "new reward appears when entering the room")
	m.talking = false
	if m.in_card:
		m.end_card()
	m.talk_moksu()
	await get_tree().create_timer(0.3).timeout
	check(m.talking and not m.mg_active, "carpenter talks about the sea materials next")
	m.talking = false
	m.save_progress()
	m.queue_free()
	await get_tree().process_frame
	m = await load_scene("res://home.tscn")
	check(m.house_stage == 3 and all_things_valid(m) and m.shelf_root != null, "stage 3 kept after reload")
	print("DONE fails=%d" % fails)
	get_tree().quit()
