class_name IceRamp
extends Obstacle
## Slippery slab of ice. It has almost no friction and gives no shells back: it only redirects.

const LENGTH: float = 3.4
const THICKNESS: float = 0.44


func clearance() -> float:
	return LENGTH * 0.5
