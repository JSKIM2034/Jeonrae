extends Node
# 언어 넷 (2026-12-12, 작업 순서 D-1): 한국어/영어/日本語/中文 틀과 글꼴.
# 일본어·중국어 표에 없는 문장은 영어로, 번역이 거의 다 되기 전엔 기기 언어로 저절로 고르지 않음,
# 가나·한자가 글꼴에 들어 있음, 표의 키가 영어 표에 있고 %d/%s 가 원문과 같음
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func load_scene(path: String) -> Node:
	var m = load(path).instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	return m
func set_code(code: String) -> void:
	var cf := ConfigFile.new()
	cf.set_value("lang", "code", code)
	cf.save("user://lang.cfg")
func marks(t: String) -> String:
	var r := ""
	var i := 0
	while i < t.length() - 1:
		if t[i] == "%" and (t[i + 1] == "d" or t[i + 1] == "s"):
			r += t[i + 1]
			i += 1
		i += 1
	return r
func _ready() -> void:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", "hero_girl")
	cf.save(sp)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://lang.cfg"))
	# 1) 표 검사: 키가 영어 표에 있고 %d/%s 가 같음
	var en: Dictionary = preload("res://lang_en.gd").EN
	for code in ["ja", "zh"]:
		var tab: Dictionary = (preload("res://lang_ja.gd").JA if code == "ja" else preload("res://lang_zh.gd").ZH)
		var bad := 0
		for k in tab:
			if not en.has(k) or marks(k) != marks(tab[k]):
				bad += 1
				print("  bad key ", code, ": ", k)
		check(bad == 0 and tab.size() > 0, code + " table keys match Korean source and %d/%s")
	# 2) 일본어로 켜기
	set_code("ja")
	var m = await load_scene("res://home.tscn")
	check(TranslationServer.get_locale() == "ja", "locale ja")
	check(m.tr("설정") == "設定", "translated text in Japanese")
	check(m.tr("흥부") == "Heungbu", "untranslated text falls back to English")
	check(m.tr("엽전 %d냥") % 5 == "銭 5文", "format string works")
	var fb: Array = m.font.fallbacks
	check(fb.size() >= 3 and fb[0].has_char("図".unicode_at(0)) and fb[0].has_char("あ".unicode_at(0)), "Japanese font first, has kana and kanji")
	check(fb[1].has_char("图".unicode_at(0)), "Chinese font second")
	check(m.font.has_char("한".unicode_at(0)) and m.font.has_char("あ".unicode_at(0)), "game font draws both Korean and kana")
	check(m.lang_label("ja").contains("翻訳中") == (m.lang_coverage("ja") < m.LANG_READY), "work-in-progress mark on language name")
	# 언어 고르기 창: 네 언어
	m.open_lang_choice()
	await get_tree().process_frame
	check(m.asking and m.options_box.get_child_count() == 4, "language choice shows four options")
	check((m.options_box.get_child(2) as Button).text.begins_with("日本語") and (m.options_box.get_child(3) as Button).text.begins_with("中文"), "options name Japanese and Chinese")
	m.queue_free()
	await get_tree().process_frame
	# 3) 중국어로 켜기 (흥부네 마을)
	set_code("zh")
	TranslationServer.set_locale("zh")
	m = await load_scene("res://main.tscn")
	check(m.tr("설정") == "设置", "translated text in Chinese")
	check(m.tr("놀부") == "Nolbu", "Chinese untranslated falls back to English")
	fb = m.font.fallbacks
	check(fb[0].has_char("图".unicode_at(0)) and fb[0].has_char("钱".unicode_at(0)), "Chinese font first in Chinese")
	check(m.ENDINGS.size() > 0, "ending table built")
	m.queue_free()
	await get_tree().process_frame
	# 4) 기기 언어로 처음 고르기: 번역이 덜 됐으면 영어
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://lang.cfg"))
	m = await load_scene("res://home.tscn")
	check(m.pick_lang("ko") == "ko", "Korean device -> Korean")
	check(m.pick_lang("fr") == "en", "other device -> English")
	check(m.pick_lang("ja") == ("ja" if m.lang_coverage("ja") >= m.LANG_READY else "en"), "Japanese device waits until translated")
	check(m.pick_lang("zh") == ("zh" if m.lang_coverage("zh") >= m.LANG_READY else "en"), "Chinese device waits until translated")
	print("ja coverage %.1f%%, zh coverage %.1f%%" % [m.lang_coverage("ja") * 100.0, m.lang_coverage("zh") * 100.0])
	m.queue_free()
	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit()
