class_name Seasons
extends RefCounted
## M20b (GDD §45b): four seasons of TURNS_PER_SEASON turns each, from turn 1 in spring. A season
## makes some terrains come up more in new land pieces (PIECE_SCALE) and changes what farms grow
## (FARM_FOOD).

enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const TURNS_PER_SEASON := 3
const NAMES: Array[String] = ["Xuân", "Hạ", "Thu", "Đông"]
## Spawn weight multipliers of land-piece terrains, by season.
const PIECE_SCALE: Array[Dictionary] = [{&"farmland": 2.0}, {&"hill": 2.0, &"steppe": 2.0}, {}, {&"forest": 2.0}]
## What farms make of their food, by season (harvest in autumn, little in winter).
const FARM_FOOD: Array[float] = [1.0, 1.0, 1.25, 0.75]
const FARM_ID: StringName = &"farm"
const DESCRIPTIONS: Array[String] = [
	"Mùa xuân: mảnh đất mới có nhiều ruộng hơn.",
	"Mùa hạ: mảnh đất mới có nhiều đồi đá và thảo nguyên hơn.",
	"Mùa thu: mùa gặt, nông trại +25% lương thực.",
	"Mùa đông: mảnh đất mới có nhiều rừng hơn, nông trại −25% lương thực.",
]


static func of(turn: int) -> int:
	return (maxi(turn, 1) - 1) / TURNS_PER_SEASON % NAMES.size()


## Turns left in the season of `turn`, `turn` included.
static func turns_left(turn: int) -> int:
	return TURNS_PER_SEASON - (maxi(turn, 1) - 1) % TURNS_PER_SEASON


## `amounts` of a building's production with the season's farm share applied (rounded).
static func apply(season: int, building_id: StringName, amounts: Dictionary[StringName, int]) -> void:
	if season < 0 or building_id != FARM_ID or not amounts.has(&"food"):
		return
	amounts[&"food"] = roundi(amounts[&"food"] * FARM_FOOD[season])
