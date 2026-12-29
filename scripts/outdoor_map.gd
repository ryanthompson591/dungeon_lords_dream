class_name OutdoorMap
extends DungeonLayout
## A place to fight under the sky, drawn as text by burning_map.gd and raid_map.gd. It uses the same rules as a dungeon,
## so monsters find their way through it in the same way. outdoor_view.gd draws it.

var area := Rect2i() # All the tiles that were drawn.
var trees: Array[Vector2i] = []


## Whether trees may grow on a tile outside the map.
func is_wooded(_tile: Vector2i) -> bool:
	return true


## Whether the ground is trodden bare there. Elsewhere it is grass.
func is_road(tile: Vector2i) -> bool:
	return is_floor(tile)
