#!/usr/bin/env python3
"""Generate a provenance-first review queue from the OpenRecipes JSONL dump."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path
from typing import Any, Iterable
from urllib.parse import urlparse


def _recipe_id(record: dict[str, Any]) -> str | None:
    value = record.get("_id")
    if isinstance(value, dict):
        value = value.get("$oid")
    return value if isinstance(value, str) and value else None


def _candidate(record: dict[str, Any]) -> dict[str, Any] | None:
    recipe_id = _recipe_id(record)
    name = record.get("name")
    raw_ingredients = record.get("ingredients")
    source_url = record.get("url")
    source = record.get("source")
    recipe_yield = record.get("recipeYield")
    prep_time = record.get("prepTime")

    if not all(
        isinstance(value, str) and value.strip()
        for value in (recipe_id, name, raw_ingredients, source_url, source)
    ):
        return None
    if not isinstance(recipe_yield, str) or not recipe_yield.strip():
        return None
    if not isinstance(prep_time, str) or not prep_time.strip():
        return None
    if urlparse(source_url).scheme not in {"http", "https"}:
        return None

    instructions = record.get("recipeInstructions")
    has_instructions = bool(instructions)
    ingredient_lines = [
        line.strip() for line in raw_ingredients.splitlines() if line.strip()
    ]

    return {
        "id": f"openrecipes:{recipe_id}",
        "source_record_id": recipe_id,
        "name": name.strip(),
        "source": source.strip(),
        "source_url": source_url.strip(),
        "source_yield": recipe_yield.strip(),
        "source_prep_time": prep_time.strip(),
        "source_cook_time": record.get("cookTime")
        if isinstance(record.get("cookTime"), str)
        else None,
        "raw_ingredients": ingredient_lines,
        "review": {
            "provenance": "pending",
            "ingredient_review": "pending",
            "directions": (
                "present_in_dataset_unverified"
                if has_instructions
                else "missing_from_dataset"
            ),
            "approval": "pending",
        },
    }


def _quality(candidate: dict[str, Any]) -> tuple[int, int, int, int, int]:
    review = candidate["review"]
    directions_available = review["directions"] == "present_in_dataset_unverified"
    has_cook_time = candidate["source_cook_time"] is not None
    ingredient_count = len(candidate["raw_ingredients"])
    exact_yield = re.fullmatch(
        r"\s*(?:makes\s+)?\d+(?:\.\d+)?(?:\s+[a-z -]+)?\.?\s*",
        candidate["source_yield"],
        re.IGNORECASE,
    )
    usual_ingredient_count = 4 <= ingredient_count <= 15
    return (
        int(directions_available),
        int(has_cook_time),
        int(exact_yield is not None),
        int(usual_ingredient_count),
        -abs(ingredient_count - 10),
    )


def build_pilot(
    records: Iterable[dict[str, Any]], limit: int = 20
) -> list[dict[str, Any]]:
    if limit < 1:
        raise ValueError("limit must be positive")

    best_by_source: dict[str, dict[str, Any]] = {}
    for record in records:
        candidate = _candidate(record)
        if candidate is None:
            continue
        source_key = candidate["source"].casefold()
        current = best_by_source.get(source_key)
        if current is None or _quality(candidate) > _quality(current) or (
            _quality(candidate) == _quality(current)
            and (candidate["name"].casefold(), candidate["id"])
            < (current["name"].casefold(), current["id"])
        ):
            best_by_source[source_key] = candidate

    candidates = sorted(
        best_by_source.values(),
        key=lambda item: (
            item["source"].casefold(),
            item["name"].casefold(),
            item["id"],
        ),
    )
    return candidates[:limit]


def read_jsonl(path: Path) -> Iterable[dict[str, Any]]:
    with path.open(encoding="utf-8") as source:
        for line_number, line in enumerate(source, start=1):
            try:
                record = json.loads(line)
            except json.JSONDecodeError as error:
                raise ValueError(
                    f"Invalid JSON on line {line_number}: {error.msg}"
                ) from error
            if not isinstance(record, dict):
                raise ValueError(f"Expected a JSON object on line {line_number}.")
            yield record


def file_metadata(path: Path) -> tuple[str, int]:
    digest = hashlib.sha256()
    line_count = 0
    with path.open("rb") as source:
        for line in source:
            digest.update(line)
            line_count += 1
    return digest.hexdigest(), line_count


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="OpenRecipes JSONL file")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("tool/openrecipes-pilot-review.json"),
        help="Review queue output path",
    )
    parser.add_argument("--limit", type=int, default=20)
    args = parser.parse_args()

    pilot = build_pilot(read_jsonl(args.source), args.limit)
    source_sha256, source_record_count = file_metadata(args.source)
    if len(pilot) < args.limit:
        raise ValueError(
            f"Found only {len(pilot)} distinct-source candidates; "
            f"{args.limit} requested."
        )

    payload = {
        "schema_version": 1,
        "status": "review_only_not_app_catalog",
        "dataset": "OpenRecipes",
        "dataset_source_url": "https://github.com/fictivekin/openrecipes",
        "dataset_license": "CC BY 3.0",
        "dataset_license_url": "https://creativecommons.org/licenses/by/3.0/",
        "dataset_license_verified_by_project_owner": True,
        "source_file": args.source.name,
        "source_sha256": source_sha256,
        "source_record_count": source_record_count,
        "selection_method": (
            "One candidate per source; prefer available dataset directions, "
            "cook time, a simple yield, and a moderate ingredient count."
        ),
        "review_note": (
            "The dataset license does not by itself establish reuse rights for "
            "every linked source. Verify per-recipe provenance and rights, "
            "review ingredient data, and provide or verify directions before "
            "approving any entry for the app."
        ),
        "recipes": pilot,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    directions = sum(
        recipe["review"]["directions"] == "present_in_dataset_unverified"
        for recipe in pilot
    )
    print(
        f"Wrote {len(pilot)} review candidates "
        f"({directions} have unverified directions in the dataset) "
        f"to {args.output}."
    )


if __name__ == "__main__":
    main()
