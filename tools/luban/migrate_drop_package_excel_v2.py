## 掉落包 v2 迁移（Excel）：旧 `package_id` 1/2 → 401011/401022；列 `global_drop_weight` → `package_total_weight`；随机包示例总权重改为 100。
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook

_REPO = Path(__file__).resolve().parents[2]

_OLD_PKG_TO_NEW: dict[int, int] = {1: 401011, 2: 401022, 1000: 401011, 2000: 401022}


def _remap_pkg_cell(val: object) -> object:
    if val is None:
        return None
    try:
        i = int(float(val))
    except (TypeError, ValueError):
        return val
    return _OLD_PKG_TO_NEW.get(i, val)


def migrate_drop_package_base() -> None:
    path = _REPO / "tables/items/drop_package_base.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    for c in range(1, ws.max_column + 1):
        h = ws.cell(row=1, column=c).value
        if h == "global_drop_weight":
            ws.cell(row=1, column=c, value="package_total_weight")
            break
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=1).value is not None:
            continue
        pid_col = 2
        raw = ws.cell(row=r, column=pid_col).value
        new_id = _remap_pkg_cell(raw)
        if new_id != raw:
            ws.cell(row=r, column=pid_col, value=new_id)
        ## 原 id=2 的随机包：旧「空槽权重 10」无直接对应，统一改为总权重 100（与 README 示例一致）。
        try:
            old_i = int(float(raw)) if raw is not None else 0
        except (TypeError, ValueError):
            old_i = 0
        if old_i in (2, 2000):
            ws.cell(row=r, column=5, value=100.0)
        new_i = int(float(ws.cell(row=r, column=pid_col).value or 0))
        if new_i == 401011:
            ws.cell(row=r, column=3, value="40101·测试固定掉落")
        elif new_i == 401022:
            ws.cell(row=r, column=3, value="40102·测试随机掉落(全物品池)")
    wb.save(path)
    print(f"[OK] {path.relative_to(_REPO)}")


def migrate_drop_package_entry() -> None:
    path = _REPO / "tables/items/drop_package_entry.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=1).value is not None:
            continue
        pid_col = 2
        raw = ws.cell(row=r, column=pid_col).value
        new_id = _remap_pkg_cell(raw)
        if new_id != raw:
            ws.cell(row=r, column=pid_col, value=new_id)
    wb.save(path)
    print(f"[OK] {path.relative_to(_REPO)}")


def migrate_monster_drop_package() -> None:
    path = _REPO / "tables/enemies/monster_drop_package.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=1).value is not None:
            continue
        pkg_col = 3
        raw = ws.cell(row=r, column=pkg_col).value
        new_id = _remap_pkg_cell(raw)
        if new_id != raw:
            ws.cell(row=r, column=pkg_col, value=new_id)
    wb.save(path)
    print(f"[OK] {path.relative_to(_REPO)}")


def main() -> int:
    migrate_drop_package_base()
    migrate_drop_package_entry()
    migrate_monster_drop_package()
    print("[DONE] drop package Excel v2 migration (ids + package_total_weight column)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
