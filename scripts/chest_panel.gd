class_name ChestPanel
extends StashPanel
## A chest in the dungeon. Everything stops while the hero looks inside.

var _take: Button


func _init() -> void:
	super("The chest", Stash.new(9))


func _ready() -> void:
	super()
	_take = _button("TakeAll", "Take all", take_all, 230)
	_take.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(_take)
	_body.move_child(_take, 1)
	_purse.visible = false


func look_in(stash: Stash) -> void:
	other.show_stash(stash)
	get_tree().paused = true
	open()


func _first_focus() -> void:
	_take.grab_focus()
	for s in other.slots:
		if not s.item().is_empty():
			_describe(s)
			break


func close() -> void:
	if visible:
		get_tree().paused = false
	super()


## Closes the chest if everything fitted.
func take_all() -> void:
	var why := ""
	for i in other.stash.slots.size():
		if not other.stash.slots[i].is_empty():
			var problem := _send(other, i, 9999)
			why = problem if problem != "" else why
	if other.stash.is_empty():
		Sfx.play("equip")
		close()
	else:
		_done(why, other.slots[0])


## What he takes counts as found on this trip, and is worn at once if he has nothing better there.
func _send(from: StashGrid, i: int, n: int) -> String:
	if from != other:
		var id: String = from.stash.slots[i].id
		var had := Game.pack.count(id)
		var why := super(from, i, n)
		_put_back(id, had - Game.pack.count(id))
		return why
	var it := from.stash.slots[i]
	for each in mini(n, it.n):
		if not Game.gain_item(it.id, it.plus):
			return "That is too heavy to carry with the rest." if Game.pack.can_bear(it.id) == 0 else "Your pack is full."
		from.stash.take(i, 1)
	return ""


func _move(from: StashGrid, i: int, to: StashGrid, j: int) -> String:
	if from == to:
		return super(from, i, to, j)
	var counts := {}
	for it: Dictionary in [from.stash.slots[i], to.stash.slots[j]]:
		if not it.is_empty():
			counts[it.id] = Game.pack.count(it.id)
	var why := super(from, i, to, j)
	for id: String in counts:
		var more: int = Game.pack.count(id) - counts[id]
		for each in more:
			Game.found_this_run.append(id)
		_put_back(id, -more)
	return why


func _put_back(id: String, n: int) -> void:
	for each in n:
		Game.found_this_run.erase(id)
