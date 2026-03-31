# -*- coding: utf-8 -*-
"""一次性：把小炮技能/绑定/职业行写入 Excel，便于后续 Luban 以表为权威源导表。"""
from __future__ import annotations

import json
from copy import deepcopy
from pathlib import Path

from openpyxl import load_workbook

REPO = Path(__file__).resolve().parents[2]
SKILL_BASE = REPO / "tables/abilities/skill_base.xlsx"
SKILL_BIND = REPO / "tables/abilities/skill_bindings.xlsx"
CHAR_BASE = REPO / "tables/characters/characters_base.xlsx"
CHAR_LEVEL_EXP = REPO / "tables/characters/characters_level_exp.xlsx"

ICON_PASSIVE = "res://assets/icon/Separated Files/64x64/fc1229.png"
ICON_ACT = "res://assets/icon/Separated Files/64x64/fc1234.png"
ICON_GREN = "res://assets/icon/Separated Files/64x64/fc732.png"

DMG_BASIC = json.dumps(
    {
        "sub_resource_id": "DamageCalculationStrategy_1",
        "scalings": [
            {"sub_resource_id": "DamageScaling_1", "coefficient": 15.0},
            {"sub_resource_id": "DamageScaling_2", "source": 1},
        ],
    },
    ensure_ascii=False,
    separators=(",", ":"),
)
DMG_21114 = json.dumps(
    {
        "sub_resource_id": "DamageCalculationStrategy_1",
        "scalings": [
            {"sub_resource_id": "DamageScaling_1", "coefficient": 10.0},
            {"sub_resource_id": "DamageScaling_2", "source": 1},
        ],
    },
    ensure_ascii=False,
    separators=(",", ":"),
)
DMG_21115 = json.dumps(
    {
        "sub_resource_id": "DamageCalculationStrategy_1",
        "scalings": [
            {"sub_resource_id": "DamageScaling_1", "coefficient": 45.0},
            {"sub_resource_id": "DamageScaling_2", "source": 1},
        ],
    },
    ensure_ascii=False,
    separators=(",", ":"),
)

SKILL_ROWS: list[dict] = [
    {
        "skill_id": "21110",
        "level": 1,
        "skill_name": "爆炸火花（说明）",
        "description": "被动效果见 E 技能「爆炸火花」：普攻击杀敌人时造成周围 AOE。",
        "energy_cost": 0.0,
        "windup_duration": 0.0,
        "active_duration": 0.0,
        "recovery_duration": 0.0,
        "can_move_during_recovery": True,
        "is_passive": True,
        "cooldown": 0.0,
        "tracking_range": 0.0,
        "ability_range": 0.0,
        "icon_path": ICON_PASSIVE,
        "stats_path": "res://resources/stats/abilities/xiaopao/21110.tres",
        "ability_scene_path": "res://src/content/heroes/xiaopao/abilities/xiaopao_passive_stub.tscn",
        "damage_strategy_json": "{}",
        "parameters_json": "{}",
        "skill_type": "passive_ability",
    },
    {
        "skill_id": "21111",
        "level": 1,
        "skill_name": "小炮普攻",
        "description": "远程普通攻击",
        "energy_cost": 0.0,
        "windup_duration": 0.0,
        "active_duration": 0.1,
        "recovery_duration": 1.0,
        "can_move_during_recovery": True,
        "is_passive": False,
        "cooldown": -1.0,
        "tracking_range": 200.0,
        "ability_range": 200.0,
        "icon_path": "",
        "stats_path": "res://resources/stats/abilities/xiaopao/21111.tres",
        "ability_scene_path": "res://src/content/heroes/xiaopao/abilities/xiaopao_attack.tscn",
        "damage_strategy_json": DMG_BASIC,
        "parameters_json": json.dumps({"speed": 400.0}, ensure_ascii=False, separators=(",", ":")),
        "skill_type": "basic_attack",
    },
    {
        "skill_id": "21112",
        "level": 1,
        "skill_name": "急速射击",
        "description": "开关：提高攻速、降低移速，消耗能量。",
        "energy_cost": 15.0,
        "windup_duration": 0.0,
        "active_duration": 0.0,
        "recovery_duration": 0.0,
        "can_move_during_recovery": True,
        "is_passive": False,
        "cooldown": -1.0,
        "tracking_range": 0.0,
        "ability_range": 0.0,
        "icon_path": ICON_ACT,
        "stats_path": "res://resources/stats/abilities/xiaopao/21112.tres",
        "ability_scene_path": "res://src/content/heroes/xiaopao/abilities/rapid_fire.tscn",
        "damage_strategy_json": "{}",
        "parameters_json": "{}",
        "skill_type": "active_skill",
    },
    {
        "skill_id": "21113",
        "level": 1,
        "skill_name": "火箭跳跃",
        "description": "向鼠标方向快速位移；不消耗能量。",
        "energy_cost": 0.0,
        "windup_duration": 0.0,
        "active_duration": 0.0,
        "recovery_duration": 0.0,
        "can_move_during_recovery": True,
        "is_passive": False,
        "cooldown": 10.0,
        "tracking_range": 0.0,
        "ability_range": 0.0,
        "icon_path": ICON_ACT,
        "stats_path": "res://resources/stats/abilities/xiaopao/21113.tres",
        "ability_scene_path": "res://src/content/heroes/xiaopao/abilities/rocket_jump.tscn",
        "damage_strategy_json": "{}",
        "parameters_json": "{}",
        "skill_type": "active_skill",
    },
    {
        "skill_id": "21114",
        "level": 1,
        "skill_name": "爆炸火花",
        "description": "投掷手雷造成范围伤害；被动：普攻击杀触发周围 AOE。",
        "energy_cost": 15.0,
        "windup_duration": 0.0,
        "active_duration": 0.0,
        "recovery_duration": 0.0,
        "can_move_during_recovery": True,
        "is_passive": False,
        "cooldown": 2.0,
        "tracking_range": 320.0,
        "ability_range": 220.0,
        "icon_path": ICON_GREN,
        "stats_path": "res://resources/stats/abilities/xiaopao/21114.tres",
        "ability_scene_path": "res://src/content/heroes/xiaopao/abilities/explosive_charge.tscn",
        "damage_strategy_json": DMG_21114,
        "parameters_json": json.dumps(
            {
                "arc_height": 80.0,
                "flight_duration": 0.5,
                "explosion_radius": 64.0,
                "passive_splash_radius": 80.0,
            },
            ensure_ascii=False,
            separators=(",", ":"),
        ),
        "skill_type": "active_skill",
    },
    {
        "skill_id": "21115",
        "level": 1,
        "skill_name": "毁灭射击",
        "description": "对单体造成巨额伤害，扇形击退并眩晕周围敌人。",
        "energy_cost": 60.0,
        "windup_duration": 0.0,
        "active_duration": 0.0,
        "recovery_duration": 0.0,
        "can_move_during_recovery": True,
        "is_passive": False,
        "cooldown": 45.0,
        "tracking_range": 400.0,
        "ability_range": 280.0,
        "icon_path": ICON_GREN,
        "stats_path": "res://resources/stats/abilities/xiaopao/21115.tres",
        "ability_scene_path": "res://src/content/heroes/xiaopao/abilities/devastating_shot.tscn",
        "damage_strategy_json": DMG_21115,
        "parameters_json": json.dumps(
            {
                "damage": 180.0,
                "speed": 520.0,
                "splash_radius": 140.0,
                "splash_sector_angle": 100.0,
                "splash_knockback": 520.0,
            },
            ensure_ascii=False,
            separators=(",", ":"),
        ),
        "skill_type": "active_skill",
    },
]

BIND_ROWS: list[tuple[str, str, str, str, str]] = [
    ("xiaopao", "res://src/content/heroes/xiaopao/entity/xiaopao.tscn", "basic_attack", "21111", "res://src/content/heroes/xiaopao/abilities/xiaopao_attack.tscn"),
    ("xiaopao", "res://src/content/heroes/xiaopao/entity/xiaopao.tscn", "passive_ability", "21110", "res://src/content/heroes/xiaopao/abilities/xiaopao_passive_stub.tscn"),
    ("xiaopao", "res://src/content/heroes/xiaopao/entity/xiaopao.tscn", "slot_1", "21112", "res://src/content/heroes/xiaopao/abilities/rapid_fire.tscn"),
    ("xiaopao", "res://src/content/heroes/xiaopao/entity/xiaopao.tscn", "slot_2", "21113", "res://src/content/heroes/xiaopao/abilities/rocket_jump.tscn"),
    ("xiaopao", "res://src/content/heroes/xiaopao/entity/xiaopao.tscn", "slot_3", "21114", "res://src/content/heroes/xiaopao/abilities/explosive_charge.tscn"),
    ("xiaopao", "res://src/content/heroes/xiaopao/entity/xiaopao.tscn", "slot_4", "21115", "res://src/content/heroes/xiaopao/abilities/devastating_shot.tscn"),
]


def _header_map(ws, row: int = 1) -> dict[str, int]:
    return {
        str(ws.cell(row=row, column=col).value): col
        for col in range(1, ws.max_column + 1)
        if ws.cell(row=row, column=col).value
    }


def _existing_skill_ids(ws, col_map: dict[str, int]) -> set[str]:
    c_skill = col_map["skill_id"]
    out: set[str] = set()
    for r in range(5, ws.max_row + 1):
        v = ws.cell(row=r, column=c_skill).value
        if v is not None and str(v).strip():
            out.add(str(v).strip())
    return out


def patch_skill_base() -> int:
    wb = load_workbook(SKILL_BASE)
    ws = wb.active
    col_map = _header_map(ws)
    existing = _existing_skill_ids(ws, col_map)
    if "21110" in existing:
        print("[SKIP] skill_base already has 21110+")
        wb.close()
        return 0
    next_r = ws.max_row + 1
    for d in SKILL_ROWS:
        ws.cell(row=next_r, column=1, value=None)
        for k, v in d.items():
            ws.cell(row=next_r, column=col_map[k], value=v)
        next_r += 1
    wb.save(SKILL_BASE)
    wb.close()
    print(f"[DONE] appended {len(SKILL_ROWS)} rows to skill_base.xlsx")
    return 0


def patch_skill_bindings() -> int:
    wb = load_workbook(SKILL_BIND)
    ws = wb.active
    col_map = _header_map(ws)
    c_owner = col_map["owner_id"]
    c_skill = col_map["skill_id"]
    existing: set[tuple[str, str]] = set()
    for r in range(5, ws.max_row + 1):
        o = ws.cell(row=r, column=c_owner).value
        s = ws.cell(row=r, column=c_skill).value
        if o and s:
            existing.add((str(o).strip(), str(s).strip()))
    if ("xiaopao", "21110") in existing:
        print("[SKIP] skill_bindings already has xiaopao")
        wb.close()
        return 0
    next_r = ws.max_row + 1
    for owner, scene, slot, sid, spath in BIND_ROWS:
        ws.cell(row=next_r, column=1, value=None)
        ws.cell(row=next_r, column=col_map["owner_id"], value=owner)
        ws.cell(row=next_r, column=col_map["owner_scene_path"], value=scene)
        ws.cell(row=next_r, column=col_map["slot_name"], value=slot)
        ws.cell(row=next_r, column=col_map["skill_id"], value=sid)
        ws.cell(row=next_r, column=col_map["skill_scene_path"], value=spath)
        next_r += 1
    wb.save(SKILL_BIND)
    wb.close()
    print(f"[DONE] appended {len(BIND_ROWS)} rows to skill_bindings.xlsx")
    return 0


def patch_characters() -> int:
    wb = load_workbook(CHAR_BASE)
    ws = wb.active
    col_map = _header_map(ws)
    c_pid = col_map["profession_id"]
    has_30004 = False
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=c_pid).value == 30004:
            has_30004 = True
            break
    if has_30004:
        print("[SKIP] characters_base already has 30004")
        wb.close()
        return 0
    vayne_rows: list[list] = []
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=c_pid).value == 30002:
            row_vals = [ws.cell(row=r, column=c).value for c in range(1, ws.max_column + 1)]
            vayne_rows.append(row_vals)
    if len(vayne_rows) != 18:
        print(f"[ERROR] expected 18 rows for 30002, got {len(vayne_rows)}")
        wb.close()
        return 1
    next_r = ws.max_row + 1
    for row_vals in vayne_rows:
        new_vals = deepcopy(row_vals)
        # columns 1-based: profession_id B=2, level C=3, name D=4, stats E=5, scene F=6
        new_vals[1] = 30004
        new_vals[3] = "xiaopao"
        new_vals[4] = "res://resources/stats/characters/30004.tres"
        new_vals[5] = "res://src/content/heroes/xiaopao/entity/xiaopao.tscn"
        for c, val in enumerate(new_vals, start=1):
            ws.cell(row=next_r, column=c, value=val)
        next_r += 1
    wb.save(CHAR_BASE)
    wb.close()
    print("[DONE] appended 18 rows for profession 30004 (xiaopao) to characters_base.xlsx")
    return 0


def patch_characters_level_exp() -> int:
    """若 xiaopao 升级经验列为 0，则从 vayne 同等级复制（导表写入 .tres 依赖此表）。"""
    if not CHAR_LEVEL_EXP.exists():
        print("[SKIP] characters_level_exp.xlsx not found")
        return 0
    wb = load_workbook(CHAR_LEVEL_EXP)
    ws = wb.active
    col_map = _header_map(ws)
    c_name = col_map.get("profession_name")
    c_level = col_map.get("level")
    c_req = col_map.get("required_exp")
    if not c_name or not c_level or not c_req:
        wb.close()
        print("[SKIP] characters_level_exp missing columns")
        return 0
    vayne_exp: dict[int, int] = {}
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=c_name).value == "vayne":
            lv = int(ws.cell(row=r, column=c_level).value or 0)
            vayne_exp[lv] = int(ws.cell(row=r, column=c_req).value or 0)
    if len(vayne_exp) < 1:
        wb.close()
        print("[WARN] no vayne rows in characters_level_exp, skip xiaopao exp fix")
        return 0
    changed = 0
    for r in range(5, ws.max_row + 1):
        if ws.cell(row=r, column=c_name).value != "xiaopao":
            continue
        lv = int(ws.cell(row=r, column=c_level).value or 0)
        cur = int(ws.cell(row=r, column=c_req).value or 0)
        if cur == 0 and lv in vayne_exp:
            ws.cell(row=r, column=c_req, value=vayne_exp[lv])
            changed += 1
    wb.save(CHAR_LEVEL_EXP)
    wb.close()
    if changed:
        print(f"[DONE] filled required_exp for {changed} xiaopao rows in characters_level_exp.xlsx (from vayne)")
    else:
        print("[SKIP] xiaopao level exp already non-zero or no rows")
    return 0


def main() -> int:
    code = patch_skill_base()
    if code != 0:
        return code
    code = patch_skill_bindings()
    if code != 0:
        return code
    code = patch_characters()
    if code != 0:
        return code
    return patch_characters_level_exp()


if __name__ == "__main__":
    raise SystemExit(main())
