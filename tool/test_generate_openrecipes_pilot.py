import unittest

from generate_openrecipes_pilot import build_pilot, read_jsonl


def record(
    identifier: str,
    name: str,
    source: str,
    *,
    instructions: list[str] | None = None,
    cook_time: str | None = "PT10M",
) -> dict:
    return {
        "_id": {"$oid": identifier},
        "name": name,
        "ingredients": "1 cup flour\n2 eggs\n",
        "url": f"https://{source}.example/recipe",
        "source": source,
        "recipeYield": "2 servings",
        "prepTime": "PT5M",
        "cookTime": cook_time,
        "recipeInstructions": instructions,
    }


class OpenRecipesPilotTests(unittest.TestCase):
    def test_selects_one_candidate_per_source_and_preserves_review_flags(self):
        selected = build_pilot(
            [
                record("1", "No directions", "alpha", instructions=None),
                record("2", "Has directions", "alpha", instructions=["Mix."]),
                record("3", "Other source", "beta", cook_time=None),
            ],
            limit=2,
        )

        self.assertEqual([item["source"] for item in selected], ["alpha", "beta"])
        self.assertEqual(selected[0]["id"], "openrecipes:2")
        self.assertEqual(
            selected[0]["review"]["directions"],
            "present_in_dataset_unverified",
        )
        self.assertEqual(
            selected[1]["review"]["directions"],
            "missing_from_dataset",
        )
        self.assertEqual(selected[1]["source_cook_time"], None)
        self.assertEqual(selected[1]["raw_ingredients"], ["1 cup flour", "2 eggs"])
        self.assertEqual(selected[0]["review"]["approval"], "pending")
        self.assertNotIn("recipeInstructions", selected[0])

    def test_selection_is_independent_of_input_order(self):
        records = [
            record("a", "Alpha Recipe", "alpha"),
            record("b", "Beta Recipe", "beta"),
            record("c", "Another Alpha Recipe", "alpha"),
        ]

        self.assertEqual(build_pilot(records), build_pilot(reversed(records)))

    def test_skips_records_missing_required_provenance_or_recipe_fields(self):
        incomplete = record("1", "Missing URL", "alpha")
        incomplete["url"] = ""
        self.assertEqual(build_pilot([incomplete]), [])

    def test_read_jsonl_reports_invalid_line(self):
        with self.assertRaisesRegex(ValueError, "line 2"):
            list(read_jsonl_from_text('{"name":"valid"}\nnot-json\n'))


def read_jsonl_from_text(text: str):
    import json
    import tempfile
    from pathlib import Path

    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "recipes.jsonl"
        path.write_text(text, encoding="utf-8")
        yield from read_jsonl(path)


if __name__ == "__main__":
    unittest.main()
