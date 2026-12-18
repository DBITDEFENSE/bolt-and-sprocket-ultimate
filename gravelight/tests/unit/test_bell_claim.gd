extends GutTest

const Claim = preload("res://gravelight/world/bell_claim.gd")
var saved: Dictionary

func before_each() -> void:
	saved = GameState.flags.duplicate()
	GameState.flags.clear()
	WeaponLocker.reset_match()

func after_each() -> void:
	GameState.flags = saved
	WeaponLocker.reset_match()

func _player(pid: int, ids: Array) -> Player:
	var p: Player = Player.new()
	p.player_id = pid
	p.is_local = false
	autofree(p)
	var h: WeaponHolder = WeaponHolder.new()
	h.mirror = true   # no viewmodel in a test
	h.player = p
	autofree(h)
	p.weapons = h
	for id: Variant in ids:
		h.slots.append(WeaponInstance.create(StringName(str(id))))
	h.current_index = 0
	return p


func test_owner_survives_loss_and_rejoin() -> void:
	var p := _player(1, ["m1911"])
	var other := _player(2, ["m1911"])
	assert_false(Claim.claim(p))
	GameState.flags[&"deep_bell_bottom"] = true
	assert_true(Claim.claim(p))
	assert_false(Claim.claim(other))
	assert_false(Claim.claim(p))
	p.weapons.remove_current()
	p.downed = true
	assert_false(Claim.can_claim(p))
	assert_false(Claim.claim(other))
	var rejoin := _player(1, ["m1911"])
	assert_true(Claim.claim(rejoin))
	assert_eq(Claim.owner(), 1)

func test_no_duplicates_or_secondary_transfer() -> void:
	GameState.flags[Claim.KEY] = 1
	GameState.flags[&"deep_bell_bottom"] = true
	var p := _player(1, ["m1911"])
	var other := _player(2, ["m1911"])
	var bell := WeaponInstance.create(&"totenglocke_up")
	WeaponLocker._put(1, WeaponHolder.net_entry(bell))
	assert_false(Claim.can_claim(p))
	other.weapons.give_weapon(&"totenglocke")
	other.weapons.give_instance(bell)
	assert_eq(other.weapons.slots.size(), 1)
	assert_false(WeaponKit.companion_accepts(bell))
	var forge := Crucible.new()
	autofree(forge)
	forge.phase = Crucible.Phase.OFFERED
	forge._result = bell.id
	forge._take(other)
	assert_eq(forge.phase, Crucible.Phase.OFFERED)
	assert_eq(other.weapons.slots.size(), 1)
	GameState.flags.clear()
	assert_true(Claim.permits(2, bell.id))
