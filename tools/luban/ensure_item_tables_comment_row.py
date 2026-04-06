## 为 tables/items 下三张表插入 Luban 第 4 行 ##comment（中文列说明），并把原数据下移一行。
## 其它 tables 子目录下的 xlsx 已自带 ##comment，无需此脚本。
## 用法：tools/python/py312/python.exe tools/luban/ensure_item_tables_comment_row.py
## 若重新运行 bootstrap_item_tables.py 覆盖了 xlsx，可再执行本脚本补回注释行。
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook

ITEM_BASE_COMMENTS: dict[str, str] = {
    "item_id": "唯一ID（字符串），运行时键；建议与 Buff ID 段错开。",
    "item_name": "物品显示名称。",
    "description": "物品描述文本。",
    "icon_path": "图标路径 res://...，规则同 Buff/Skill。",
    "item_type": "物品大类：0=装备(EQUIPMENT)，1=消耗品(CONSUMABLE)。",
    "rarity": "稀有度：0=普通 … 4=传说（与 ItemData.Rarity 顺序一致）。",
    "is_stackable": "是否可堆叠。",
    "max_stack": "最大堆叠数量；不可堆叠时一般为 1。",
}

EQUIPMENT_COMMENTS: dict[str, str] = {
    "item_id": "与 item_base 一致；运行时唯一键。",
    "item_name": "仅备注给人看，不参与逻辑；勿当 ID 使用。",
    "equipment_slot": "装备槽位：0=武器 … 6=饰品（与 EquipmentData 一致）。",
    "stat_modifiers_json": "属性修饰 JSON 数组：stat_type、layer、value。",
    "passive_buff_ids": "被动 Buff ID 列表，英文逗号分隔；须在 Buff 表存在。",
    "inventory_stats_unique": "true 时背包多格同 ID 仅最小序号格施加被动；false 时每格各自施加。",
}

CONSUMABLE_COMMENTS: dict[str, str] = {
    "item_id": "与 item_base 一致；item_base 须 item_type=1。",
    "item_name": "仅备注给人看，不参与逻辑；勿当 ID 使用。",
    "consumable_type": "消耗品子类：0=药水(POTION)，1=弹匣(MAGAZINE)。",
    "reserve_ammo_add": "MAGAZINE 时增加的备弹数；POTION 填 0。",
    "use_cooldown": "使用冷却（秒）；0 表示无冷却。",
    "buff_id": "使用后对自身施加的 Buff ID（须在 buff 表配置完整效果）。",
}


def _patch(path: Path, comments: dict[str, str]) -> None:
    wb = load_workbook(path)
    ws = wb.active
    if str(ws.cell(row=1, column=1).value or "") != "##var":
        raise SystemExit(f"[FAIL] {path.name}: A1 应为 ##var")
    if str(ws.cell(row=4, column=1).value or "") == "##comment":
        print(f"[SKIP] {path.name}: 已有 ##comment 行")
        wb.close()
        return
    ws.insert_rows(4, 1)
    ws.cell(row=4, column=1, value="##comment")
    for col in range(2, ws.max_column + 1):
        header = ws.cell(row=1, column=col).value
        if header is None:
            continue
        key = str(header).strip()
        if key in comments:
            ws.cell(row=4, column=col, value=comments[key])
    wb.save(path)
    wb.close()
    print(f"[OK] {path.name}: 已插入第 4 行中文注释，数据自第 5 行起")


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    items_dir = root / "tables" / "items"
    _patch(items_dir / "item_base.xlsx", ITEM_BASE_COMMENTS)
    _patch(items_dir / "equipment_base.xlsx", EQUIPMENT_COMMENTS)
    _patch(items_dir / "consumable_base.xlsx", CONSUMABLE_COMMENTS)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
