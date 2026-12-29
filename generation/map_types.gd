class_name MapTypes
extends RefCounted
## The kinds of map offered on the start screen. To add one, copy an entry,
## rename it and change the numbers; it appears in the menu by itself.
##
## Positions and sizes are percentages of the map: [0, 0] is the top left and
## [100, 100] the bottom right (a Standard world is about 158 km across).
## Heights run from 0 to 1. Below 0.30 is sea, about 0.31-0.34 is low ground,
## 0.45 is ordinary land. Mountains come from "ridges" and "ranges".
##
## SHAPES ("shapes" sets the lie of the land in order, later ones on top.
## "carve" cuts sea channels afterwards, so they are never blocked):
##   {"shape": "blob", "at": [x, y], "size": [across, down], "angle": degrees, "height": h}
##   {"shape": "line", "points": [[x, y], ...], "width": w, "height": h}
##   {"shape": "ring", "at": [x, y], "radius": r, "width": w, "height": h}
##   {"shape": "scatter", "count": n, "size": [smallest, largest], "area": [x1, y1, x2, y2], "height": h}
##   {"shape": "gaps", "at": [x, y], "radius": r, "count": n, "width": w}      (carve: openings in a ring)
##   {"shape": "fjords", "count": n, "from": [x, y], "to": [x, y], "heading": degrees,
##       "length": [shortest, longest], "width": w}                            (carve: inlets)
## Any blob, line or ring can add "soft" (0 = sharp edge, 1 = very gradual).
##
## RIDGES (mountains placed by hand; "tall" is 1.0 for a normal range):
##   {"points": [[x, y], ...], "width": w, "tall": t}      one point makes a peak
##   {"ring": [x, y], "radius": r, "width": w, "tall": t, "gap_at": [degrees, ...]}
## (gap_at leaves a pass through the ring: 0 is east, 90 is south)
##
## RIVERS: large rivers placed by hand, each a list of [x, y] points.

## Anything an entry leaves out is taken from here.
const DEFAULTS := {
	"classic": false,      # true = the original noise-only land, ignoring shapes
	"island_mask": true,   # classic only: false lets land run off the edges
	"background": 0.14,    # height before any shapes (0.14 sea, 0.46 land)
	"shapes": [],
	"carve": [],
	"roughness": 0.17,     # how broken the ground and coastline heights are
	"coast_warp": 5.0,     # how far coastlines wander from the drawn shape
	"ranges": 0,           # mountain ranges placed at random
	"ridges": [],
	"rivers": [],
	"river_width": 3,  # tiles x2 across, for hand-placed rivers
	"warmth": 0.0,         # added to temperature (-0.3 cold ... 0.3 hot)
	"wetness": 0.0,        # added to moisture
	"max_lake_km2": 15.0,
	"all_islands": true,   # false = settle only the largest landmass
	"lakes": [],           # hand-placed: [x, y, half across, half down, degrees]
	"hills": true,         # false = no hill country (low coral or sand)
	"marsh": true,         # false = no swamps or salt marsh (sandy, stony shores)
}

## Every map type: its name, description and the numbers that shape it.
const LIST := [
	{
		"name": "Island",
		"about": "One large, varied island with mountain ranges.",
		"classic": true,
		"ranges": 6,
	},
	{
		"name": "Great Mountain Island",
		"about": "A round island rising to a single huge mountain.",
		"shapes": [{"shape": "blob", "at": [50, 50], "size": [37, 35], "height": 0.45}],
		"ridges": [
			{"points": [[50, 50]], "width": 23, "tall": 1.6},
			{"points": [[50, 50], [72, 40]], "width": 6, "tall": 0.8},
			{"points": [[50, 50], [62, 72]], "width": 6, "tall": 0.8},
			{"points": [[50, 50], [30, 64]], "width": 6, "tall": 0.8},
			{"points": [[50, 50], [34, 30]], "width": 6, "tall": 0.8},
		],
	},
	{
		"name": "Archipelago",
		"about": "Many islands scattered across open sea.",
		"shapes": [
			{"shape": "scatter", "count": 34, "size": [3, 10], "area": [10, 10, 90, 90], "height": 0.45},
			{"shape": "scatter", "count": 3, "size": [11, 14], "area": [25, 25, 75, 75], "height": 0.47},
		],
		"ranges": 4,
		"warmth": 0.05,
		"all_islands": true,
	},
	{
		"name": "Isthmus",
		"about": "Two great lands joined by a narrow neck between two seas.",
		"shapes": [
			{"shape": "blob", "at": [20, 20], "size": [32, 25], "angle": -20, "height": 0.47},
			{"shape": "blob", "at": [80, 80], "size": [32, 25], "angle": -20, "height": 0.47},
			{"shape": "line", "points": [[30, 30], [46, 54], [54, 47], [70, 70]], "width": 6, "height": 0.45},
		],
		"ranges": 4,
	},
	{
		"name": "Caldera",
		"about": "A drowned volcano: a ringed bay, an islet and a way out to sea.",
		"shapes": [{"shape": "blob", "at": [50, 50], "size": [37, 35], "height": 0.46}],
		"ridges": [{"ring": [50, 50], "radius": 20, "width": 6, "tall": 0.9, "gap_at": [25]}],
		"carve": [
			{"shape": "ring", "at": [50, 50], "radius": 9, "width": 6},
			{"shape": "line", "points": [[60, 54], [72, 60], [100, 74]], "width": 2.6},
		],
		"warmth": 0.08,
	},
	{
		"name": "Crater Basin",
		"about": "A ring of mountains around a sheltered plain and crater lake.",
		"shapes": [
			{"shape": "blob", "at": [50, 50], "size": [43, 41], "height": 0.46},
			{"shape": "blob", "at": [50, 50], "size": [22, 21], "height": 0.365},
			{"shape": "blob", "at": [48, 52], "size": [9, 8], "height": 0.3},
			{"shape": "line", "points": [[52, 54], [70, 62], [97, 74]], "width": 2.5, "height": 0.33},
		],
		"ridges": [{"ring": [50, 50], "radius": 25, "width": 7, "tall": 1.0, "gap_at": [25]}],
		"roughness": 0.1,
		"max_lake_km2": 250.0,
	},
	{
		"name": "River Delta",
		"about": "A great river fanning into marshy channels at the sea.",
		"shapes": [
			{"shape": "blob", "at": [50, 12], "size": [75, 45], "height": 0.47},
			{"shape": "blob", "at": [50, 64], "size": [33, 23], "height": 0.35, "soft": 0.2},
		],
		"river_width": 5,
		"rivers": [
			[[47, 2], [54, 17], [46, 32], [51, 46], [50, 55]],
			[[50, 55], [40, 66], [30, 72], [20, 84]],
			[[50, 55], [46, 70], [42, 82], [40, 94]],
			[[50, 55], [54, 68], [52, 80], [56, 94]],
			[[50, 55], [62, 66], [70, 74], [80, 84]],
			[[40, 66], [38, 76], [28, 88]],
			[[62, 66], [64, 80], [70, 92]],
		],
		"roughness": 0.1,
		"ranges": 2,
		"warmth": 0.1,
		"wetness": -0.05,
	},
	{
		"name": "Fjord Coast",
		"about": "A cold, mountainous shore cut by long, deep inlets.",
		"background": 0.47,
		"shapes": [{"shape": "blob", "at": [-8, 50], "size": [36, 85], "height": 0.13, "soft": 0.1}],
		"carve": [{"shape": "fjords", "count": 11, "from": [24, 5], "to": [24, 95], "heading": 0,
			"length": [16, 40], "width": 1.1}],
		"ridges": [
			{"points": [[46, 2], [52, 25], [44, 48], [55, 72], [48, 98]], "width": 17, "tall": 1.0},
		],
		"ranges": 2,
		"warmth": -0.22,
		"wetness": 0.08,
	},
	{
		"name": "Rift Valley",
		"about": "A long, low trough with lakes between two walls of highland.",
		"background": 0.49,
		"shapes": [
			{"shape": "line", "points": [[62, -5], [50, 30], [53, 62], [40, 105]], "width": 9, "height": 0.35},
		],
		"ridges": [
			{"points": [[49, -5], [37, 30], [40, 62], [27, 105]], "width": 7, "tall": 0.9},
			{"points": [[75, -5], [63, 30], [66, 62], [53, 105]], "width": 7, "tall": 0.9},
		],
		"roughness": 0.085,
		"warmth": 0.1,
		"max_lake_km2": 3.0,
		"lakes": [[56, 17, 2.2, 10, 18], [51.5, 46, 2.8, 14, -5], [47, 80, 2.0, 10, 16]],
	},
	{
		"name": "Atoll",
		"about": "A broken ring of low, sandy islands around a lagoon.",
		"shapes": [
			{"shape": "ring", "at": [50, 50], "radius": 32, "width": 3.6, "height": 0.37},
			{"shape": "scatter", "count": 5, "size": [1.5, 3], "area": [40, 40, 60, 60], "height": 0.36},
		],
		"carve": [{"shape": "gaps", "at": [50, 50], "radius": 32, "count": 11, "width": 1.3}],
		"roughness": 0.1,
		"coast_warp": 4.0,
		"warmth": 0.2,
		"wetness": 0.18,
		"hills": false,
		"marsh": false,
		"all_islands": true,
	},
	{
		"name": "Inland Sea",
		"about": "Lands encircling a great sea, open to the ocean by one strait.",
		"background": 0.47,
		"shapes": [
			{"shape": "blob", "at": [52, 50], "size": [34, 22], "angle": -8, "height": 0.13},
			{"shape": "line", "points": [[47, 20], [50, 42], [56, 52]], "width": 4, "height": 0.45},
			{"shape": "scatter", "count": 8, "size": [2, 5], "area": [28, 38, 76, 64], "height": 0.42},
		],
		"carve": [{"shape": "line", "points": [[-3, 57], [10, 52], [24, 55]], "width": 1.8}],
		"ranges": 6,
		"warmth": 0.08,
		"all_islands": true,
	},
	{
		"name": "Peninsula",
		"about": "A mountain-spined finger of land reaching into the sea.",
		"shapes": [
			{"shape": "blob", "at": [50, -2], "size": [70, 25], "height": 0.47},
			{"shape": "line", "points": [[45, 12], [48, 40], [58, 62], [55, 84]], "width": 15, "height": 0.46},
			{"shape": "scatter", "count": 7, "size": [2, 6], "area": [20, 50, 85, 90], "height": 0.42},
		],
		"ridges": [{"points": [[46, 8], [47, 38], [57, 62], [55, 80]], "width": 7, "tall": 0.9}],
		"warmth": 0.08,
		"all_islands": true,
	},
	{
		"name": "Twin Islands",
		"about": "Two large islands facing each other across a channel.",
		"shapes": [
			{"shape": "blob", "at": [29, 47], "size": [21, 34], "angle": 14, "height": 0.46},
			{"shape": "blob", "at": [72, 53], "size": [21, 34], "angle": 14, "height": 0.46},
		],
		"carve": [{"shape": "line", "points": [[56, -5], [50, 50], [44, 105]], "width": 2.5}],
		"ranges": 5,
		"all_islands": true,
	},
	{
		"name": "Lake Highlands",
		"about": "Inland hill country full of lakes and mountain valleys.",
		"background": 0.5,
		"shapes": [{"shape": "scatter", "count": 14, "size": [3, 8], "area": [8, 8, 92, 92], "height": 0.33}],
		"roughness": 0.26,
		"ranges": 7,
		"warmth": -0.08,
		"max_lake_km2": 60.0,
	},
	{
		"name": "Continent",
		"about": "Land running off every side of the map, with little coast.",
		"classic": true,
		"island_mask": false,
		"ranges": 7,
	},
]

## The full settings for one entry, with the defaults filled in.
static func settings(index: int) -> Dictionary:
	var all: Dictionary = DEFAULTS.duplicate()
	all.merge(LIST[index], true)
	return all
