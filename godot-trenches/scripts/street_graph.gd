class_name StreetGraph
extends RefCounted
# v1.3.1 GPS street graph. Streets are axis-aligned centre lines [x0, z0, x1, z1, name];
# nodes are every endpoint + every crossing (snapped within SNAP m), edges join
# consecutive nodes along each street. route() is A* (euclidean heuristic).

const SNAP: = 6.0

# the drivable network that exists in the world (LV 26th St, the avenues, the
# district roads, the highway + airport roads, downtown, Lake Shore Drive) + the
# OSM-laid west expansion (CityExpansion.street_segments()).
const BASE_SEGMENTS: = [
	[-180.0, 0.0, 180.0, 0.0, "W 26th St"],
	[-20.0, -45.0, -20.0, 45.0, "S Kedzie Ave"],
	[40.0, -45.0, 40.0, 45.0, "S Albany Ave"],
	[-90.0, -45.0, 90.0, -45.0, "North Avenue"],
	[-90.0, 45.0, 90.0, 45.0, "South Avenue"],
	[-60.0, -130.0, -60.0, -45.0, "West Ramp"],
	[60.0, -130.0, 60.0, -45.0, "East Ramp"],
	[0.0, -175.0, 0.0, -45.0, "Airport Rd"],
	[-60.0, 45.0, -60.0, 67.5, "South Ave spur"],
	[0.0, 45.0, 0.0, 67.5, "South Ave spur"],
	[60.0, 45.0, 60.0, 67.5, "South Ave spur"],
	[-180.0, -130.0, 180.0, -130.0, "The Highway"],
	[-110.0, -175.0, 110.0, -175.0, "Midway Terminal Rd"],
	[80.0, -90.0, 200.0, -90.0, "Downtown — The Loop"],
	[60.0, -90.0, 80.0, -90.0, "Loop connector"],
	[270.0, -100.0, 270.0, 40.0, "Lake Shore Drive"],
	[180.0, -130.0, 270.0, -100.0, "LSD ramp"],
]

var nodes: Array = []          # Vector2 (x, z)
var adj: Array = []            # Array of Array [neighbor, cost, street]
var segs: Array = []

static func build_default() -> StreetGraph:
	var g: = StreetGraph.new()
	var all: Array = BASE_SEGMENTS.duplicate(true)
	all.append_array(CityExpansion.street_segments())
	g.build(all)
	return g

func _node_at(p: Vector2) -> int:
	for i in nodes.size():
		if (nodes[i] as Vector2).distance_to(p) <= SNAP:
			return i
	nodes.append(p)
	adj.append([])
	return nodes.size() - 1

func build(segments: Array) -> void:
	nodes.clear()
	adj.clear()
	segs = segments
	var on_seg: = []   # per segment: [t, node]
	for s in segments:
		on_seg.append([])
	for i in segments.size():
		var a: Array = segments[i]
		var pa: = Vector2(a[0], a[1])
		var pb: = Vector2(a[2], a[3])
		(on_seg[i] as Array).append([0.0, _node_at(pa)])
		(on_seg[i] as Array).append([1.0, _node_at(pb)])
	for i in segments.size():
		for j in range(i + 1, segments.size()):
			var hit: = _cross(segments[i], segments[j])
			if hit.x != INF:
				var n: = _node_at(hit)
				(on_seg[i] as Array).append([_t(segments[i], hit), n])
				(on_seg[j] as Array).append([_t(segments[j], hit), n])
	for i in segments.size():
		var lst: Array = on_seg[i]
		lst.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
		for k in lst.size() - 1:
			var u: int = lst[k][1]
			var v: int = lst[k + 1][1]
			if u == v:
				continue
			var c: = (nodes[u] as Vector2).distance_to(nodes[v])
			(adj[u] as Array).append([v, c, String(segments[i][4])])
			(adj[v] as Array).append([u, c, String(segments[i][4])])

static func _t(s: Array, p: Vector2) -> float:
	var a: = Vector2(s[0], s[1])
	var b: = Vector2(s[2], s[3])
	var l2: = a.distance_squared_to(b)
	return 0.0 if l2 < 0.001 else clampf((p - a).dot(b - a) / l2, 0.0, 1.0)

# intersection of two segments (allowing SNAP slop at the ends) or Vector2(INF, INF)
static func _cross(s1: Array, s2: Array) -> Vector2:
	var p: = Vector2(s1[0], s1[1])
	var r: = Vector2(s1[2], s1[3]) - p
	var q: = Vector2(s2[0], s2[1])
	var sv: = Vector2(s2[2], s2[3]) - q
	var den: = r.cross(sv)
	if absf(den) < 0.0001:
		return Vector2(INF, INF)
	var t: = (q - p).cross(sv) / den
	var u: = (q - p).cross(r) / den
	var et: = SNAP / maxf(r.length(), 0.001)
	var eu: = SNAP / maxf(sv.length(), 0.001)
	if t < -et or t > 1.0 + et or u < -eu or u > 1.0 + eu:
		return Vector2(INF, INF)
	return p + r * clampf(t, 0.0, 1.0)

func nearest_node(p: Vector2) -> int:
	var best: = -1
	var bd: = INF
	for i in nodes.size():
		var d: = (nodes[i] as Vector2).distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best

# point on the network closest to p (projection onto the nearest segment)
func snap_to_street(p: Vector2) -> Vector2:
	var best: = p
	var bd: = INF
	for s in segs:
		var a: = Vector2(s[0], s[1])
		var b: = Vector2(s[2], s[3])
		var c: = a + (b - a) * _t(s, p)
		var d: = c.distance_squared_to(p)
		if d < bd:
			bd = d
			best = c
	return best

# A*: returns node indices from start to goal, [] when unreachable
func astar(start: int, goal: int) -> Array:
	if start < 0 or goal < 0:
		return []
	var open: = {start: true}
	var came: = {}
	var gs: = {start: 0.0}
	var fs: = {start: (nodes[start] as Vector2).distance_to(nodes[goal])}
	while not open.is_empty():
		var cur: = -1
		var cf: = INF
		for k in open.keys():
			if float(fs.get(k, INF)) < cf:
				cf = float(fs[k])
				cur = k
		if cur == goal:
			var path: = [cur]
			while came.has(cur):
				cur = came[cur]
				path.push_front(cur)
			return path
		open.erase(cur)
		for e in adj[cur]:
			var nb: int = e[0]
			var tg: = float(gs[cur]) + float(e[1])
			if tg < float(gs.get(nb, INF)):
				came[nb] = cur
				gs[nb] = tg
				fs[nb] = tg + (nodes[nb] as Vector2).distance_to(nodes[goal])
				open[nb] = true
	return []

# full route as world points: from -> on-street -> ... -> on-street -> to
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out: = PackedVector2Array()
	var a: = nearest_node(snap_to_street(from))
	var b: = nearest_node(snap_to_street(to))
	var path: = astar(a, b)
	out.append(from)
	if path.is_empty():
		out.append(to)
		return out
	for n in path:
		out.append(nodes[n])
	out.append(to)
	return out

static func route_length(pts: PackedVector2Array) -> float:
	var l: = 0.0
	for i in range(1, pts.size()):
		l += pts[i - 1].distance_to(pts[i])
	return l

# turn at route point i: "left" / "right" / "straight" (screen-space, -z = north/up)
static func turn_at(pts: PackedVector2Array, i: int) -> String:
	if i <= 0 or i >= pts.size() - 1:
		return "straight"
	var d1: = (pts[i] - pts[i - 1]).normalized()
	var d2: = (pts[i + 1] - pts[i]).normalized()
	var c: = d1.cross(d2)
	if absf(c) < 0.35:
		return "straight"
	# x right, z down (south): positive cross = clockwise = right turn
	return "right" if c > 0.0 else "left"

# next maneuver from the player's position: {"turn", "dist", "index"}
static func next_turn(pts: PackedVector2Array, pos: Vector2) -> Dictionary:
	if pts.size() < 3:
		return {"turn": "straight", "dist": pos.distance_to(pts[pts.size() - 1]) if pts.size() > 0 else 0.0, "index": -1}
	# closest route vertex ahead of the player
	var best: = 1
	var bd: = INF
	for i in range(1, pts.size()):
		var d: = pos.distance_to(pts[i])
		if d < bd:
			bd = d
			best = i
	for i in range(best, pts.size() - 1):
		if i == 1 and pts[0].distance_to(pts[1]) < 8.0:
			continue   # the short hop from the player onto the street is not a turn
		var t: = turn_at(pts, i)
		if t != "straight":
			return {"turn": t, "dist": pos.distance_to(pts[i]), "index": i}
	return {"turn": "straight", "dist": pos.distance_to(pts[pts.size() - 1]), "index": -1}
