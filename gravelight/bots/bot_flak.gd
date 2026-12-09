class_name BotFlak
extends RefCounted
## T-394 (UPDATE 29; the owner: "bots can buy these"): the bots' rule for Map 0's flak emplacements (FlakLine). A
## new shop kind beside the others ("flak"): BotEconomy.candidates offers it, BotTasks walks it like every shop
## (BotBrain.shop_stand: a spot on the emplacement's own ground, in sight of its price board; a give-up with its
## reason), the squad's claim keeps two bots off one emplacement. The numbers are flak_line.json "bots"; the
## priority beside the other shops is economy.json priorities.flak.
##
## The rule (wants, pure): a bot buys an unbought emplacement when the airship is here or due (the jet has flown
## and the round is within due_rounds of its next visit), it holds the price on top of bots.reserve, and it has
## bought fewer than per_bot this match. While the ship is in the sky per_bot does not count (guns still for sale
## are bought by whoever can pay) and the errand outranks everything but a revive and the bot's own survival
## (BotBrain._think, as a gun waiting in the Crucible does).
##
## Two things follow from the rest of the game, not from this rule:
## - A bot that can pay for an emplacement it may buy keeps that Scrip back from every other shop (holds_back): in
##   the first run of the smoke two bots with 6,000 each bought a BAR and a magazine on the way and could no longer
##   pay. Once the emplacements in its reach are crewed it shops as before.
## - The airship's own stations (the free flak gun, the two searchlights: TotenvogelStation._seat_bot) each take the
##   nearest squad bot 5 s into a visit, from anywhere on the map, and hold its body at the seat. Round 2 (the
##   lead's call): a bot buys before a station takes it. A station passes over a bot that is on its way to an
##   emplacement or could set out for one now (keeps_from_seat); once the emplacements are all bought, or the bot
##   cannot pay, or it has given the one it could reach up, it is seated as before. A seated bot (Player.carry) is
##   offered no emplacement and drops the errand it had.
## - With the ship in the sky every emplacement is in reach (bots.here_range_m covers the map): the squad's fight is
##   at the airfield then anyway.

const KIND: String = "flak"


static func cfg() -> Dictionary:
	return FlakLine.sec("bots")


## Pure: is the airship due? The jet has flown this match and `round_n` is within `due_rounds` of `next_round`.
static func due(b: Dictionary, flown: bool, round_n: int, next_round: int) -> bool:
	return flown and round_n >= next_round - int(b.get("due_rounds", 2))


## Pure: does a bot holding `scrip` that has bought `mine` emplacements buy one of the `unbought` now?
static func wants(b: Dictionary, here: bool, is_due: bool, scrip: int, price: int, mine: int, unbought: int) -> bool:
	if not bool(b.get("enabled", true)) or unbought <= 0 or not (here or is_due):
		return false
	if scrip < price + int(b.get("reserve", 500)):
		return false
	return here or mine < int(b.get("per_bot", 1))


## Pure: the errand's value. In the sky: value_here (above every shop's 0..1, so it is the Buy errand). Due: the
## shop value the economy gives the kind.
static func value(b: Dictionary, here: bool, shop_value: float) -> float:
	return float(b.get("value_here", 2.0)) if here else shop_value


## Pure: how far (flat, from the bot) an emplacement may be.
static func range_m(b: Dictionary, here: bool) -> float:
	return float(b.get("here_range_m", 160.0)) if here else float(b.get("due_range_m", 90.0))


## {"here": the airship is in the sky, "due": it comes within due_rounds} on this map.
static func ship_state(tree: SceneTree) -> Dictionary:
	var enc: TotenvogelEncounter = TotenvogelEncounter.find(tree)
	if enc == null:
		return {"here": false, "due": false}
	var here: bool = enc.ship != null and is_instance_valid(enc.ship) and not enc.ship.departing and int(enc.ship.phase) < TotenvogelRules.DOWN
	var sch: Dictionary = TotenvogelRules.sec("schedule", enc.cfg)
	var flown: bool = bool(GameState.flags.get(StringName(str(sch.get("need_flag", "ho229_flown"))), false))
	return {"here": here, "due": not here and due(cfg(), flown, RoundManager.current_round, enc.next_round)}


## How many emplacements `pid` bought this match.
static func bought_by(line: FlakLine, pid: int) -> int:
	var n: int = 0
	for g: FlakEmplacement in line.guns:
		if g.bought and g.buyer_id == pid:
			n += 1
	return n


## The errand for this bot ({} none): the nearest unbought emplacement in range that no other bot is on the way to,
## that it has not given up a moment ago and that has a spot to stand on (the shop rule).
static func candidate(brain: BotBrain, scrip: int, shop_value: float, forced: bool = false) -> Dictionary:
	var line: FlakLine = FlakLine.find(brain.get_tree())
	if line == null or line.guns.is_empty():
		return {}
	if brain.player.carry != null:
		return {}   # seated at one of the airship's stations (or carrying something): it goes nowhere
	var st: Dictionary = ship_state(brain.get_tree())
	return offer(brain, line, bool(st["here"]), bool(st["due"]), scrip, shop_value, forced)


## candidate() with the airship's state given (the unit test's door: no encounter needed).
static func offer(brain: BotBrain, line: FlakLine, here: bool, is_due: bool, scrip: int, shop_value: float, forced: bool = false) -> Dictionary:
	var b: Dictionary = cfg()
	var pid: int = brain.player.player_id
	var price: int = FlakLine.price()
	var free: Array[FlakEmplacement] = line.unbought()
	if forced:
		if free.is_empty() or scrip < price:
			return {}
	elif not wants(b, here, is_due, scrip, price, bought_by(line, pid), free.size()):
		return {}
	var me: Vector3 = brain.player.global_position
	var max_d: float = range_m(b, here or forced)
	var best: FlakEmplacement = null
	var best_d: float = INF
	var best_s: Vector3 = Vector3.INF
	for g: FlakEmplacement in free:
		var d: float = Vector2(g.global_position.x - me.x, g.global_position.z - me.z).length()
		if d > max_d or d >= best_d or not brain.squad.can_claim(g, pid) or brain.shop_skipped(g):
			continue
		var s: Vector3 = brain.shop_stand(g)
		if s == Vector3.INF:
			continue
		best = g
		best_d = d
		best_s = s
	if best == null:
		return {}
	return {"node": best, "kind": KIND, "slot": -1, "value": value(b, here, shop_value), "cost": price, "stand": best_s, "urgent": here,
		"label": "crew the %s (%d Scrip)%s" % [str(best.spot.get("label", "flak emplacement")).to_lower(), price, ": the airship is here" if here else ""]}


## The Scrip this bot keeps back from every other shop: an emplacement's price while the rule has it buy one (it
## holds the price on top of the reserve) and an unbought one is in range with a spot to stand on. 0 otherwise.
## (One another bot is walking to still counts, and one it gave up a moment ago: if that errand fails, this bot is
## the next to try, and it comes back to its own.)
static func holds_back(brain: BotBrain, scrip: int) -> int:
	var line: FlakLine = FlakLine.find(brain.get_tree())
	if line == null or line.guns.is_empty() or brain.player.carry != null:
		return 0
	var b: Dictionary = cfg()
	var st: Dictionary = ship_state(brain.get_tree())
	var here: bool = bool(st["here"])
	var pid: int = brain.player.player_id
	var free: Array[FlakEmplacement] = line.unbought()
	if not wants(b, here, bool(st["due"]), scrip, FlakLine.price(), bought_by(line, pid), free.size()):
		return 0
	var me: Vector3 = brain.player.global_position
	var max_d: float = range_m(b, here)
	for g: FlakEmplacement in free:
		if Vector2(g.global_position.x - me.x, g.global_position.z - me.z).length() <= max_d and brain.shop_stand(g) != Vector3.INF:
			return FlakLine.price()
	return 0


## The squad bot's brain (null: not a squad bot of this match).
static func brain_of(p: Player) -> BotBrain:
	if p == null or not p.is_inside_tree():
		return null
	for n: Node in p.get_tree().get_nodes_in_group(&"bot_squad"):
		var sq: BotSquad = n as BotSquad
		if sq == null:
			continue
		for b: BotBrain in sq.brains:
			if b != null and is_instance_valid(b) and b.player == p:
				return b
	return null


## Asked by the airship's stations before they seat a bot (TotenvogelStation._seat_bot; round 2, the lead's call:
## a bot buys before a station takes it): is this bot on its way to an emplacement, or could it set out for one now?
## "Could": an emplacement is still for sale, the bot holds the price above its reserve, and its own errand list
## (the economy's, so the shop rule, the squad's claim, a give-up a moment ago and the bot's shopping option all
## count) has the flak errand as its Buy. The cheap questions come first.
static func keeps_from_seat(p: Player) -> bool:
	var brain: BotBrain = brain_of(p)
	if brain == null or brain.economy == null or brain.squad == null:
		return false
	if str(brain.task.get("kind", "")) == KIND:
		return true
	var line: FlakLine = FlakLine.find(p.get_tree())
	if line == null or line.guns.is_empty() or line.bought_count() >= line.guns.size():
		return false
	if Economy.get_scrip(p.player_id) < FlakLine.price() + int(cfg().get("reserve", 500)):
		return false
	return str((brain.economy.best(brain.squad.time()).get("buy", {}) as Dictionary).get("kind", "")) == KIND


## The airship is in the sky and this bot has an emplacement to buy: the Buy errand goes first (BotBrain._think).
## The cheap questions come first (a ship, a gun for sale, the Scrip): the errand list is asked only then.
static func urgent(brain: BotBrain) -> bool:
	if brain.economy == null or brain.player.is_companion or brain.player.carry != null or not bool(brain.options.get("shopping", true)):
		return false
	var line: FlakLine = FlakLine.find(brain.get_tree())
	if line == null or line.guns.is_empty() or line.bought_count() >= line.guns.size():
		return false
	var b: Dictionary = cfg()
	if Economy.get_scrip(brain.player.player_id) < FlakLine.price() + int(b.get("reserve", 500)) or not bool(ship_state(brain.get_tree())["here"]):
		return false
	if brain.perception != null and brain.perception.pressure >= float(b.get("max_pressure", 0.85)):
		return false   # its own survival first
	var c: Dictionary = brain.economy.best(brain.squad.time()).get("buy", {})
	return str(c.get("kind", "")) == KIND and bool(c.get("urgent", false))
