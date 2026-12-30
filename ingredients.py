"""
Ingredient name clean-up shared by scheduler.py (shopping_list.txt) and the
web planner, so both produce the same de-duplicated shopping list.

Merges:
  - case differences            "bay leaf"  / "Bay Leaf"
  - simple plurals              "Tomato"    / "Tomatoes", "Cardamom" / "Cardamoms"
  - typos and synonyms (ALIASES) "Avacado"  -> "Avocado", "Rajma" -> "Kidney Beans"
"""

# Lowercased name -> the name it should be listed as.
# Add an entry here when two different names mean the same thing to buy.
ALIASES = {
    "avacado": "Avocado",
    "aubergine": "Eggplant",
    "bhindi": "Okra",
    "borocolli": "Broccoli",
    "rajma": "Kidney Beans",
    "coriander leaves": "Coriander",
    "cumin seeds": "Cumin",
    "red chili powder": "Chili Powder",
}


def _clean(name):
    return " ".join(name.split())


def _capitalize(name):
    return " ".join(w[:1].upper() + w[1:] for w in name.split(" "))


def ingredient_key(name):
    """Key used to decide whether two names are the same ingredient."""
    name = _clean(name)
    name = ALIASES.get(name.lower(), name)
    key = name.lower()
    if key.endswith("oes"):
        key = key[:-2]
    elif key.endswith("s") and not key.endswith("ss") and len(key) > 4:
        key = key[:-1]
    return key


def ingredient_groups(names):
    """
    Returns {key: {"name": display name, "variants": [original spellings]}}.
    The display name is the alias target if there is one, otherwise the
    shortest spelling (so "Tomato" wins over "Tomatoes").
    """
    groups = {}
    for raw in names:
        cleaned = _clean(raw)
        if not cleaned:
            continue
        key = ingredient_key(cleaned)
        group = groups.setdefault(key, {"name": None, "variants": []})
        if cleaned not in group["variants"]:
            group["variants"].append(cleaned)

    for group in groups.values():
        alias = next((ALIASES[v.lower()] for v in group["variants"] if v.lower() in ALIASES), None)
        if alias:
            group["name"] = alias
        else:
            best = min(group["variants"], key=lambda v: (len(v), not v[:1].isupper(), v))
            group["name"] = _capitalize(best)
        group["variants"].sort()

    return groups


def dedupe_ingredients(names, vocabulary=None):
    """
    Sorted list of unique ingredient names, duplicates merged.
    vocabulary: every ingredient spelling you have (e.g. all of Meals.csv), so the
    same ingredient always gets the same display name whichever spellings are in `names`.
    """
    names = list(names)
    groups = ingredient_groups(list(vocabulary or []) + names)
    keys = {ingredient_key(n) for n in names if _clean(n)}
    return sorted((groups[k]["name"] for k in keys), key=str.lower)


def ingredient_map(names):
    """{original spelling: {"key": ..., "name": ...}} for the web planner."""
    result = {}
    for key, group in ingredient_groups(names).items():
        for variant in group["variants"]:
            result[variant] = {"key": key, "name": group["name"]}
    return result


if __name__ == "__main__":
    import csv
    import sys

    filename = sys.argv[1] if len(sys.argv) > 1 else "Meals.csv"
    names = []
    with open(filename, "r", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            names.extend(i for i in row.get("Ingredients", "").split(","))

    groups = ingredient_groups(names)
    merged = {k: g for k, g in groups.items() if len(g["variants"]) > 1}
    print(f"{len(set(_clean(n) for n in names if _clean(n)))} spellings -> {len(groups)} ingredients\n")
    for group in sorted(merged.values(), key=lambda g: g["name"].lower()):
        print(f"  {group['name']:<20} <- {', '.join(group['variants'])}")
