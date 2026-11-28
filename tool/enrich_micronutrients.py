"""Exact-source micronutrient enrichment. No API keys or cloud writes.
Source archives are hash pinned; use --write to regenerate the overlay/report.
No name-based matching, AI confidence scores or recipe retention assumptions.
"""
import argparse
from collections import Counter
import csv
import hashlib
import io
import json
import math
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parent.parent
SCHEMA = json.loads((ROOT / "data/food_catalog/micronutrient-schema.json").read_text(encoding="utf-8"))["nutrients"]
BY_ID = {str(n["usdaId"]): n for n in SCHEMA}
CORE = {"1008": "kcalPer100g", "1003": "proteinGPer100g", "1005": "carbsGPer100g", "1004": "fatGPer100g"}
IDENTITY = ["name", "sourceLabel", "servingBasis", "unit", *CORE.values()]
FILES = ["vietnamese-foods.json", "usda-sr-legacy.json", "usda-current.json", "catalog-additions-2026-11-19.json"]
HASHES = {
    "sr": "b80817294b8850530aaedf2e515c02593b1824f763a0ff356e5c2081643e6fd0",
    "foundation": "186e988ec542e913f51ef62b86a47758e8cdd0d1dc3889e7b055581f3c09c77a",
    "fndds": "dfb06ae7ddc397ccd570b91c14b75438ab2ba39f64f22d321f61d4a52a77f3eb",
    "vdd": "6c4838ba5623df6d62b2bf4ef1a82968bbfad8a10980247c32b7e60c0c9ca281",
}
URLS = {
    "sr": "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip",
    "foundation": "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_foundation_food_json_2026-04-30.zip",
    "fndds": "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_survey_food_json_2024-10-31.zip",
    "vdd": "https://www.fao.org/fileadmin/templates/food_composition/documents/pdf/VTN_FCT_2007.pdf",
}


def valid(value, maximum=1000000):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value) and 0 <= value <= maximum


def compatible_additions(food, additions):
    # Sources can combine measurements from different samples/years. Do not
    # introduce a component exceeding its parent nutrient in this food row.
    result = dict(additions)
    excluded = []
    for key, parent in [('sugar', 'carbsGPer100g'), ('saturatedFat', 'fatGPer100g')]:
        if key in result and result[key] > food[parent] + .05:
            excluded.append({'id': food['id'], 'nutrient': key, 'sourceValue': result.pop(key),
                             'parent': parent, 'parentValue': food[parent], 'reason': 'component-exceeds-parent'})
    return result, excluded


def checked(path, kind):
    if hashlib.sha256(path.read_bytes()).hexdigest() != HASHES[kind]:
        raise ValueError("Source hash mismatch: " + kind)
    return path


def csv_rows(archive, suffix):
    name = next(n for n in archive.namelist() if n.endswith("/" + suffix))
    return csv.DictReader(io.TextIOWrapper(archive.open(name), encoding="utf-8-sig"))


def sr_records(path):
    with zipfile.ZipFile(checked(path, "sr")) as archive:
        units = {r["id"]: r["unit_name"].lower().replace("ug", "mcg") for r in csv_rows(archive, "nutrient.csv")}
        records = {}
        for row in csv_rows(archive, "food_nutrient.csv"):
            key = row["nutrient_id"]
            if key not in BY_ID and key not in CORE:
                continue
            try:
                value = float(row["amount"])
            except ValueError:
                continue
            expected = BY_ID[key]["unit"] if key in BY_ID else ("kcal" if key == "1008" else "g")
            if not valid(value) or units.get(key) != expected:
                continue
            record = records.setdefault(int(row["fdc_id"]), {})
            if key in record and record[key] != value:
                raise ValueError("Conflicting source rows")
            record[key] = value
        return records


def json_records(path, kind):
    with zipfile.ZipFile(checked(path, kind)) as archive:
        name = next(n for n in archive.namelist() if n.endswith(".json"))
        raw = json.loads(archive.read(name))
    records = {}
    for row in raw["FoundationFoods" if kind == "foundation" else "SurveyFoods"]:
        if not isinstance(row, dict):
            continue
        values = {}
        conflicts = set()
        for entry in row.get("foodNutrients", []):
            n = entry.get("nutrient", {})
            key = str(n.get("id"))
            if key not in BY_ID and key not in CORE and key not in {"2047", "2048"}:
                continue
            expected = BY_ID[key]["unit"] if key in BY_ID else ("kcal" if key in {"1008", "2047", "2048"} else "g")
            unit = str(n.get("unitName", "")).lower().replace("µg", "mcg").replace("ug", "mcg")
            value = entry.get("amount")
            if not valid(value) or unit != expected:
                continue
            if key in values and values[key] != value:
                conflicts.add(key)
            values[key] = value
        for key in conflicts:
            values.pop(key, None)
        if kind == "foundation":
            energy = next((values[k] for k in ["2048", "2047", "1008"] if k in values), None)
            if energy is not None:
                values["1008"] = energy
        records[row["fdcId"]] = values
    return records


def value_cell(words, label, right=False):
    # VDD pages have two independent column groups. Match the English label
    # and read ONLY the Value cell, never the Source reference number.
    lo, hi = (295, 445) if right else (70, 205)
    anchors = [w for w in words if lo <= w["x0"] < hi and label.casefold() in w["text"].casefold()]
    if len(anchors) != 1:
        # Multi-word English labels can be split across words.
        lines = {}
        for word in words:
            if lo <= word["x0"] < hi:
                lines.setdefault(round(word["top"] / 3) * 3, []).append(word)
        anchors = [ws[0] for ws in lines.values() if label.casefold() in " ".join(w["text"] for w in ws).casefold()]
    if len(anchors) != 1:
        return None
    y = anchors[0]["top"]
    value_lo, value_hi = (475, 520) if right else (225, 268)
    tokens = [w["text"] for w in words if value_lo < w["x0"] < value_hi and abs(w["top"] - y) < 3]
    cell = " ".join(tokens)
    if not re.fullmatch(r"\d+(?:\.\d+)?", cell):
        return None
    unit_lo, unit_hi = (445, 474) if right else (200, 224)
    unit = " ".join(w["text"] for w in words if unit_lo <= w["x0"] < unit_hi and abs(w["top"] - y) < 3)
    return float(cell), unit.replace("μg", "mcg").replace("µg", "mcg"), cell


def vdd_records(path, foods):
    import pdfplumber
    checked(path, "vdd")
    records = {}
    with pdfplumber.open(path) as pdf:
        for food in foods:
            d = food.get("sourceDetails", {})
            if d.get("method") != "reference_table" or not isinstance(d.get("pdfPage"), int):
                continue
            page = d["pdfPage"]
            words = pdf.pages[page - 1].extract_words()
            code = str(d.get("foodCode", ""))
            if not any(w["text"] == code and w["top"] < 100 for w in words):
                continue
            # Existing four core values must match the same page before reuse.
            core = {}
            for key, label in [("1008", "Energy"), ("1003", "Protein"), ("1004", "Lipid"), ("1005", "Glucid")]:
                cell = value_cell(words, label)
                if cell:
                    core[key] = cell[0]
            if not all(k in core and abs(core[k] - food[field]) <= .02 for k, field in CORE.items()):
                continue
            extras = {}
            evidence = {}
            for n in SCHEMA:
                label = n["vddLabel"]
                if not label:
                    continue
                cell = value_cell(words, label, n["key"] in {"cholesterol", "saturatedFat"})
                if cell is None:
                    continue
                value, unit, raw = cell
                # Copper in VDD is micrograms, while the product stores mg.
                if n["key"] == "copper" and unit == "mcg":
                    value, unit = value / 1000, "mg"
                if unit != n["unit"] or not valid(value, n["maximum"]):
                    continue
                extras[n["key"]] = value
                evidence[n["key"]] = {"label": label, "valueCell": raw, "unit": cell[1]}
            records[food["id"]] = (extras, {"source": "vdd", "foodCode": code, "pdfPage": page, "cells": evidence})
    return records


def build(args):
    catalog = {}
    for filename in FILES:
        for food in json.loads((ROOT / "assets/nutrition" / filename).read_text(encoding="utf-8"))["foods"]:
            catalog[food["id"]] = food
    references = {}
    for kind in ["sr", "foundation", "fndds"]:
        path = getattr(args, kind)
        if path:
            references[kind] = sr_records(path) if kind == "sr" else json_records(path, kind)
    vietnam = vdd_records(args.vdd, list(catalog.values())) if args.vdd else {}
    updates, skips, counts = {}, Counter(), Counter()
    excluded_values = []
    for food in catalog.values():
        details = food.get("sourceDetails", {})
        method = details.get("method", "")
        kind = "sr" if method == "usda_sr_legacy" else ("foundation" if method == "usda_foundation" else ("fndds" if method == "usda_fndds" else None))
        # Current asset uses source dataset or dataSource for exact-ID provenance.
        if kind is None and food["id"].startswith("usda-foundation-"):
            kind = "foundation"
        if kind is None and food["id"].startswith("usda-fndds-"):
            kind = "fndds"
        candidates, evidence = {}, None
        if food["id"] in vietnam:
            candidates, evidence = vietnam[food["id"]]
        elif kind in references:
            fdc = food.get("fdcId") or details.get("fdcId")
            values = references[kind].get(fdc, {})
            if all(k in values and abs(values[k] - food[field]) <= .02 for k, field in CORE.items()):
                candidates = {n["key"]: values[str(n["usdaId"])] for n in SCHEMA
                              if str(n["usdaId"]) in values and valid(values[str(n["usdaId"])], n["maximum"])}
                evidence = {"source": kind, "fdcId": fdc, "nutrientIds": {n["key"]: n["usdaId"] for n in SCHEMA if n["key"] in candidates}}
            else:
                skips["source_or_macro_mismatch"] += 1
        else:
            skips["no_exact_source"] += 1
        existing = food.get("extraNutrientsPer100g") or {}
        additions = {k: v for k, v in candidates.items() if k not in existing}
        additions, excluded = compatible_additions(food, additions)
        excluded_values.extend(excluded)
        if not additions:
            continue
        counts.update(additions.keys())
        updates[food["id"]] = {"identity": {k: food[k] for k in IDENTITY},
                              "extraNutrientsPer100g": additions, "evidence": evidence}
    sources = {k: {"url": URLS[k], "sha256": HASHES[k]} for k in references}
    if args.vdd:
        sources["vdd"] = {"url": URLS["vdd"], "sha256": HASHES["vdd"]}
    manufacturer_path = ROOT / 'data/food_catalog/manufacturer-micronutrients-2026-11-29.json'
    manufacturer_count = 0
    if manufacturer_path.exists():
        manufacturer = json.loads(manufacturer_path.read_text(encoding='utf-8'))
        sources.update(manufacturer['sources'])
        for food_id, supplement in manufacturer['foods'].items():
            food = catalog.get(food_id)
            if food is None or supplement['identity'] != {k: food[k] for k in IDENTITY}:
                continue
            additions = {k: v for k, v in supplement['extraNutrientsPer100g'].items()
                         if k not in (food.get('extraNutrientsPer100g') or {}) and
                         any(n['key'] == k and valid(v, n['maximum']) for n in SCHEMA)}
            additions, excluded = compatible_additions(food, additions)
            excluded_values.extend(excluded)
            if additions and food_id not in updates:
                updates[food_id] = {**supplement, 'extraNutrientsPer100g': additions}
                counts.update(additions.keys())
                manufacturer_count += 1
    overlay = {"version": 2, "reviewedOn": "2026-11-29", "basis": "per_100g", "sources": sources, "foods": updates}
    skips['no_exact_source'] -= manufacturer_count
    coverage = Counter()
    positive_coverage = Counter()
    for food in catalog.values():
        merged = {**(food.get("extraNutrientsPer100g") or {}), **updates.get(food["id"], {}).get("extraNutrientsPer100g", {})}
        coverage.update(k for k, v in merged.items() if valid(v))
        positive_coverage.update(k for k, v in merged.items() if valid(v) and v > 0)
    report = {"catalogCount": len(catalog), "enrichedFoods": len(updates), "addedValues": sum(counts.values()),
              "addedByNutrient": dict(counts), "coverageAfter": dict(coverage),
              "positiveCoverageAfter": dict(positive_coverage), "skipped": dict(skips),
              "excludedInconsistentValues": excluded_values,
              "policy": "Exact source ID/page, same food state, units and core values. Missing/ambiguous stays unknown. Source zero preserved. No AI estimates or unvalidated 80% confidence.",
              "manufacturerFoodsEnriched": manufacturer_count, "cloudWrites": 0}
    return overlay, report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in HASHES:
        parser.add_argument("--" + key, type=Path)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    if args.write and any(getattr(args, key) is None for key in HASHES):
        parser.error('--write requires all four pinned sources: --sr, --foundation, --fndds and --vdd. Partial checks must not replace the full overlay.')
    overlay, report = build(args)
    if args.write:
        for name, data in [("assets/nutrition/micronutrients-2026-11-29.json", overlay),
                           ("data/food_catalog/micronutrients-2026-11-29-report.json", report)]:
            (ROOT / name).write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
