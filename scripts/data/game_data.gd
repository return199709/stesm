extends RefCounted
## Balance tables for the phase-1 prototype, copied from the design doc
## 《燈塔守夜人》遊戲設計文件 (sections 系統規則與數值, 勝負條件與難度曲線, 內容清單).
##
## Units: pixels in the 1920x1080 reference space, seconds, degrees where a name
## ends in _DEG. Tune numbers here; nothing else in the code hard-codes them.

const SCREEN := Vector2(1920, 1080)
const CENTER := Vector2(960, 540)

# --- Lighthouse --------------------------------------------------------------
const LIGHTHOUSE_MAX_HP := 100.0
const LIGHTHOUSE_RADIUS := 60.0
const NIGHT_END_HEAL := 10.0

# --- Beam --------------------------------------------------------------------
const DAMAGE_TICK := 0.1 # damage is applied every 0.1 s (DPS x 0.1)
const TURN_SPEED_DEG := 180.0
const NORMAL_ANGLE_DEG := 30.0
const NORMAL_RANGE := 400.0
const NORMAL_DPS := 20.0
const FOCUS_ANGLE_DEG := 12.0
const FOCUS_RANGE := 520.0
const FOCUS_DPS := 60.0
const ARMOR_REDUCTION := 0.5 # normal beam only; focus ignores armour

# --- Fuel ----------------------------------------------------------------------
const FUEL_MAX := 100.0
const FUEL_REGEN := 5.0
const FUEL_DRAIN := 10.0
const FUEL_REGEN_DELAY := 0.5
const FUEL_UNLOCK := 30.0 # after running dry, focus is locked until fuel >= 30

# --- Light shards and levels -------------------------------------------------
const SHARD_FLY_SPEED := 600.0
const SHARD_LIFETIME := 10.0
const SHARD_COLLECT_RADIUS := 30.0
const SHARD_SCATTER := 16.0

static func xp_to_next(level: int) -> int:
	return 10 + 5 * (level - 1)

const CARD_CHOICES := 3
const REROLLS_PER_RUN := 1
const RARITY_WEIGHTS := {"common": 60, "rare": 30, "legendary": 10}
const LEVELUP_SLOWMO := 0.5
const LEVELUP_SLOWMO_SCALE := 0.25
const MAXED_LEVELUP_HEAL := 10.0 # prototype-only fallback once all 8 cards are maxed

# --- Nights ------------------------------------------------------------------
const NIGHT_LENGTH := 180.0
const SPAWN_MARGIN := 80.0
const SPAWN_RAMP_START := 0.5
const SPAWN_RAMP_END := 1.5
const NEW_ENEMY_WEIGHT := 2.0
const SUMMARY_TIME := 3.0

## Grey Cape (灰岬). The doc introduces 8 enemies over nights 1-4; the prototype
## ships the 3 that exercise the core verbs (turn, collect, focus).
const NIGHTS := [
	{"threat_per_sec": 1.0, "hp_mult": 1.00, "new": ["mistworm", "crow"]},
	{"threat_per_sec": 1.6, "hp_mult": 1.15, "new": ["crab"]},
	{"threat_per_sec": 2.2, "hp_mult": 1.30, "new": []},
	{"threat_per_sec": 2.8, "hp_mult": 1.50, "new": []},
	{"threat_per_sec": 3.4, "hp_mult": 1.70, "new": []},
]

# --- Enemies -----------------------------------------------------------------
## threat = spawn cost = light shards dropped.
##
## Prototype tuning, differs from the doc: crab hp 90 -> 68. The doc's night 2+
## assumes lamps (油燈 ignores armour) built with whale oil; the prototype has no
## lamps, and with hp 90 the autopilot won 0 of 8 runs (tests/balance_sweep.gd).
## At 68 it wins 6 of 8, often with little hp left. Restore 90 when lamps land.
const ENEMIES := {
	"mistworm": {"threat": 1, "hp": 20.0, "speed": 60.0, "contact": 2.0, "radius": 16.0, "armored": false, "flying": false},
	"crow": {"threat": 1, "hp": 12.0, "speed": 140.0, "contact": 2.0, "radius": 15.0, "armored": false, "flying": true},
	"crab": {"threat": 3, "hp": 68.0, "speed": 35.0, "contact": 8.0, "radius": 22.0, "armored": true, "flying": false},
}

# --- Upgrade cards -------------------------------------------------------------
## The prototype's 8 of the doc's 24 cards. Names and texts live in loc.gd under
## CARD_<ID>_NAME / CARD_<ID>_DESC.
const CARDS := {
	"wide_lens": {"rarity": "common", "max": 3},
	"long_focus": {"rarity": "common", "max": 3},
	"ember_core": {"rarity": "common", "max": 5},
	"fuel_saver": {"rarity": "common", "max": 3},
	"thick_walls": {"rarity": "common", "max": 3},
	"twin_beam": {"rarity": "rare", "max": 1},
	"hot_spot": {"rarity": "rare", "max": 1},
	"prism": {"rarity": "legendary", "max": 1},
}
const CARD_ORDER := ["wide_lens", "long_focus", "ember_core", "fuel_saver", "thick_walls", "twin_beam", "hot_spot", "prism"]

const WIDE_LENS_DEG := 5.0
const LONG_FOCUS_RANGE := 40.0
const EMBER_CORE_DPS := 0.15
const FUEL_SAVER_CUT := 0.15
const THICK_WALLS_HP := 15.0
const TWIN_BEAM_DPS := 0.4
const HOT_SPOT_DEG := 3.0
const HOT_SPOT_MULT := 1.5
const PRISM_SPREAD_DEG := 25.0
const PRISM_DPS := 0.7

# --- Tutorial (first run, night 1) ---------------------------------------------
const TUTORIAL_CRAB_AT := 30.0
