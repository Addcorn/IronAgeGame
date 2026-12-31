#!/usr/bin/env python3
"""Writes maps/scenarios/peloponnesian_war.json (431 BC).

The coastline comes from Natural Earth (public domain) by way of the world-atlas
package; pass the clipped outlines as the first argument. Positions are real,
populations are rounded modern estimates, and anything invented is flagged.
"""
import json, math, sys, os

LAND = json.load(open(sys.argv[1]))
OUT = os.path.join(os.path.dirname(__file__), "..", "maps", "scenarios", "peloponnesian_war.json")
BOUNDS = {"west": 19.2, "east": 30.8, "south": 34.7, "north": 41.9}

# name lon lat population [culture] ; side: D = Delian League, P = Peloponnesian
# League, A = ally of Athens outside the tribute, N = neutral. Lower-case
# suffix "*" marks a figure that is largely a guess.
PLACES = """
Athens 23.727 37.975 110000 D
Piraeus 23.643 37.943 35000 D colony=Athens
Eleusis 23.539 38.043 8000 D colony=Athens
Acharnae 23.735 38.083 9000 D colony=Athens
Marathon 23.955 38.150 5000 D colony=Athens
Thorikos 24.055 37.735 8000 D colony=Athens
Salamis 23.495 37.950 6000 D colony=Athens
Oropus 23.800 38.300 3000 D
Aegina 23.428 37.750 12000 D
Chalcis 23.600 38.463 16000 D
Eretria 23.795 38.398 15000 D
Histiaea 23.095 38.955 6000 D
Carystus 24.420 38.015 6000 D
Scyros 24.565 38.905 3000 D
Hephaestia 25.400 39.965 5000 D
Myrina 25.070 39.875 4000 D
Imbros 25.900 40.180 3000 D
Samothrace 25.505 40.500 3500 D Thracian
Thasos 24.715 40.780 18000 D
Andros 24.935 37.835 7000 D
Tenos 25.162 37.540 6000 D
Delos 25.268 37.397 1500 D
Ceos 24.335 37.645 5000 D
Siphnos 24.715 36.970 4500 D
Paros 25.150 37.085 10000 D
Naxos 25.376 37.105 11000 D
Ios 25.285 36.722 1500 D
Amorgos 25.900 36.830 3500 D
Mytilene 26.550 39.100 30000 D
Methymna 26.175 39.368 8000 D
Chios 26.135 38.368 35000 D
Samos 26.945 37.690 35000 D
Cos 27.285 36.890 12000 D
Ialysus 28.140 36.400 9000 D
Camirus 27.920 36.335 8000 D
Lindus 28.085 36.090 9000 D
Carpathos 27.140 35.510 2000 D
Phocaea 26.755 38.670 5000 D
Cyme 26.940 38.760 9000 D
Clazomenae 26.770 38.360 7000 D
Erythrae 26.480 38.385 11000 D
Teos 26.785 38.178 9000 D
Colophon 27.140 38.115 9000 D
Ephesus 27.340 37.940 22000 D
Priene 27.298 37.660 4000 D
Miletus 27.278 37.530 22000 D
Halicarnassus 27.424 37.038 11000 D
Cnidus 27.375 36.685 9000 D
Caunus 28.622 36.827 5000 D
Phaselis 30.550 36.525 5000 D
Assos 26.337 39.490 4000 D
Antandros 26.780 39.580 3000 D
Sigeum 26.180 39.990 2000 D
Abydos 26.420 40.200 7000 D
Lampsacus 26.690 40.350 11000 D
Cyzicus 27.890 40.385 18000 D
Chalcedon 29.040 40.980 10000 D
Byzantium 28.975 41.010 30000 D
Selymbria 28.250 41.080 5000 D
Perinthus 27.955 40.970 11000 D
Sestos 26.400 40.240 5000 D
Cardia 26.700 40.540 4000 D
Aenus 26.085 40.725 9000 D
Maronea 25.520 40.880 10000 D
Abdera 24.975 40.935 17000 D
Eion 23.900 40.780 2000 D
Amphipolis 23.845 40.825 11000 D
Stagira 23.750 40.590 3500 D
Acanthus 23.880 40.400 8000 D
Torone 23.905 39.985 5000 D
Mende 23.420 39.960 7000 D
Scione 23.535 39.945 5000 D
Methone 22.585 40.460 3500 D
Corcyra 19.920 39.608 40000 A
Zacynthus 20.897 37.787 14000 A
Cranii 20.505 38.170 7000 A
Naupactus 21.830 38.393 7000 A
Plataea 23.272 38.220 4000 A
Stratus 21.320 38.665 8000 A
Larissa 22.420 39.640 20000 A
Pharsalus 22.385 39.295 12000 A
Pherae 22.740 39.385 11000 A
Sparta 22.430 37.075 35000 P
Amyclae 22.450 37.040 5000 P colony=Sparta
Gytheion 22.562 36.758 5000 P colony=Sparta
Helos 22.700 36.830 3000 P colony=Sparta
Sellasia 22.440 37.170 2500 P colony=Sparta
EpidaurusLimera 23.040 36.720 4000 P colony=Sparta
Cythera 23.000 36.265 3500 P colony=Sparta
Messene 21.920 37.175 6000 P colony=Sparta
Thuria 22.040 37.080 4000 P colony=Sparta
Cyparissia 21.670 37.250 2500 P colony=Sparta
Mothone 21.705 36.815 3000 P colony=Sparta
Corinth 22.878 37.906 60000 P
Megara 23.345 37.998 28000 P
Sicyon 22.710 37.985 20000 P
Phlius 22.660 37.850 9000 P
Epidaurus 23.160 37.633 9000 P
Troezen 23.360 37.500 7000 P
Hermione 23.250 37.385 5000 P
Elis 21.375 37.890 22000 P
Olympia 21.630 37.638 1200 P
Lepreum 21.720 37.440 4000 P
Tegea 22.420 37.455 16000 P
Mantinea 22.392 37.618 14000 P
OrchomenusArcadia 22.310 37.725 5000 P
Heraea 21.860 37.610 4000 P
Pellene 22.550 38.050 6000 P
Thebes 23.319 38.322 30000 P
Tanagra 23.535 38.315 10000 P
Thespiae 23.155 38.300 9000 P
OrchomenusBoeotia 22.975 38.492 9000 P
Haliartus 23.090 38.375 4000 P
Coronea 22.955 38.395 4000 P
Opus 23.035 38.645 7000 P
Elateia 22.765 38.630 5000 P
Amphissa 22.378 38.525 7000 P
Ambracia 20.985 39.160 18000 P
Leucas 20.710 38.830 9000 P
Anactorium 20.760 38.940 4000 P
Potidaea 23.330 40.195 7000 P
Olynthus 23.355 40.295 10000 P
Argos 22.722 37.632 32000 N
Patrae 21.735 38.245 7000 N
Aegium 22.085 38.248 6000 N
Dyme 21.550 38.140 5000 N
Delphi 22.501 38.482 2500 N
Thermum 21.670 38.575 3000 N
Trachis 22.480 38.830 4000 N
Tricca 21.770 39.555 6000 N
Pagasae 22.840 39.305 4000 N
Dodona 20.787 39.546 1800 N Illyrian
Phoenice 20.060 39.915 5000 N Illyrian
Apollonia 19.475 40.720 11000 N
Epidamnus 19.455 41.315 14000 N
Lychnidos 20.800 41.115 3000 N Illyrian
Aegae 22.320 40.480 10000 N
Pella 22.524 40.760 7000 N
Pydna 22.580 40.370 5000 N
Dium 22.490 40.170 4000 N
Beroea 22.200 40.520 5000 N
Therme 22.940 40.630 6000 N
Heraclea 23.050 41.200 3000 N Thracian*
Uscudama 26.555 41.675 5000 N Thracian*
Cypsela 26.085 40.915 2500 N Thracian*
Melos 24.425 36.740 4000 N
Thera 25.475 36.365 3500 N
Astypalaea 26.355 36.545 1500 N
Cnossus 25.163 35.298 20000 N
Gortyn 24.947 35.063 18000 N
Lyctus 25.370 35.210 8000 N
Cydonia 24.018 35.512 10000 N
Phaestus 24.815 35.052 5000 N
Praesus 26.070 35.125 3000 N
Sardis 28.040 38.488 30000 N Persian
Dascylium 28.050 40.130 6000 N Persian
Magnesia 27.530 37.852 7000 N
Smyrna 27.150 38.440 3000 N
Pergamum 27.183 39.130 4000 N Persian*
Adramyttium 26.970 39.500 4000 N Persian*
Gordium 30.000 39.650 4000 N Persian*
Celaenae 30.170 38.070 8000 N Persian
Colossae 29.260 37.790 5000 N Persian
Alabanda 27.985 37.590 4000 N Persian*
Xanthus 29.320 36.355 5000 N Persian
Pylos 21.7 36.95 600 P colony=Sparta
Decelea 23.775 38.15 2000 D colony=Athens
Oeniadae 21.2 38.41 5000 N
Pale 20.43 38.21 4000 A
Same 20.65 38.25 4000 A
Pronni 20.73 38.12 2500 A
"""

FANTASY = {  # race by rough region, fantasy mode only: west, south, east, north
    "Centaur": [(21.5, 39.0, 23.2, 39.85)],
    "Minotaur": [(23.3, 34.7, 26.5, 35.75)],
    "Triton": [(24.2, 36.2, 26.1, 37.95), (26.5, 35.3, 28.4, 37.0), (19.4, 37.6, 21.0, 39.9)],
    "Goblin": [(23.0, 40.95, 27.0, 41.9), (19.6, 40.7, 21.6, 41.9)],
}

def places():
    out, guesses = [], set()
    for line in PLACES.strip().split("\n"):
        parts = line.split()
        name, lon, lat, pop, side = parts[:5]
        s = {"name": name.replace("EpidaurusLimera", "Epidaurus Limera").replace("OrchomenusArcadia", "Orchomenus in Arcadia")
             .replace("OrchomenusBoeotia", "Orchomenus"), "at": [float(lon), float(lat)], "population": int(pop),
             "culture": "Hellenic", "side": side}
        for extra in parts[5:]:
            if extra.startswith("colony="):
                s["colony_of"] = extra[7:]
            else:
                s["culture"] = extra.rstrip("*")
                if extra.endswith("*"):
                    s["guessed"] = True
        for race, boxes in FANTASY.items():
            if any(w <= s["at"][0] <= e and so <= s["at"][1] <= n for w, so, e, n in boxes):
                s["fantasy_race"] = race
        out.append(s)
    return out + sheet_places(BOUNDS["west"], BOUNDS["east"])

def sheet_places(west, east):
    """The smaller places of the research workbook, between these longitudes."""
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "religion", "added_places.json")) as f:
        return [p for p in json.load(f) if west <= p["at"][0] <= east]

def land():
    out = [[[round(x, 4), round(y, 4)] for x, y in o["p"]] for o in LAND if o["a"] > 2.0]
    # Delos is too small to show at this scale, so it is drawn larger than life.
    out.append([[round(25.268 + 0.045 * math.cos(k / 10 * math.tau), 4),
                 round(37.397 + 0.04 * math.sin(k / 10 * math.tau), 4)] for k in range(10)])
    # Sphacteria too, off Pylos.
    out.append([[21.648, 36.962], [21.668, 36.958], [21.672, 36.93], [21.668, 36.9], [21.652, 36.895], [21.644, 36.93]])
    return out

def ridge(height, width, *pts):
    return {"height_m": height, "width_km": width, "points": [list(p) for p in pts]}

RIDGES = [  # Pindus, Olympus and the other ranges
    ridge(2300, 40, (20.7, 40.6), (21.1, 40.1), (21.2, 39.7), (21.4, 39.2), (21.8, 38.85)),
    ridge(2500, 22, (22.35, 40.1), (22.35, 40.0)), ridge(1700, 16, (22.7, 39.8), (22.85, 39.65), (23.05, 39.4)),
    ridge(2100, 26, (22.0, 38.65), (22.4, 38.6), (22.65, 38.52)), ridge(1100, 14, (23.2, 38.17), (23.6, 38.17)),
    ridge(2000, 22, (22.15, 38.0), (22.4, 37.95)), ridge(1900, 24, (21.75, 37.97), (22.0, 37.95)),
    ridge(2100, 16, (22.33, 37.2), (22.36, 36.95), (22.42, 36.65)), ridge(1500, 18, (22.6, 37.35), (22.7, 37.05), (22.9, 36.75)),
    ridge(1400, 16, (23.75, 38.65), (23.9, 38.55)), ridge(2100, 45, (23.6, 41.8), (24.5, 41.6), (25.3, 41.45)),
    ridge(1700, 20, (24.0, 40.95), (24.15, 40.9)), ridge(2200, 25, (23.9, 35.33), (24.1, 35.3)),
    ridge(2300, 18, (24.65, 35.23), (24.9, 35.22)), ridge(1900, 18, (25.4, 35.17), (25.55, 35.12)),
    ridge(1600, 25, (27.9, 38.35), (28.6, 38.3)), ridge(1300, 18, (27.4, 37.95), (28.6, 37.92)),
    ridge(1600, 22, (26.7, 39.7), (27.1, 39.68)), ridge(2500, 40, (29.2, 37.0), (29.8, 36.6), (30.3, 36.9)),
    ridge(2000, 35, (21.0, 41.6), (21.7, 41.0), (21.8, 40.3)),
]

def river(size, *pts):
    return {"size": size, "points": [list(p) for p in pts]}

RIVERS = [
    river("large", (21.2, 39.75), (21.55, 39.55), (22.0, 39.6), (22.42, 39.65), (22.68, 39.93)),
    river("large", (21.2, 39.7), (21.3, 39.1), (21.4, 38.7), (21.12, 38.33)),
    river("medium", (22.2, 37.4), (21.95, 37.62), (21.65, 37.62), (21.43, 37.61)),
    river("medium", (22.2, 37.35), (22.43, 37.1), (22.6, 36.9), (22.68, 36.8)),
    river("large", (21.6, 41.85), (22.3, 41.35), (22.55, 40.9), (22.72, 40.52)),
    river("large", (23.1, 41.85), (23.35, 41.3), (23.6, 40.95), (23.88, 40.78)),
    river("medium", (23.9, 41.85), (24.4, 41.3), (24.75, 40.87)),
    river("large", (26.55, 41.85), (26.55, 41.65), (26.35, 41.2), (26.05, 40.75)),
    river("large", (30.0, 38.07), (29.2, 37.9), (28.3, 37.85), (27.6, 37.75), (27.2, 37.52)),
    river("medium", (29.6, 38.8), (28.6, 38.55), (27.7, 38.6), (26.9, 38.6)),
    river("medium", (27.6, 39.2), (27.2, 39.08), (26.95, 38.95)),
    river("medium", (22.0, 38.95), (22.3, 38.86), (22.6, 38.87)),
    river("medium", (22.5, 38.6), (22.85, 38.55), (23.05, 38.45)),
]

LAKES = [[[23.0, 38.48], [23.18, 38.46], [23.16, 38.39], [23.0, 38.42]],
         [[21.45, 38.58], [21.65, 38.56], [21.62, 38.53], [21.46, 38.55]],
         [[20.68, 41.15], [20.78, 41.1], [20.75, 40.9], [20.65, 40.95]],
         [[23.0, 40.68], [23.6, 40.7], [23.55, 40.62], [23.05, 40.62]]]

def deposit(kind, lon, lat, richness="good", note="", radius=3.0):
    return {"type": kind, "at": [lon, lat], "richness": richness, "radius_km": radius, "note": note}

DEPOSITS = [
    deposit("silver", 24.05, 37.74, "rich", "Laurion mines", 5), deposit("marble", 23.87, 38.08, "rich", "Pentelikon"),
    deposit("marble", 25.17, 37.05, "rich", "Parian marble"), deposit("marble", 25.45, 37.1, "good", "Naxos"),
    deposit("marble", 24.7, 40.7, "good", "Thasos"), deposit("gold", 24.7, 40.75, "good", "Thasos workings"),
    deposit("gold", 24.1, 40.92, "rich", "Pangaion"), deposit("silver", 24.05, 40.9, "rich", "Pangaion"),
    deposit("silver", 24.7, 36.98, "good", "Siphnos"), deposit("gold", 24.69, 36.96, "poor", "Siphnos"),
    deposit("gold", 28.05, 38.42, "rich", "Pactolus sands"), deposit("copper", 23.62, 38.55, "good", "Euboea"),
    deposit("iron", 23.65, 38.6, "good", "Euboea"), deposit("iron", 22.42, 36.55, "good", "Laconian ore", 5),
    deposit("iron", 24.45, 37.15, "rich", "Seriphos"), deposit("iron", 23.3, 40.5, "good", "Chalcidice"),
    deposit("iron", 28.9, 36.9, "good", "Carian ore"), deposit("copper", 22.9, 37.85, "poor", "Corinthia"),
    deposit("marble", 22.42, 36.45, "good", "Taenaron"), deposit("stone", 22.9, 37.9, "rich", "Corinth limestone"),
    deposit("clay", 22.87, 37.93, "rich", "Corinthian clay"), deposit("clay", 23.72, 37.99, "rich", "Kerameikos"),
    deposit("salt_pans", 23.6, 38.02, "good", "Saronic pans"), deposit("salt_pans", 21.4, 38.35, "good", "Missolonghi"),
    deposit("salt_pans", 26.8, 38.55, "good", "Hermus mouth"), deposit("salt_pans", 28.9, 41.0, "poor", "Propontis"),
    deposit("grapes", 26.0, 38.4, "rich", "Chian wine"), deposit("grapes", 24.65, 40.72, "rich", "Thasian wine"),
    deposit("grapes", 26.3, 39.2, "good", "Lesbian wine"), deposit("grapes", 24.4, 35.3, "good", "Cretan wine"),
    deposit("shellfish", 23.05, 36.2, "rich", "Purple of Cythera"), deposit("shellfish", 23.27, 37.36, "good", "Purple of Hermione"),
    deposit("timber", 22.2, 40.35, "rich", "Macedonian timber", 12), deposit("timber", 24.3, 41.3, "rich", "Thracian forests", 14),
    deposit("timber", 22.1, 37.7, "good", "Arcadian woods", 9), deposit("timber", 21.3, 39.6, "rich", "Pindus forests", 14),
    deposit("timber", 26.9, 39.7, "rich", "Mount Ida", 10), deposit("timber", 24.0, 35.3, "good", "Cretan cypress", 8),
    deposit("fish", 29.0, 41.08, "rich", "Bosporus tunny", 6), deposit("fish", 27.6, 40.55, "good", "Propontis", 8),
]

def region(kind, *pts):
    return {"type": kind, "polygon": [list(p) for p in pts]}

REGIONS = [region("plains", (21.7, 39.75), (22.8, 39.8), (22.8, 39.2), (21.8, 39.2)),
           region("plains", (22.9, 38.5), (23.6, 38.42), (23.6, 38.22), (23.0, 38.25)),
           region("plains", (21.3, 38.0), (21.7, 37.95), (21.65, 37.6), (21.35, 37.65)),
           region("plains", (21.85, 37.2), (22.1, 37.2), (22.1, 36.98), (21.9, 37.0)),
           region("forest", (23.9, 41.6), (25.2, 41.5), (25.0, 41.2), (24.0, 41.25)),
           region("scrub", (23.7, 38.1), (24.05, 38.0), (24.0, 37.7), (23.8, 37.85)),
           region("marsh", (23.02, 38.5), (23.22, 38.46), (23.2, 38.38), (23.05, 38.4))]

def main():
    data = {"format": "ironage-map", "name": "The Peloponnesian War",
            "about": "431 BC: Athens and the Delian League against Sparta and her allies.",
            "bounds": BOUNDS, "warmth": 0.1, "wetness": -0.02, "base_height_m": 200, "coast_roughness": 1,
            "fill_villages": True, "culture": "Hellenic",
            "cultures": [{"culture": "Thracian", "polygon": [[23.3, 41.9], [28.5, 41.9], [27.5, 41.15], [23.6, 41.05]]},
                         {"culture": "Illyrian", "polygon": [[19.2, 41.9], [21.2, 41.9], [21.0, 40.2], [19.2, 39.9]]},
                         {"culture": "Persian", "polygon": [[27.8, 40.1], [30.8, 40.6], [30.8, 37.2], [27.9, 37.4]]}],
            "land": land(), "ridges": RIDGES, "rivers": RIVERS, "lakes": LAKES, "regions": REGIONS,
            "deposits": DEPOSITS, "no_random": ["tin", "gold", "silver"], "settlements": places()}
    with open(OUT, "w") as f:
        json.dump(data, f, separators=(",", ":"))
    print(len(data["settlements"]), sum(s["population"] for s in data["settlements"]), os.path.getsize(OUT))

main()
