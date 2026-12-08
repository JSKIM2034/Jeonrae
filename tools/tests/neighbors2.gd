extends Node
# 이사 온 이웃 둘째 단위 (2026-12-09, 작업 순서 C-2: 오누이)
# 해와 달이 된 오누이를 끝내야 북쪽 빈 집터로 이사 옴, 오빠는 낮에만·누이는 밤에만 집 앞에,
# 누이 부탁은 낮엔 할 일 글과 도감에 "밤에만" 안내, 밤에 누이에게 달빛 잉어 드리기,
# 바닷가 길이 닫혔으면 해녀 전하기 부탁은 안 나옴, 정 단계 꾸밈(수수 → 감나무 동아줄 → 별 일곱 개는 밤에만),
# 누이의 손수건을 고갯길 떡집 할머니께 전하기
var m
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func cfg() -> ConfigFile:
	var cf := ConfigFile.new()
	cf.load("user://save.cfg")
	return cf
func settle() -> void:
	for i in 400:
		await get_tree().process_frame
		if m.in_card:
			if m.card_tween != null:
				m.card_tween.kill()
			m.end_card()
		elif m.talking and not m.asking:
			m.last_advance_ms = 0
			m.next_line()
		else:
			return
func write_save(tales: Array, roads: Array) -> void:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	cf.set_value("world", "version", 2)
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "coins", 0)
	cf.set_value("common", "tales_done", tales)
	cf.set_value("common", "roads_open", roads)
	cf.set_value("home", "data", {"met": true, "stage": 1})
	cf.save(sp)
func open_scene(path: String) -> void:
	if m != null:
		m.queue_free()
		await get_tree().process_frame
	m = load(path).instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.5).timeout
	await settle()
func req_index(id: String) -> int:
	for i in m.NB_REQ.size():
		if m.NB_REQ[i]["id"] == id:
			return i
	return -1
func give(id: String) -> void:
	m.talk_neighbor(id)
	await get_tree().process_frame
	if m.asking:
		m.on_option(0)
	await settle()
	await get_tree().create_timer(0.4).timeout
	await settle()
func _ready() -> void:
	write_save(["ch1"], ["home", "ch1", "ch2"])
	await open_scene("res://home.tscn")
	check(not m.npcs.has("oppa"), "no siblings before their tale is done")
	write_save(["ch1", "ch2"], ["home", "ch1", "ch2"])
	await open_scene("res://home.tscn")
	await run()
	print("DONE fails=%d" % fails)
	get_tree().quit()
func run() -> void:
	check(m.npcs.has("oppa") and m.npcs.has("nui"), "siblings moved in")
	check(m.lot_text(1) == m.tr("오누이네 집"), "lot sign says the siblings' house")
	check(m.npcs["oppa"].visible and not m.npcs["nui"].visible, "day: only big brother is out")
	m.set_home_night(true)
	check(not m.npcs["oppa"].visible and m.npcs["nui"].visible, "night: only little sister is out")
	m.set_home_night(false)
	check(m.nb_marks.has("oppa") and m.nb_marks["oppa"].visible, "brother has a ! mark before greeting")
	m.talk_neighbor("oppa")
	await settle()
	var d: Dictionary = m.nb_of("ch2")
	check(d["met"] and int(d["i"]) >= 0, "greeting gives a first request")
	var ok_closed := true
	m.roads_cache["ch3"] = false
	for i in 40:
		var k: int = m.nb_pick("ch2")
		ok_closed = ok_closed and k >= 0 and m.NB_REQ[k]["home"] == "ch2" and m.NB_REQ[k]["id"] != "o_haenyeo"
		m.nb_day += 1
	check(ok_closed, "never picks the haenyeo delivery while the seaside road is closed")
	m.roads_cache["ch3"] = true
	# 흥부네는 오늘 부탁을 다 들어준 걸로
	var d1: Dictionary = m.nb_of("ch1")
	d1["met"] = true
	d1["st"] = "rest"
	d1["trip"] = m.trips
	d1["day"] = m.nb_day + 1000
	var ok_items := true
	for q in m.NB_REQ:
		for n in q.get("need", []):
			ok_items = ok_items and m.item_index(n[0], n[1]) >= 0
		ok_items = ok_items and m.NB_TEXT.has(q["id"])
	check(ok_items, "every request item and text exists")
	# 누이의 달빛 잉어 부탁 (낮)
	d["i"] = req_index("n_moon")
	d["st"] = ""
	m.refresh_nb_marks()
	m.update_quest_text()
	check(m.quest_label.text.find(m.tr(" · %s는 밤에만 나와요") % m.NB_NAMES["nui"]) >= 0, "day quest text says sister only comes at night")
	var rows: Array = m.nb_rows()
	var row_txt := ""
	for rw in rows:
		row_txt += rw[1]
	check(row_txt.find(m.NB_NAMES["ch2"]) >= 0, "book has a siblings row")
	m.talk_neighbor("oppa")
	await settle()
	check(d["st"] == "", "brother only hints at sister's request")
	m.set_home_night(true)
	check(m.nb_marks["nui"].visible and m.npcs["nui"].visible, "night: sister with a ! mark")
	m.talk_neighbor("nui")
	await settle()
	check(d["st"] == "asked", "sister asks for a moonlight carp")
	m.fish_caught[m.item_index("fish", "moon_ingeo")] = 1
	var c0: int = m.coins
	await give("nui")
	check(d["st"] == "rest" and int(d["heart"]) == 1 and m.coins == c0 + 14, "done: friendship 1, 14 coins")
	m.nb_new_day()
	check(d["st"] == "" and int(d["i"]) != req_index("n_moon"), "next morning brings a different request")
	m.set_home_night(false)
	# 정 3: 수수 한 이랑
	d["heart"] = 2
	d["i"] = req_index("o_beodeul")
	d["st"] = "asked"
	m.fish_caught[m.item_index("fish", "beodeulchi")] = 2
	var deco0: int = m.nb_decor["ch2"].get_child_count()
	c0 = m.coins
	await give("oppa")
	check(int(d["heart"]) == 3 and m.nb_level("ch2") == 1, "friendship level 1")
	check(m.coins == c0 + 12 + 20, "level bonus coins")
	await get_tree().process_frame
	check(m.nb_decor["ch2"].get_child_count() > deco0, "sorghum row planted")
	d["heart"] = 6
	m.build_nb_decor("ch2")
	await get_tree().process_frame
	var lv2: int = m.nb_decor["ch2"].get_child_count()
	check(m.nb_level("ch2") == 2 and lv2 > 3, "level 2: persimmon tree with a rope")
	d["heart"] = 10
	m.build_nb_decor("ch2")
	await get_tree().process_frame
	check(m.nb_level("ch2") == 3 and m.nb_stars != null and not m.nb_stars.visible, "level 3: stars hidden by day")
	m.set_home_night(true)
	check(m.nb_stars.visible, "stars shine at night")
	m.set_home_night(false)
	# 전하기: 누이의 손수건을 떡집 할머니께
	d["i"] = req_index("n_cook")
	d["st"] = ""
	m.set_home_night(true)
	m.talk_neighbor("nui")
	await settle()
	check(d["st"] == "carry", "carrying the handkerchief")
	m.save_progress()
	m.save_nb()
	var cw := cfg()
	cw.set_value("world", "chapter", "ch2")
	cw.set_value("world", "region", "ch2")
	cw.save("user://save.cfg")
	await open_scene("res://chapter2.tscn")
	check(m.nb_of("ch2")["st"] == "carry", "carry state survives the trip")
	check(m.request_talk("cook") and m.talking, "rice cake granny takes the handkerchief")
	await settle()
	check(m.nb_of("ch2")["st"] == "given", "delivered")
	var cf := cfg()
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "region", "home")
	cf.save("user://save.cfg")
	await open_scene("res://home.tscn")
	d = m.nb_of("ch2")
	m.set_home_night(false)
	check(not m.nb_marks["nui"].visible or not m.npcs["nui"].visible, "by day sister isn't there to hear the news")
	m.set_home_night(true)
	check(m.nb_marks["nui"].visible and m.npcs["nui"].visible, "at night sister waits for the news")
	var h0: int = int(d["heart"])
	await give("nui")
	check(d["st"] == "rest" and int(d["heart"]) == h0 + 1, "delivery finished")
	check(m.nb_stars != null and m.nb_stars.visible, "stars still shine after reload at night")
	# 흥부네 이웃은 그대로
	check(m.npcs.has("heungbu") and m.npcs["heungbu"].visible, "Heungbu's family still there at night")
