class_name Stash
extends RefCounted
## Slots that hold items: the hero's pack, the treasury, a chest, the altar or the store's shelves.
## A slot is {} when empty, or a stack: {"id": item, "n": how many, "plus": times upgraded}.

var slots: Array[Dictionary] = []
var piles := false # Any number of the same thing share one slot, as on the store's shelves.
var most_weight := Callable() # Returns the most it can bear. Without one, weight doesn't matter.


func _init(size: int, in_piles := false) -> void:
	piles = in_piles
	for i in size:
		slots.append({})


static func stack(id: String, n := 1, plus := 0) -> Dictionary:
	return {"id": id, "n": n, "plus": plus}


static func weight_of(it: Dictionary) -> int:
	return 0 if it.is_empty() else int(Items.info(it.id).weight) * it.n


static func same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.id == b.id and a.plus == b.plus


func weight() -> int:
	return slots.reduce(func(sum: int, it: Dictionary): return sum + weight_of(it), 0)


func most_in_slot(id: String) -> int:
	return 9999 if piles else Items.most_in_slot(id)


func is_empty() -> bool:
	return slots.all(func(it: Dictionary): return it.is_empty())


func count(id: String) -> int:
	return slots.reduce(func(sum: int, it: Dictionary): return sum + (it.n if it.get("id", "") == id else 0), 0)


## The first slot with this item, or -1.
func find(id: String) -> int:
	return slots.find_custom(func(it: Dictionary): return it.get("id", "") == id)


## How many more of an item it can bear, as far as weight goes.
func can_bear(id: String) -> int:
	if not most_weight.is_valid():
		return 9999
	return maxi(int(most_weight.call()) - weight(), 0) / maxi(int(Items.info(id).weight), 1)


## Whether it can bear this instead of that. It may always become lighter.
func can_swap(gets: Dictionary, gives: Dictionary) -> bool:
	var change := weight_of(gets) - weight_of(gives)
	return change <= 0 or not most_weight.is_valid() or weight() + change <= int(most_weight.call())


## Puts away as many as fit, on like stacks first. Returns how many did.
func add(id: String, n := 1, plus := 0) -> int:
	var left := mini(n, can_bear(id))
	var put := 0
	var new := stack(id, 1, plus)
	for wanted_empty: bool in [false, true]:
		for i in slots.size():
			if left == 0:
				return put
			if slots[i].is_empty() != wanted_empty or not wanted_empty and not same(slots[i], new):
				continue
			var fits := mini(left, most_in_slot(id) - (0 if wanted_empty else slots[i].n))
			if fits <= 0:
				continue
			if wanted_empty:
				slots[i] = stack(id, 0, plus)
			slots[i].n += fits
			left -= fits
			put += fits
	return put


## Takes up to this many out of a slot.
func take(i: int, n: int) -> void:
	if not slots[i].is_empty():
		slots[i].n -= n
		if slots[i].n <= 0:
			slots[i] = {}


## Takes one of an item, a plain one if there is one. False if there is none.
func remove(id: String) -> bool:
	var best := -1
	for i in slots.size():
		if slots[i].get("id", "") == id and (best < 0 or slots[i].plus < slots[best].plus):
			best = i
	if best >= 0:
		take(best, 1)
	return best >= 0


## Moves up to n from a slot onto one of another stash (or of this one). Like stacks join, and others trade places.
## Returns how many went across, or -1 if it is too heavy.
func move(i: int, to: Stash, j: int, n: int) -> int:
	var it := slots[i]
	if it.is_empty() or (to == self and i == j):
		return 0
	n = mini(n, it.n)
	var there := to.slots[j]
	if there.is_empty() or same(it, there):
		var fits := mini(n, to.most_in_slot(it.id) - there.get("n", 0))
		if to != self:
			fits = mini(fits, to.can_bear(it.id))
			if fits == 0 and to.can_bear(it.id) == 0:
				return -1
		if fits <= 0:
			return 0
		if there.is_empty():
			to.slots[j] = stack(it.id, 0, it.plus)
		to.slots[j].n += fits
		take(i, fits)
		return fits
	if n < it.n:
		return 0 # Part of a stack can't trade places.
	if to != self and not (to.can_swap(it, there) and can_swap(there, it)):
		return -1
	slots[i] = there
	to.slots[j] = it
	return n


## Moves up to n from a slot to wherever there is room. Returns how many went.
func send(i: int, to: Stash, n: int) -> int:
	var it := slots[i]
	if it.is_empty():
		return 0
	var went := to.add(it.id, mini(n, it.n), it.plus)
	take(i, went)
	return went


func clear() -> void:
	for i in slots.size():
		slots[i] = {}


# --- Saving ------------------------------------------------------------------

## Each filled slot as [slot, item, how many, upgrades].
func to_data() -> Array:
	var out := []
	for i in slots.size():
		if not slots[i].is_empty():
			out.append([i, slots[i].id, slots[i].n, slots[i].plus])
	return out


func fill(data: Array) -> void:
	clear()
	for d: Array in data:
		if int(d[0]) < slots.size() and Items.exists(d[1]):
			var it := stack(d[1], int(d[2]), int(d[3]))
			var pile := slots.find_custom(same.bind(it)) if piles else -1 # Older saves have like things on several shelves.
			if pile >= 0:
				slots[pile].n += it.n
			else:
				slots[int(d[0])] = it
