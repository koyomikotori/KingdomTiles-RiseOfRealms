class_name UiFormat
extends RefCounted
## Shared text formatting for the UI.


## Whole up to 9999, then shortened (never rounded up): 12737 -> "12,7k", 127370 -> "127k",
## 1273700 -> "1,2tr". The top bar uses it so big stocks keep their room (M30h).
static func short(amount: int) -> String:
	var size := absi(amount)
	if size < 10000:
		return str(amount)
	var minus := "-" if amount < 0 else ""
	if size < 100000:
		return minus + "%d,%dk" % [size / 1000, size % 1000 / 100]
	if size < 1000000:
		return minus + "%dk" % (size / 1000)
	return minus + "%d,%dtr" % [size / 1000000, size % 1000000 / 100000]


## short() with a plus sign for what is not negative.
static func short_signed(amount: int) -> String:
	return ("+" if amount >= 0 else "") + short(amount)


## "+2 Lương thực, -1 Gỗ" in `types` order, big numbers shortened; zero amounts are skipped.
static func amounts(values: Dictionary[StringName, int], types: Array[ResourceTypeData], signed: bool = false) -> String:
	var parts: Array[String] = []
	for type in types:
		var amount: int = values.get(type.resource_id, 0)
		if amount != 0:
			parts.append("%s %s" % [short_signed(amount) if signed else short(amount), type.display_name])
	return ", ".join(parts)
