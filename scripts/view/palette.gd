extends RefCounted
## The doc's palette (美術 → 配色). Rule: enemies only ever use MIST and
## PHOSPHOR, never LIGHT, so "mine" and "theirs" read apart at a glance.

const NIGHT := Color("#0B1424") # 夜幕: background, deepest sea
const DEEP := Color("#13263F") # 深海: waves, island shade
const MIST := Color("#3A4A63") # 霧: unlit enemy silhouettes
const LIGHT := Color("#FFC857") # 燈光: beam, fuel ring, legendary border
const CORE := Color("#FFF4D6") # 光芯: beam core, shards, hit flash
const PHOSPHOR := Color("#7FE7C4") # 磷光: enemy eyes and weak points
const TIDE := Color("#5DA9E9") # 潮藍: rare border
const DANGER := Color("#E4572E") # 危險: health bar, damage, warnings

# Derived tones (not in the doc's table)
const MIST_WHITE := Color("#C9D3DF") # 霧白: common border
const LIT_MIST := Color("#71849F") # an enemy fully revealed by the beam
const ISLAND := Color("#172A43")
const ISLAND_RIM := Color("#24405F")
const STONE := Color("#2B3547")
const STONE_RIM := Color("#47566F")
const TOWER_RED := Color("#B8473A")
const TOWER_WHITE := Color("#E9E2D0")
const LAMP_FRAME := Color("#3A2E1A")
const TEXT := Color("#E8ECF2")
const TEXT_DIM := Color("#8C9AB0")
const DAWN := Color("#F2A27E")


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"rare":
			return TIDE
		"legendary":
			return LIGHT
	return MIST_WHITE
