class_name Claimable
extends RefCounted
## Something only one villager can work with at a time.

## Id of the villager who intends to use this, or -1.
var claimed_by: int = -1


func is_free() -> bool:
	return claimed_by < 0
