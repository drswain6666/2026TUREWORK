"""One-off / idempotent patches for skill Excel tables (attribute pick + min learn level)."""
from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook, load_workbook

REPO = Path(__file__).resolve().parents[2]
ABILITIES = REPO / "tables" / "abilities"
ATTRIBUTE_TABLES = REPO / "tables" / "attribute"


def patch_skill_bindings() -> None:
    path = ABILITIES / "skill_bindings.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    if ws.cell(1, 3).value == "skill_id":
        print("[SKIP] skill_bindings.xlsx already new schema (owner_id + skill_id)")
        wb.close()
        return
    last_col = ws.max_column
    if ws.cell(1, last_col).value == "min_learn_level":
        print("[SKIP] skill_bindings.xlsx already has min_learn_level")
        wb.close()
        return
    col = last_col + 1
    ws.cell(1, col, "min_learn_level")
    ws.cell(2, col, "int")
    ws.cell(3, col, None)
    ws.cell(4, col, "0=无限制；达到该玩家等级后才可用技能点升级此槽")
    for r in range(5, ws.max_row + 1):
        if ws.cell(r, 2).value is None and ws.cell(r, 3).value is None:
            continue
        if any(ws.cell(r, c).value not in (None, "") for c in range(2, last_col + 1)):
            ws.cell(r, col, 0)
    wb.save(path)
    wb.close()
    print("[OK] skill_bindings.xlsx +min_learn_level")


def patch_progression_constants() -> None:
    path = ABILITIES / "skill_progression_constants.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    last_col = ws.max_column
    if ws.cell(1, last_col).value == "attribute_select_unlock_level":
        print("[SKIP] skill_progression_constants.xlsx already has attribute_select_unlock_level")
        wb.close()
        return
    col = last_col + 1
    ws.cell(1, col, "attribute_select_unlock_level")
    ws.cell(2, col, "int")
    ws.cell(3, col, None)
    ws.cell(4, col, "3选1属性界面解锁等级；0=始终开启")
    ws.cell(5, col, 2)
    wb.save(path)
    wb.close()
    print("[OK] skill_progression_constants.xlsx +attribute_select_unlock_level (default 2)")


def create_attribute_pool() -> None:
    ATTRIBUTE_TABLES.mkdir(parents=True, exist_ok=True)
    path = ATTRIBUTE_TABLES / "attribute_pool.xlsx"
    if path.exists():
        wb = load_workbook(path)
        ws = wb.active
        if ws.cell(1, 2).value == "entry_id":
            print("[SKIP] attribute_pool.xlsx already present")
            wb.close()
            return
        wb.close()
    wb = Workbook()
    ws = wb.active
    headers = [
        "entry_id",
        "character_id",
        "level_range_min",
        "level_range_max",
        "stat_type",
        "modify_layer",
        "quality",
        "value",
        "weight",
    ]
    types = ["string", "string", "int", "int", "string", "string", "string", "float", "int"]
    row1 = ["##var"] + headers
    row2 = ["##type"] + types
    row3 = ["##group"] + [None] * len(headers)
    row4 = ["##comment"] + [
        "唯一ID",
        "空=全英雄；否则填 profession_id 如 garen",
        "含",
        "-1=无上限",
        "StatType 枚举名",
        "FLAT_ADD 等",
        "COMMON/RARE/EPIC/LEGENDARY",
        "修饰数值",
        "池内权重",
    ]
    for i, vals in enumerate([row1, row2, row3, row4], start=1):
        for j, v in enumerate(vals, start=1):
            ws.cell(i, j, v)
    samples = [
        ("ap_c1", "", 1, -1, "ATTACK_POWER", "FLAT_ADD", "COMMON", 8.0, 50),
        ("ap_c2", "", 1, -1, "ATTACK_POWER", "FLAT_ADD", "RARE", 14.0, 20),
        ("ap_c3", "", 1, -1, "ATTACK_POWER", "FLAT_ADD", "EPIC", 22.0, 8),
        ("hp_c1", "", 1, -1, "MAX_HEALTH", "FLAT_ADD", "COMMON", 80.0, 50),
        ("hp_c2", "", 1, -1, "MAX_HEALTH", "FLAT_ADD", "RARE", 140.0, 20),
        ("def_c1", "", 1, -1, "DEFENSE", "FLAT_ADD", "COMMON", 6.0, 40),
        ("crit_c1", "", 1, -1, "CRIT_RATE", "FLAT_ADD", "COMMON", 0.03, 30),
        ("crit_r1", "", 1, -1, "CRIT_RATE", "FLAT_ADD", "RARE", 0.06, 12),
        ("spd_c1", "", 1, -1, "MOVE_SPEED", "FLAT_ADD", "COMMON", 15.0, 35),
    ]
    r = 5
    for row in samples:
        ws.cell(r, 1, None)
        for j, v in enumerate(row, start=2):
            ws.cell(r, j, v)
        r += 1
    wb.save(path)
    wb.close()
    print("[OK] attribute_pool.xlsx created with sample rows")


def main() -> int:
    patch_skill_bindings()
    patch_progression_constants()
    create_attribute_pool()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
