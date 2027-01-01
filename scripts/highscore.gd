class_name HighScore
extends RefCounted

## Local classic-mode high score, stored under user:// so it survives restarts.

const PATH := "user://snake_highscore.cfg"
const SECTION := "scores"
const KEY := "classic"


static func load_classic() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return 0
	return int(cfg.get_value(SECTION, KEY, 0))


static func save_classic(score: int) -> int:
	var best := maxi(score, load_classic())
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY, best)
	cfg.save(PATH)
	return best
