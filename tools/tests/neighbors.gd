extends Node
# 이사 온 이웃과 날마다 부탁 (2026-12-05, 작업 순서 C-1: 흥부네)
# 흥부와 놀부를 끝내야 이사 옴, 흥부에게 먼저 인사, 열린 길의 부탁만, 막내 부탁(송사리) 드리기 → 정 1 + 엽전,
# 오늘 부탁 끝 → 아침까지 자면 새 부탁, 전하기 부탁(놀부에게 박죽: 흥부네 마을에서 건넴 → 돌아와 마침),
# 정 3이 되면 집 꾸밈(제비 둥지), 도감 부탁 쪽 줄, [common] 저장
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
func _ready() -> void:
	write_save([], ["home", "ch1"])
	await open_scene("res://home.tscn")
	check(not m.npcs.has("heungbu"), "no neighbors before Heungbu's tale is done")
	write_save(["ch1"], ["home", "ch1"])
	await open_scene("res://home.tscn")
	await run()
	print("DONE fails=%d" % fails)
	get_tree().quit()
func run() -> void:
	check(m.npcs.has("heungbu") and m.npcs.has("kid1") and m.npcs.has("kid2"), "Heungbu's family moved in")
	check(m.lot_text(0) == m.tr("흥부네 집"), "lot sign says Heungbu's house")
	check(m.nb_marks.has("heungbu") and m.nb_marks["heungbu"].visible, "Heungbu has a ! mark before greeting")
	check(m.quest_label.text.find(m.NB_NAMES["ch1"]) >= 0, "quest text points to the neighbors")
	m.talk_neighbor("kid2")
	await settle()
	check(not m.nb_of("ch1")["met"], "the youngest sends you to dad first")
	m.talk_neighbor("heungbu")
	await settle()
	var d: Dictionary = m.nb_of("ch1")
	check(d["met"] and int(d["i"]) >= 0, "greeting gives a first request")
	var r: Dictionary = m.NB_REQ[int(d["i"])]
	check(m.nb_req_ok(r), "first request only needs open roads")
	var ok_closed := true
	for i in 30:
		var k: int = m.nb_pick("ch1")
		ok_closed = ok_closed and k >= 0 and m.nb_req_ok(m.NB_REQ[k])
		m.nb_day += 1
	check(ok_closed, "never picks a request behind a closed road")
	var ok_items := true
	for q in m.NB_REQ:
		for n in q.get("need", []):
			ok_items = ok_items and m.item_index(n[0], n[1]) >= 0
		ok_items = ok_items and m.NB_TEXT.has(q["id"])
	check(ok_items, "every request item and text exists")
	# 막내의 송사리 부탁으로 맞춰 놓고
	d["i"] = req_index("k_songsari")
	d["st"] = ""
	m.refresh_nb_marks()
	check(m.nb_marks["kid2"].visible and not m.nb_marks["heungbu"].visible, "mark moves to the youngest")
	m.talk_neighbor("heungbu")
	await settle()
	check(d["st"] == "", "dad only hints at the youngest's request")
	m.talk_neighbor("kid2")
	await settle()
	check(d["st"] == "asked", "youngest asks for ricefish")
	check((cfg().get_value("common", "nb", {}) as Dictionary)["ch1"]["st"] == "asked", "asked saved in [common] nb")
	m.talk_neighbor("kid2")
	await settle()
	check(d["st"] == "asked" and not m.asking, "without fish: reminder only")
	m.fish_caught[m.item_index("fish", "songsari")] = 2
	m.refresh_nb_marks()
	check(m.nb_marks["kid2"].visible, "mark when you have everything")
	var c0: int = m.coins
	m.talk_neighbor("kid2")
	await get_tree().process_frame
	check(m.asking, "give or later")
	m.on_option(0)
	await settle()
	await get_tree().create_timer(0.4).timeout
	check(d["st"] == "rest" and int(d["heart"]) == 1, "done: friendship 1")
	check(m.coins == c0 + 8, "8 coins")
	check(m.item_have("fish", "songsari") == 0, "fish handed over")
	check(m.nb_rows().size() == 1 and m.nb_rows()[0][0], "book row says today's favor done")
	m.talk_neighbor("kid2")
	await settle()
	check(d["st"] == "rest", "no new request on the same day")
	m.nb_new_day()
	check(d["st"] == "" and int(d["i"]) != req_index("k_songsari"), "sleeping till morning brings a different request")
	# 전하기: 놀부에게 박죽
	d["i"] = req_index("h_nolbu")
	d["st"] = ""
	m.talk_neighbor("heungbu")
	await settle()
	check(d["st"] == "carry", "carrying porridge to Nolbu")
	m.save_progress()
	m.save_nb()
	var cw := cfg()
	cw.set_value("world", "chapter", "ch1")
	cw.set_value("world", "region", "ch1")
	cw.save("user://save.cfg")
	await open_scene("res://main.tscn")
	check(m.nb_of("ch1")["st"] == "carry", "carry state survives the trip")
	check(not m.nb_deliver_talk("heungbu"), "other people don't take the delivery")
	check(m.request_talk("nolbu") and m.talking, "Nolbu takes the porridge")
	await settle()
	check(m.nb_of("ch1")["st"] == "given", "delivered")
	check((cfg().get_value("common", "nb", {}) as Dictionary)["ch1"]["st"] == "given", "delivery saved")
	var cf := cfg()
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "region", "home")
	cf.save("user://save.cfg")
	await open_scene("res://home.tscn")
	d = m.nb_of("ch1")
	check(m.nb_marks["heungbu"].visible, "Heungbu waits for the news")
	c0 = m.coins
	m.talk_neighbor("heungbu")
	await settle()
	await get_tree().create_timer(0.4).timeout
	check(d["st"] == "rest" and int(d["heart"]) == 2 and m.coins == c0 + 15, "delivery finished: friendship 2, 15 coins")
	# 정 3: 집이 달라져요
	d["trip"] = m.trips - 1
	m.nb_refresh("ch1")
	check(d["st"] == "", "a trip to another village also brings a new request")
	d["i"] = req_index("k_mindeulle")
	d["st"] = "asked"
	m.herb_counts[m.item_index("herb", "mindeulle")] = 3
	c0 = m.coins
	var deco0: int = m.nb_decor["ch1"].get_child_count()
	m.talk_neighbor("kid2")
	await get_tree().process_frame
	m.on_option(0)
	await settle()
	await get_tree().create_timer(0.4).timeout
	check(int(d["heart"]) == 3 and m.nb_level("ch1") == 1, "friendship level 1")
	check(m.coins == c0 + 8 + 20, "level bonus coins")
	await get_tree().process_frame
	check(m.nb_decor["ch1"].get_child_count() > deco0, "neighbor house got a nest and gourd")
	d["heart"] = 10
	m.build_nb_decor("ch1")
	await get_tree().process_frame
	check(m.nb_level("ch1") == 3 and m.nb_decor["ch1"].get_child_count() >= 6, "level 3 decorations")
