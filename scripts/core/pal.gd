class_name Pal
extends RefCounted
## Bubble Garden palette: extra-soft pastels. The four blueprint tokens are
## AQUA, PINK, LAVENDER and GRASS; everything else is derived. Text is always
## dark ink on light - checked for contrast. No flashing anywhere.

const AQUA := Color("B6E6F0")
const PINK := Color("F7C9DE")
const LAVENDER := Color("D8C5F2")
const GRASS := Color("9ACA8D")

const PAPER := Color("F6FBF4")
const MIST := Color("EAF3EC")
const GRASS_DEEP := Color("3E7A43")
const PINK_DEEP := Color("B04A7A")
const AQUA_DEEP := Color("2F7F95")
const LAVENDER_DEEP := Color("6B4FA3")
const SOIL := Color("B58E6A")
const SOIL_DEEP := Color("8A6747")
const INK := Color("2F3A3A")
const INK_SOFT := Color("54605F")
const WHITE := Color("FFFFFF")


static func ui() -> Dictionary:
	return {
		"bg": PAPER,
		"surface": WHITE,
		"surface_alt": MIST,
		"primary": GRASS,
		"on_primary": INK,
		"accent": LAVENDER_DEEP,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": PINK_DEEP,
		"success": GRASS_DEEP,
		"outline": Color(0, 0, 0, 0.12),
	}
