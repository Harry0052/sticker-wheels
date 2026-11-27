class_name Pal
extends RefCounted
## Sticker Wheels palette: cardboard and construction paper. The four blueprint
## tokens are YELLOW, BLUE, CORAL and MINT; everything else is derived. Text is
## dark ink on light, or white on a deep colour - checked for contrast.

const YELLOW := Color("EBC96B")
const BLUE := Color("7AA9D8")
const CORAL := Color("E77C7B")
const MINT := Color("95C5A2")

const CARD := Color("FBF3E4")
const CARDBOARD := Color("D9B98C")
const CARDBOARD_DEEP := Color("A9875E")
const YELLOW_DEEP := Color("94700F")
const BLUE_DEEP := Color("355F8C")
const CORAL_DEEP := Color("A9433F")
const MINT_DEEP := Color("3E7A55")
const INK := Color("2E3340")
const INK_SOFT := Color("525A69")
const WHITE := Color("FFFFFF")


static func ui() -> Dictionary:
	return {
		"bg": CARD,
		"surface": WHITE,
		"surface_alt": Color("F1E4CB"),
		"primary": YELLOW,
		"on_primary": INK,
		"accent": BLUE_DEEP,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL_DEEP,
		"success": MINT_DEEP,
		"outline": Color(0, 0, 0, 0.14),
	}
