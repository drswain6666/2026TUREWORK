## 一次性：将掉落相关 Excel 中 package_id 从字符串改为整数（与 schema / .tres 一致）。
## 若表仍为旧 id 1/2 与列名 global_drop_weight，请先跑 migrate_drop_package_excel_v2.py，再更新 item_schema 中的 package_total_weight 列后导表。
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook

_REPO = Path(__file__).resolve().parents[2]

_MAP = {"test_fixed_loot": 401011, "test_random_loot": 401022}


def _norm_pid(cell_val: object) -> object:
    if cell_val is None:
        return None
    if isinstance(cell_val, int):
        return cell_val
    s = str(cell_val).strip()
    if s in _MAP:
        return _MAP[s]
    try:
        return int(float(s))
    except (TypeError, ValueError):
        return cell_val


def patch_drop_package_base() -> None:
    path = _REPO / "tables/items/drop_package_base.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    # B2: package_id 列类型
    ws["B2"] = "int"
    for r in range(1, ws.max_row + 1):
        if ws.cell(row=r, column=1).value is None and ws.cell(row=r, column=2).value not in (None, "##var", "##type"):
            ws.cell(row=r, column=2).value = _norm_pid(ws.cell(row=r, column=2).value)
    wb.save(path)
    print(f"[OK] {path.relative_to(_REPO)}")


def patch_drop_package_entry() -> None:
    path = _REPO / "tables/items/drop_package_entry.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    ws["B2"] = "int"
    for r in range(1, ws.max_row + 1):
        if ws.cell(row=r, column=1).value is None and ws.cell(row=r, column=2).value not in (None, "##var", "##type"):
            ws.cell(row=r, column=2).value = _norm_pid(ws.cell(row=r, column=2).value)
    wb.save(path)
    print(f"[OK] {path.relative_to(_REPO)}")


def patch_monster_drop_package() -> None:
    path = _REPO / "tables/enemies/monster_drop_package.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    ws["C2"] = "int"
    for r in range(1, ws.max_row + 1):
        if ws.cell(row=r, column=1).value is None and ws.cell(row=r, column=2).value not in (None, "##var", "##type"):
            ws.cell(row=r, column=3).value = _norm_pid(ws.cell(row=r, column=3).value)
    wb.save(path)
    print(f"[OK] {path.relative_to(_REPO)}")


def main() -> int:
    patch_drop_package_base()
    patch_drop_package_entry()
    patch_monster_drop_package()
    print("[DONE] package_id -> int in Excel (401011=fixed, 401022=random pool)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
