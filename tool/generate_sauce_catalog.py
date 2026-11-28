#!/usr/bin/env python3

import argparse
import json
import re
from pathlib import Path


COUNTRY_PATTERN = re.compile(r"^###\s+(\d+)\.\s+(.+?)\s*$")
SAUCE_PATTERN = re.compile(r"^(\d+)\.\s+\*\*(.+?)\*\*:\s*(.+?)\s*$")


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
        if len(country["sauces"]) != 3:
            raise ValueError(
                f'{country["name"]} must have exactly 3 sauces; '
                f'found {len(country["sauces"])}'
            )

    return {
        "schemaVersion": 1,
        "source": source.name,
        "countryCount": len(countries),
        "sauceCount": sum(len(country["sauces"]) for country in countries),
        "countries": countries,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Convert the project sauce guide to a validated JSON asset."
    )
    parser.add_argument("source", type=Path, help="Path to sauces.md")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(__file__).resolve().parents[1]
        / "data"
        / "sauce_catalog.json",
    )
    args = parser.parse_args()

    catalog = convert(args.source)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        f'Wrote {catalog["countryCount"]} countries and '
        f'{catalog["sauceCount"]} sauces to {args.output}'
    )


if __name__ == "__main__":
    main()
