class_name TerrainData
extends RefCounted

# Tile ids. The order must match TERRAIN_DATA below.
enum {
	DEEP_WATER, SHALLOW_WATER, BEACH, ROCK, SNOW_PEAK,
	DESERT, SAVANNA, RAINFOREST, PLAINS, GRASSLAND, DENSE_FOREST,
	TUNDRA, TAIGA, ICE, RIVER, LAKE, SWAMP, BOG_WATER, ROAD, BRIDGE, BUILDING, MINE, HILLS, FARMLAND,
}

# [move cost (0 = impassable), colour]
const TERRAIN_DATA := [
	[0.0, "1f4e8c"], [6.0, "3a7bd5"], [1.2, "e6d59a"], [4.0, "7d7a75"], [6.0, "f4f6f8"],
	[2.0, "e0c068"], [1.2, "b5ad4f"], [2.5, "1f7a3a"], [1.0, "a8c060"], [1.0, "5a9e4b"], [3.0, "4a6b4a"],
	[1.5, "a0a890"], [2.0, "3f6b5c"], [2.0, "d5ecf5"], [5.0, "4a95e8"], [8.0, "2f6fc0"], [4.0, "55552b"], [7.0, "33453a"], [0.5, "8b5a2b"], [0.5, "c08a50"], [1.0, "b5473a"], [1.5, "2b2b2b"], [3.0, "8a8050"], [1.2, "c2ab55"],
]
