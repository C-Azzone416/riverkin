extends RefCounted
# Presentation geometry only; coordinates match the generator's river outline.
# Positions locate the head. Collision tests the feet, including their width.
const MIN = Vector2(12, 130)
const MAX = Vector2(166, 295)
static var RIVER = PackedVector2Array([Vector2(149,62),Vector2(142,91),Vector2(145,119),Vector2(128,149),Vector2(119,174),Vector2(121,204),Vector2(138,232),Vector2(146,264),Vector2(138,294),Vector2(127,320),Vector2(180,320),Vector2(180,273),Vector2(165,235),Vector2(144,203),Vector2(142,177),Vector2(150,147),Vector2(174,119),Vector2(169,90),Vector2(174,62)])
const DECK = Rect2(106, 184, 48, 11)
const WEST = Vector2(111, 171)
const EAST = Vector2(153, 171)

static func allowed(point: Vector2, bridge: bool) -> bool:
	if point.x < MIN.x or point.x > MAX.x or point.y < MIN.y or point.y > MAX.y:
		return false
	for offset in [Vector2(-4, 20), Vector2(0, 20), Vector2(6, 20)]:
		var foot = point + offset
		if Geometry2D.is_point_in_polygon(foot, RIVER) and not (bridge and DECK.has_point(foot)):
			return false
	return true

static func segment(from: Vector2, to: Vector2, bridge: bool) -> bool:
	# Subpixel sampling prevents a long tap/key step from tunnelling over water.
	var steps = maxi(1, int(ceil(from.distance_to(to) * 2)))
	for i in range(steps + 1):
		if not allowed(from.lerp(to, float(i) / steps), bridge):
			return false
	return true

static func route(from: Vector2, to: Vector2, bridge: bool) -> Array[Vector2]:
	if not allowed(from, bridge) or not allowed(to, bridge):
		return []
	if segment(from, to, bridge):
		return [to]
	if bridge:
		# A curving bank cannot be classified by a single x threshold.
		# Accept an anchor order only when every approach/span/exit is dry.
		for anchors in [[WEST, EAST], [EAST, WEST]]:
			if segment(from, anchors[0], bridge) and segment(anchors[0], anchors[1], bridge) and segment(anchors[1], to, bridge):
				return [anchors[0], anchors[1], to]
	return []
