extends SceneTree

## Headless rules tests. Run:
##   godot --headless --path . -s res://tests/test_snake_logic.gd

var _failed: int = 0
var _passed: int = 0


func _init() -> void:
	_run()
	print("")
	print("Passed: %d  Failed: %d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	_test_board_size()
	_test_classic_starts_moving_right()
	_test_wall_kills()
	_test_no_reverse()
	_test_one_turn_buffer()
	_test_eat_grows_and_scores()
	_test_food_never_on_snake()
	_test_speed_ramps_and_caps()
	_test_self_collision()
	_test_versus_head_on()
	_test_versus_cross()
	_test_versus_body_hit()
	_test_versus_last_alive()


func _ok(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)


func _test_board_size() -> void:
	_ok("board is 32x18", SnakeLogic.COLS == 32 and SnakeLogic.ROWS == 18)


func _test_classic_starts_moving_right() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	var head: Vector2i = game.snakes[0]["cells"][0]
	game.step()
	var next: Vector2i = game.snakes[0]["cells"][0]
	_ok("classic starts moving right", next == head + SnakeLogic.DIR_RIGHT, str(next))
	_ok("classic snake stays alive on first step", game.snakes[0]["alive"])


func _test_wall_kills() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	game.snakes[0]["cells"] = [Vector2i(31, 4), Vector2i(30, 4), Vector2i(29, 4)]
	game.snakes[0]["dir"] = SnakeLogic.DIR_RIGHT
	game.food = Vector2i(0, 0)
	game.step()
	_ok("hitting the right wall kills", not game.snakes[0]["alive"] and game.game_over)


func _test_no_reverse() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	game.queue_turn(0, SnakeLogic.DIR_LEFT)
	game.step()
	_ok("cannot reverse 180 degrees", game.snakes[0]["dir"] == SnakeLogic.DIR_RIGHT)


func _test_one_turn_buffer() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	game.queue_turn(0, SnakeLogic.DIR_UP)
	game.queue_turn(0, SnakeLogic.DIR_DOWN)
	game.step()
	_ok("later buffered turn replaces the earlier one", game.snakes[0]["dir"] == SnakeLogic.DIR_DOWN)
	game.queue_turn(0, SnakeLogic.DIR_LEFT)
	game.queue_turn(0, SnakeLogic.DIR_RIGHT)
	game.step()
	# After moving down, RIGHT is a legal turn; LEFT would also be legal.
	# The second press replaces the first, so the snake turns right.
	_ok("only one turn is kept per tick", game.snakes[0]["dir"] == SnakeLogic.DIR_RIGHT)


func _test_eat_grows_and_scores() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	var head: Vector2i = game.snakes[0]["cells"][0]
	game.food = head + SnakeLogic.DIR_RIGHT
	var length_before: int = game.snakes[0]["cells"].size()
	game.step()
	_ok("eating grows the snake", game.snakes[0]["cells"].size() == length_before + 1)
	_ok("eating scores 10", game.classic_score() == 10)
	_ok("food moves after it is eaten", game.food != head + SnakeLogic.DIR_RIGHT)


func _test_food_never_on_snake() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 42)
	var on_snake := false
	for _i in 40:
		for cell in game.snakes[0]["cells"]:
			if cell == game.food:
				on_snake = true
		if game.game_over:
			break
		# Keep the snake alive by steering in a small loop if needed.
		var head: Vector2i = game.snakes[0]["cells"][0]
		if head.x >= 28:
			game.queue_turn(0, SnakeLogic.DIR_DOWN)
		game.step()
	_ok("food never sits on the snake", not on_snake)


func _test_speed_ramps_and_caps() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	var start := game.ticks_per_second()
	game.foods_eaten = 4
	var faster := game.ticks_per_second()
	game.foods_eaten = 400
	var capped := game.ticks_per_second()
	_ok("speed starts at the base rate", is_equal_approx(start, SnakeLogic.START_TICKS_PER_SEC))
	_ok("speed rises after food", faster > start)
	_ok("speed is capped", is_equal_approx(capped, SnakeLogic.MAX_TICKS_PER_SEC))


func _test_self_collision() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.CLASSIC, 1)
	# Head at (6,5) facing left into the body cell (5,5).
	game.snakes[0]["cells"] = [
		Vector2i(6, 5),
		Vector2i(6, 6),
		Vector2i(5, 6),
		Vector2i(5, 5),
		Vector2i(5, 4),
	]
	game.snakes[0]["dir"] = SnakeLogic.DIR_LEFT
	game.food = Vector2i(0, 0)
	game.step()
	_ok("running into your own body kills", not game.snakes[0]["alive"])


func _test_versus_head_on() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.VERSUS, 1)
	game.snakes[0]["cells"] = [Vector2i(10, 8), Vector2i(9, 8), Vector2i(8, 8)]
	game.snakes[0]["dir"] = SnakeLogic.DIR_RIGHT
	game.snakes[1]["cells"] = [Vector2i(12, 8), Vector2i(13, 8), Vector2i(14, 8)]
	game.snakes[1]["dir"] = SnakeLogic.DIR_LEFT
	game.food = Vector2i(0, 0)
	game.step()
	_ok("head-on collision kills both snakes", not game.snakes[0]["alive"] and not game.snakes[1]["alive"])
	_ok("head-on is a draw", game.game_over and game.winner == -1)


func _test_versus_cross() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.VERSUS, 1)
	# Adjacent heads facing each other: each steps into the other's head cell.
	game.snakes[0]["cells"] = [Vector2i(10, 8), Vector2i(9, 8), Vector2i(8, 8)]
	game.snakes[0]["dir"] = SnakeLogic.DIR_RIGHT
	game.snakes[1]["cells"] = [Vector2i(11, 8), Vector2i(12, 8), Vector2i(13, 8)]
	game.snakes[1]["dir"] = SnakeLogic.DIR_LEFT
	game.food = Vector2i(0, 0)
	game.step()
	_ok("cross / swap collision kills both snakes", not game.snakes[0]["alive"] and not game.snakes[1]["alive"])
	_ok("cross collision is a draw", game.game_over and game.winner == -1)


func _test_versus_body_hit() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.VERSUS, 1)
	game.snakes[0]["cells"] = [Vector2i(10, 8), Vector2i(9, 8), Vector2i(8, 8)]
	game.snakes[0]["dir"] = SnakeLogic.DIR_RIGHT
	game.snakes[1]["cells"] = [Vector2i(11, 7), Vector2i(11, 6), Vector2i(11, 5)]
	game.snakes[1]["dir"] = SnakeLogic.DIR_DOWN
	game.food = Vector2i(0, 0)
	game.step()
	# P2 is a vertical snake whose body sits on (11,8).
	game = SnakeLogic.new(SnakeLogic.Mode.VERSUS, 1)
	game.snakes[0]["cells"] = [Vector2i(10, 8), Vector2i(9, 8), Vector2i(8, 8)]
	game.snakes[0]["dir"] = SnakeLogic.DIR_RIGHT
	game.snakes[1]["cells"] = [Vector2i(11, 6), Vector2i(11, 7), Vector2i(11, 8), Vector2i(11, 9)]
	game.snakes[1]["dir"] = SnakeLogic.DIR_UP
	game.food = Vector2i(0, 0)
	game.step()
	_ok("hitting the other snake's body kills the mover", not game.snakes[0]["alive"] and game.snakes[1]["alive"])


func _test_versus_last_alive() -> void:
	var game := SnakeLogic.new(SnakeLogic.Mode.VERSUS, 1)
	game.snakes[0]["cells"] = [Vector2i(31, 3), Vector2i(30, 3), Vector2i(29, 3)]
	game.snakes[0]["dir"] = SnakeLogic.DIR_RIGHT
	game.snakes[1]["cells"] = [Vector2i(4, 4), Vector2i(3, 4), Vector2i(2, 4)]
	game.snakes[1]["dir"] = SnakeLogic.DIR_RIGHT
	game.food = Vector2i(0, 0)
	game.step()
	_ok("last living snake wins", game.game_over and game.winner == 1)
