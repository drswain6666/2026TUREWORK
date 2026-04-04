## 向掉落/宝箱相关 Excel **追加**测试行（数据从第 5 行起，A 列为 None）。
##
## 权威流程仍是 **xlsx → Luban → merge → sync**；本脚本等价于在 Excel 里手填示例，**不是**运行时写死数据。
## 勿重复执行，否则会重复追加行。建议空表顺序：`bootstrap_loot_and_chest_tables.py` → 本脚本 → `bootstrap_item_tables.py`（须含 2001～2102 等 item_id）→ `gen_item.bat` / `gen_stats.bat`。
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook

_REPO = Path(__file__).resolve().parents[2]
CHEST_SCENE = "res://src/content/entities/enemies/chest/chest.tscn"

## 与 drop_package_entry 列一致：A=None, package_id, entry_id, item_id, min_count, max_count, weight（与仓库内常用测试权重一致，合计>100 无空奖）
_DROP_ENTRY_ROWS_401022: list[list[object]] = [
    [None, 401022, 1, "2001", 1, 3, 35.0],
    [None, 401022, 2, "2002", 1, 2, 25.0],
    [None, 401022, 3, "2003", 1, 2, 20.0],
    [None, 401022, 4, "2101", 1, 2, 20.0],
    [None, 401022, 5, "2102", 1, 2, 20.0],
]


def _append_rows(path: Path, rows: list[list[object]]) -> None:
    wb = load_workbook(path)
    ws = wb.active
    for row in rows:
        ws.append(row)
    wb.save(path)
    print(f"[OK] appended {len(rows)} row(s) -> {path.relative_to(_REPO)}")


def main() -> int:
    _append_rows(
        _REPO / "tables/items/drop_package_base.xlsx",
        [
            [None, 401011, "40101·测试固定掉落", 0, 0.0],
            [None, 401022, "40102·测试随机掉落(全物品池)", 1, 100.0],
        ],
    )
    _append_rows(
        _REPO / "tables/items/drop_package_entry.xlsx",
        [
            [None, 401011, 1, "2001", 1, 2, 1.0],
            [None, 401011, 2, "2002", 1, 1, 1.0],
            *_DROP_ENTRY_ROWS_401022,
        ],
    )
    _append_rows(
        _REPO / "tables/enemies/monster_drop_package.xlsx",
        [
            [None, 40101, 401011],
            [None, 40102, 401022],
        ],
    )
    _append_rows(
        _REPO / "tables/levels/level_chest_spawn_point.xlsx",
        [
            [None, 50001, "chest_spawn_a", 0.0, 180.0],
            [None, 50001, "chest_spawn_b", -220.0, 200.0],
            [None, 50001, "chest_spawn_c", 220.0, 200.0],
        ],
    )
    _append_rows(
        _REPO / "tables/levels/level_chest_schedule.xlsx",
        [
            [None, 50001, 1, "chest_spawn_a", 0, 0.0, 0, 1.0, CHEST_SCENE],
            [None, 50001, 2, "chest_spawn_b,chest_spawn_c", 1, 20.0, 1, 0.55, CHEST_SCENE],
        ],
    )
    print("[DONE] seed loot/chest test data")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
