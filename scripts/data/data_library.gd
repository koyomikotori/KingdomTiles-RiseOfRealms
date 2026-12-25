class_name DataLibrary
extends RefCounted
## Loads every .tres in a folder into a dictionary keyed by one of its properties.
## Adding content means adding a .tres file; no code changes needed.

## The sorted file names of each folder read so far: a new kingdom loads a dozen folders, and listing
## them on the disk was most of its cost. The files themselves stay in Godot's own cache.
static var _names: Dictionary[String, Array] = {}


static func load_folder(folder: String, id_property: StringName) -> Dictionary:
	var result := {}
	if not _names.has(folder):
		var file_names := Array(ResourceLoader.list_directory(folder))
		file_names.sort()
		_names[folder] = file_names
	for file_name: String in _names[folder]:
		if not file_name.ends_with(".tres"):
			continue
		var resource := load(folder + file_name)
		var id: Variant = resource.get(id_property) if resource != null else null
		if id == null or str(id).is_empty():
			push_error("%s%s has no '%s'" % [folder, file_name, id_property])
			continue
		if result.has(id):
			push_error("Duplicate %s '%s' in %s%s" % [id_property, id, folder, file_name])
			continue
		result[id] = resource
	return result
