class_name Hud
extends CanvasLayer
## Hitpoint and experience bars, shield, potions, money, mana, skills, the "press E" prompt and short messages, used in the crawl and in town.

const BAR := Vector2(380, 28)
const SLOT := 52.0 # Skill pictures.
const ALLY_BAR := Vector2(170, 10)
const BOSS_BAR := Vector2(560, 16)

var _bar: Control
var _hp := 0
var _hp_max := 0
var _guard := 0
var _boss := ""
var _boss_hp := 0
var _boss_hp_max := 1
var _skills: Control
var _hero: Hero
var _allies: Control
var _company: Company
var _points := Ui.label("", 22, Ui.GOLD)
var _corner := VBoxContainer.new() # What he carries, and more about it, at the top right.
var _carrying := Ui.label("", 26, Ui.GOLD)
var _purse := Purse.new()
var _tally := Ui.label("", 26, Ui.GOLD)
var _loot := LootBar.new()
var _prompt := Ui.label("", 26)
var _banner := Ui.label("", 34, Ui.GOLD, true)
var _message := Ui.label("", 30, Ui.PARCHMENT, true)
var _said_at := -1 # The frame when the last message came.
var _message_tween: Tween


func _ready() -> void:
	_bar = Control.new()
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_allies = Control.new()
	_allies.draw.connect(_draw_allies)
	_allies.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_allies)
	_skills = Control.new()
	_skills.draw.connect(_draw_skills)
	add_child(_skills)
	_skills.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.pin(_points, Control.PRESET_BOTTOM_LEFT, 20))
	Game.skills_changed.connect(_show_points)
	_show_points()
	_corner.visible = false
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	top.add_child(_carrying)
	top.add_child(_purse)
	_corner.add_child(top)
	_tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_corner.add_child(_tally)
	_corner.add_child(_loot)
	add_child(Ui.pin(_corner, Control.PRESET_TOP_RIGHT, 20))
	add_child(Ui.pin(_prompt, Control.PRESET_CENTER_BOTTOM, 70))
	add_child(Ui.pin(_message, Control.PRESET_CENTER_BOTTOM, 116))
	add_child(Ui.pin(_banner, Control.PRESET_CENTER_TOP, 128))


func set_hero(now: int, most: int, guard: int) -> void:
	_hp = now
	_hp_max = most
	_guard = guard
	_bar.queue_redraw()
	_show_points()


## Shows the mana bar and what he has learned, in the bottom left corner.
func show_skills_of(hero: Hero) -> void:
	_hero = hero
	hero.mana_changed.connect(_skills.queue_redraw)
	Game.skills_changed.connect(_skills.queue_redraw)
	_points.position.y -= SLOT + 74


## Shows who came along and how they are, in the top left corner.
func show_company(company: Company) -> void:
	_company = company
	company.changed.connect(_allies.queue_redraw)
	_allies.queue_redraw()


func _process(_delta: float) -> void:
	if is_instance_valid(_hero) and _hero.whirl_wait() > 0.0:
		_skills.queue_redraw()


func _show_points() -> void:
	var n := Game.skill_points()
	_points.text = "" if not Skills.can_learn_any(Game.level, Game.skills) else "%d skill point%s to spend  (%s)" % [n, "" if n == 1 else "s", Ui.key("skills")]


## An empty name hides the boss's bar.
func set_boss(boss_name: String, now: int, most: int) -> void:
	if boss_name == _boss and now == _boss_hp:
		return
	_boss = boss_name
	_boss_hp = now
	_boss_hp_max = most
	_bar.queue_redraw()


## Shows money in the top right corner, with a word before it and more lines under it.
func show_money(amount: int, before: String, under: String) -> void:
	_corner.visible = true
	_carrying.text = before
	_carrying.visible = before != ""
	_purse.amount = amount
	_tally.text = under


## Shows how much danger he has overcome since he last opened a chest, which decides what the next one holds.
func show_loot(danger: int) -> void:
	_loot.visible = true
	_loot.danger = danger


func hide_money() -> void:
	_corner.visible = false


func set_prompt(text: String) -> void:
	_prompt.text = text


## Stays near the top until it is changed.
func set_banner(text: String) -> void:
	_banner.text = text


## Adds a line to what was said in this same moment, if anything was.
func say_also(text: String, seconds := 3.5) -> void:
	say(_message.text + "\n" + text if _said_at == Engine.get_process_frames() else text, seconds)


func say(text: String, seconds := 3.5) -> void:
	_said_at = Engine.get_process_frames()
	if _message_tween:
		_message_tween.kill()
	_message.text = text
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.8)


## Everything is drawn around the top middle of the screen.
func _draw_bar() -> void:
	if _hp_max == 0:
		return
	var font := _message.get_theme_default_font()
	var bar := Rect2(-BAR.x / 2, 16, BAR.x, BAR.y)
	_bar.draw_rect(bar.grow(4), Ui.INK)
	_bar.draw_rect(bar, Color("4a2430"))
	_bar.draw_rect(Rect2(bar.position, Vector2(BAR.x * _hp / _hp_max, BAR.y)), Color("c93a40"))
	_bar.draw_string_outline(font, bar.position + Vector2(0, 21), "%d / %d" % [_hp, _hp_max], HORIZONTAL_ALIGNMENT_CENTER, BAR.x, 21, 6, Ui.INK)
	_bar.draw_string(font, bar.position + Vector2(0, 21), "%d / %d" % [_hp, _hp_max], HORIZONTAL_ALIGNMENT_CENTER, BAR.x, 21, Ui.PARCHMENT)
	var xp := Rect2(-BAR.x / 2, 16 + BAR.y + 8, BAR.x, 8)
	_bar.draw_rect(xp.grow(3), Ui.INK)
	_bar.draw_rect(Rect2(xp.position, Vector2(BAR.x * Game.xp / Game.xp_needed(), 8)), Ui.GOLD)
	var name_ := "Level %d" % Game.level
	_bar.draw_string_outline(font, Vector2(-BAR.x / 2 - 122, 42), name_, HORIZONTAL_ALIGNMENT_RIGHT, 108, 24, 6, Ui.INK)
	_bar.draw_string(font, Vector2(-BAR.x / 2 - 122, 42), name_, HORIZONTAL_ALIGNMENT_RIGHT, 108, 24, Ui.PARCHMENT)
	if _boss != "":
		_draw_boss()
	for i in _guard:
		var spot := Vector2(BAR.x / 2 + 32 + i * 36, 30)
		_shield(spot, 17.0, Ui.INK)
		_shield(spot, 13.0, Color("7db8f0"))
	var at := Vector2(BAR.x / 2 + 34 + _guard * 36, 34)
	for id: String in Potions.ALL:
		var count := Game.potion_count(id)
		if count == 0:
			continue
		_bar.draw_rect(Rect2(at + Vector2(-5, -17), Vector2(10, 12)), Ui.INK)
		_bar.draw_circle(at, 12, Ui.INK)
		_bar.draw_circle(at, 9, Potions.ALL[id].color)
		_bar.draw_string_outline(font, at + Vector2(15, 8), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Ui.INK)
		_bar.draw_string(font, at + Vector2(15, 8), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ui.PARCHMENT)
		at.x += 48


func _draw_boss() -> void:
	var bar := Rect2(-BOSS_BAR.x / 2, 100, BOSS_BAR.x, BOSS_BAR.y)
	_bar.draw_rect(bar.grow(4), Ui.INK)
	_bar.draw_rect(bar, Color("2b2140"))
	_bar.draw_rect(Rect2(bar.position, Vector2(bar.size.x * maxi(_boss_hp, 0) / _boss_hp_max, bar.size.y)), Color("8d46c9"))
	var at := bar.position + Vector2(0, -10)
	_bar.draw_string_outline(Ui.TITLE_FONT, at, _boss, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 24, 6, Ui.INK)
	_bar.draw_string(Ui.TITLE_FONT, at, _boss, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 24, Ui.PARCHMENT)


func _draw_allies() -> void:
	if not is_instance_valid(_company):
		return
	var font := _message.get_theme_default_font()
	var at := Vector2(24, 34)
	for a in _company.allies:
		var words := "%s  %d%s" % [Adventurers.ALL[a.id].name, Allies.level(a.id), "  (down)" if a.is_down() else ""]
		_allies.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Ui.INK)
		_allies.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("9a92ac") if a.is_down() else Ui.PARCHMENT)
		var bar := Rect2(at + Vector2(0, 8), ALLY_BAR)
		_allies.draw_rect(bar.grow(3), Ui.INK)
		_allies.draw_rect(bar, Color("33402f"))
		_allies.draw_rect(Rect2(bar.position, Vector2(ALLY_BAR.x * a.hitpoints / a.max_hitpoints, ALLY_BAR.y)), Color("6fbf5a"))
		at.y += 50


## Drawn up from the bottom left corner of the screen. Spells he can't afford are grey.
func _draw_skills() -> void:
	if not is_instance_valid(_hero):
		return
	var font := _message.get_theme_default_font()
	var known := Skills.ALL.keys().filter(func(id: String): return id != "roll" and Game.skill(id) > 0)
	var at := Vector2(20, -SLOT - 40)
	for id: String in known:
		var spell := Skills.is_spell(id)
		var box := Rect2(at, Vector2(SLOT, SLOT))
		SkillIcon.picture(_skills, id, box, not spell or _hero.mana() >= Skills.ALL[id].mana)
		if id == "whirl" and _hero.whirl_wait() > 0.0:
			_skills.draw_rect(Rect2(at, Vector2(SLOT, SLOT * _hero.whirl_wait())), Color(0.05, 0.04, 0.1, 0.75))
		if spell and id == _hero.chosen_spell and not Input.get_connected_joypads().is_empty():
			_skills.draw_rect(box.grow(2), Ui.GOLD, false, 3.0)
		var key := {"block": "RMB"}.get(id, Skills.key_name(id)) as String
		_skills.draw_string_outline(font, at + Vector2(0, SLOT + 22), key, HORIZONTAL_ALIGNMENT_CENTER, SLOT, 20, 6, Ui.INK)
		_skills.draw_string(font, at + Vector2(0, SLOT + 22), key, HORIZONTAL_ALIGNMENT_CENTER, SLOT, 20, Ui.PARCHMENT)
		at.x += SLOT + 10
	if known.any(Skills.is_spell):
		var most := Game.max_mana()
		var bar := Rect2(20, -SLOT - 72, 3.5 * SLOT + 30, 18)
		_skills.draw_rect(bar.grow(3), Ui.INK)
		_skills.draw_rect(bar, Color("23284a"))
		_skills.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _hero.mana() / most, bar.size.y)), Color("4f7fe8"))
		var words := "%d / %d" % [_hero.mana(), most]
		_skills.draw_string_outline(font, bar.position + Vector2(0, 15), words, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 17, 5, Ui.INK)
		_skills.draw_string(font, bar.position + Vector2(0, 15), words, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 17, Ui.PARCHMENT)


func _shield(at: Vector2, size: float, color: Color) -> void:
	_bar.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.85, -0.9) * size, at + Vector2(0.85, -0.9) * size, at + Vector2(0.8, 0.2) * size, at + Vector2(0, size), at + Vector2(-0.8, 0.2) * size]), color)
