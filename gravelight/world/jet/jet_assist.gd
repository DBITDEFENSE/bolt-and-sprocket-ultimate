class_name JetAssist
extends RefCounted
## UPDATE 27 (T-360 contract; T-363 owns and grows this file): the Ho 229's three assist levels.
##   easy      the new default: point and it flies there, cannot stall, will not hit the ground, manages the throttle
##   assisted  UPDATE 23's instructor (mouse-aim) as it was
##   direct    UPDATE 23's direct mode
## The level is the setting `jet_assist_level`; a flight may carry its own (JetFlight.assist_level: the cockpit key,
## the flight school, tests). Every section keeps its per-level numbers in its own table as either a plain value (the
## same on every level) or a dictionary {"easy": .., "assisted": .., "direct": ..} and reads them with pick().

const LEVELS: Array[StringName] = [&"easy", &"assisted", &"direct"]
const DEFAULT: StringName = &"easy"


## The level the settings ask for.
static func setting() -> StringName:
	var v: StringName = StringName(str(GLSettings.values.get("jet_assist_level", String(DEFAULT))))
	return v if LEVELS.has(v) else DEFAULT


## The level of this flight (its own if it carries one, else the setting). `flight` may be null.
static func of(flight: Object) -> StringName:
	if flight != null and is_instance_valid(flight):
		var l: Variant = flight.get(&"assist_level")
		if (l is StringName or l is String) and LEVELS.has(StringName(l)):
			return StringName(l)
	return setting()


## A per-level number: `v` is a plain value or {"easy": .., "assisted": .., "direct": ..}; a level the dictionary
## lacks gives `default`.
static func pick(flight: Object, v: Variant, default: Variant = null) -> Variant:
	if v is Dictionary:
		var d: Dictionary = v
		var lv: String = String(of(flight))
		if d.has(lv):
			return d[lv]
		return default
	return default if v == null else v


## Shorthand: table[key] picked for the flight's level.
static func f(flight: Object, table: Dictionary, key: String, default: Variant = null) -> Variant:
	return pick(flight, table.get(key, null), default)
