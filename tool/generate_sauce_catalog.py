#!/usr/bin/env python3

import argparse
import json
import re
from hashlib import sha256
from pathlib import Path

from generate_entree_catalog import shopping_ingredient


COUNTRY_PATTERN = re.compile(r"^###\s+(\d+)\.\s+(.+?)\s*$")
SAUCE_PATTERN = re.compile(r"^(\d+)\.\s+\*\*(.+?)\*\*:\s*(.+?)\s*$")
SHOPPING_DRAFT = re.compile(
    r"\*\*Batch yield:\*\* (?P<yield>[^\n]+)\n"
    r"\*\*Ingredients\*\*\n(?P<ingredients>(?:- [^\n]+\n)+)"
    r"\*\*Instructions\*\*\n(?P<instructions>(?:\d+\. [^\n]+\n)+)"
    r"\*\*Food safety:\*\* (?P<safety>[^\n]+)\n"
    r"\*\*Sources:\*\* (?P<sources>[^\n]+)\n"
    r"\*\*Review:\*\* (?P<review>[^\n]+)"
)


def convert(source: Path) -> dict:
    countries = []
    current_country = None

    for line_number, line in enumerate(
        source.read_text(encoding="utf-8").splitlines(), start=1
    ):
        country_match = COUNTRY_PATTERN.match(line)
        if country_match:
            if current_country is not None:
                countries.append(current_country)
            current_country = {
                "number": int(country_match.group(1)),
                "name": country_match.group(2).strip(),
                "sauces": [],
            }
            continue

        if line.startswith("### "):
            raise ValueError(f"Malformed country heading on line {line_number}")

        if re.match(r"^\d+\.\s+\*\*", line):
            sauce_match = SAUCE_PATTERN.match(line)
            if sauce_match is None:
                raise ValueError(f"Malformed sauce entry on line {line_number}")
            if current_country is None:
                raise ValueError(
                    f"Sauce entry appears before a country on line {line_number}"
                )
            sauce_number = int(sauce_match.group(1))
            if sauce_number != len(current_country["sauces"]) + 1:
                raise ValueError(
                    f"Unexpected sauce number on line {line_number}: "
                    f"{sauce_number}"
                )
            current_country["sauces"].append(
                {
                    "id": f'{current_country["number"]:03d}-{sauce_number}',
                    "name": sauce_match.group(2).strip(),
                    "description": sauce_match.group(3).strip(),
                }
            )

    if current_country is not None:
        countries.append(current_country)

    if len(countries) != 100:
        raise ValueError(f"Expected 100 countries; found {len(countries)}")
    if [country["number"] for country in countries] != list(range(1, 101)):
        raise ValueError("Country headings must be numbered consecutively 1-100")
    for country in countries:
        if len(country["sauces"]) < 3:
            raise ValueError(
                f'{country["name"]} must have at least 3 sauces; '
                f'found {len(country["sauces"])}'
            )

    return {
        "schemaVersion": 1,
        "source": source.name,
        "countryCount": len(countries),
        "sauceCount": sum(len(country["sauces"]) for country in countries),
        "countries": countries,
    }


def parse_shopping_draft(draft_text: str, sauce_id: str) -> dict:
    draft = SHOPPING_DRAFT.fullmatch(draft_text)
    if draft is None:
        raise ValueError(f'Invalid shopping draft for {sauce_id}')
    ingredients = [line[2:] for line in draft["ingredients"].splitlines()]
    yield_measure = draft["yield"].removesuffix(" (estimated)")
    parsed_yield = shopping_ingredient(
        f'{yield_measure} finished sauce', f'guide:sauce:{sauce_id}'
    )
    if parsed_yield["unit"] not in {"cup", "tbsp", "tsp"}:
        raise ValueError(f'Expected a batch volume for {sauce_id}')
    return {
        "batchYield": draft["yield"],
        "shoppingBatchYield": {
            "quantity": parsed_yield["quantity"],
            "unit": parsed_yield["unit"],
            "estimated": yield_measure != draft["yield"],
        },
        "ingredients": ingredients,
        "shoppingIngredients": [
            shopping_ingredient(line, f'guide:sauce:{sauce_id}')
            for line in ingredients
        ],
        "instructions": [
            line.split(". ", 1)[1] for line in draft["instructions"].splitlines()
        ],
        "foodSafety": draft["safety"],
        "sources": draft["sources"],
        "review": draft["review"],
    }


def shopping_prototype(source: Path, catalog: dict) -> dict:
    raw = source.read_bytes()
    country_blocks = re.split(r"^### (\d+)\. ", raw.decode("utf-8"), flags=re.M)
    drafts = {}
    for index in range(1, len(country_blocks), 2):
        number, block = country_blocks[index:index + 2]
        sauce_blocks = re.split(r"^(\d+)\. \*\*", block, flags=re.M)
        for sauce_index in range(1, len(sauce_blocks), 2):
            entry_number, section = sauce_blocks[sauce_index:sauce_index + 2]
            if "**Batch yield:**" in section:
                drafts[f"{int(number):03d}-{entry_number}"] = section
    countries = []

    for country in catalog["countries"]:
        sauces = []
        for sauce in country["sauces"]:
            section = drafts.get(sauce["id"])
            if section is None:
                continue
            recipe_section = re.split(r"^(?:---|## )", section, maxsplit=1, flags=re.M)[0]
            block = recipe_section.splitlines()[1:]
            draft_text = "\n".join(line.strip() for line in block).strip()
            if not draft_text.startswith("**Variant:** "):
                sauces.append({**sauce, **parse_shopping_draft(draft_text, sauce["id"])})
                continue

            variants = []
            names = set()
            for title, body in re.findall(
                r"^\*\*Variant:\*\* ([^\n]+)\n(.*?)(?=^\*\*Variant:|\Z)",
                draft_text,
                flags=re.M | re.S,
            ):
                variant_id = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")
                if not variant_id or variant_id in names:
                    raise ValueError(f'Invalid or duplicate variant for {sauce["id"]}')
                names.add(variant_id)
                variants.append({
                    "id": f'{sauce["id"]}:{variant_id}',
                    "name": title,
                    **parse_shopping_draft(body.strip(), sauce["id"]),
                })
            if len(variants) < 2:
                raise ValueError(f'Expected separate variants for {sauce["id"]}')
            sauces.append({**sauce, "variants": variants})
        if sauces:
            countries.append({**country, "sauces": sauces})

    sauce_count = sum(len(country["sauces"]) for country in countries)
    if sauce_count != len(drafts):
        raise ValueError("Every shopping draft must match one catalog entry")
    return {
        **catalog,
        "sourceSha256": sha256(raw).hexdigest(),
        "countryCount": len(countries),
        "sauceCount": sauce_count,
        "countries": countries,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Convert the project sauce guide to a validated JSON asset."
    )
    parser.add_argument("source", type=Path, help="Path to sauces.md")
    parser.add_argument("--shopping-prototype", action="store_true")
    parser.add_argument(
        "--output",
        type=Path,
    )
    args = parser.parse_args()

    catalog = convert(args.source)
    filename = "sauce_catalog.json"
    if args.shopping_prototype:
        catalog = shopping_prototype(args.source, catalog)
        filename = "sauce_shopping_prototype.json"
    output = args.output or Path(__file__).resolve().parents[1] / "data" / filename
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        f'Wrote {catalog["countryCount"]} countries and '
        f'{catalog["sauceCount"]} sauces to {output}'
    )


if __name__ == "__main__":
    main()
