"""
根据 resources/luban_json/buff_db.json 中的 effects 重建 BuffData .tres 的
[sub_resource] 与 effects = Array[...] 行。

与 sync_excel_json_to_tres.py 配合：导表合并 buff_db 后写回 .tres。
"""
from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any

# 与 stat_type.gd enum Type 顺序一致（从 0 递增）
_STAT_TYPE_BY_NAME: dict[str, int] = {
    "MAX_HEALTH": 0,
    "CURRENT_HEALTH": 1,
    "MAX_ENERGY": 2,
    "CURRENT_ENERGY": 3,
    "MOVE_SPEED": 4,
    "ATTACK_POWER": 5,
    "ATTACK_SPEED": 6,
    "DEFENSE": 7,
    "CRIT_RATE": 8,
    "CRIT_DAMAGE": 9,
    "ENERGY_REGEN": 10,
    "ABILITY_RANGE_BONUS": 11,
    "HEALTH_REGEN": 12,
    "ATTACK_RANGE_POINTS": 13,
}

_LAYER_BY_NAME: dict[str, int] = {
    "FLAT_ADD": 0,
    "PERCENT_ADD": 1,
    "PERCENT_MULT": 2,
    "FINAL_ADD": 3,
}

_EFFECT_SCRIPT: dict[str, str] = {
    "stat_modifier_effect": "res://src/framework/buffs/effects/stat_modifier_effect.gd",
    "damage_over_time_effect": "res://src/framework/buffs/effects/damage_over_time_effect.gd",
    "heal_over_time_effect": "res://src/framework/buffs/effects/heal_over_time_effect.gd",
    "duration_vfx_effect": "res://src/framework/buffs/effects/duration_vfx_effect.gd",
    "consume_on_hit_effect": "res://src/framework/buffs/effects/consume_on_hit_effect.gd",
    "weapon_glow_effect": "res://src/framework/buffs/effects/weapon_glow_effect.gd",
    "trail_effect": "res://src/framework/buffs/effects/trail_effect.gd",
    "cleanse_debuff_effect": "res://src/framework/buffs/effects/cleanse_debuff_effect.gd",
    "silver_bolts_effect": "res://src/framework/buffs/effects/silver_bolts_effect.gd",
    "stacked_ring_visual_effect": "res://src/framework/buffs/effects/stacked_ring_visual_effect.gd",
    "follow_camera_zoom_effect": "res://src/framework/buffs/effects/follow_camera_zoom_effect.gd",
}

_BUFF_DATA_PATH = "res://src/framework/buffs/buff_data.gd"
_BUFF_EFFECT_BASE_PATH = "res://src/framework/buffs/buff_effect.gd"
_STAT_MODIFIER_PATH = "res://src/framework/stats/modifier/stat_modifier.gd"


def _coerce_param(param_entry: dict[str, Any] | None) -> Any:
    if param_entry is None:
        return None
    ptype = str(param_entry.get("type", "")).strip()
    val = param_entry.get("value")
    if ptype == "json":
        return val
    if ptype == "float":
        return float(val)
    if ptype == "int":
        return int(float(val))
    if ptype == "bool":
        if isinstance(val, bool):
            return val
        return str(val).lower() in ("true", "1", "yes")
    if ptype == "string":
        return str(val) if val is not None else ""
    return val


def _get_param(params: dict, key: str, default: Any = None) -> Any:
    if key not in params:
        return default
    return _coerce_param(params[key])


def _parse_ext_resource_lines(text: str) -> dict[str, str]:
    """path -> full line (Script / PackedScene / Texture2D)."""
    out: dict[str, str] = {}
    for line in text.splitlines():
        s = line.strip()
        if not s.startswith("[ext_resource"):
            continue
        m = re.search(r'path="([^"]+)"', s)
        if m:
            out[m.group(1)] = s
    return out


def _collect_used_ids(text: str) -> set[str]:
    return set(re.findall(r'\bid="([^"]+)"', text))


def _next_id(used: set[str], prefix: str) -> str:
    n = 0
    while True:
        cand = f"{prefix}_{n}" if prefix else str(n)
        if cand not in used:
            used.add(cand)
            return cand
        n += 1


def _format_float_gd(v: float) -> str:
    return format(float(v), "g")


def _parse_sections(text: str) -> tuple[str, list[str], str] | None:
    """返回 (gd_line, ext_lines, resource_block含[resource]行)."""
    text = text.replace("\r\n", "\n")
    lines = text.split("\n")
    if not lines:
        return None
    gd_line = lines[0]
    i = 1
    while i < len(lines) and lines[i].strip() == "":
        i += 1
    ext_lines: list[str] = []
    while i < len(lines):
        stripped = lines[i].strip()
        if stripped == "":
            i += 1
            continue
        if stripped.startswith("[ext_resource"):
            ext_lines.append(lines[i].rstrip())
            i += 1
            continue
        break
    rest = "\n".join(lines[i:])
    if "[resource]" not in rest:
        return None
    return gd_line, ext_lines, rest


def _strip_subresources(rest: str) -> str:
    """去掉 rest 开头连续的 [sub_resource ...] 块，保留 [resource] 及之后。"""
    lines = rest.split("\n")
    i = 0
    while i < len(lines) and lines[i].strip() == "":
        i += 1
    while i < len(lines):
        s = lines[i].strip()
        if s.startswith("[sub_resource"):
            i += 1
            while i < len(lines):
                if lines[i].strip().startswith("[") and not lines[i].strip().startswith("[sub_resource"):
                    break
                i += 1
            continue
        break
    return "\n".join(lines[i:])


def _ensure_ext_line(
    path: str,
    res_type: str,
    ext_by_path: dict[str, str],
    used_ids: set[str],
    prefer_id: str | None = None,
) -> str:
    if path in ext_by_path:
        m = re.search(r'\bid="([^"]+)"', ext_by_path[path])
        if m:
            used_ids.add(m.group(1))
        return ext_by_path[path]
    eid: str
    if prefer_id and prefer_id not in used_ids:
        eid = prefer_id
    else:
        eid = _next_id(used_ids, "ext")
        while eid in used_ids:
            eid = _next_id(used_ids, "ext")
    used_ids.add(eid)
    line = f'[ext_resource type="{res_type}" path="{path}" id="{eid}"]'
    ext_by_path[path] = line
    return line


def _ext_id_for_path(ext_by_path: dict[str, str], path: str) -> str:
    line = ext_by_path[path]
    m = re.search(r'\bid="([^"]+)"', line)
    if not m:
        raise ValueError(f"missing id in ext_resource for {path}")
    return m.group(1)


def _build_effect_subresources(
    buff: dict,
    original_text: str,
) -> tuple[list[str], list[str], str, str]:
    """
    返回 (ordered_ext_lines, sub_blocks, buff_effect_ext_id, effects_array_line)
    """
    parsed_hdr = _parse_sections(original_text)
    original_ext_lines: list[str] = list(parsed_hdr[1]) if parsed_hdr else []
    ext_by_path = _parse_ext_resource_lines(original_text)
    used_ids = _collect_used_ids(original_text)
    # 释放本脚本占用的 SubResource id 命名空间，避免二次同步时 sb_e0 等被误判为已占用
    for _sid in list(used_ids):
        if re.match(r"^sb_e\d+$", _sid) or re.match(r"^sb_m\d+_\d+$", _sid):
            used_ids.discard(_sid)

    texture_lines = [ln for ln in original_ext_lines if "Texture2D" in ln]
    tex_paths: set[str] = set()
    for ln in texture_lines:
        m = re.search(r'path="([^"]+)"', ln)
        if m:
            tex_paths.add(m.group(1))

    _ensure_ext_line(_BUFF_DATA_PATH, "Script", ext_by_path, used_ids, prefer_id="1_buff_data")
    _ensure_ext_line(_BUFF_EFFECT_BASE_PATH, "Script", ext_by_path, used_ids)

    buff_effect_id = _ext_id_for_path(ext_by_path, _BUFF_EFFECT_BASE_PATH)

    effects_raw = buff.get("effects", [])
    effects_sorted = sorted(effects_raw, key=lambda e: int(e.get("effect_order", 0)))

    sub_blocks: list[str] = []
    effect_sub_ids: list[str] = []

    eff_idx = 0
    for eff in effects_sorted:
        if not bool(eff.get("enabled", True)):
            continue
        etype = str(eff.get("effect_type", "")).strip()
        params = eff.get("params") or {}
        if not isinstance(params, dict):
            params = {}

        if etype not in _EFFECT_SCRIPT:
            raise ValueError(
                f"[sync_buff_effects_to_tres] unknown effect_type={etype!r} in buff_id={buff.get('buff_id')!r}"
            )

        script_path = _EFFECT_SCRIPT[etype]
        _ensure_ext_line(script_path, "Script", ext_by_path, used_ids)
        eff_script_id = _ext_id_for_path(ext_by_path, script_path)

        # 前缀避免与常见 ext id（如 eff_0）或上一轮 SubResource id 冲突，保证多次同步幂等
        while True:
            sub_id = f"sb_e{eff_idx}"
            if sub_id not in used_ids:
                break
            eff_idx += 1
        used_ids.add(sub_id)

        if etype == "stat_modifier_effect":
            mod_path = _STAT_MODIFIER_PATH
            _ensure_ext_line(mod_path, "Script", ext_by_path, used_ids)
            mod_ext_id = _ext_id_for_path(ext_by_path, mod_path)

            raw_mods = _get_param(params, "modifiers", [])
            if not isinstance(raw_mods, list):
                raw_mods = []
            mod_sub_ids: list[str] = []
            for mi, mod in enumerate(raw_mods):
                if not isinstance(mod, dict):
                    continue
                msub = f"sb_m{eff_idx}_{mi}"
                used_ids.add(msub)
                mod_sub_ids.append(msub)
                st_name = str(mod.get("stat_type", "MAX_HEALTH")).strip()
                st = _STAT_TYPE_BY_NAME.get(st_name)
                if st is None:
                    raise ValueError(f"unknown stat_type {st_name!r} in buff {buff.get('buff_id')}")
                layer_name = str(mod.get("layer", "FLAT_ADD")).strip()
                layer = _LAYER_BY_NAME.get(layer_name, 0)
                val = float(mod.get("value", 0.0))
                lines_m = [
                    f'[sub_resource type="Resource" id="{msub}"]',
                    f'script = ExtResource("{mod_ext_id}")',
                    f"stat_type = {st}",
                ]
                if layer != 0:
                    lines_m.append(f"layer = {layer}")
                lines_m.append(f"value = {_format_float_gd(val)}")
                sub_blocks.append("\n".join(lines_m))

            arr_inner = ", ".join(f'SubResource("{x}")' for x in mod_sub_ids)
            sub_blocks.append(
                "\n".join(
                    [
                        f'[sub_resource type="Resource" id="{sub_id}"]',
                        f'script = ExtResource("{eff_script_id}")',
                        f'modifiers = Array[ExtResource("{mod_ext_id}")]([{arr_inner}])',
                    ]
                )
            )
        elif etype in (
            "damage_over_time_effect",
            "heal_over_time_effect",
            "trail_effect",
            "weapon_glow_effect",
            "stacked_ring_visual_effect",
            "silver_bolts_effect",
        ):
            prop_lines: list[str] = [
                f'[sub_resource type="Resource" id="{sub_id}"]',
                f'script = ExtResource("{eff_script_id}")',
            ]
            if etype == "damage_over_time_effect":
                dpt = _get_param(params, "damage_per_tick", 5.0)
                tint = _get_param(params, "tick_interval", 1.0)
                sws = _get_param(params, "scale_with_stacks", True)
                if dpt is not None:
                    prop_lines.append(f"damage_per_tick = {_format_float_gd(float(dpt))}")
                if tint is not None:
                    prop_lines.append(f"tick_interval = {_format_float_gd(float(tint))}")
                prop_lines.append(f"scale_with_stacks = {'true' if bool(sws) else 'false'}")
            elif etype == "heal_over_time_effect":
                hpt = _get_param(params, "heal_per_tick", 5.0)
                tint = _get_param(params, "tick_interval", 2.0)
                sws = _get_param(params, "scale_with_stacks", False)
                if hpt is not None:
                    prop_lines.append(f"heal_per_tick = {_format_float_gd(float(hpt))}")
                if tint is not None:
                    prop_lines.append(f"tick_interval = {_format_float_gd(float(tint))}")
                prop_lines.append(f"scale_with_stacks = {'true' if bool(sws) else 'false'}")
            elif etype == "trail_effect":
                gi = _get_param(params, "ghost_interval", 0.05)
                gl = _get_param(params, "ghost_lifetime", 0.3)
                gc = _get_param(params, "ghost_color", "Color(0.6, 0.8, 1.0, 0.6)")
                if gi is not None:
                    prop_lines.append(f"ghost_interval = {_format_float_gd(float(gi))}")
                if gl is not None:
                    prop_lines.append(f"ghost_lifetime = {_format_float_gd(float(gl))}")
                if gc is not None:
                    gct = str(gc).strip()
                    if not gct.startswith("Color("):
                        gct = f"Color({gct})"
                    prop_lines.append(f"ghost_color = {gct}")
            elif etype == "weapon_glow_effect":
                gc = _get_param(params, "glow_color", None)
                if gc is not None:
                    gct = str(gc).strip()
                    if not gct.startswith("Color("):
                        gct = f"Color({gct})"
                    prop_lines.append(f"glow_color = {gct}")
            elif etype == "silver_bolts_effect":
                for key, default in (
                    ("trigger_stacks", 3),
                    ("damage_base", 50.0),
                    ("max_health_percent", 0.08),
                    ("min_damage", 50.0),
                ):
                    v = _get_param(params, key, default)
                    if v is None:
                        continue
                    if key == "trigger_stacks":
                        prop_lines.append(f"trigger_stacks = {int(v)}")
                    else:
                        prop_lines.append(f"{key} = {_format_float_gd(float(v))}")
            elif etype == "stacked_ring_visual_effect":
                rs = _get_param(params, "ring_scene", "")
                if rs:
                    rs = str(rs).strip()
                    _ensure_ext_line(rs, "PackedScene", ext_by_path, used_ids)
                    sc_id = _ext_id_for_path(ext_by_path, rs)
                    prop_lines.append(f"ring_scene = ExtResource(\"{sc_id}\")")
                for key in (
                    "base_scale",
                    "scale_increment",
                    "y_offset",
                    "ring_spacing",
                    "perspective_ratio",
                ):
                    if key not in params:
                        continue
                    v = _coerce_param(params[key])
                    if v is None:
                        continue
                    prop_lines.append(f"{key} = {_format_float_gd(float(v))}")
                if "ring_color" in params:
                    rc = _coerce_param(params["ring_color"])
                    if rc is not None:
                        rct = str(rc).strip()
                        if not rct.startswith("Color("):
                            rct = f"Color({rct})"
                        prop_lines.append(f"ring_color = {rct}")

            sub_blocks.append("\n".join(prop_lines))
        elif etype == "follow_camera_zoom_effect":
            prop_lines: list[str] = [
                f'[sub_resource type="Resource" id="{sub_id}"]',
                f'script = ExtResource("{eff_script_id}")',
            ]
            zd = _get_param(params, "zoom_delta", 0.0)
            if zd is not None:
                prop_lines.append(f"zoom_delta = {_format_float_gd(float(zd))}")
            sub_blocks.append("\n".join(prop_lines))
        else:
            # duration_vfx, consume_on_hit, cleanse_debuff: 无导出字段
            sub_blocks.append(
                "\n".join(
                    [
                        f'[sub_resource type="Resource" id="{sub_id}"]',
                        f'script = ExtResource("{eff_script_id}")',
                    ]
                )
            )

        effect_sub_ids.append(sub_id)
        eff_idx += 1

    inner = ", ".join(f'SubResource("{x}")' for x in effect_sub_ids)
    effects_line = f'effects = Array[ExtResource("{buff_effect_id}")]([{inner}])'

    ordered_ext: list[str] = list(texture_lines)
    for p in sorted(ext_by_path.keys()):
        if p in tex_paths:
            continue
        ordered_ext.append(ext_by_path[p])

    return ordered_ext, sub_blocks, buff_effect_id, effects_line


def merge_buff_effects_into_tres_text(text: str, buff: dict) -> tuple[str, bool]:
    """将 buff['effects'] 写入 text；返回 (新全文, 是否变化)。"""
    parsed = _parse_sections(text)
    if parsed is None:
        return text, False
    gd_line, _old_ext, rest_with_subs = parsed
    resource_part = _strip_subresources(rest_with_subs)
    if not resource_part.strip().startswith("[resource]"):
        return text, False

    ordered_ext, sub_blocks, _beid, effects_line = _build_effect_subresources(buff, text)

    # resource 正文：替换 effects 行
    res_lines = resource_part.split("\n")
    new_res_lines: list[str] = []
    replaced = False
    for line in res_lines:
        if re.match(r"^\s*effects\s*=\s*Array\[ExtResource", line):
            new_res_lines.append(effects_line)
            replaced = True
        else:
            new_res_lines.append(line)
    if not replaced:
        # 插在 [resource] 后 script 行之后不可靠；尝试插在 duration 后
        out: list[str] = []
        inserted = False
        for line in res_lines:
            out.append(line)
            if not inserted and re.match(r"^\s*duration\s*=", line):
                out.append(effects_line)
                inserted = True
        new_res_lines = out if inserted else res_lines
        replaced = inserted

    # 未在 [resource] 内写入 effects 行时，ext/sub 仍可能与原文不同；若据此写盘会留下无引用的 SubResource，属损坏。
    if not replaced:
        return text, False

    new_body = "\n".join(new_res_lines)
    sub_text = "\n\n".join(sub_blocks) if sub_blocks else ""
    ext_text = "\n".join(ordered_ext)
    if sub_text:
        assembled = f"{gd_line}\n{ext_text}\n\n{sub_text}\n\n{new_body}"
    else:
        assembled = f"{gd_line}\n{ext_text}\n\n{new_body}"

    changed = assembled != text
    return assembled, changed


def merge_buff_effects_into_tres_file(tres_path: Path, buff: dict) -> bool:
    text = tres_path.read_text(encoding="utf-8", errors="ignore")
    new_text, changed = merge_buff_effects_into_tres_text(text, buff)
    if changed:
        tres_path.write_text(new_text, encoding="utf-8")
    return changed
