## 生成 character_gameplay_constants.xlsx、item_world_constants.xlsx（Luban 表头第 1～3 行，第 4 行 ##comment，数据第 5 行起）。
##   tools/python/py312/python.exe tools/luban/bootstrap_gameplay_constants_tables.py
from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook


def _write_sheet(
    ws,
    headers: list[str],
    types: list[str],
    groups: list[str],
    comments: list[str],
    data_row: list[object],
) -> None:
    ws.cell(row=1, column=1, value="##var")
    ws.cell(row=2, column=1, value="##type")
    ws.cell(row=3, column=1, value="##group")
    ws.cell(row=4, column=1, value="##comment")
    for i, h in enumerate(headers, start=2):
        ws.cell(row=1, column=i, value=h)
        ws.cell(row=2, column=i, value=types[i - 2])
        ws.cell(row=3, column=i, value=groups[i - 2])
        ws.cell(row=4, column=i, value=comments[i - 2])
    for col, val in enumerate(data_row, start=2):
        ws.cell(row=5, column=col, value=val)


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    char_path = repo / "tables" / "characters" / "character_gameplay_constants.xlsx"
    item_path = repo / "tables" / "items" / "item_world_constants.xlsx"

    wb_c = Workbook()
    ws_c = wb_c.active
    ws_c.title = "constants"
    _write_sheet(
        ws_c,
        headers=["config_key", "pickup_range", "move_target_tolerance"],
        types=["string", "float", "float"],
        groups=["base"] * 3,
        comments=[
            "固定填 default，唯一一行",
            "地面物品拾取距离（角色物理位置到掉落物）",
            "右键走过去拾取时，移动目标点与掉落点允许偏差",
        ],
        data_row=["default", 80.0, 56.0],
    )
    char_path.parent.mkdir(parents=True, exist_ok=True)
    wb_c.save(char_path)

    wb_i = Workbook()
    ws_i = wb_i.active
    ws_i.title = "constants"
    _write_sheet(
        ws_i,
        headers=[
            "config_key",
            "drop_scatter_attempts",
            "drop_radius_min",
            "drop_radius_max",
            "drop_clearance_radius",
        ],
        types=["string", "int", "float", "float", "float"],
        groups=["base"] * 5,
        comments=[
            "固定填 default，唯一一行",
            "丢弃时随机落点尝试次数",
            "相对角色落点随机距离下限",
            "相对角色落点随机距离上限",
            "落点是否与障碍重叠的检测圆半径",
        ],
        data_row=["default", 8, 40.0, 100.0, 14.0],
    )
    wb_i.save(item_path)

    print(f"[DONE] {char_path.relative_to(repo).as_posix()}")
    print(f"[DONE] {item_path.relative_to(repo).as_posix()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
