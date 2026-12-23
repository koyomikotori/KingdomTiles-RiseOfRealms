class_name RealmSnapshot
extends RefCounted
## Who owned every town and where every army stood when the player last looked at the realm map
## (M22c, GDD §48c): the map replays what changed since then (RealmMapView.play_since). Not saved.

var owners: Array[StringName] = []
## Realm.Force / NationArmy -> the town it stood in.
var places: Dictionary[RefCounted, int] = {}


func _init(realm: Realm) -> void:
	for town in realm.towns:
		owners.append(town.owner)
	for force in realm.forces:
		places[force] = force.town
	for army in realm.armies:
		places[army] = army.town


## Every army that is somewhere else now -> the towns it passed, both ends included.
func moves(realm: Realm) -> Dictionary[RefCounted, Array]:
	var result: Dictionary[RefCounted, Array] = {}
	for force in realm.forces:
		if places.has(force) and places[force] != force.town:
			result[force] = RealmMap.path(places[force], force.town)
	for army in realm.armies:
		# An army of the horde rode in from outside the map: no road to replay.
		if places.has(army) and places[army] >= 0 and places[army] != army.town:
			result[army] = RealmMap.path(places[army], army.town)
	return result


## Every town that changed hands -> its owner before.
func flips(realm: Realm) -> Dictionary[int, StringName]:
	var result: Dictionary[int, StringName] = {}
	for town in realm.towns:
		if town.id < owners.size() and owners[town.id] != town.owner:
			result[town.id] = owners[town.id]
	return result
