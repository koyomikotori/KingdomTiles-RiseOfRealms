class_name TerrainData
extends Resource
## Static definition of a terrain type. One .tres per terrain in data/terrains/.

@export var terrain_id: StringName
@export var display_name: String
## Placeholder color until pixel-art tiles exist.
@export var color: Color = Color.MAGENTA
## Relative chance of this terrain appearing on a land-piece cell. 0 = never.
@export var spawn_weight: float = 1.0
## Resources one owned cell of this terrain produces each turn, e.g. {&"food": 1}.
@export var yields: Dictionary[StringName, int] = {}


## The terrain of a saved cell. Steppe (M20b) is gone since M23a: grass now, or farmland under a
## key mark, which would do nothing on grass.
static func saved_id(id: StringName, is_key: bool) -> StringName:
	if id != &"steppe":
		return id
	return &"farmland" if is_key else &"grass"
