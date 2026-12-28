## One place on a page that shows different things at different times. It is
## always as big as the biggest of them, hidden ones included, so switching
## never moves anything around it (Mike, Dec 28: the Play page wiggled).
extends Container


func _get_minimum_size() -> Vector2:
	var need := Vector2.ZERO
	for c in get_children():
		if c is Control:
			need = need.max(c.get_combined_minimum_size())
	return need


## Hidden ones get their place too: wrapped text only knows its height once
## it knows its width.
func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		for c in get_children():
			if c is Control:
				fit_child_in_rect(c, Rect2(Vector2.ZERO, size))
