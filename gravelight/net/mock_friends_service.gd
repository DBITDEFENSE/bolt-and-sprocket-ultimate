class_name MockFriendsService
extends Node
## FriendsService's test backend (UPDATE 30, T-398): the same request(fn, args, cb) as SupabaseFriendsBackend,
## answered by a MockFriendsBackend (the SQL's rules in memory). Two modes, as MockLobbyService:
##   in-memory (port 0)  one shared table in this process, beside MockLobbyService's lobby table (unit tests)
##   relay (port > 0)    the table inside a MockSignalServer on 127.0.0.1:<port> (the smoke; two game instances on
##                       one PC started with --mock-online-serve=<port> and --mock-online=<port>)
## Nothing here ever leaves the machine.

static var shared: MockFriendsBackend = null

var port: int = 0
var _ws: WebSocketPeer = null
var _rid: int = 0
var _pending: Dictionary = {}   # rid -> Callable
var _queue: Array[String] = []


func _init(relay_port: int = 0) -> void:
	port = relay_port


static func table() -> MockFriendsBackend:
	if shared == null or shared.lobbies != MockLobbyService.table():
		shared = MockFriendsBackend.new(MockLobbyService.table())
	return shared


## A fresh table (tests).
static func reset() -> MockFriendsBackend:
	shared = null
	return table()


func request(fn: String, args: Dictionary, cb: Callable) -> void:
	if port <= 0:
		var r: Dictionary = table().call_fn(fn, args.duplicate(true), MockLobbyService.now())
		(func() -> void: cb.call(bool(r["ok"]), r["result"], str(r["error"]))).call_deferred()
		return
	_rid += 1
	_pending[_rid] = cb
	var text: String = JSON.stringify({"op": "friends", "rid": _rid, "fn": fn, "args": args})
	if _ws == null:
		_ws = WebSocketPeer.new()
		_ws.connect_to_url("ws://127.0.0.1:%d/" % port)
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(text)
	else:
		_queue.append(text)


func _process(_delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var st: WebSocketPeer.State = _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		for q: String in _queue:
			_ws.send_text(q)
		_queue.clear()
		while _ws.get_available_packet_count() > 0:
			var v: Variant = NetSignaling.parse_json(_ws.get_packet().get_string_from_utf8())
			if v is Dictionary and str((v as Dictionary).get("op", "")) == "friends_reply":
				var d: Dictionary = v
				var rid: int = int(d.get("rid", 0))
				var cb: Callable = _pending.get(rid, Callable())
				_pending.erase(rid)
				if cb.is_valid():
					cb.call(bool(d.get("ok", false)), d.get("result"), str(d.get("error", "")))
	elif st == WebSocketPeer.STATE_CLOSED:
		_ws = null
		for rid: Variant in _pending.keys():
			(_pending[rid] as Callable).call(false, null, "network")
		_pending.clear()
		_queue.clear()
