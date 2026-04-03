## 将 monster_base.xlsx 重建为与 LevelBaseStatsEntry / sync_stats_json_to_tres 字段一致（含护盾与 attack_range_points）。
## 从旧版列顺序迁移数据；新增列默认 0。可重复执行（覆盖 Sheet）。
from __future__ import annotations

import sys
from pathlib import Path

from openpyxl import Workbook
from openpyxl import load_workbook

_REPO = Path(__file__).resolve().parents[2]
_MONSTER_PATH = _REPO / "tables" / "enemies" / "monster_base.xlsx"
_CHAR_PATH = _REPO / "tables" / "characters" / "characters_base.xlsx"

# 与 stats_schema.xml MonsterBaseRow、sync_stats_json_to_tres._build_level_entry_block 对齐
_MONSTER_VARS: list[str] = [
    "monster_id",
    "monster_level",
    "monster_name",
    "monster_display_name",
    "stats_path",
    "enemy_scene_path",
    "movement_type",
    "max_health",
    "speed",
    "attack_power",
    "attack_speed",
    "defense",
    "crit_rate",
    "crit_damage",
    "shield_max",
    "shield_current",
    "shield_regen_per_second",
    "shield_unbroken_recovery_delay",
    "shield_broken_recovery_delay",
    "shield_type",
    "shield_priority",
    "energy_max",
    "energy_current",
    "energy_regen_per_second",
    "health_regen_per_second",
    "attack_range_points",
    "exp_reward",
    "corruption_value",
]

_MONSTER_TYPES: list[str] = (
    ["int", "int", "string", "string", "string", "string", "int"]
    + ["float"] * 7
    + ["float"] * 5
    + ["int", "int"]
    + ["float"] * 4
    + ["float", "int"]
)

_MONSTER_COMMENTS: list[str] = [
    "怪物唯一ID（全局唯一数值）",
    "怪物等级（与 monster_id 组成联合索引）",
    "内部名称",
    "界面显示名（中文等，可空）",
    "属性资源路径（EnemyStats .tres）",
    "怪物场景路径",
    "移动形态：0=地面 1=飞行（EnemyStats.MovementType）",
    "最大生命值",
    "移动速度",
    "攻击力",
    "攻击速度倍率",
    "防御力",
    "暴击率（0~1）",
    "暴击伤害倍率",
    "护盾上限",
    "护盾初始值",
    "护盾每秒回复",
    "未破盾回复延迟（秒）",
    "破盾后回复延迟（秒）",
    "护盾类型（0=普通）",
    "护盾扣除优先级（数值越大越先扣）",
    "能量上限",
    "能量初始值",
    "能量每秒回复",
    "生命每秒回复",
    "普攻射程补偿点；额外像素距离=该值×10（与 LevelBaseStatsEntry 一致）",
    "击杀奖励经验",
]


def _read_old_monster_rows(path: Path) -> list[dict[str, object]]:
    wb = load_workbook(path, data_only=True)
    ws = wb.active
    headers: list[str] = []
    for c in range(2, ws.max_column + 1):
        v = ws.cell(1, c).value
        if v:
            headers.append(str(v))
    rows_out: list[dict[str, object]] = []
    for r in range(5, ws.max_row + 1):
        if all(ws.cell(r, c).value in (None, "") for c in range(2, ws.max_column + 1)):
            continue
        row: dict[str, object] = {}
        for i, h in enumerate(headers):
            row[h] = ws.cell(r, i + 2).value
        rows_out.append(row)
    wb.close()
    return rows_out


def _migrate_old_row(old: dict[str, object]) -> dict[str, object]:
    """旧列：… crit_damage, exp_reward, energy_*, health_regen（无护盾、无 attack_range_points）。"""
    return {
        "monster_id": old.get("monster_id"),
        "monster_level": old.get("monster_level"),
        "monster_name": old.get("monster_name"),
        "monster_display_name": old.get("monster_display_name", "") or "",
        "stats_path": old.get("stats_path"),
        "enemy_scene_path": old.get("enemy_scene_path"),
        "movement_type": old.get("movement_type", 0),
        "max_health": old.get("max_health"),
        "speed": old.get("speed"),
        "attack_power": old.get("attack_power"),
        "attack_speed": old.get("attack_speed"),
        "defense": old.get("defense"),
        "crit_rate": old.get("crit_rate"),
        "crit_damage": old.get("crit_damage"),
        "shield_max": 0.0,
        "shield_current": 0.0,
        "shield_regen_per_second": 0.0,
        "shield_unbroken_recovery_delay": 0.0,
        "shield_broken_recovery_delay": 0.0,
        "shield_type": 0,
        "shield_priority": 0,
        "energy_max": old.get("energy_max", 0),
        "energy_current": old.get("energy_current", 0),
        "energy_regen_per_second": old.get("energy_regen_per_second", 0),
        "health_regen_per_second": old.get("health_regen_per_second", 0),
        "attack_range_points": 0.0,
        "exp_reward": old.get("exp_reward"),
    }


def rebuild_monster_sheet(path: Path = _MONSTER_PATH) -> int:
    old_rows = _read_old_monster_rows(path)
    migrated = [_migrate_old_row(r) for r in old_rows]

    wb = Workbook()
    ws = wb.active
    ws.title = "Sheet"

    ws.cell(1, 1, "##var")
    ws.cell(2, 1, "##type")
    ws.cell(3, 1, "##group")
    ws.cell(4, 1, "##comment")
    for i, name in enumerate(_MONSTER_VARS):
        c = i + 2
        ws.cell(1, c, name)
        ws.cell(2, c, _MONSTER_TYPES[i])
        ws.cell(3, c, None)
        ws.cell(4, c, _MONSTER_COMMENTS[i])

    start_row = 5
    for idx, row in enumerate(migrated):
        r = start_row + idx
        ws.cell(r, 1, None)
        for i, key in enumerate(_MONSTER_VARS):
            ws.cell(r, i + 2, row.get(key))

    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)
    wb.close()
    return len(migrated)


def patch_character_attack_range_meta(path: Path = _CHAR_PATH) -> bool:
    wb = load_workbook(path)
    ws = wb.active
    cols: dict[str, int] = {}
    for c in range(2, ws.max_column + 1):
        v = ws.cell(1, c).value
        if v:
            cols[str(v)] = c
    col = cols.get("attack_range_points")
    if col is None:
        wb.close()
        return False
    ws.cell(2, col, "float")
    ws.cell(3, col, None)
    ws.cell(4, col, "普攻射程补偿点；额外像素距离=该值×10（与 LevelBaseStatsEntry 一致）")
    wb.save(path)
    wb.close()
    return True


def main() -> int:
    n = rebuild_monster_sheet()
    print(f"[OK] monster_base.xlsx rebuilt, data rows={n}")
    if patch_character_attack_range_meta():
        print("[OK] characters_base.xlsx attack_range_points ##type/##comment patched")
    else:
        print("[WARN] characters_base.xlsx missing attack_range_points column")
    return 0


if __name__ == "__main__":
    sys.exit(main())
