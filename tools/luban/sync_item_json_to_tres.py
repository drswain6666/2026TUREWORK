## 将 `resources/luban_json/item_db.json` 同步到 `resources/stats/items/**/*.tres`。
## 与 Buff 的 [sync_excel_json_to_tres.py] 同层：导表 merge 后由 [gen_item.bat] 调用。
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

_luban_dir = Path(__file__).resolve().parent
if str(_luban_dir) not in sys.path:
    sys.path.insert(0, str(_luban_dir))

from tres_texture_icon_sync import sync_texture_icon_in_tres


def _escape_gd_string(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"')


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _parse_item_id(text: str) -> str | None:
    m = re.search(r'item_id\s*=\s*&"([^"]+)"', text)
    return m.group(1) if m else None


def _sync_item_data_tres(tres_path: Path, row: dict) -> bool:
    original = tres_path.read_text(encoding="utf-8", errors="ignore")
    updated = original
    updated = _replace_line(updated, "item_name", f"\"{_escape_gd_string(str(row.get('item_name', '')))}\"")
    updated = _replace_line(updated, "description", f"\"{_escape_gd_string(str(row.get('description', '')))}\"")
    updated = _replace_line(updated, "icon_path", f"\"{_escape_gd_string(str(row.get('icon_path', '')))}\"")
    updated = sync_texture_icon_in_tres(updated, str(row.get("icon_path", "")))
    updated = _replace_line(updated, "item_type", str(int(row.get("item_type", 1))))
    updated = _replace_line(updated, "rarity", str(int(row.get("rarity", 0))))
    updated = _replace_line(updated, "is_stackable", "true" if bool(row.get("is_stackable", False)) else "false")
    updated = _replace_line(updated, "max_stack", str(int(row.get("max_stack", 1))))
    if updated != original:
        tres_path.write_text(updated, encoding="utf-8")
        return True
    return False


def _sync_consumable_tres(tres_path: Path, row: dict) -> bool:
    original = tres_path.read_text(encoding="utf-8", errors="ignore")
    updated = original
    updated = _replace_line(updated, "item_name", f"\"{_escape_gd_string(str(row.get('item_name', '')))}\"")
    updated = _replace_line(updated, "consumable_type", str(int(row.get("consumable_type", 0))))
    cd = row.get("use_cooldown", 0.0)
    try:
        cd_f = float(cd)
    except (TypeError, ValueError):
        cd_f = 0.0
    updated = _replace_line(updated, "use_cooldown", f"{cd_f:g}" if cd_f == int(cd_f) else str(cd_f))
    bid = str(row.get("buff_id", "") or "").strip()
    buff_rhs = f'&"{_escape_gd_string(bid)}"' if bid else '&""'
    updated = _replace_line(updated, "buff_id", buff_rhs)
    if updated != original:
        tres_path.write_text(updated, encoding="utf-8")
        return True
    return False


def _format_passive_buff_ids_line(eq: dict) -> str:
    raw = str(eq.get("passive_buff_ids", "") or "").strip()
    parts = [p.strip() for p in raw.split(",") if p.strip()]
    inner = ", ".join(f'&"{_escape_gd_string(p)}"' for p in parts)
    return f"passive_buff_ids = Array[StringName]([{inner}])"


def _write_equipment_tres(tres_path: Path, eq: dict, item_id: str) -> bool:
    sm_raw = eq.get("stat_modifiers_json", "[]")
    try:
        mods = json.loads(sm_raw) if isinstance(sm_raw, str) else sm_raw
    except json.JSONDecodeError:
        mods = []
    if not isinstance(mods, list):
        mods = []

    lines: list[str] = [
        '[gd_resource type="Resource" script_class="EquipmentData" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/items/equipment_data.gd" id="1_eq"]',
        '[ext_resource type="Script" path="res://src/framework/stats/modifier/stat_modifier.gd" id="2_mod"]',
        "",
    ]
    sub_names: list[str] = []
    for i, m in enumerate(mods):
        if not isinstance(m, dict):
            continue
        sid = f"mod_{i}"
        sub_names.append(sid)
        lines.append(f'[sub_resource type="Resource" id="{sid}"]')
        lines.append('script = ExtResource("2_mod")')
        lines.append(f"stat_type = {int(m.get('stat_type', 0))}")
        lines.append(f"layer = {int(m.get('layer', 0))}")
        try:
            val = float(m.get("value", 0.0))
        except (TypeError, ValueError):
            val = 0.0
        lines.append(f"value = {val}")
        lines.append("")

    arr_inner = ", ".join(f'SubResource("{n}")' for n in sub_names)
    lines.append("[resource]")
    lines.append('script = ExtResource("1_eq")')
    lines.append(f'item_id = &"{item_id}"')
    lines.append(f'item_name = "{_escape_gd_string(str(eq.get("item_name", "")))}"')
    lines.append(f'equipment_slot = {int(eq.get("equipment_slot", 0))}')
    lines.append(f'stat_modifiers = Array[ExtResource("2_mod")]([{arr_inner}])')
    lines.append(_format_passive_buff_ids_line(eq))
    inv_u = bool(eq.get("inventory_stats_unique", False))
    lines.append("inventory_stats_unique = true" if inv_u else "inventory_stats_unique = false")
    lines.append("")
    new_text = "\n".join(lines)
    old_text = tres_path.read_text(encoding="utf-8", errors="ignore") if tres_path.exists() else ""
    if new_text != old_text:
        tres_path.write_text(new_text, encoding="utf-8")
        return True
    return False


def _build_item_runtime_catalog_text(
    item_entries: list[dict],
    equipment_entries: list[dict],
    consumable_entries: list[dict],
) -> str:
    lines: list[str] = [
        '[gd_resource type="Resource" script_class="ItemRuntimeCatalog" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/stats/item_runtime_catalog.gd" id="1_cat"]',
        '[ext_resource type="Script" path="res://src/framework/stats/item_runtime_entry.gd" id="2_entry"]',
        "",
    ]

    def emit_entries(prefix: str, rows: list[dict]) -> list[str]:
        sub_ids: list[str] = []
        for index, row in enumerate(rows):
            sub_id = f"{prefix}_{index}"
            sub_ids.append(sub_id)
            lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
            lines.append('script = ExtResource("2_entry")')
            lines.append(f'item_id = &"{_escape_gd_string(str(row.get("item_id", "")))}"')
            lines.append(f'data_path = "{_escape_gd_string(str(row.get("resource_path", "")))}"')
            lines.append("")
        return sub_ids

    item_ids = emit_entries("item", item_entries)
    equipment_ids = emit_entries("equipment", equipment_entries)
    consumable_ids = emit_entries("consumable", consumable_entries)

    lines.append("[resource]")
    lines.append('script = ExtResource("1_cat")')
    lines.append(
        "item_entries = [%s]"
        % ", ".join(f'SubResource("{sub_id}")' for sub_id in item_ids)
    )
    lines.append(
        "equipment_entries = [%s]"
        % ", ".join(f'SubResource("{sub_id}")' for sub_id in equipment_ids)
    )
    lines.append(
        "consumable_entries = [%s]"
        % ", ".join(f'SubResource("{sub_id}")' for sub_id in consumable_ids)
    )
    lines.append('world_drop_config_path = "res://resources/stats/world_drop_config.tres"')
    lines.append("")
    return "\n".join(lines)


def _collect_catalog_entries(repo_root: Path, tres_paths: list[Path]) -> list[dict]:
    entries: list[dict] = []
    for tres_path in sorted(tres_paths):
        text = tres_path.read_text(encoding="utf-8", errors="ignore")
        item_id = _parse_item_id(text)
        if not item_id:
            continue
        try:
            rel_path = "res://" + tres_path.resolve().relative_to(repo_root.resolve()).as_posix()
        except ValueError:
            continue
        entries.append({"item_id": item_id, "resource_path": rel_path})
    entries.sort(key=lambda row: str(row["item_id"]))
    return entries


def _sync_item_runtime_catalog(repo_root: Path, item_paths: list[Path], equipment_paths: list[Path], consumable_paths: list[Path]) -> bool:
    catalog_path = repo_root / "resources" / "stats" / "items" / "item_runtime_catalog.tres"
    new_text = _build_item_runtime_catalog_text(
        _collect_catalog_entries(repo_root, item_paths),
        _collect_catalog_entries(repo_root, equipment_paths),
        _collect_catalog_entries(repo_root, consumable_paths),
    )
    old_text = catalog_path.read_text(encoding="utf-8", errors="ignore") if catalog_path.exists() else ""
    if new_text != old_text:
        catalog_path.write_text(new_text, encoding="utf-8")
        return True
    return False


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    db_path = repo_root / "resources" / "luban_json" / "item_db.json"
    items_root = repo_root / "resources" / "stats" / "items"

    if not db_path.exists():
        raise SystemExit(f"[ERROR] missing item_db.json: {db_path}")

    db = json.loads(db_path.read_text(encoding="utf-8"))
    items_map: dict = db.get("items", {})
    equipments_map: dict = db.get("equipments", {})
    consumables_map: dict = db.get("consumables", {})

    updated = 0
    checked = 0
    item_paths: list[Path] = []
    consumable_paths: list[Path] = []
    equipment_paths: list[Path] = []

    base_dir = items_root / "base"
    if base_dir.is_dir():
        for tres_path in sorted(base_dir.glob("*.tres")):
            text = tres_path.read_text(encoding="utf-8", errors="ignore")
            if 'script_class="ItemData"' not in text:
                continue
            item_paths.append(tres_path)
            iid = _parse_item_id(text)
            if not iid or iid not in items_map:
                continue
            checked += 1
            if _sync_item_data_tres(tres_path, items_map[iid]):
                updated += 1
                print(f"[SYNC] {tres_path.relative_to(repo_root).as_posix()}")

    con_dir = items_root / "consumable"
    if con_dir.is_dir():
        for tres_path in sorted(con_dir.glob("*.tres")):
            text = tres_path.read_text(encoding="utf-8", errors="ignore")
            if 'script_class="ConsumableData"' not in text:
                continue
            consumable_paths.append(tres_path)
            iid = _parse_item_id(text)
            if not iid or iid not in consumables_map:
                continue
            checked += 1
            if _sync_consumable_tres(tres_path, consumables_map[iid]):
                updated += 1
                print(f"[SYNC] {tres_path.relative_to(repo_root).as_posix()}")

    eq_dir = items_root / "equipment"
    if eq_dir.is_dir():
        for tres_path in sorted(eq_dir.glob("*.tres")):
            text = tres_path.read_text(encoding="utf-8", errors="ignore")
            if 'script_class="EquipmentData"' not in text:
                continue
            equipment_paths.append(tres_path)
            iid = _parse_item_id(text)
            if not iid or iid not in equipments_map:
                continue
            checked += 1
            if _write_equipment_tres(tres_path, equipments_map[iid], iid):
                updated += 1
                print(f"[SYNC] {tres_path.relative_to(repo_root).as_posix()}")

    if _sync_item_runtime_catalog(repo_root, item_paths, equipment_paths, consumable_paths):
        updated += 1
        print("[SYNC] resources/stats/items/item_runtime_catalog.tres")

    print(f"[DONE] synced item .tres from item_db.json. checked={checked}, updated={updated}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
