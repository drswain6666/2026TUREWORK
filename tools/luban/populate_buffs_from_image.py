from __future__ import annotations

import json
from pathlib import Path

from openpyxl import load_workbook


BASE_ROWS = [
    {
        "buff_id": "1001",
        "buff_name": "中毒",
        "description": "每秒受到5点伤害",
        "buff_type": "DEBUFF",
        "duration": 3.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "中毒",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1002",
        "buff_name": "减速",
        "description": "移动速度降低30%",
        "buff_type": "DEBUFF",
        "duration": 3.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "减速",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1003",
        "buff_name": "勇气",
        "description": "防御力+50",
        "buff_type": "BUFF",
        "duration": 2.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "勇气",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "res://src/content/vfx/courage_vfx.tscn",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 12.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1004",
        "buff_name": "致命打击",
        "description": "移动速度+30%，攻击力+30，下次攻击后消失",
        "buff_type": "BUFF",
        "duration": 3.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "致命打击",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1005",
        "buff_name": "坚韧",
        "description": "每2秒回复5点生命",
        "buff_type": "HIDDEN",
        "duration": -1.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": False,
        "show_float_text": True,
        "float_text_content": "坚韧",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1006",
        "buff_name": "终极时刻",
        "description": "攻击力+40",
        "buff_type": "BUFF",
        "duration": 8.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "终极时刻",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "res://src/content/vfx/final_hour_vfx.tscn",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1007",
        "buff_name": "暗影猎手",
        "description": "移动速度+15%",
        "buff_type": "HIDDEN",
        "duration": -1.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": False,
        "show_float_text": True,
        "float_text_content": "暗影猎手",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1008",
        "buff_name": "圣银弩箭",
        "description": "3层时触发额外伤害",
        "buff_type": "DEBUFF",
        "duration": 3.0,
        "max_stacks": 3,
        "stack_behavior": "STACK",
        "is_dispellable": True,
        "show_float_text": False,
        "float_text_content": "圣银弩箭",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1009",
        "buff_name": "翻滚突袭",
        "description": "下次攻击伤害+30",
        "buff_type": "BUFF",
        "duration": 3.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "翻滚突袭",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
    {
        "buff_id": "1010",
        "buff_name": "疾风",
        "description": "冲刺后移动速度提升50%",
        "buff_type": "BUFF",
        "duration": 2.0,
        "max_stacks": 1,
        "stack_behavior": "REFRESH",
        "is_dispellable": True,
        "show_float_text": True,
        "float_text_content": "疾风",
        "float_text_animation": "",
        "float_text_color": "",
        "vfx_scene": "",
        "vfx_offset_x": 0.0,
        "vfx_offset_y": 0.0,
        "vfx_scale_x": 1.0,
        "vfx_scale_y": 1.0,
        "sfx_apply": "",
        "sfx_remove": "",
    },
]

EFFECT_ROWS = [
    ("1001", 1, "damage_over_time_effect", True, "", "", ""),
    (
        "1002",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [{"stat_type": "MOVE_SPEED", "layer": "PERCENT_ADD", "value": -0.3}],
    ),
    (
        "1003",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [{"stat_type": "DEFENSE", "layer": "FLAT_ADD", "value": 50.0}],
    ),
    ("1003", 2, "duration_vfx_effect", True, "", "", ""),
    (
        "1004",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [
            {"stat_type": "MOVE_SPEED", "layer": "PERCENT_ADD", "value": 0.3},
            {"stat_type": "ATTACK_POWER", "layer": "FLAT_ADD", "value": 30.0},
        ],
    ),
    ("1004", 2, "consume_on_hit_effect", True, "", "", ""),
    ("1004", 3, "weapon_glow_effect", True, "", "", ""),
    ("1004", 4, "trail_effect", True, "", "", ""),
    ("1005", 1, "heal_over_time_effect", True, "", "", ""),
    (
        "1006",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [{"stat_type": "ATTACK_POWER", "layer": "FLAT_ADD", "value": 40.0}],
    ),
    ("1006", 2, "duration_vfx_effect", True, "", "", ""),
    ("1006", 3, "trail_effect", True, "", "", ""),
    (
        "1007",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [{"stat_type": "MOVE_SPEED", "layer": "PERCENT_ADD", "value": 0.15}],
    ),
    ("1008", 1, "silver_bolts_effect", True, "", "", ""),
    ("1008", 2, "stacked_ring_visual_effect", True, "", "", ""),
    (
        "1009",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [{"stat_type": "ATTACK_POWER", "layer": "FLAT_ADD", "value": 30.0}],
    ),
    ("1009", 2, "consume_on_hit_effect", True, "", "", ""),
    ("1009", 3, "weapon_glow_effect", True, "", "", ""),
    (
        "1010",
        1,
        "stat_modifier_effect",
        True,
        "modifiers",
        "json",
        [{"stat_type": "MOVE_SPEED", "layer": "PERCENT_ADD", "value": 0.5}],
    ),
]

BASE_COLUMN_COMMENTS = {
    "buff_id": "唯一ID，代码按这个ID读取。",
    "buff_name": "显示名称。",
    "description": "描述文本。",
    "icon_path": "Buff 图标路径（res://...），可空；非空时禁止 .../textures/icon/Free - Raven Fantasy Icons/...",
    "buff_type": "BUFF/DEBUFF/HIDDEN。",
    "duration": "持续时间(秒)，-1表示永久。",
    "max_stacks": "最大层数。",
    "stack_behavior": "REFRESH/EXTEND/STACK/INDEPENDENT/DENY。",
    "is_dispellable": "TRUE/FALSE，是否可驱散。",
    "show_float_text": "TRUE/FALSE，是否显示飘字。",
    "float_text_content": "飘字内容，空则用buff_name。",
    "float_text_animation": "飘字动画名，可空。",
    "float_text_color": "飘字颜色字符串，可空。",
    "vfx_scene": "VFX场景路径，可空。",
    "vfx_offset_x": "VFX偏移X。",
    "vfx_offset_y": "VFX偏移Y。",
    "vfx_scale_x": "VFX缩放X。",
    "vfx_scale_y": "VFX缩放Y。",
    "sfx_apply": "应用音效路径，可空。",
    "sfx_remove": "移除音效路径，可空。",
}

EFFECT_COLUMN_COMMENTS = {
    "buff_id": "所属Buff ID。",
    "effect_order": "效果顺序，1开始递增。",
    "effect_type": "效果类型名(如stat_modifier_effect)。",
    "enabled": "TRUE/FALSE，是否生效。",
    "param_key": "参数键(如modifiers)，无参数留空。",
    "param_type": "参数类型(常用json/string/float/bool)，无参数留空。",
    "param_value": "参数值；json类型填JSON字符串，无参数留空。",
}


def _header_map(ws) -> dict[str, int]:
    return {
        str(ws.cell(row=1, column=col).value): col
        for col in range(2, ws.max_column + 1)
        if ws.cell(row=1, column=col).value
    }


def _reset_sheet(ws) -> None:
    ws.delete_rows(4, ws.max_row - 3 if ws.max_row >= 4 else 0)
    ws.cell(row=4, column=1, value="##comment")


def _set_column_comments(ws, cols: dict[str, int], comments: dict[str, str]) -> None:
    for key, col in cols.items():
        ws.cell(row=4, column=col, value=comments.get(key, ""))


def main() -> None:
    repo_root = Path(__file__).resolve().parents[2]
    buffs_dir = repo_root / "tables" / "buffs"

    wb_base = load_workbook(buffs_dir / "buff_base.xlsx")
    ws_base = wb_base.active
    base_cols = _header_map(ws_base)
    _reset_sheet(ws_base)
    _set_column_comments(ws_base, base_cols, BASE_COLUMN_COMMENTS)
    row = 5
    for item in BASE_ROWS:
        for k, v in item.items():
            ws_base.cell(row=row, column=base_cols[k], value=v)
        row += 1
    wb_base.save(buffs_dir / "buff_base.xlsx")

    wb_effect = load_workbook(buffs_dir / "buff_effects.xlsx")
    ws_effect = wb_effect.active
    effect_cols = _header_map(ws_effect)
    _reset_sheet(ws_effect)
    _set_column_comments(ws_effect, effect_cols, EFFECT_COLUMN_COMMENTS)
    row = 5
    for buff_id, order, effect_type, enabled, param_key, param_type, param_value in EFFECT_ROWS:
        ws_effect.cell(row=row, column=effect_cols["buff_id"], value=buff_id)
        ws_effect.cell(row=row, column=effect_cols["effect_order"], value=order)
        ws_effect.cell(row=row, column=effect_cols["effect_type"], value=effect_type)
        ws_effect.cell(row=row, column=effect_cols["enabled"], value=enabled)
        ws_effect.cell(row=row, column=effect_cols["param_key"], value=param_key)
        ws_effect.cell(row=row, column=effect_cols["param_type"], value=param_type)
        if param_type == "json":
            ws_effect.cell(row=row, column=effect_cols["param_value"], value=json.dumps(param_value, ensure_ascii=False))
        else:
            ws_effect.cell(row=row, column=effect_cols["param_value"], value=param_value)
        row += 1
    wb_effect.save(buffs_dir / "buff_effects.xlsx")

    print("[DONE] 已写入图片中的全部 Buff 到两张 Excel（base/effects），并补充每列注释。")


if __name__ == "__main__":
    main()
