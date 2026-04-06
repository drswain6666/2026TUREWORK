## 生成 tables/items 下三张 Luban Excel（含测试数据）。仓库内执行：
##   tools/python/py312/python.exe tools/luban/bootstrap_item_tables.py
##
## 仅写入 Luban 三行表头（##var / ##type / ##group）与数据；**不在此脚本写入 ##comment**。
## 生成后若需第 4 行中文备注：tools/python/py312/python.exe tools/luban/ensure_item_tables_comment_row.py
from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook


def _write_luban_sheet(
    ws,
    headers: list[str],
    types: list[str],
    groups: list[str],
    data_rows: list[list[object]],
) -> None:
    ws.cell(row=1, column=1, value="##var")
    ws.cell(row=2, column=1, value="##type")
    ws.cell(row=3, column=1, value="##group")
    for i, h in enumerate(headers, start=2):
        ws.cell(row=1, column=i, value=h)
        ws.cell(row=2, column=i, value=types[i - 2])
        ws.cell(row=3, column=i, value=groups[i - 2])
    out_row = 4
    for row in data_rows:
        for col_idx, val in enumerate(row, start=2):
            ws.cell(row=out_row, column=col_idx, value=val)
        out_row += 1


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    out_dir = repo / "tables" / "items"
    out_dir.mkdir(parents=True, exist_ok=True)

    icon = "res://assets/icon/Separated Files/64x64/fc1234.png"

    wb_item = Workbook()
    ws_i = wb_item.active
    ws_i.title = "items"
    _write_luban_sheet(
        ws_i,
        headers=[
            "item_id",
            "item_name",
            "description",
            "icon_path",
            "item_type",
            "rarity",
            "is_stackable",
            "max_stack",
        ],
        types=["string", "string", "string", "string", "int", "int", "bool", "int"],
        groups=["base"] * 8,
        data_rows=[
            ["2001", "净化药水", "驱散可驱散的减益效果", icon, 1, 0, True, 20],
            ["2002", "红药水", "持续恢复生命值", icon, 1, 0, True, 20],
            ["2003", "蓝药水", "提升能量恢复速度", icon, 1, 0, True, 20],
            ["2101", "测试长剑", "测试用武器，增加攻击力", icon, 0, 1, False, 1],
            ["2102", "测试板甲", "测试用护甲，增加防御力", icon, 0, 1, False, 1],
        ],
    )
    wb_item.save(out_dir / "item_base.xlsx")

    wb_eq = Workbook()
    ws_e = wb_eq.active
    ws_e.title = "equipment"
    _write_luban_sheet(
        ws_e,
        headers=[
            "item_id",
            "item_name",
            "equipment_slot",
            "stat_modifiers_json",
            "passive_buff_ids",
            "inventory_stats_unique",
        ],
        types=["string", "string", "int", "string", "string", "bool"],
        groups=["base"] * 6,
        data_rows=[
            [
                "2101",
                "测试长剑",
                0,
                '[{"stat_type":5,"layer":0,"value":15}]',
                "",
                False,
            ],
            [
                "2102",
                "测试板甲",
                1,
                '[{"stat_type":7,"layer":0,"value":12}]',
                "",
                False,
            ],
        ],
    )
    wb_eq.save(out_dir / "equipment_base.xlsx")

    wb_c = Workbook()
    ws_c = wb_c.active
    ws_c.title = "consumable"
    _write_luban_sheet(
        ws_c,
        headers=["item_id", "item_name", "consumable_type", "use_cooldown", "buff_id", "reserve_ammo_add"],
        types=["string", "string", "int", "float", "string"],
        groups=["base"] * 5,
        data_rows=[
            ["2001", "净化药水", 0, 30.0, "1011"],
            ["2002", "红药水", 0, 15.0, "1012"],
            ["2003", "蓝药水", 0, 15.0, "1013"],
        ],
    )
    wb_c.save(out_dir / "consumable_base.xlsx")

    print(f"[DONE] wrote item tables under {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
