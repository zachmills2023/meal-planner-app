#!/usr/bin/env python3

import argparse
import json
import re
from fractions import Fraction
from hashlib import sha256
from pathlib import Path


COUNTRY = re.compile(r"^### (\d+)\. (.+)$", re.MULTILINE)
ENTREE = re.compile(r"^#### (\d+)\.(\d+) (.+)$", re.MULTILINE)
SECTION = re.compile(r"^(?:---|## .+)$", re.MULTILINE)
FIRST_PROTOTYPE_END = 30
APP_PROTOTYPE_END = 50
SECOND_PROTOTYPE_END = 80
THIRD_PROTOTYPE_END = 100
FOURTH_PROTOTYPE_END = 150
FOURTH_REVIEW_END = 153
FIFTH_REVIEW_END = 203
SIXTH_REVIEW_END = 253
SHOPPING_REVIEW_END = 300
SHOPPING_AMOUNT = re.compile(
    r"^(?P<amount>\d+ \d+/\d+|\d+/\d+|\d+\.\d+|\d+) "
    r"(?:(?P<unit>cups?|tbsp|tsp|lb|oz) )?(?P<name>.+)$"
)
COUNT_ITEMS = (
    (r"prepared 9-inch pie crusts?", "prepared 9-inch pie crust", "count"),
    (r"garlic cloves?", "garlic", "clove"),
    (r"(?:dried )?bay lea(?:f|ves)", "dried bay leaf", "leaf"),
    (r"thyme sprigs?", "fresh thyme", "sprig"),
    (r"culantro leaves", "fresh culantro", "leaf"),
    (r"slices bacon(?: \(about .+\))?", "bacon", "slice"),
    (r"celery stalks", "celery", "stalk"),
    (r"ears corn", "corn", "ear"),
    (r"(?:whole )?Scotch bonnet chile", "Scotch bonnet chile", "count"),
    (r"scallions", "scallion", "count"),
    (r"limes", "lime", "count"),
    (r"corn tortillas", "corn tortilla", "count"),
    (r"prepared paratha rotis", "prepared paratha roti", "count"),
    (r"large eggs?", "large egg", "count"),
    (r"slices cooked ham", "cooked ham", "slice"),
    (r"slices mozzarella", "mozzarella", "slice"),
    (r"pieces? food-safe kitchen twine", "food-safe kitchen twine", "piece"),
    (r"sheet baking parchment", "baking parchment", "sheet"),
    (r"slices prosciutto", "prosciutto", "slice"),
    (r"thick slices white sandwich bread", "thick white sandwich bread", "slice"),
    (r"slices mild melting cheese", "mild melting cheese", "slice"),
    (r"slices rye bread", "rye bread", "slice"),
    (r"slices prepared Czech bread dumplings", "prepared Czech bread dumpling", "slice"),
    (r"green cabbage leaves", "green cabbage", "leaf"),
    (r"preserved cabbage leaves", "preserved cabbage leaf", "leaf"),
    (r"preserved sour cabbage leaves", "preserved sour cabbage leaf", "leaf"),
    (r"preserved grape leaves", "preserved grape leaf", "leaf"),
    (r"dried culinary sorghum leaves", "dried culinary sorghum leaf", "leaf"),
)
SHOPPING_SUPPLIES = {
    "baking parchment",
    "food-safe kitchen twine",
    "post oak wood chunks",
    "untreated food-grade cedar grilling plank",
}
FIXED_FRYING_AMOUNTS = {
    ("guide:entree:001-3", "peanut oil"),
    ("guide:entree:021-3", "neutral frying oil"),
    ("guide:entree:028-3", "neutral frying oil"),
    ("guide:entree:031-1", "clarified butter"),
    ("guide:entree:041-2", "lard"),
    ("guide:entree:045-1", "neutral frying oil"),
    ("guide:entree:049-1", "neutral frying oil"),
    ("guide:entree:055-3", "neutral frying oil"),
    ("guide:entree:086-2", "neutral frying oil"),
    ("guide:entree:090-2", "neutral frying oil"),
    ("guide:entree:098-3", "neutral frying oil"),
}
RECIPE = re.compile(
    r"\*\*Description:\*\* (?P<description>[^\n]+)\n"
    r"\*\*Servings:\*\* (?P<servings>[^\n]+)\n"
    r"\*\*Prep time:\*\* (?P<prep>[^\n]+)\n"
    r"\*\*Cook time:\*\* (?P<cook>[^\n]+)\n"
    r"\*\*Ingredients\*\*\n(?P<ingredients>.+?)\n"
    r"\*\*Instructions\*\*\n(?P<instructions>.+?)\n"
    r"\*\*Food safety:\*\* (?P<safety>[^\n]+)\n"
    r"\*\*Sources:\*\* (?P<sources>[^\n]+)\n"
    r"\*\*Review:\*\* (?P<review>[^\n]+)",
    re.DOTALL,
)


def pending_value(text):
    return None if text.rstrip(".") == "Pending curation" else text


def shopping_ingredient(line, recipe_id):
    match = SHOPPING_AMOUNT.fullmatch(line)
    if match is None:
        raise ValueError(f"Unrecognized shopping quantity for {recipe_id}: {line}")
    if re.match(r"^(?:to\b|[–−-]|\d)", match["name"]):
        raise ValueError(f"Ambiguous shopping quantity for {recipe_id}: {line}")
    amount = sum(Fraction(part) for part in match["amount"].split())
    if amount <= 0:
        raise ValueError(f"Nonpositive shopping quantity for {recipe_id}: {line}")

    unit = match["unit"] or "count"
    if unit == "cups":
        unit = "cup"
    name = match["name"].split(",", maxsplit=1)[0]
    name = re.sub(r" \((?:optional|for the [^)]+)\)$", "", name)
    if unit == "count":
        for pattern, shopping_name, shopping_unit in COUNT_ITEMS:
            if re.fullmatch(pattern, name):
                name, unit = shopping_name, shopping_unit
                break
        else:
            name = re.sub(r"^\(3-inch\) ", "", name)
            name = re.sub(r" \(about [^)]+\)$", "", name)

    name = {
        "cold water": "water",
        "fresh water": "water",
        "freshly ground black pepper": "ground black pepper",
        "hot water": "water",
        "medium yellow onions": "medium yellow onion",
        "russet potatoes": "russet potato",
        "skin-on wild Pacific salmon fillets": "skin-on wild Pacific salmon fillet",
        "tap water": "water",
    }.get(name, name)
    kind = "food"
    if name == "water":
        kind = "pantry"
    elif name in SHOPPING_SUPPLIES:
        kind = "supply"
    frying_setup = (recipe_id, name) in FIXED_FRYING_AMOUNTS
    per_roll_twine = (
        name == "food-safe kitchen twine"
        and recipe_id in {"guide:entree:030-2", "guide:entree:064-3"}
    )

    return {
        "sourceText": line,
        "name": name,
        "quantity": int(amount) if amount.denominator == 1 else float(amount),
        "unit": unit,
        "kind": kind,
        "optional": line.endswith("(optional)"),
        "scaleWithServings": (kind != "supply" or per_roll_twine) and not frying_setup,
    }


def parse_recipe(body, country_number, entry_number, name):
    recipe_id = f"guide:entree:{country_number:03d}-{entry_number}"
    match = RECIPE.fullmatch(body.strip())
    if match is None:
        raise ValueError(f"Invalid recipe fields for {recipe_id}")

    ingredients = []
    for line in match["ingredients"].splitlines():
        if line.startswith("- ") and line[2:].strip():
            ingredients.append(line[2:])
        elif line.strip():
            raise ValueError(f"Invalid ingredient line for {recipe_id}: {line}")
    if not ingredients:
        raise ValueError(f"No ingredients for {recipe_id}")

    instructions = []
    steps = pending_value(match["instructions"])
    if steps is not None:
        for number, line in enumerate(steps.splitlines(), start=1):
            prefix = f"{number}. "
            if not line.startswith(prefix) or not line[len(prefix):].strip():
                raise ValueError(f"Invalid instruction for {recipe_id}: {line}")
            instructions.append(line[len(prefix):])

    recipe = {
        "id": recipe_id,
        "number": entry_number,
        "name": name,
        "description": match["description"],
        "servings": match["servings"],
        "prepTime": pending_value(match["prep"]),
        "cookTime": pending_value(match["cook"]),
        "ingredients": ingredients,
        "instructions": instructions,
        "foodSafety": pending_value(match["safety"]),
        "sources": pending_value(match["sources"]),
        "review": match["review"],
    }
    if (country_number - 1) * 3 + entry_number <= SHOPPING_REVIEW_END:
        if not re.fullmatch(r"[1-9]\d*", match["servings"]):
            raise ValueError(f"Prototype entrée needs a fixed yield: {recipe_id}")
        recipe["shoppingServings"] = int(match["servings"])
        recipe["shoppingIngredients"] = [
            shopping_ingredient(line, recipe_id) for line in ingredients
        ]
    return recipe


def convert(source: Path) -> dict:
    raw = source.read_bytes()
    country_blocks = COUNTRY.split(raw.decode("utf-8").replace("\r\n", "\n"))
    countries = []

    for index in range(1, len(country_blocks), 3):
        number_text, name, body = country_blocks[index:index + 3]
        number = int(number_text)
        if number != len(countries) + 1:
            raise ValueError(f"Unexpected country number {number} for {name}")

        entry_blocks = ENTREE.split(SECTION.split(body, maxsplit=1)[0])
        if len(entry_blocks) != 13 or entry_blocks[0].strip():
            raise ValueError(f"Expected three numbered entrées for {name}")

        entrees = []
        for entry_index in range(1, len(entry_blocks), 4):
            parent, entry, title, recipe = entry_blocks[entry_index:entry_index + 4]
            entry_number = len(entrees) + 1
            if int(parent) != number or int(entry) != entry_number:
                raise ValueError(f"Unexpected entrée number {parent}.{entry}")
            entrees.append(parse_recipe(recipe, number, entry_number, title))

        countries.append({"number": number, "name": name, "entrees": entrees})

    if len(countries) != 100:
        raise ValueError(f"Expected 100 countries; found {len(countries)}")

    return {
        "schemaVersion": 1,
        "source": source.name,
        "sourceSha256": sha256(raw).hexdigest(),
        "countryCount": len(countries),
        "entreeCount": sum(len(country["entrees"]) for country in countries),
        "countries": countries,
    }


def select_entries(catalog, start, end):
    countries = []
    offset = 0
    for country in catalog["countries"]:
        entries = country["entrees"]
        selected = entries[max(0, start - offset):max(0, end - offset)]
        if selected:
            countries.append({**country, "entrees": selected})
        offset += len(entries)
        if offset >= end:
            break
    return {
        **catalog,
        "countries": countries,
        "countryCount": len(countries),
        "entreeCount": end - start,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Convert entrees.md to an app asset.")
    parser.add_argument("source", type=Path)
    exports = parser.add_mutually_exclusive_group()
    exports.add_argument(
        "--shopping-prototype-app",
        action="store_true",
        help="Export the first 50 shopping-list entrées bundled in the app.",
    )
    exports.add_argument(
        "--shopping-prototype-only",
        action="store_true",
        help="Export only the shopping-list prototype countries.",
    )
    exports.add_argument(
        "--shopping-prototype-next-50",
        action="store_true",
        help="Export shopping-list prototype entries 31 through 80.",
    )
    exports.add_argument(
        "--shopping-prototype-81-to-100",
        action="store_true",
        help="Export shopping-list prototype entries 81 through 100.",
    )
    exports.add_argument(
        "--shopping-prototype-101-to-150",
        action="store_true",
        help="Export shopping-list prototype entries 101 through 150.",
    )
    exports.add_argument(
        "--shopping-prototype-154-to-203",
        action="store_true",
        help="Export shopping-list prototype entries 154 through 203.",
    )
    exports.add_argument(
        "--shopping-prototype-204-to-253",
        action="store_true",
        help="Export shopping-list prototype entries 204 through 253.",
    )
    exports.add_argument(
        "--shopping-prototype-254-to-300",
        action="store_true",
        help="Export shopping-list prototype entries 254 through 300.",
    )
    parser.add_argument(
        "--output",
        type=Path,
    )
    args = parser.parse_args()
    catalog = convert(args.source)
    filename = "entree_catalog.json"
    if args.shopping_prototype_app:
        catalog = select_entries(catalog, 0, APP_PROTOTYPE_END)
        filename = "entree_shopping_prototype_50.json"
    elif args.shopping_prototype_only:
        catalog = select_entries(catalog, 0, FIRST_PROTOTYPE_END)
        filename = "entree_shopping_prototype_30.json"
    elif args.shopping_prototype_next_50:
        catalog = select_entries(catalog, FIRST_PROTOTYPE_END, SECOND_PROTOTYPE_END)
        filename = "entree_shopping_prototype_31_to_80.json"
    elif args.shopping_prototype_81_to_100:
        catalog = select_entries(catalog, SECOND_PROTOTYPE_END, THIRD_PROTOTYPE_END)
        filename = "entree_shopping_prototype_81_to_100.json"
    elif args.shopping_prototype_101_to_150:
        catalog = select_entries(catalog, THIRD_PROTOTYPE_END, FOURTH_PROTOTYPE_END)
        filename = "entree_shopping_prototype_101_to_150.json"
    elif args.shopping_prototype_154_to_203:
        catalog = select_entries(catalog, FOURTH_REVIEW_END, FIFTH_REVIEW_END)
        filename = "entree_shopping_prototype_154_to_203.json"
    elif args.shopping_prototype_204_to_253:
        catalog = select_entries(catalog, FIFTH_REVIEW_END, SIXTH_REVIEW_END)
        filename = "entree_shopping_prototype_204_to_253.json"
    elif args.shopping_prototype_254_to_300:
        catalog = select_entries(catalog, SIXTH_REVIEW_END, SHOPPING_REVIEW_END)
        filename = "entree_shopping_prototype_254_to_300.json"
    output = args.output or Path(__file__).resolve().parents[1] / "data" / filename
    output.write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {catalog['entreeCount']} entrées to {output}")


if __name__ == "__main__":
    main()
