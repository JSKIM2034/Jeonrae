extends Node
# 이사 온 이웃 셋째 단위 (2026-12-11, 작업 순서 C-3: 토끼·자라)
# 별주부전을 끝내야 동북 빈 집터로 이사 옴(토끼 굴 언덕, 자라 연못), 인사와 첫 부탁, 부탁 물건·글 확인,
# 정 단계 꾸밈(연못 바위 → 당근밭 → 등불·해녀 좌판), 해녀는 낮에 이틀에 한 번꼴로 와서 톳·미역을 팔고(하루 한 가지),
# 산 것은 도감 수에 안 들어가고 부탁에 쓰임, 자라의 편지를 바닷가 갯바위 어부에게 전하기,
# 날씨·본 결말에 따라 달라지는 이웃 말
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
	write_save(["ch1", "ch2"], ["home", "ch1", "ch2", "ch3"])
	await open_scene("res://home.tscn")
	check(not m.npcs.has("rabbit"), "no rabbit before the tale is done")
	write_save(["ch1", "ch2", "ch3"], ["home", "ch1", "ch2", "ch3"])
	var cf0 := cfg()
	cf0.set_value("common", "endings", {"ch3": ["ginseng"]})
	cf0.save("user://save.cfg")
	await open_scene("res://home.tscn")
	await run()
	print("DONE fails=%d" % fails)
	get_tree().quit()
func run() -> void:
	check(m.npcs.has("rabbit") and m.npcs.has("jara"), "rabbit and turtle moved in")
	check(m.lot_text(2) == m.tr("토끼·자라네 집"), "lot sign says their house")
	check(m.npcs["rabbit"].visible and m.npcs["jara"].visible, "both out by day")
	m.set_home_night(true)
	check(m.npcs["rabbit"].visible and m.npcs["jara"].visible, "both out at night too")
	m.set_home_night(false)
	check(m.nb_marks.has("rabbit") and m.nb_marks["rabbit"].visible and not m.nb_marks["jara"].visible, "rabbit has the ! mark first")
	m.talk_neighbor("jara")
	await settle()
	var d: Dictionary = m.nb_of("ch3")
	check(d["met"], "turtle can greet too")
	check(int(d["i"]) >= 0 and m.NB_REQ[int(d["i"])]["home"] == "ch3", "greeting gives a first request")
	var ok_items := true
	var n3 := 0
	for q in m.NB_REQ:
		for n in q.get("need", []):
			ok_items = ok_items and m.item_index(n[0], n[1]) >= 0
		ok_items = ok_items and m.NB_TEXT.has(q["id"])
		if q["home"] == "ch3":
			n3 += 1
	check(ok_items and n3 == 8, "8 requests, every item and text exists")
	# 날씨·결말 말
	m.weather = "rain"
	var said := {}
	for i in 8:
		said[m.nb_small_talk("jara")] = true
	check(said.has(m.tr(m.NB_WX_KO["jara"]["rain"])), "turtle talks about the rain")
	check(said.has(m.tr(m.NB_END_KO["jara"]["ginseng"])), "turtle remembers the ginseng ending")
	check(not said.has(m.tr(m.NB_END_KO["jara"]["plain"])), "no line about an unseen ending")
	m.weather = "clear"
	# 각시붕어 부탁
	d["i"] = req_index("j_gaksi")
	d["st"] = ""
	m.refresh_nb_marks()
	check(m.nb_marks["jara"].visible, "turtle has a ! with a request")
	m.talk_neighbor("jara")
	await settle()
	check(d["st"] == "asked", "turtle asks for bitterlings")
	m.fish_caught[m.item_index("fish", "gaksi")] = 2
	var c0: int = m.coins
	await give("jara")
	check(d["st"] == "rest" and int(d["heart"]) == 1 and m.coins == c0 + 10, "done: friendship 1, 10 coins")
	# 정 3: 연못 바위
	var deco0: int = m.nb_decor["ch3"].get_child_count()
	m.nb_new_day()
	d["heart"] = 2
	d["i"] = req_index("t_jilgyeong")
	d["st"] = "asked"
	m.herb_counts[m.item_index("herb", "jilgyeong")] = 3
	c0 = m.coins
	await give("rabbit")
	check(int(d["heart"]) == 3 and m.nb_level("ch3") == 1 and m.coins == c0 + 8 + 20, "level 1 with bonus")
	await get_tree().process_frame
	check(m.nb_decor["ch3"].get_child_count() > deco0, "pond rock and lotus")
	d["heart"] = 6
	m.build_nb_decor("ch3")
	await get_tree().process_frame
	var lv2: int = m.nb_decor["ch3"].get_child_count()
	check(m.nb_level("ch3") == 2 and lv2 > 10, "level 2: carrot field")
	d["heart"] = 10
	m.build_nb_decor("ch3")
	await get_tree().process_frame
	check(m.npcs.has("haenyeo") and m.nb_stall != null, "level 3: haenyeo stall")
	# 해녀가 오는 날 찾기
	if not m.nb_haenyeo_here():
		m.nb_new_day()
	check(m.nb_haenyeo_here() and m.npcs["haenyeo"].visible, "haenyeo is here today")
	m.set_home_night(true)
	check(not m.npcs["haenyeo"].visible, "haenyeo goes home at night")
	m.set_home_night(false)
	check(m.npcs["haenyeo"].visible, "back by day")
	m.nb_new_day()
	check(not m.npcs["haenyeo"].visible, "not every day")
	m.nb_new_day()
	check(m.npcs["haenyeo"].visible, "comes again")
	# 톳 사기 (도감 수는 그대로, 부탁엔 쓰임)
	var tot_i: int = m.item_index("herb", "tot")
	var book0: int = int(m.herb_counts[tot_i])
	var have0: int = m.item_have("herb", "tot")
	m.coins = 50
	m.talk_haenyeo_stall()
	for i in 200:
		await get_tree().process_frame
		if m.asking:
			break
		if m.talking:
			m.last_advance_ms = 0
			m.next_line()
	check(m.asking, "stall offers goods")
	m.on_option(0)
	await settle()
	check(m.coins == 40 and m.item_have("herb", "tot") == have0 + 2 and int(m.herb_counts[tot_i]) == book0, "bought 2 tot for 10 coins, book count unchanged")
	m.talk_haenyeo_stall()
	await get_tree().process_frame
	check(not m.asking, "only one purchase per visit")
	await settle()
	var cfb := cfg()
	check(int((cfb.get_value("common", "bought", {}) as Dictionary).get("herb.tot", 0)) == 2, "purchase saved")
	# 흥부의 톳 부탁에 쓰기
	var d1: Dictionary = m.nb_of("ch1")
	d1["met"] = true
	d1["i"] = req_index("h_tot")
	d1["st"] = "asked"
	check(m.nb_has_all(m.NB_REQ[req_index("h_tot")]), "bought tot fills Heungbu's request")
	# 전하기: 자라의 편지를 갯바위 어부에게
	d["i"] = req_index("j_seafisher")
	d["st"] = ""
	m.talk_neighbor("jara")
	await settle()
	check(d["st"] == "carry", "carrying the letter")
	m.save_progress()
	m.save_nb()
	var cw := cfg()
	cw.set_value("world", "chapter", "ch3")
	cw.set_value("world", "region", "ch3")
	cw.save("user://save.cfg")
	await open_scene("res://chapter3.tscn")
	check(m.nb_of("ch3")["st"] == "carry", "carry state survives the trip")
	check(m.request_talk("seafisher") and m.talking, "sea fisher takes the letter")
	await settle()
	check(m.nb_of("ch3")["st"] == "given", "delivered")
	var cf := cfg()
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "region", "home")
	cf.save("user://save.cfg")
	await open_scene("res://home.tscn")
	d = m.nb_of("ch3")
	check(m.nb_marks["jara"].visible, "turtle waits for the news")
	var h0: int = int(d["heart"])
	await give("jara")
	check(d["st"] == "rest" and int(d["heart"]) == h0 + 1, "delivery finished")
	check(m.npcs.has("oppa") and m.npcs.has("heungbu"), "other neighbors still there")
