#!/usr/bin/env python3
"""Writes maps/scenarios/peloponnesian_war_full.json: the war map widened to take
in Sicily and southern Italy, as a turned rectangle.

Run after the Greece map exists. Give the land-10m.json file of the world-atlas
package (Natural Earth, public domain) as the only argument. Everything east of
Italy comes from the Greece map, so change that first and run this again.
"""
import json, math, os, sys

ROOT = os.path.join(os.path.dirname(__file__), "..", "maps")
OUT = os.path.join(ROOT, "scenarios", "peloponnesian_war_full.json")
CLIP = (10.5, 32.5, 32.5, 45.0)  # west, south, east, north: wider than the frame
TURN = 5.0                       # degrees anticlockwise, to lay the theatre level
# Places the frame has to take in.
KEEP = [(12.4, 37.9), (15.1, 36.65), (24.5, 34.95), (26.3, 35.05), (28.2, 36.0), (30.5, 36.3),
        (29.1, 41.2), (24.0, 41.3), (14.0, 40.9), (19.4, 41.4), (16.2, 41.9), (12.3, 42.0)]
MARGIN = 0.3
# Cells per degree of latitude are kept as on the Greece map, which is this wide.
GREECE_ACROSS = (30.8 - 19.2) * math.cos(math.radians((41.9 + 34.7) / 2))

def frame():
    lat0 = 40.3
    k = math.cos(math.radians(lat0))
    t = math.radians(TURN)
    q = [(x * k * math.cos(t) - y * math.sin(t), x * k * math.sin(t) + y * math.cos(t)) for x, y in KEEP]
    x0, x1 = min(p[0] for p in q) - MARGIN, max(p[0] for p in q) + MARGIN
    y0, y1 = min(p[1] for p in q) - MARGIN, max(p[1] for p in q) + MARGIN
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    centre = [(cx * math.cos(t) + cy * math.sin(t)) / k, -cx * math.sin(t) + cy * math.cos(t)]
    return {"centre": [round(centre[0], 4), round(centre[1], 4)], "width": round(x1 - x0, 3),
            "height": round(y1 - y0, 3), "turn": TURN, "like": round(GREECE_ACROSS, 4)}

def inside(f, lon, lat):
    k = math.cos(math.radians(f["centre"][1]))
    t = math.radians(f["turn"])
    x, y = (lon - f["centre"][0]) * k, lat - f["centre"][1]
    rx, ry = x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t)
    return abs(rx) < f["width"] / 2 and abs(ry) < f["height"] / 2

def rings(path):
    """The outer ring of every landmass, as [lon, lat] lists."""
    topo = json.load(open(path))
    sx, sy = topo["transform"]["scale"]
    tx, ty = topo["transform"]["translate"]
    arcs = []
    for arc in topo["arcs"]:
        x = y = 0
        line = []
        for dx, dy in arc:
            x += dx
            y += dy
            line.append((x * sx + tx, y * sy + ty))
        arcs.append(line)
    out = []
    def polygon(p):
        ring = []
        for i in p[0]:
            a = arcs[i] if i >= 0 else arcs[~i][::-1]
            ring.extend(a[1:] if ring else a)
        out.append(ring[:-1])
    for g in topo["objects"]["land"]["geometries"]:
        for p in (g["arcs"] if g["type"] == "MultiPolygon" else [g["arcs"]]):
            polygon(p)
    return out

def clip(ring):
    w, s, e, n = CLIP
    for axis, limit, keep_less in ((0, w, False), (0, e, True), (1, s, False), (1, n, True)):
        out = []
        for i, b in enumerate(ring):
            a = ring[i - 1]
            ina = (a[axis] <= limit) == keep_less
            inb = (b[axis] <= limit) == keep_less
            if ina != inb:
                t = (limit - a[axis]) / (b[axis] - a[axis])
                cut = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
                cut[axis] = limit
                out.append(tuple(cut))
            if inb:
                out.append(b)
        ring = out
        if not ring:
            break
    return ring

def simplify(line, tolerance):
    if len(line) < 3:
        return line
    (ax, ay), (bx, by) = line[0], line[-1]
    dx, dy = bx - ax, by - ay
    length = math.hypot(dx, dy)
    far, at = 0.0, 0
    for i in range(1, len(line) - 1):
        px, py = line[i]
        d = abs(dx * (ay - py) - dy * (ax - px)) / length if length else math.hypot(px - ax, py - ay)
        if d > far:
            far, at = d, i
    if far <= tolerance:
        return [line[0], line[-1]]
    return simplify(line[:at + 1], tolerance)[:-1] + simplify(line[at:], tolerance)

def area(ring):
    return abs(sum(ring[i - 1][0] * p[1] - p[0] * ring[i - 1][1] for i, p in enumerate(ring))) / 2

def main():
    sys.setrecursionlimit(20000)
    greece = json.load(open(os.path.join(ROOT, "scenarios", "peloponnesian_war.json")))
    sicily = json.load(open(os.path.join(ROOT, "sicily.json")))
    f = frame()
    land = []
    for ring in rings(sys.argv[1]):
        ring = clip(ring)
        if len(ring) < 3 or area(ring) < 0.0006:
            continue
        closed = simplify(ring + [ring[0]], 0.012)[:-1]
        if len(closed) >= 3:
            land.append([[round(x, 4), round(y, 4)] for x, y in closed])
    land += greece["land"][-2:]  # Delos and Sphacteria, drawn larger than life

    data = dict(greece)
    data["name"] = "The Peloponnesian War, full theatre"
    data["about"] = "431 BC: the war with Sicily and southern Italy."
    data["bounds"] = {"west": CLIP[0], "south": CLIP[1], "east": CLIP[2], "north": CLIP[3]}
    data["frame"] = f
    data["land"] = land
    for key in ["ridges", "rivers", "lakes", "regions", "peaks", "highlands", "deposits"]:
        data[key] = greece.get(key, []) + sicily.get(key, [])
    def ridge(height, width, *points):
        return {"height_m": height, "width_km": width, "points": [list(p) for p in points]}
    data["ridges"] = data["ridges"] + [
        ridge(2200, 45, (13.0, 42.5), (13.6, 42.1), (14.1, 41.7), (14.9, 41.15), (15.4, 40.6)),
        ridge(1800, 35, (15.4, 40.6), (15.9, 40.2), (16.2, 39.8), (16.4, 39.35)),
        ridge(1500, 26, (16.4, 39.1), (16.3, 38.7), (15.9, 38.15))]
    data["cultures"] = greece["cultures"] + sicily.get("cultures", [])

    names = {p["name"] for p in greece["settlements"]}
    places = list(greece["settlements"])
    later = {"Tauromenium", "Tyndaris", "Lilybaeum", "Halaesa"}  # founded after 431
    rename = {"Syracusae": "Syracuse", "Naxos": "Naxos in Sicily", "Heraclea Minoa": "Minoa"}
    allies = {"Rhegium", "Leontini"}
    for p in sicily["settlements"]:
        if p["name"] in later:
            continue
        q = {"name": rename.get(p["name"], p["name"]), "at": p["at"], "population": p["population"],
             "culture": "Hellenic", "side": "A" if p["name"] in allies else "N"}
        if p.get("colony_of"):
            q["colony_of"] = rename.get(p["colony_of"], p["colony_of"])
        places.append(q)
    # name, lon, lat, people (all rounded guesses), side
    for name, lon, lat, people, side in [
            ("Rhegium", 15.66, 38.11, 15000, "A"), ("Locri", 16.26, 38.23, 14000, "N"),
            ("Croton", 17.12, 39.08, 30000, "N"), ("Thurii", 16.49, 39.72, 15000, "N"),
            ("Metapontum", 16.82, 40.38, 15000, "N"), ("Taras", 17.24, 40.47, 35000, "N"),
            ("Heraclea in Italy", 16.69, 40.23, 8000, "N"), ("Elea", 15.155, 40.16, 8000, "N"),
            ("Poseidonia", 15.01, 40.42, 12000, "N"), ("Neapolis", 14.26, 40.85, 20000, "N"),
            ("Cumae", 14.055, 40.848, 10000, "N"), ("Capua", 14.25, 41.08, 20000, "N"),
            ("Rome", 12.49, 41.89, 35000, "N"), ("Brundisium", 17.94, 40.63, 6000, "N")]:
        places.append({"name": name, "at": [lon, lat], "population": people, "culture": "Hellenic", "side": side})
    for p in places:
        if p["name"] not in names:
            p["guessed"] = True
    have = {p["name"] for p in places}
    with open(os.path.join(ROOT, "..", "data", "religion", "added_places.json")) as added:
        places += [p for p in json.load(added) if p["name"] not in have]
    data["settlements"] = [p for p in places if inside(f, *p["at"])]
    with open(OUT, "w") as out:
        json.dump(data, out, separators=(",", ":"))
    print(len(data["settlements"]), "of", len(places), "places,", len(land), "coasts,", f, os.path.getsize(OUT))

main()
