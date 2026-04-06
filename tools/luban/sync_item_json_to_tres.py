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

## 约定：掉落包 ID 与怪物等业务 ID 关联（如 [code]monster_id * 10 + slot[/code]）。本常量对应表中「可走全表自动生成」的包 id；
## 仅当合并后的该包 **无任何有效 drop_package_entry 行** 时，才用 [code]items[/code] 全表生成条目；**有表行则一律以表为准**。
PACKAGE_ID_AUTO_EXPAND_FROM_ALL_ITEMS: int = 401022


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
    r_raw = int(row.get("rarity", 0))
    # 表里常见 1～5 表示品质档（1=普通…5=传说）；Godot ItemData.Rarity 为 0～4。0 保留为「普通」。
    if r_raw <= 0:
        r_godot = 0
    elif r_raw <= 5:
        r_godot = max(0, min(4, r_raw - 1))
    else:
        r_godot = 4
    updated = _replace_line(updated, "rarity", str(r_godot))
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
    updated = _replace_line(updated, "reserve_ammo_add", str(int(row.get("reserve_ammo_add", 0))))
    if updated != original:
        tres_path.write_text(updated, encoding="utf-8")
        return True
    return False


def _format_passive_buff_ids_line(eq: dict) -> str:
    raw = str(eq.get("passive_buff_ids", "") or "").strip()
    parts = [p.strip() for p in raw.split(",") if p.strip()]
    inner = ", ".join(f'&"{_escape_gd_string(p)}"' for p in parts)
    return f"passive_buff_ids = Array[StringName]([{inner}])"


def _fmt_float_item(value: object, default: float = 0.0) -> str:
    try:
        return format(float(value), "g")
    except Exception:
        return format(default, "g")


def _write_drop_package_data_tres(tres_path: Path, pkg_id: int, payload: dict) -> bool:
    entries = payload.get("entries", [])
    if not isinstance(entries, list):
        entries = []
    lines: list[str] = [
        '[gd_resource type="Resource" script_class="DropPackageData" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/items/drop_package_data.gd" id="1_pkg"]',
        '[ext_resource type="Script" path="res://src/framework/items/drop_package_entry_data.gd" id="2_ent"]',
        "",
    ]
    sub_refs: list[str] = []
    for i, ent in enumerate(sorted(entries, key=lambda x: int(x.get("entry_id", 0) or 0))):
        if not isinstance(ent, dict):
            continue
        sid = f"de_{i}"
        sub_refs.append(f'SubResource("{sid}")')
        iid = str(ent.get("item_id", "") or "").strip()
        lines.append(f'[sub_resource type="Resource" id="{sid}"]')
        lines.append('script = ExtResource("2_ent")')
        lines.append(f'item_id = &"{_escape_gd_string(iid)}"')
        lines.append(f'min_count = {int(ent.get("min_count", 1) or 1)}')
        lines.append(f'max_count = {int(ent.get("max_count", 1) or 1)}')
        lines.append(f'weight = {_fmt_float_item(ent.get("weight", 1.0), 1.0)}')
        lines.append("")
    ptype = int(payload.get("package_type", 0) or 0)
    try:
        ptw_f = float(payload.get("package_total_weight", 0.0))
    except (TypeError, ValueError):
        ptw_f = 0.0
    pname = str(payload.get("package_name", "") or "")
    lines.append("[resource]")
    lines.append('script = ExtResource("1_pkg")')
    lines.append(f"package_id = {int(pkg_id)}")
    lines.append(f'package_name = "{_escape_gd_string(pname)}"')
    lines.append(f"package_type = {ptype}")
    lines.append(f"package_total_weight = {_fmt_float_item(ptw_f, 0.0)}")
    inner = ", ".join(sub_refs)
    lines.append(f"entries = Array[Resource]([{inner}])")
    lines.append("")
    new_text = "\n".join(lines)
    old = tres_path.read_text(encoding="utf-8", errors="ignore") if tres_path.exists() else ""
    if new_text != old:
        tres_path.parent.mkdir(parents=True, exist_ok=True)
        tres_path.write_text(new_text, encoding="utf-8")
        return True
    return False


def _build_auto_expand_drop_package(items_map: dict, base_meta: dict | None, pkg_id: int) -> dict:
    ## 仅当 [PACKAGE_ID_AUTO_EXPAND_FROM_ALL_ITEMS] 对应包在表里**无 entry 行**时调用：按 [items] 全表生成条目（权重均等）。
    ptw = 100.0
    pname = "随机宝箱·全物品池"
    ptype = 1
    if isinstance(base_meta, dict):
        try:
            ptw = float(base_meta.get("package_total_weight", ptw))
        except (TypeError, ValueError):
            ptw = 100.0
        pname = str(base_meta.get("package_name", pname) or pname)
        ptype = int(base_meta.get("package_type", ptype) or 0)
    entries: list[dict] = []
    weight = 10.0
    pid = int(pkg_id)
    for idx, iid in enumerate(sorted(items_map.keys(), key=lambda k: str(k))):
        row = items_map.get(iid)
        if not isinstance(row, dict):
            continue
        iid_s = str(iid).strip()
        if not iid_s:
            continue
        try:
            mx = int(row.get("max_stack", 1) or 1)
        except (TypeError, ValueError):
            mx = 1
        stk = bool(row.get("is_stackable", False))
        max_c = min(3, max(1, mx)) if stk else 1
        entries.append(
            {
                "package_id": pid,
                "entry_id": idx + 1,
                "item_id": iid_s,
                "min_count": 1,
                "max_count": max_c,
                "weight": weight,
            }
        )
    ## 表里的 package_total_weight（如 100）是「人工随机包」的空奖预算；全表池条目由脚本生成，若保留固定 100
    ## 而条目 weight 合计 < 100，运行时会出现大量空奖。生成后令总权重 = 条目 weight 合计，保证每次必出一条。
    sum_w = 0.0
    for ent in entries:
        try:
            sum_w += max(0.0, float(ent.get("weight", 0.0)))
        except (TypeError, ValueError):
            pass
    if sum_w > 0.0:
        ptw = sum_w
    return {
        "package_id": pid,
        "package_name": pname,
        "package_type": ptype,
        "package_total_weight": ptw,
        "entries": entries,
    }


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
    gen_at = db.get("generated_at", "(无 generated_at 字段，可能为旧合并结果)")
    print(
        f"[INFO] 使用 {db_path.relative_to(repo_root)}  generated_at={gen_at}\n"
        "       改 Excel 后须跑 tools/luban/gen_item.bat（或 run_all_export.py --force），仅手改 JSON 不会更新表源。\n"
        "       品质列 rarity：表内整数 1～5 → Godot ItemData 枚举 0～4（1=普通灰边，5=传说）。\n"
        f"       掉落包 package_id：须为**正整数**；.tres 文件名为 {{id}}.tres；"
        f"id={PACKAGE_ID_AUTO_EXPAND_FROM_ALL_ITEMS}：若 drop_package_entry 无有效条目则按 items 全表自动生成，否则按表写。"
    )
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

    drop_pkgs: dict = db.get("drop_packages", {})
    drop_dir = items_root / "drop_packages"
    auto_id = PACKAGE_ID_AUTO_EXPAND_FROM_ALL_ITEMS
    auto_key = str(auto_id)

    def _drop_pkg_has_table_entries(pdata: dict) -> bool:
        raw = pdata.get("entries", [])
        if not isinstance(raw, list) or not raw:
            return False
        for e in raw:
            if isinstance(e, dict) and str(e.get("item_id", "") or "").strip():
                return True
        return False

    if isinstance(drop_pkgs, dict) and drop_pkgs:
        drop_dir.mkdir(parents=True, exist_ok=True)
        for pkg_key, pdata in sorted(
            drop_pkgs.items(),
            key=lambda kv: (int(kv[0]) if str(kv[0]).isdigit() else 0, str(kv[0])),
        ):
            if not isinstance(pdata, dict):
                continue
            try:
                pid_int = int(pkg_key)
            except (TypeError, ValueError):
                print(f"[WARN] skip drop package: invalid package_id {pkg_key!r}")
                continue
            if pid_int <= 0:
                continue
            if pid_int == auto_id:
                ## 常量 id（如 401022）：若 [drop_package_entry] 里配了条目，**必须按表写**，否则策划在表里调的 weight 永远不会进 .tres。
                if _drop_pkg_has_table_entries(pdata):
                    tres_dp = drop_dir / f"{pid_int}.tres"
                    if _write_drop_package_data_tres(tres_dp, pid_int, pdata):
                        updated += 1
                        print(
                            f"[SYNC] {tres_dp.relative_to(repo_root).as_posix()} "
                            f"(package_id={auto_id} 使用表条目 {len(pdata.get('entries', []))} 条)"
                        )
                continue
            tres_dp = drop_dir / f"{pid_int}.tres"
            if _write_drop_package_data_tres(tres_dp, pid_int, pdata):
                updated += 1
                print(f"[SYNC] {tres_dp.relative_to(repo_root).as_posix()}")

    drop_dir.mkdir(parents=True, exist_ok=True)
    if isinstance(drop_pkgs, dict) and auto_key in drop_pkgs:
        pdata_auto = drop_pkgs.get(auto_key)
        if isinstance(pdata_auto, dict) and not _drop_pkg_has_table_entries(pdata_auto):
            rnd_payload = _build_auto_expand_drop_package(items_map, pdata_auto, auto_id)
            rnd_path = drop_dir / f"{auto_id}.tres"
            if _write_drop_package_data_tres(rnd_path, auto_id, rnd_payload):
                updated += 1
                n_ent = len(rnd_payload.get("entries", []))
                print(f"[SYNC] {rnd_path.relative_to(repo_root).as_posix()} (package_id={auto_id} 全物品池 {n_ent} 条)")

    print(f"[DONE] synced item .tres from item_db.json. checked={checked}, updated={updated}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
