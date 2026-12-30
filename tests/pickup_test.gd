extends "res://tests/game_test.gd"
## Power-ups.


func _run() -> void:
	await clear_first_wave()
	player.health = 3
	var bread := _drop(Pickup.Kind.HEALTH, player.position + Vector2(90, 0))
	await wait(0.8)
	check("bread drifts over and heals", not is_instance_valid(bread) and player.health == 4, player.health)
	player.health = player.max_health
	bread = _drop(Pickup.Kind.HEALTH, player.position)
	await wait(0.3)
	check("it is left alone at full health", is_instance_valid(bread))
	bread.queue_free()
	_drop(Pickup.Kind.STAMINA, player.position)
	await wait(0.3)
	check("a potion speeds up the spin meter", player._boost > 0.0)
	var forgotten := _drop(Pickup.Kind.STAMINA, player.position + Vector2(600, 0))
	forgotten.lifetime = 0.3
	await wait(0.6)
	check("one left too long disappears", not is_instance_valid(forgotten))


func _drop(kind: Pickup.Kind, at: Vector2) -> Pickup:
	var pickup: Pickup = load("res://pickup/pickup.tscn").instantiate()
	pickup.kind = kind
	pickup.target = player
	pickup.position = at
	main._pickups.add_child(pickup)
	return pickup
