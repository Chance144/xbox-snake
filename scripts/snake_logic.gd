class_name SnakeLogic
extends RefCounted

## Pure grid-snake rules. No nodes, drawing, or input devices.

const COLS := 32
const ROWS := 18
const START_LENGTH := 3
const START_TICKS_PER_SEC := 7.0
const MAX_TICKS_PER_SEC := 14.0
const SPEED_PER_FOOD := 0.35
const POINTS_PER_FOOD := 10

const DIR_UP := Vector2i(0, -1)
const DIR_DOWN := Vector2i(0, 1)
const DIR_LEFT := Vector2i(-1, 0)
const DIR_RIGHT := Vector2i(1, 0)

enum Mode { CLASSIC, VERSUS }

var mode: Mode = Mode.CLASSIC
var snakes: Array[Dictionary] = []
var food: Vector2i = Vector2i(-1, -1)
var foods_eaten: int = 0
var game_over: bool = false
var winner: int = -2 ## -2 still playing, -1 draw, 0 or 1 winner index
var rng := RandomNumberGenerator.new()


func _init(p_mode: Mode = Mode.CLASSIC, seed_value: int = 0) -> void:
	mode = p_mode
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	reset()


func reset() -> void:
	snakes.clear()
	foods_eaten = 0
	game_over = false
	winner = -2
	if mode == Mode.CLASSIC:
		snakes.append(_make_snake(Vector2i(8, 9), DIR_RIGHT, 0))
	else:
		snakes.append(_make_snake(Vector2i(6, 9), DIR_RIGHT, 0))
		snakes.append(_make_snake(Vector2i(25, 8), DIR_LEFT, 1))
	_spawn_food()


func ticks_per_second() -> float:
	return minf(MAX_TICKS_PER_SEC, START_TICKS_PER_SEC + float(foods_eaten) * SPEED_PER_FOOD)


func tick_seconds() -> float:
	return 1.0 / ticks_per_second()


func queue_turn(snake_index: int, direction: Vector2i) -> void:
	if game_over:
		return
	if snake_index < 0 or snake_index >= snakes.size():
		return
	var snake: Dictionary = snakes[snake_index]
	if not snake["alive"]:
		return
	if direction == Vector2i.ZERO:
		return
	# One buffered turn per tick. A later press replaces the buffer.
	snake["queued"] = direction


func step() -> void:
	if game_over:
		return

	var count := snakes.size()
	var new_heads: Array[Vector2i] = []
	var grow: Array[bool] = []
	new_heads.resize(count)
	grow.resize(count)

	for i in count:
		var snake: Dictionary = snakes[i]
		if not snake["alive"]:
			new_heads[i] = snake["cells"][0]
			grow[i] = false
			continue
		_apply_queued_turn(snake)
		var cells: Array = snake["cells"]
		new_heads[i] = cells[0] + snake["dir"]
		grow[i] = new_heads[i] == food

	var occupied := _occupied_after_moves(grow)
	var dying: Array[bool] = []
	dying.resize(count)
	for i in count:
		dying[i] = false
		var snake: Dictionary = snakes[i]
		if not snake["alive"]:
			continue
		var head: Vector2i = new_heads[i]
		if not _in_bounds(head):
			dying[i] = true
			continue
		if occupied.has(head):
			dying[i] = true

	if mode == Mode.VERSUS and count == 2 and snakes[0]["alive"] and snakes[1]["alive"]:
		# Head-on: both heads enter the same cell.
		if new_heads[0] == new_heads[1]:
			dying[0] = true
			dying[1] = true
		# Cross: each snake steps into the cell the other is leaving as its head.
		var head0: Vector2i = snakes[0]["cells"][0]
		var head1: Vector2i = snakes[1]["cells"][0]
		if new_heads[0] == head1 and new_heads[1] == head0:
			dying[0] = true
			dying[1] = true

	var ate := false
	for i in count:
		var snake: Dictionary = snakes[i]
		if not snake["alive"]:
			continue
		if dying[i]:
			snake["alive"] = false
			continue
		var cells: Array = snake["cells"]
		cells.insert(0, new_heads[i])
		if grow[i]:
			snake["score"] = int(snake["score"]) + POINTS_PER_FOOD
			ate = true
		else:
			cells.pop_back()
		snake["cells"] = cells

	if ate:
		foods_eaten += 1
		_spawn_food()

	_resolve_end()


func living_count() -> int:
	var n := 0
	for snake in snakes:
		if snake["alive"]:
			n += 1
	return n


func classic_score() -> int:
	if snakes.is_empty():
		return 0
	return int(snakes[0]["score"])


func _make_snake(head: Vector2i, direction: Vector2i, color_id: int) -> Dictionary:
	var cells: Array[Vector2i] = []
	for i in START_LENGTH:
		cells.append(head - direction * i)
	return {
		"cells": cells,
		"dir": direction,
		"queued": Vector2i.ZERO,
		"alive": true,
		"score": 0,
		"color_id": color_id,
	}


func _apply_queued_turn(snake: Dictionary) -> void:
	var queued: Vector2i = snake["queued"]
	snake["queued"] = Vector2i.ZERO
	if queued == Vector2i.ZERO:
		return
	var current: Vector2i = snake["dir"]
	# No 180-degree reversal.
	if queued + current == Vector2i.ZERO:
		return
	snake["dir"] = queued


func _occupied_after_moves(grow: Array[bool]) -> Dictionary:
	var occupied := {}
	for i in snakes.size():
		var snake: Dictionary = snakes[i]
		var cells: Array = snake["cells"]
		var last := cells.size() - 1
		# A living snake that is not growing vacates its tail this tick.
		if snake["alive"] and not grow[i]:
			last -= 1
		for c in range(last + 1):
			occupied[cells[c]] = true
	return occupied


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < COLS and cell.y < ROWS


func _spawn_food() -> void:
	var taken := {}
	for snake in snakes:
		for cell in snake["cells"]:
			taken[cell] = true
	var free: Array[Vector2i] = []
	for y in ROWS:
		for x in COLS:
			var cell := Vector2i(x, y)
			if not taken.has(cell):
				free.append(cell)
	if free.is_empty():
		food = Vector2i(-1, -1)
		game_over = true
		winner = 0 if mode == Mode.CLASSIC else -1
		return
	food = free[rng.randi_range(0, free.size() - 1)]


func _resolve_end() -> void:
	if mode == Mode.CLASSIC:
		if not snakes[0]["alive"]:
			game_over = true
			winner = -1
		return
	var alive_ids: Array[int] = []
	for i in snakes.size():
		if snakes[i]["alive"]:
			alive_ids.append(i)
	if alive_ids.size() == 1:
		game_over = true
		winner = alive_ids[0]
	elif alive_ids.is_empty():
		game_over = true
		winner = -1
