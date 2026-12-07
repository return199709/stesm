extends Node
## Strings for the two prototype languages, registered with TranslationServer so
## tr("KEY") and Control text keys translate everywhere. The doc plans 繁中, 簡中,
## English and 日本語; add a column here to add a language.
##
## After adding or changing Chinese text, rerun tools/build_fonts.py so the
## bundled font subset contains the new glyphs.

const LOCALES := ["zh_TW", "en"]
const SAVE_PATH := "user://settings.cfg"

const STRINGS := {
	"GAME_TITLE": ["燈塔守夜人", "Lighthouse Night Watch"],
	"GAME_SUBTITLE": ["轉動光束，撐過五個夜晚", "Turn the beam. Survive five nights."],
	"PROTOTYPE_TAG": ["原型 v0.1 · 第一階段", "Prototype v0.1 · Phase 1"],
	"MENU_START": ["開始守夜", "Begin the watch"],
	"MENU_LANGUAGE": ["語言：繁體中文", "Language: English"],
	"MENU_QUIT": ["離開", "Quit"],
	"CONTROLS_HINT": ["滑鼠轉向 · 按住左鍵聚焦 · Esc 暫停", "Mouse to aim · Hold left click to focus · Esc to pause"],

	"NIGHT_TIMER": ["第 {n} 夜 · {t}", "Night {n} · {t}"],
	"NIGHT_BANNER": ["第 {n} 夜", "Night {n}"],
	"NIGHT_BANNER_SUB": ["撐到黎明", "Hold until dawn"],
	"NIGHT_END_TITLE": ["第 {n} 夜結束", "Night {n} survived"],
	"SUMMARY_KILLS": ["擊殺 {v}", "Kills {v}"],
	"SUMMARY_SHARDS": ["光屑 {v}", "Light shards {v}"],
	"SUMMARY_HEAL": ["生命 +{v}", "Health +{v}"],
	"TIMER_DONE": ["天快亮了：清掉剩下的", "Dawn is near: clear the rest"],
	"LEVEL_SHORT": ["Lv {v}", "Lv {v}"],

	"LEVEL_UP_TITLE": ["升級！選一張卡", "Level up! Choose a card"],
	"LEVEL_UP_TUTORIAL": ["選一張，整局都有效", "Pick one: it lasts the whole run"],
	"REROLL": ["重抽（剩 {v} 次）[R]", "Reroll ({v} left) [R]"],
	"REROLL_NONE": ["沒有重抽次數了", "No rerolls left"],
	"PICK_KEYS": ["點擊卡片或按 1 / 2 / 3", "Click a card or press 1 / 2 / 3"],
	"STACK": ["{a} / {b}", "{a} / {b}"],
	"RARITY_COMMON": ["普通", "Common"],
	"RARITY_RARE": ["稀有", "Rare"],
	"RARITY_LEGENDARY": ["傳說", "Legendary"],
	"MAXED_HEAL": ["卡牌全部滿級：生命 +{v}", "Every card maxed: health +{v}"],

	"CARD_WIDE_LENS_NAME": ["寬鏡", "Wide Lens"],
	"CARD_WIDE_LENS_DESC": ["一般光束角度 +5°", "Normal beam angle +5°"],
	"CARD_LONG_FOCUS_NAME": ["長焦", "Long Throw"],
	"CARD_LONG_FOCUS_DESC": ["一般與聚焦光束射程各 +40 px", "Normal and focused beam range +40 px"],
	"CARD_EMBER_CORE_NAME": ["熾芯", "Ember Core"],
	"CARD_EMBER_CORE_DESC": ["光束傷害 +15%", "Beam damage +15%"],
	"CARD_FUEL_SAVER_NAME": ["節油", "Oil Saver"],
	"CARD_FUEL_SAVER_DESC": ["聚焦燃料消耗 −15%", "Focus uses 15% less fuel"],
	"CARD_THICK_WALLS_NAME": ["厚牆", "Thick Walls"],
	"CARD_THICK_WALLS_DESC": ["生命上限 +15，並立即回復 15", "Max health +15, and heal 15 now"],
	"CARD_TWIN_BEAM_NAME": ["雙光", "Twin Beam"],
	"CARD_TWIN_BEAM_DESC": ["反方向多一道一般光束，傷害為 40%，不會聚焦", "A second normal beam points backward at 40% damage. It never focuses."],
	"CARD_HOT_SPOT_NAME": ["熱點", "Hot Spot"],
	"CARD_HOT_SPOT_DESC": ["光束中線左右 3° 內的敵人受傷 ×1.5", "Enemies within 3° of the beam's centre line take ×1.5 damage"],
	"CARD_PRISM_NAME": ["三稜鏡", "Prism"],
	"CARD_PRISM_DESC": ["聚焦時分成 3 道 12° 光束（相隔 25°），每道傷害 70%，燃料消耗不變", "Focusing splits into three 12° beams 25° apart, each at 70% damage. Same fuel use."],

	"HINT_TURN": ["移動滑鼠，轉動光束", "Move the mouse to turn the beam"],
	"HINT_SHARD": ["用光照到光屑，把它收回來", "Shine on light shards to bring them home"],
	"HINT_FOCUS": ["按住左鍵聚焦，燒穿硬殼", "Hold left click to focus and burn through shells"],

	"PAUSE_TITLE": ["暫停", "Paused"],
	"PAUSE_RESUME": ["繼續", "Resume"],
	"PAUSE_ABANDON": ["放棄本局", "Abandon run"],

	"RESULT_WIN": ["黎明已至", "Dawn has come"],
	"RESULT_LOSE": ["燈火熄滅", "The light went out"],
	"RESULT_NIGHTS": ["撐過夜數", "Nights survived"],
	"RESULT_TIME": ["總時間", "Time"],
	"RESULT_KILLS": ["擊殺數", "Kills"],
	"RESULT_LEVEL": ["最終等級", "Final level"],
	"RESULT_CARDS": ["本局選過的卡", "Cards taken"],
	"RESULT_NO_CARDS": ["（沒有選卡）", "(none)"],
	"RESULT_RETRY": ["再守一夜", "Watch again"],
	"RESULT_TO_TITLE": ["回標題", "Title screen"],
}

var settings := ConfigFile.new()


func _ready() -> void:
	for i in LOCALES.size():
		var t := Translation.new()
		t.locale = LOCALES[i]
		for key in STRINGS:
			t.add_message(key, STRINGS[key][i])
		TranslationServer.add_translation(t)
	settings.load(SAVE_PATH)
	var saved: String = settings.get_value("general", "locale", "")
	if saved in LOCALES:
		TranslationServer.set_locale(saved)
	elif OS.get_locale_language() == "zh":
		TranslationServer.set_locale("zh_TW")
	else:
		TranslationServer.set_locale("en")


func is_zh() -> bool:
	return TranslationServer.get_locale().begins_with("zh")


func toggle_language() -> void:
	TranslationServer.set_locale("en" if is_zh() else "zh_TW")
	set_setting("locale", TranslationServer.get_locale())


func get_setting(key: String, default_value: Variant) -> Variant:
	return settings.get_value("general", key, default_value)


func set_setting(key: String, value: Variant) -> void:
	settings.set_value("general", key, value)
	settings.save(SAVE_PATH)


## tr() plus {name} substitution: Loc.f("NIGHT_BANNER", {"n": 3})
func f(key: String, args: Dictionary = {}) -> String:
	return tr(key).format(args)
