class_name LakeHud
extends HudSkin
## The Lake has no display, as a film has none: draw() is left as HudSkin has it. The title
## stands in the sky, thin and wide, and lessons lie at the foot like subtitles.

func draw_card(hud: Hud, band: Rect2, alpha: float) -> bool:
	var card := hud.card()
	# In the sky, clear of whoever stands in the middle.
	var middle := Vector2(band.get_center().x, band.position.y - 14.0)
	_line(hud, _spread(String(card.get("title", ""))), middle, 22, Palette.paper, alpha)
	_line(hud, String(card.get("epigraph", "")).to_lower(),
		middle + Vector2(0.0, 16.0), 9, Palette.light_soft, alpha)
	return true


func draw_lesson(hud: Hud, band: Rect2, alpha: float, lines: Array[String]) -> bool:
	for i: int in lines.size():
		_line(hud, lines[i].to_lower(), Vector2(band.get_center().x, band.position.y + 8.0
			+ 13.0 * i), 10, Palette.paper if i == 0 else Palette.light_soft, alpha)
	return true


func _line(hud: Hud, words: String, at: Vector2, size: int, tone: Color, alpha: float) -> void:
	var half := Lettering.width(words, Lettering.Cut.THIN, size) * 0.5
	Lettering.write(hud, words, at - Vector2(half, 0.0), Lettering.Cut.THIN, size,
		Palette.with_alpha(tone, alpha), 2.0, Palette.with_alpha(Palette.ink, alpha * 0.35))


static func _spread(words: String) -> String:
	return " ".join(words.to_lower().split(""))
