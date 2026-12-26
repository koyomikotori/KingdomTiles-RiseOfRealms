class_name BattleRecord
extends RefCounted
## Everything that happened in one battle, for the report screen and (M7) the battle animation.

const ATTACKER := 0
const DEFENDER := 1
const NO_SIDE := -1

## Why the battle ended.
enum EndReason { NO_ARMY, ALL_BROKEN, RETREAT, TIME_LIMIT }

## [attacker, defender]
var sides: Array[BattleSide] = []
## Notable moments, in time order: {"time": float, "type": StringName, "side": int, "unit": int}.
## Types: &"gun_volley", &"arrow_volley", &"charge", &"broken", &"retreat", &"general_fallen",
## &"stratagem" (also has "stratagem": the StratagemData id), &"weather" (side NO_SIDE, also has
## "weather": the new one).
var events: Array[Dictionary] = []
## Taken every BattleSimulator.SNAPSHOT_INTERVAL seconds and at the end:
## {"time": float, "soldiers": [[int...], [int...]], "morale": [[float...], [float...]]}.
## Index i of each inner array matches sides[s].units[i].
var snapshots: Array[Dictionary] = []
var winner: int = DEFENDER
var end_reason: EndReason = EndReason.TIME_LIMIT
## The side that pressed retreat, or NO_SIDE.
var retreated_side: int = NO_SIDE
var duration := 0.0
## Where and in what weather (M21b, BattleField.Terrain / Weather); set before the first step, the
## weather may turn once (M27c): `weather_before` until `weather_since` battle-seconds.
var terrain: int = BattleField.Terrain.PLAIN
var weather: int = BattleField.Weather.SUNNY
var weather_before: int = BattleField.Weather.SUNNY
var weather_since := 0.0
## A siege of a town (GDD §58b, M31b), else {}: "style" (whose walls: a nation id), "capital", "level" (the
## fortress), "sally" (the defenders came out to fight: no wall, a SiegeSimulator otherwise), "color".
var siege := {}


func _init(attacker: BattleSide, defender: BattleSide) -> void:
	sides = [attacker, defender]


func loser() -> int:
	return 1 - winner
