extends RefCounted
## Delta at record granularity. Every transmitted pose is independently
## decodable, so a dropped datagram cannot invalidate later positions.
const REFRESH := 8
const PAYLOAD := 1180
const RECORD := 19
const LIMIT := (PAYLOAD - 5) / RECORD
const WORLD_MAX := 1048576
var _history: Dictionary = {}
var seq := 0


static func pack_world(world: Dictionary, joined := false) -> Dictionary:
	var raw := var_to_bytes(world)
	if raw.size() < 640 or raw.size() > WORLD_MAX:
		return world
	var zipped := raw.compress(FileAccess.COMPRESSION_FASTLZ)
	# Both districts share the state packet. Try denser compression only
	# when the fast path would exceed the datagram budget. Old maps keep
	# their wire format. Each packet remains independently decodable.
	if joined and zipped.size() + 80 > PAYLOAD:
		var compact := raw.compress(FileAccess.COMPRESSION_ZSTD)
		if not compact.is_empty() and compact.size() + 80 < mini(raw.size(), zipped.size()):
			return {"packed":compact, "length":raw.size(), "z":true}
	if zipped.is_empty() or zipped.size() + 80 >= raw.size():
		return world
	return {"packed":zipped, "length":raw.size()}


static func unpack_world(envelope: Dictionary) -> Dictionary:
	if not envelope.has("packed"):
		return envelope
	if typeof(envelope.packed) != TYPE_PACKED_BYTE_ARRAY or typeof(envelope.get("length")) != TYPE_INT:
		return {}
	var n: int = envelope.length
	var packed: PackedByteArray = envelope.packed
	if n <= 0 or n > WORLD_MAX or packed.is_empty() or packed.size() >= n:
		return {}
	var raw := packed.decompress(n, FileAccess.COMPRESSION_ZSTD if envelope.get("z",false) else FileAccess.COMPRESSION_FASTLZ)
	if raw.size() != n:
		return {}
	var value: Variant = bytes_to_var(raw)
	return value if value is Dictionary else {}


static func interval(offset: Vector3, forward: Vector3) -> int:
	var d2 := offset.length_squared()
	if d2 < 12.0 * 12.0:
		return 1
	# Conservative view cone in the ground plane. No additional physics queries.
	var dot := forward.x * offset.x + forward.z * offset.z
	var visible := dot > 0 and dot * dot > 0.16 * offset.length_squared()
	if visible and d2 < 32.0 * 32.0:
		return 1
	return 2 if visible or d2 < 32.0 * 32.0 else 3


func forget(id: int) -> void:
	for cache: Dictionary in _history.values():
		cache.erase(id)


func begin(peers: PackedInt32Array) -> void:
	seq += 1
	for key: int in _history.keys():
		if not peers.has(key):
			_history.erase(key)


func select_for(peer: int, at: Vector3, forward: Vector3, rows: Array, stamp: int) -> Array[PackedByteArray]:
	var cache: Dictionary = _history.get_or_add(peer, {})
	var messages: Array[PackedByteArray] = []
	var packet := PackedByteArray()
	for row: Array in rows:
		var id: int = row[0]
		var bytes: PackedByteArray = row[2]
		var prev: Array = cache.get(id, [])
		if not prev.is_empty():
			var age: int = seq - prev[0]
			if age < REFRESH:
				# Hurt, held, burning and all AI state changes bypass relevance throttling.
				if prev[2] == row[3]:
					var cadence := interval(row[1] - at, forward)
					if age < cadence:
						continue
					# Send a second stationary sample to stop extrapolation.
					if bytes == prev[1] and prev[3]:
						continue
		var stopped: bool = not prev.is_empty() and bytes == prev[1]
		cache[id] = [seq, bytes, row[3], stopped]
		if packet.is_empty():
			packet.resize(5)
			packet.encode_u32(0, stamp)
		packet.append_array(bytes)
		packet[4] += 1
		if packet[4] == LIMIT:
			messages.append(packet)
			packet = PackedByteArray()
	if not packet.is_empty():
		messages.append(packet)
	return messages
