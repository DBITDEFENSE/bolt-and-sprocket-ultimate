class_name SupabaseFriendsBackend
extends Node
## FriendsService's backend over Supabase REST (UPDATE 30, T-398; schema: supabase/migrations/0004_friends.sql).
## Every call is one POST to a SECURITY DEFINER function with the public anon key in `apikey` + `Authorization`;
## the tables themselves cannot be read or written with that key (RLS on, no policies, no grants).
##
## request(fn, args, cb): fn is one of MockFriendsBackend.FUNCTIONS; args are the function's arguments by name without
## the SQL's p_ prefix; cb(ok: bool, result: Variant, error: String). Errors are the short keys of the SQL
## (MockFriendsBackend.ERRORS), "not_applied" when the functions are not there (the migration has not been run on this
## project: PostgREST answers 404 / PGRST202), "network" / "http_<code>" otherwise.
##
## A refusal arrives in one of two ways and both end as the same cb(false, null, key): RAISED (HTTP 400, the key is
## the message) while the call had written nothing, or RETURNED ({"error": key} with HTTP 200) once the call had
## counted a try against a limit. The SQL has to return those: the API runs a call as one transaction, and an
## exception would take the limit's log row back with it (returned_error() below is the one place that reads them).
##
## The secret is only ever in a POST body, never in a URL, and nothing here prints a body.

const TIMEOUT_S: float = 12.0
## fn -> [the SQL function, the argument names it takes].
const RPC: Dictionary = {
	"register": ["friends_register", ["secret", "name", "card"]],
	"beat": ["friends_beat", ["id", "secret", "state", "have"]],
	"request": ["friends_request", ["id", "secret", "code"]],
	"accept": ["friends_accept", ["id", "secret", "code"]],
	"remove": ["friends_remove", ["id", "secret", "code"]],
	"block": ["friends_block", ["id", "secret", "code", "on"]],
	"invite": ["friends_invite", ["id", "secret", "code", "lobby"]],
	"invite_clear": ["friends_invite_clear", ["id", "secret", "code"]],
	"move_arm": ["friends_move_arm", ["id", "secret", "token_hash"]],
	"move_claim": ["friends_move_claim", ["code", "token", "secret"]],
	"forget": ["friends_forget", ["id", "secret"]],
}

var url: String = ""
var anon_key: String = ""
## Every request sent, by function name (never its arguments).
var sent: Array[String] = []


func _init(supabase_url: String = "", key: String = "") -> void:
	url = supabase_url.strip_edges().trim_suffix("/")
	anon_key = key


func is_configured() -> bool:
	return url != "" and anon_key != ""


## The POST body for `fn`: {"p_<name>": value} for each argument the function takes (others are dropped).
static func body_for(fn: String, args: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if not RPC.has(fn):
		return out
	for k: String in (RPC[fn] as Array)[1]:
		out["p_" + k] = args.get(k, null)
	return out


func request(fn: String, args: Dictionary, cb: Callable) -> void:
	if not RPC.has(fn):
		cb.call(false, null, "unknown_fn")
		return
	if not is_configured():
		cb.call(false, null, "not_configured")
		return
	sent.append(fn)
	var http: HTTPRequest = HTTPRequest.new()
	http.timeout = TIMEOUT_S
	add_child(http)
	var headers: PackedStringArray = ["apikey: " + anon_key, "Authorization: Bearer " + anon_key,
		"Content-Type: application/json", "Accept: application/json"]
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray) -> void:
		http.queue_free()
		var text: String = data.get_string_from_utf8()
		if result != HTTPRequest.RESULT_SUCCESS:
			cb.call(false, null, "network")
			return
		if code >= 200 and code < 300:
			var answer: Variant = NetSignaling.parse_json(text) if text.strip_edges() != "" else null
			var refused: String = returned_error(answer)
			if refused != "":
				cb.call(false, null, refused)   # a refusal the SQL returned instead of raising: the same to the game
				return
			cb.call(true, answer, "")
			return
		cb.call(false, null, error_key(code, text)))
	var err: Error = http.request(url + "/rest/v1/rpc/" + str((RPC[fn] as Array)[0]), headers, HTTPClient.METHOD_POST,
		JSON.stringify(body_for(fn, args)))
	if err != OK:
		http.queue_free()
		cb.call(false, null, "network")


## The key of a refusal the SQL RETURNED ({"error": key} in a 200 answer), "" when `answer` is not one. No answer of
## a call that worked has a key named "error". A key this build does not know still refuses ("http_200").
static func returned_error(answer: Variant) -> String:
	if not (answer is Dictionary) or not (answer as Dictionary).has("error"):
		return ""
	var key: String = str((answer as Dictionary)["error"]) if (answer as Dictionary)["error"] is String else ""
	return key if MockFriendsBackend.ERRORS.has(key) else "http_200"


## The short error key from a PostgREST error reply ({"code", "message", ...}).
static func error_key(http_code: int, text: String) -> String:
	var v: Variant = NetSignaling.parse_json(text) if text.strip_edges() != "" else null
	if v is Dictionary:
		var d: Dictionary = v
		if str(d.get("code", "")) == "PGRST202" or str(d.get("code", "")) == "42883":
			return "not_applied"   # no such function: 0004_friends.sql has not been run on this project
		var msg: String = str(d.get("message", ""))
		for key: String in MockFriendsBackend.ERRORS:
			if msg == key or msg.begins_with(key + ":"):
				return key
	if http_code == 404:
		return "not_applied"
	return "http_%d" % http_code
