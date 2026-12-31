#!/usr/bin/env python3
"""Turns the research workbook in reference/ into the data the game reads.

    python3 tools/make_sheet_data.py

writes data/religion/*.json. tools/sheet/places.txt says where each place in the
workbook sits in the game. Needs openpyxl. Run tools/make_peloponnesian_war.py
and tools/make_full_war.py afterwards if the places changed.
"""
import json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BOOK = os.path.join(ROOT, "reference", "Cults and temples of Greece and Western Anatolia.xlsx")
OUT = os.path.join(ROOT, "data", "religion")

def tabs():
    import openpyxl
    out = {}
    for ws in openpyxl.load_workbook(BOOK, data_only=True):
        rows = [["" if v is None else str(v) for v in r] for r in ws.iter_rows(values_only=True)]
        rows = [r for r in rows if any(r)]
        head = [h for h in rows[0] if h]
        out[ws.title] = [dict(zip(head, r)) for r in rows[1:]]
    return out

def placing():
    """sheet name -> (kind, game town, extra settlement or None)"""
    found = {}
    with open(os.path.join(ROOT, "tools", "sheet", "places.txt")) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            m = re.match(r"^(.*?) \+ ([\d.]+) ([\d.]+) (\d+) (\w) (.*)$", line)
            if m:
                name, lon, lat, people, side, rest = m.groups()
                extra = {}
                a = re.search(r" as=(.*)$", rest)
                if a:
                    extra["as"], rest = a.group(1), rest[:a.start()]
                of = re.search(r" of=(\S+)", rest)
                if of:
                    extra["of"], rest = of.group(1), rest[:of.start()]
                town = extra.get("as", name)
                s = {"name": town, "at": [float(lon), float(lat)], "population": int(people),
                     "culture": "Hellenic", "side": side, "subculture": rest, "guessed": True}
                if "of" in extra:
                    s["colony_of"] = s["subject_of"] = extra["of"]
                found[name] = ("town", town, s)
            elif " @ " in line:
                name, town = line.split(" @ ")
                found[name] = ("near", town, None)
            elif " = " in line:
                name, town = line.split(" = ")
                found[name] = ("town", town, None)
            elif line.endswith(" -"):
                found[line[:-2]] = ("none", "", None)
    return found

# Words in the workbook's god names -> the cult the game plays them as. The
# first that matches the first god named wins.
CULT_WORDS = [
    ("Kore", "Demeter and Kore"), ("Demeter", "Demeter and Kore"), ("Persephone", "Demeter and Kore"),
    ("Athena", "Athena Polias"), ("Apollo", "Apollo Delphinios"), ("Zeus Ammon", "Ammon"), ("Zeus", "Zeus Olympios"),
    ("Poseidon", "Poseidon Soter"), ("Artemis", "Artemis Agrotera"), ("Hera(?!cl)", "Hera"), ("Dionys", "Dionysian Rites"),
    ("Heracles", "Herakles"), ("Aphrodite", "Aphrodite"), ("Ascl|Askl", "Asklepios"), ("Hephaest", "Hephaistos"),
    ("Hermes", "Hermes"), ("Pan$|Pan;", "Pan"), ("Ares|Enodia|Mamers", "Ares"), ("Hades", "Hades Plouton"),
    ("Nemesis", "Nemesis"), ("Helios|sun god", "Helios"), ("Great Gods|Kabeiroi", "The Great Gods"),
    ("Jupiter", "Jupiter Optimus Maximus"), ("Uni|Tinia|Feronia", "Uni"), ("Diana|Mefitis", "Italic Gods"),
    ("Baal|Astarte", "Baal and Astarte"), ("Bendis|Thracian", "Bendis"), ("Cybele|Mother", "Great Mother"),
    ("Ahura|Persian|Anait", "Persian Gods"), ("Trqqas|Malija|Eni |Pandaros", "Lycian Gods"),
    ("Karios|Kaunios|Labraundos|Sinuri|Carian|Osogoa|Lepsynos|Hemithea", "Carian Zeus"),
    ("Palikoi|Hybla", "Sicel Gods"), ("Zis", "Italic Gods"), ("Eileithyia|Britomartis|Diktynna", "Artemis Agrotera"),
    ("Leto", "Apollo Delphinios"), ("Priapos", "Dionysian Rites"), ("Eros", "Aphrodite"),
    ("Ajax|Amphi|Achilles|Hero|hero|Protesilaos|Trophonios|Agamemnon|Siren|Nike|Charites|Hebe|Ino|River", "Heroes"),
]

def cult_of(text):
    """The game's cult for "Held above the others", or "" if the sheet can't say."""
    if not text or re.match(r"(Unclear|Not known|Same |Varies|As their)", text) and "perhaps" not in text:
        return ""
    text = re.sub(r"^Unclear, perhaps ", "", text)
    first = re.split(r";| or | and (?!Kore)|/", text)[0]
    for part in (first, text):
        for word, cult in CULT_WORDS:
            if re.search(word, part):
                return cult
    return ""

def main():
    book, where = tabs(), placing()
    os.makedirs(OUT, exist_ok=True)
    places, added, missing = {}, [], []
    for r in book["War-era places"]:
        name = r["Place"]
        plain = re.sub(r"\s*\(.*?\)", "", name)
        kind, town, extra = where.get(name, ("town", None, None))
        if kind == "none":
            continue
        if town is None:
            town = plain
            missing.append(plain)
        if extra:
            added.append(extra)
        entry = {"sheet": name, "region": r["Region"], "group": r["Greek group"],
                 "held": r["Held above the others"], "cult": cult_of(r["Held above the others"]),
                 "temples": r["Temples and sanctuaries in the war"], "others": r["Other gods and heroes"],
                 "worship": r["Form of worship"], "war": r["What happened in the war"], "known": r["Known for"],
                 "origin": r["Origin or mother city"], "government": r["Government"],
                 "certain": r["Certainty"], "doubt": r["What is unsure or a guess"]}
        entry = {k: v for k, v in entry.items() if v}
        if kind == "town":
            entry["festivals_at"] = sorted({name, plain, town})
            places.setdefault(town, {}).update(entry)
        else:
            places.setdefault(town, {}).setdefault("near", []).append(
                {**entry, "festivals_at": sorted({name, plain})})
    def rows(tab, keys):
        return [{short: r.get(long, "") for long, short in keys if r.get(long, "")} for r in book[tab]]
    festivals = rows("Festivals and quirks", [("Place", "place"), ("Festival or custom", "name"), ("Type", "type"),
        ("When", "when"), ("What people did or believed", "what"), ("God or hero", "god"),
        ("Certainty", "certain"), ("What is unsure or a guess", "doubt")])
    data = {
        "places": places,
        "festivals": festivals,
        "gods": rows("Gods and offerings", [("God", "name"), ("Main role", "role"),
            ("Animal most often given", "offering"), ("Worshipped strongly by", "by"), ("Useful when", "useful"),
            ("Certainty", "certain")]),
        "groups": rows("Greek groups", [("Group", "name"), ("Kind of group", "kind"),
            ("Where they lived in the war", "lived"), ("Dialect", "dialect"),
            ("Tribes or social divisions", "divisions"), ("Gods and festivals that marked them", "gods"),
            ("Shared shrine or league", "shrine"), ("Usual side in the war", "side"),
            ("Certainty", "certain"), ("What is unsure or a guess", "doubt")]),
        "foreign_temples": rows("Foreign temples", [("Place", "place"), ("People", "people"),
            ("God or goddess", "god"), ("Temple or shrine", "temple"), ("Standing in 431-404?", "standing"),
            ("Certainty", "certain")]),
    }
    for name, value in data.items():
        with open(os.path.join(OUT, name + ".json"), "w") as f:
            json.dump(value, f, ensure_ascii=False, indent=1)
    with open(os.path.join(OUT, "added_places.json"), "w") as f:
        json.dump(added, f, ensure_ascii=False, indent=1)
    print(len(places), "towns described,", len(added), "towns to add,", len(festivals), "customs")
    game = set()
    for path in ("maps/scenarios/peloponnesian_war_full.json",):
        with open(os.path.join(ROOT, path)) as f:
            game = {p["name"] for p in json.load(f)["settlements"]}
    game |= {a["name"] for a in added}
    print("not on the map:", sorted(set(places) - game))
    print("no god:", sorted(t for t, p in places.items() if p.get("held") and not p.get("cult")))

main()
