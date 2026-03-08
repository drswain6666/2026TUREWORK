from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from openpyxl import load_workbook


REQUIRED_BASE_COLUMNS = [
    "skill_id",
    "skill_name",
    "description",
    "is_passive",
    "cooldown",
    "energy_cost",
    "tracking_range",
    "ability_range",
    "stats_path",
    "ability_scene_path",
    "damage_strategy_json",
    "parameters_json",
]

REQUIRED_BINDING_COLUMNS = [
    "owner_id",
    "owner_scene_path",
    "slot_name",
    "skill_id",
    "skill_scene_path",
]

VALID_SLOT_NAMES = {"basic_attack", "passive_ability", "slot_1", "slot_2", "slot_3", "slot_4"}


def _header_map(ws) -> dict[str, int]:
    return {
        str(ws.cell(row=1, column=col).value): col
        for col in range(2, ws.max_column + 1)
        if ws.cell(row=1, column=col).value
    }


def _is_empty_row(ws, row: int, cols: dict[str, int]) -> bool:
    for col in cols.values():
        if ws.cell(row=row, column=col).value not in (None, ""):
            return False
    return True


def _as_str(value: Any) -> str:
    if value is None:
        return ""
    return str(value).strip()


def _parse_bool(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    text = _as_str(value).lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    raise ValueError(f"invalid bool value: {value}")


def _parse_float(value: Any) -> float:
    if isinstance(value, (int, float)):
        return float(value)
    text = _as_str(value)
    if text == "":
        raise ValueError("cannot be empty")
    return float(text)


def _err(errors: list[str], table_name: str, row: int, field: str, message: str) -> None:
    errors.append(f"[ERROR] {table_name} row={row} field=[{field}] {message}")


def validate_skill_base(base_path: Path) -> tuple[set[str], list[str]]:
    wb = load_workbook(base_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_BASE_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] skill_base.xlsx missing column: {key}")
    if errors:
        return set(), errors

    seen_ids: set[str] = set()
    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue

        skill_id = _as_str(ws.cell(row=row, column=cols["skill_id"]).value)
        if not skill_id:
            _err(errors, "skill_base.xlsx", row, "skill_id", "cannot be empty")
            continue
        if not skill_id.isdigit():
            _err(errors, "skill_base.xlsx", row, "skill_id", "must be numeric string")
        if skill_id in seen_ids:
            _err(errors, "skill_base.xlsx", row, "skill_id", f"duplicate id: {skill_id}")
        seen_ids.add(skill_id)

        if _as_str(ws.cell(row=row, column=cols["skill_name"]).value) == "":
            _err(errors, "skill_base.xlsx", row, "skill_name", "cannot be empty")
        if _as_str(ws.cell(row=row, column=cols["stats_path"]).value) == "":
            _err(errors, "skill_base.xlsx", row, "stats_path", "cannot be empty")
        if _as_str(ws.cell(row=row, column=cols["ability_scene_path"]).value) == "":
            _err(errors, "skill_base.xlsx", row, "ability_scene_path", "cannot be empty")

        try:
            _parse_bool(ws.cell(row=row, column=cols["is_passive"]).value)
        except Exception as exc:
            _err(errors, "skill_base.xlsx", row, "is_passive", str(exc))

        for field in ("cooldown", "energy_cost", "tracking_range", "ability_range"):
            try:
                _parse_float(ws.cell(row=row, column=cols[field]).value)
            except Exception as exc:
                _err(errors, "skill_base.xlsx", row, field, str(exc))

        for json_field in ("damage_strategy_json", "parameters_json"):
            text = _as_str(ws.cell(row=row, column=cols[json_field]).value)
            if not text:
                continue
            try:
                json.loads(text)
            except Exception as exc:
                _err(errors, "skill_base.xlsx", row, json_field, f"json parse failed: {exc}")

    return seen_ids, errors


def validate_skill_bindings(bindings_path: Path, skill_ids: set[str]) -> list[str]:
    wb = load_workbook(bindings_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_BINDING_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] skill_bindings.xlsx missing column: {key}")
    if errors:
        return errors

    seen_slot_key: set[tuple[str, str]] = set()
    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue
        owner_id = _as_str(ws.cell(row=row, column=cols["owner_id"]).value)
        slot_name = _as_str(ws.cell(row=row, column=cols["slot_name"]).value)
        skill_id = _as_str(ws.cell(row=row, column=cols["skill_id"]).value)

        if not owner_id:
            _err(errors, "skill_bindings.xlsx", row, "owner_id", "cannot be empty")
        if slot_name not in VALID_SLOT_NAMES:
            _err(errors, "skill_bindings.xlsx", row, "slot_name", f"invalid slot: {slot_name}")
        if not skill_id:
            _err(errors, "skill_bindings.xlsx", row, "skill_id", "cannot be empty")
        elif skill_id not in skill_ids:
            _err(errors, "skill_bindings.xlsx", row, "skill_id", f"not found in skill_base.xlsx: {skill_id}")

        unique_key = (owner_id, slot_name)
        if unique_key in seen_slot_key:
            _err(errors, "skill_bindings.xlsx", row, "slot_name", "duplicate owner_id+slot_name")
        seen_slot_key.add(unique_key)

    return errors


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    base_path = repo_root / "config" / "abilities" / "skill_base.xlsx"
    bindings_path = repo_root / "config" / "abilities" / "skill_bindings.xlsx"

    if not base_path.exists():
        print(f"[ERROR] missing file: {base_path.as_posix()}")
        return 1
    if not bindings_path.exists():
        print(f"[ERROR] missing file: {bindings_path.as_posix()}")
        return 1

    skill_ids, base_errors = validate_skill_base(base_path)
    binding_errors = validate_skill_bindings(bindings_path, skill_ids)
    all_errors = [*base_errors, *binding_errors]
    if all_errors:
        print("[ERROR] Skill Excel precheck failed. Please fix following issues:")
        for err in all_errors:
            print(err)
        return 1
    print("[INFO] Skill Excel precheck passed: skill_base.xlsx / skill_bindings.xlsx")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
