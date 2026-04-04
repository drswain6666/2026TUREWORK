## 新建掉落包 / 宝箱 / 怪物掉落绑定表（Luban 表头与 stats_schema / item_schema 一致）。
## 仅生成**空表头**；示例数据请用 `seed_loot_chest_test_data.py` 写入 xlsx，再 `gen_item.bat` / `gen_stats.bat` 导出；运行时以 .tres 为准，**勿**依赖脚本写死掉落内容。
from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook

_REPO = Path(__file__).resolve().parents[2]
_LEVELS = _REPO / "tables" / "levels"
_ENEMIES = _REPO / "tables" / "enemies"
_ITEMS = _REPO / "tables" / "items"


def _write_level_chest_spawn_point() -> None:
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "level_id", "point_id", "x", "y"]
    types = ["##type", "int", "string", "float", "float"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 4)
    ws.append(["##comment", "关卡", "点ID", "世界X", "世界Y"])
    out = _LEVELS / "level_chest_spawn_point.xlsx"
    wb.save(out)
    print(f"[OK] {out}")


def _write_level_chest_schedule() -> None:
    wb = Workbook()
    ws = wb.active
    headers = [
        "##var",
        "level_id",
        "schedule_id",
        "spawn_point_ids",
        "time_mode",
        "time_value",
        "spawn_mode",
        "probability",
        "chest_scene_path",
    ]
    types = ["##type", "int", "int", "string", "int", "float", "int", "float", "string"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * (len(headers) - 1))
    ws.append(
        [
            "##comment",
            "关卡",
            "计划ID",
            "逗号分隔 point_id",
            "0=FIXED_TIME 1=INTERVAL",
            "秒",
            "0=全点 1=概率随机一点",
            "0~1",
            "宝箱场景 res://",
        ]
    )
    out = _LEVELS / "level_chest_schedule.xlsx"
    wb.save(out)
    print(f"[OK] {out}")


def _write_monster_drop_package() -> None:
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "monster_id", "package_id"]
    types = ["##type", "int", "int"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 2)
    ws.append(["##comment", "monster_base", "掉落包ID（正整数）"])
    out = _ENEMIES / "monster_drop_package.xlsx"
    wb.save(out)
    print(f"[OK] {out}")


def _write_drop_package_base() -> None:
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "package_id", "package_name", "package_type", "package_total_weight"]
    ## package_id：正整数，建议与怪物等业务 ID 关联（如 monster_id*10+槽位）。
    types = ["##type", "int", "string", "int", "float"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 4)
    ws.append(
        [
            "##comment",
            "包ID(正整数)",
            "备注名",
            "0=FIXED 1=RANDOM",
            "RANDOM 时轮盘总权重；条目 weight 合计<此值则差额为不掉落，合计>此值则以合计为总权重",
        ]
    )
    out = _ITEMS / "drop_package_base.xlsx"
    wb.save(out)
    print(f"[OK] {out}")


def _write_drop_package_entry() -> None:
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "package_id", "entry_id", "item_id", "min_count", "max_count", "weight"]
    types = ["##type", "int", "int", "string", "int", "int", "float"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 6)
    ws.append(["##comment", "包ID(正整数)", "序号", "物品ID", "最小数量", "最大数量", "条目权重"])
    out = _ITEMS / "drop_package_entry.xlsx"
    wb.save(out)
    print(f"[OK] {out}")


def main() -> int:
    _LEVELS.mkdir(parents=True, exist_ok=True)
    _ENEMIES.mkdir(parents=True, exist_ok=True)
    _ITEMS.mkdir(parents=True, exist_ok=True)
    _write_level_chest_spawn_point()
    _write_level_chest_schedule()
    _write_monster_drop_package()
    _write_drop_package_base()
    _write_drop_package_entry()
    print("[DONE] bootstrap loot/chest xlsx")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
