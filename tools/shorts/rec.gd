extends Node
# 쇼츠 녹화용 (2026-12-02). source/tests_tmp/ 에 rec.gd 와 rec.tscn 을 두고 tools/shorts/rec.sh 이름 으로 녹화. 환경 변수: SCENE, PRE(시작 명령), KEYS(W/A/S/D 누르고 있기), CAM("F|옆뒤|바라볼 곳" 따라가기 또는 "시작위치|시작대상|끝위치|끝대상"), EACH(매 프레임: gampick 감 따기, welldrag 두레박 당기기), ACTS(시간@명령), KEEPUI(미니게임 화면 보이기), DUR, HERO
var m
func v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _ready() -> void:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", OS.get_environment("HERO") if OS.get_environment("HERO") != "" else "hero_girl")
	cf.set_value("ui", "walk_hint_seen", true)
	cf.set_value("ui", "cam_hint_seen", true)
	# 새 저장은 이야기골에서 시작하니, 녹화할 마을을 저장에 적어 둬요 (2026-12-09). TALES=ch1,ch2 끝낸 이야기, STAGE 집 단계, NB 이웃 정
	var scene := OS.get_environment("SCENE")
	var chid: String = {"res://main.tscn": "ch1", "res://chapter2.tscn": "ch2", "res://chapter3.tscn": "ch3", "res://home.tscn": "home"}.get(scene if scene != "" else "res://main.tscn", "ch1")
	cf.set_value("world", "version", 2)
	cf.set_value("world", "chapter", chid)
	cf.set_value("world", "region", chid)
	var tl := Array(OS.get_environment("TALES").split(",", false))
	cf.set_value("common", "tales_done", tl)
	cf.set_value("common", "roads_open", ["home", "ch1", "ch2", "ch3"])
	cf.set_value("home", "data", {"met": true, "stage": int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 1})
	if OS.get_environment("NB") != "":
		var nbd := {}
		for h in tl:
			nbd[h] = {"i": -1, "st": "rest", "trip": 0, "day": 99, "heart": int(OS.get_environment("NB")), "met": true, "last": -1}
		cf.set_value("common", "nb", nbd)
	cf.save(sp)
	m = load(scene if scene != "" else "res://main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(5.0).timeout
	if m.in_card:
		if m.card_tween != null:
			m.card_tween.kill()
		m.end_card()
	# 늦게 뜨는 글 카드(마을 제목 등)도 넘겨요 (2026-12-09)
	for i in 90:
		if m.in_card:
			if m.card_tween != null:
				m.card_tween.kill()
			m.end_card()
		await get_tree().process_frame
	m.set_weather("clear", true)
	for c in OS.get_environment("PRE").split(";", false):
		do_cmd(c)
	await get_tree().create_timer(float(OS.get_environment("PREWAIT")) if OS.get_environment("PREWAIT") != "" else 1.5).timeout
	if OS.get_environment("KEEPUI") == "":
		for cl in m.find_children("*", "CanvasLayer", true, false):
			cl.visible = false
	else:
		# 미니게임 화면만 남기고 위쪽 할 일·버튼은 숨겨요
		for n in ["quest_panel", "settings_button", "book_button"]:
			if n in m and m.get(n) != null:
				(m.get(n) as CanvasItem).visible = false
	var dur := float(OS.get_environment("DUR"))
	var cam: Camera3D = null
	var c0 := OS.get_environment("CAM")
	if c0 != "":
		cam = Camera3D.new()
		cam.fov = 55.0
		m.add_child(cam)
		cam.make_current()
	for k in OS.get_environment("KEYS").split(",", false):
		var ev := InputEventKey.new()
		ev.physical_keycode = {"W": KEY_W, "A": KEY_A, "D": KEY_D, "S": KEY_S}[k]
		ev.keycode = ev.physical_keycode
		ev.pressed = true
		Input.parse_input_event(ev)
	var each := OS.get_environment("EACH")
	var acts := []
	for a in OS.get_environment("ACTS").split(";", false):
		acts.append(a.split("@"))
	print("START_FRAME ", Engine.get_frames_drawn())
	var t := 0.0
	var tick := 0
	while t < dur:
		var f := t / dur
		for a in acts:
			if a.size() == 2 and t >= float(a[0]):
				do_cmd(a[1])
				a.append("done")
		if each != "":
			do_cmd(each)
		if cam != null and c0.begins_with("F|"):
			# 주인공을 따라가는 카메라: F|옆뒤 거리|바라볼 높이
			var q := c0.split("|")
			cam.position = m.player.global_position + v3(q[1])
			cam.look_at(m.player.global_position + v3(q[2]))
		elif cam != null:
			var p := c0.split("|")
			var s := smoothstep(0.0, 1.0, f)
			cam.position = v3(p[0]).lerp(v3(p[2]), s)
			cam.look_at(v3(p[1]).lerp(v3(p[3]), s))
		if tick % 10 == 0:
			for lb in m.find_children("*", "Label3D", true, false):
				lb.visible = false
		tick += 1
		if OS.get_environment("STILL") != "" and tick % 30 == 15:
			get_viewport().get_texture().get_image().save_png("/tmp/shots/%s_%d.png" % [OS.get_environment("STILL"), tick / 30])
		await get_tree().process_frame
		t += get_process_delta_time()
	print("END_FRAME ", Engine.get_frames_drawn())
	get_tree().quit()

var pick_cd := 0.0
func do_cmd(c: String) -> void:
	var parts := c.split(":")
	match parts[0]:
		"hide":
			m.npc(parts[1]).visible = false
		"night":
			m.set_home_night(true)
		"nofollow":
			m.follow_on = false
		"setw":
			m.w[parts[1]] = float(parts[2])
		"player":
			m.player.global_position = v3(parts[1])
		"yaw":
			m.cam_yaw = float(parts[1]); m.cam_yaw_target = float(parts[1])
		"zoom":
			m.cam_zoom = float(parts[1]); m.cam_zoom_target = float(parts[1])
		"tiger":
			var q := parts[1].split(",")
			m.tiger.visible = true
			m.tiger.position = Vector3(float(q[0]), m.height_at(float(q[0]), float(q[1])), float(q[1]))
			m.tiger.rotation.y = float(parts[2])
		"sawpick":
			for t in m.things:
				if t["kind"] == "gourd" and absf((t["node"] as Node3D).position.z - float(parts[1])) < 0.1:
					m.saw_thing = t
		"setv":
			m.set(parts[1], int(parts[2]))
		"ok":
			m.call(parts[1], true, true)
		"gampick":
			pick_cd -= get_process_delta_time()
			if pick_cd > 0.0 or not m.mg_active:
				return
			var fr: Array = m.w.get("fruits", [])
			for i in fr.size():
				if fr[i]["state"] == "ripe":
					m.gam_pick(i)
					pick_cd = 0.55
					return
			# 익은 감이 없으면 하나를 익혀요 (영상용)
			for i in fr.size():
				if fr[i]["state"] == "green" and (fr[i]["node"] as Node3D).visible:
					fr[i]["state"] = "ripe"
					fr[i]["t"] = 3.0
					m.gam_color(fr[i]["node"], 1.0)
					pick_cd = 0.15
					return
		"nbgrow":
			# 이웃 정 단계를 올려 꾸밈이 톡 솟아나게 (2026-12-11): nbgrow:ch3:6
			var d: Dictionary = m.nb_of(parts[1])
			d["heart"] = int(parts[2])
			m.build_nb_decor(parts[1])
			m.pop3d(m.nb_decor[parts[1]], true)
			m.sfx("good")
			m.burst3d(m.get_nb_center(parts[1]) + Vector3(0, 1.0, 0), Color(1.0, 0.75, 0.5))
		"nbreq":
			# 이웃 부탁 걸어 두기: nbreq:ch3:t_jilgyeong:asked (2026-12-11)
			var d2: Dictionary = m.nb_of(parts[1])
			for i in m.NB_REQ.size():
				if m.NB_REQ[i]["id"] == parts[2]:
					d2["i"] = i
			d2["st"] = parts[3] if parts.size() > 3 else ""
			m.refresh_nb_marks()
		"herbset":
			m.herb_counts[m.item_index("herb", parts[1])] = int(parts[2])
		"opt":
			m.on_option(int(parts[1]))
		"adv":
			m.last_advance_ms = 0
			if m.talking and not m.asking:
				m.next_line()
		"act":
			m.current_thing = m.find_thing()
			m.on_action()
		"sayline":
			m.say([[m.tr(parts[1]), m.tr(parts[2])]], Callable())
		"face":
			m.player.rotation.y = float(parts[1])
		"welldrag":
			if m.mg_active and m.w.get("state", "") == "pull":
				m.well_drag(26.0, 33.0)
		_:
			if parts.size() > 1:
				m.callv(parts[0], Array(parts.slice(1)))
			else:
				m.call(parts[0])
