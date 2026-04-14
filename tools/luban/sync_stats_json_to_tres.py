from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from openpyxl import load_workbook

_TOOLS_LUBAN_DIR = Path(__file__).resolve().parent
if str(_TOOLS_LUBAN_DIR) not in sys.path:
    sys.path.insert(0, str(_TOOLS_LUBAN_DIR))

from stats_level_entry_contract import LEVEL_ENTRY_FLOAT_KEYS, LEVEL_ENTRY_INT_KEYS
from sync_level_tres_pipeline_v2 import _write_level_tres_pipeline_v2


def _load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _escape_gd_string(value: object) -> str:
    return str(value).replace("\\", "\\\\").replace('"', '\\"')


def _split_tres_head_and_resource_body(text: str) -> tuple[str, str] | None:
    ## .tres 仅有一个根 [resource]；其前有 ext_resource / sub_resource（含 LevelEntry_*）。
    m = re.search(r"\n\[resource\]\n", text)
    if not m:
        return None
    return text[: m.end()], text[m.end() :]


def _sync_int_field_in_resource(
    text: str,
    key: str,
    int_val: int,
    anchor_key: str | None,
    *,
    only_resource_body: bool = False,
) -> str:
    ## 根 [resource] 上的整型字段：已存在则替换；否则插在 anchor 行之后，避免 _replace_line 追加到文件末尾破坏 .tres 结构。
    ## only_resource_body=True：只在 [resource] 段内匹配，避免命中 LevelEntry_* 子资源里的 `level =` 等，防止导表后子资源被半更新、移速落回脚本默认 300。
    line = f"{key} = {int(int_val)}"
    pat = rf"^{re.escape(key)}\s*=.*$"
    if only_resource_body:
        split = _split_tres_head_and_resource_body(text)
        if split is None:
            only_resource_body = False
        else:
            head, body = split
            if re.search(pat, body, flags=re.MULTILINE):
                body = re.sub(pat, line, body, count=1, flags=re.MULTILINE)
                return head + body
            if anchor_key:
                anchor_pat = rf"^({re.escape(anchor_key)}\s*=.*)$"
                m = re.search(anchor_pat, body, flags=re.MULTILINE)
                if m:
                    pos = m.end()
                    return head + body[:pos] + "\n" + line + body[pos:]
            return head + body + "\n" + line + "\n"
    if re.search(pat, text, flags=re.MULTILINE):
        return re.sub(pat, line, text, count=1, flags=re.MULTILINE)
    if anchor_key:
        anchor_pat = rf"^({re.escape(anchor_key)}\s*=.*)$"
        m = re.search(anchor_pat, text, flags=re.MULTILINE)
        if m:
            pos = m.end()
            return text[:pos] + "\n" + line + text[pos:]
    return text + f"\n{line}\n"


def _sync_gd_quoted_string_in_resource(text: str, key: str, raw: str, insert_after: str | None) -> str:
    val = str(raw).replace("\\", "\\\\").replace('"', '\\"')
    line = f'{key} = "{val}"'
    pat = rf"^{re.escape(key)}\s*=.*$"
    if re.search(pat, text, flags=re.MULTILINE):
        return re.sub(pat, line, text, count=1, flags=re.MULTILINE)
    if insert_after:
        anchor_pat = rf"^({re.escape(insert_after)}\s*=.*)$"
        m = re.search(anchor_pat, text, flags=re.MULTILINE)
        if m:
            pos = m.end()
            return text[:pos] + "\n" + line + text[pos:]
    return text + "\n" + line + "\n"


def _ensure_script_before_custom_fields(text: str) -> str:
    marker = "[resource]\n"
    resource_idx = text.find(marker)
    if resource_idx < 0:
        return text
    block = text[resource_idx + len(marker) :]
    script_match = re.search(r"^script\s*=.*$", block, flags=re.MULTILINE)
    if not script_match:
        return text
    script_line = script_match.group(0)
    # Remove the existing script line and insert it as the first line under [resource].
    block_wo_script = re.sub(r"^script\s*=.*$\n?", "", block, count=1, flags=re.MULTILINE)
    block_fixed = script_line + "\n" + block_wo_script.lstrip("\n")
    return text[: resource_idx + len(marker)] + block_fixed


def _fmt_float(value: object, default: float = 0.0) -> str:
    try:
        return format(float(value), "g")
    except Exception:
        return format(default, "g")


def _safe_int(value: object, default: int = 0) -> int:
    try:
        return int(float(value))
    except Exception:
        return default


def _load_rows_from_excel(excel_path: Path, level_key: str) -> dict[str, list[dict]]:
    if not excel_path.exists():
        return {}
    ws = load_workbook(excel_path).active
    headers = [ws.cell(row=1, column=col).value for col in range(1, ws.max_column + 1)]
    idx = {str(h): col for col, h in enumerate(headers, start=1) if h is not None}
    rows_by_path: dict[str, list[dict]] = {}
    for row_idx in range(5, ws.max_row + 1):
        stats_path = ws.cell(row=row_idx, column=idx.get("stats_path", 0)).value if "stats_path" in idx else None
        level_val = ws.cell(row=row_idx, column=idx.get(level_key, 0)).value if level_key in idx else None
        if not stats_path or level_val is None:
            continue
        row: dict = {}
        for key, col in idx.items():
            row[key] = ws.cell(row=row_idx, column=col).value
        stats_path_text = str(stats_path)
        if stats_path_text.startswith("res://"):
            rows_by_path.setdefault(stats_path_text, []).append(row)
    for path_key in rows_by_path.keys():
        rows_by_path[path_key].sort(key=lambda x: _safe_int(x.get(level_key, 1), 1))
    return rows_by_path


def _load_character_level_exp_from_excel(excel_path: Path) -> dict[str, dict[int, int]]:
    if not excel_path.exists():
        return {}
    ws = load_workbook(excel_path).active
    headers = [ws.cell(row=1, column=col).value for col in range(1, ws.max_column + 1)]
    idx = {str(h): col for col, h in enumerate(headers, start=1) if h is not None}
    if "profession_name" not in idx or "level" not in idx or "required_exp" not in idx:
        return {}
    exp_map: dict[str, dict[int, int]] = {}
    for row_idx in range(5, ws.max_row + 1):
        profession_name = ws.cell(row=row_idx, column=idx["profession_name"]).value
        level_val = ws.cell(row=row_idx, column=idx["level"]).value
        required_exp_val = ws.cell(row=row_idx, column=idx["required_exp"]).value
        if profession_name in (None, "") or level_val is None:
            continue
        profession_key = str(profession_name).strip()
        if profession_key == "":
            continue
        level = _safe_int(level_val, 0)
        if level <= 0:
            continue
        required_exp = max(0, _safe_int(required_exp_val, 0))
        exp_map.setdefault(profession_key, {})[level] = required_exp
    return exp_map


def _ensure_level_entry_ext_resource(text: str) -> tuple[str, str]:
    m = re.search(r'\[ext_resource type="Script"[^\n]*level_base_stats_entry\.gd[^\n]*id="([^"]+)"\]', text)
    if m:
        return text, m.group(1)
    ext_lines = list(re.finditer(r"^\[ext_resource .*\]$", text, flags=re.MULTILINE))
    insert_pos = ext_lines[-1].end() if ext_lines else 0
    ext_id = "2_level_entry"
    ext_line = (
        f'\n[ext_resource type="Script" path="res://src/framework/stats/entity/level_base_stats_entry.gd" '
        f'id="{ext_id}"]\n'
    )
    return text[:insert_pos] + ext_line + text[insert_pos:], ext_id


_LEVEL_ENTRY_SUBRESOURCE_HEADER_RE = re.compile(r'\[sub_resource type="Resource" id="LevelEntry_\d+"\]')


def _cell_blank(value: object) -> bool:
    if value is None:
        return True
    if isinstance(value, str) and value.strip() == "":
        return True
    return False


def _coerce_float_cell(value: object) -> float | None:
    if _cell_blank(value):
        return None
    try:
        return float(value)
    except Exception:
        return None


def _merge_monster_excel_rows_with_db(excel_rows: list[dict], db_rows: list[dict]) -> list[dict]:
    ## Excel 行数多于合并 JSON 时仍用 Excel 编排，但用 JSON（monsters_by_level）同等级行补全空单元格，
    ## 避免 xlsx 缺 speed/max_health 列时写出「仅 level」子资源，运行时落回 LevelBaseStatsEntry 默认 speed=300。
    db_by_level: dict[int, dict] = {}
    for r in db_rows:
        lv = _safe_int(r.get("monster_level", 1), 1)
        db_by_level[lv] = dict(r)
    merged: list[dict] = []
    for er in excel_rows:
        lv = _safe_int(er.get("monster_level", 1), 1)
        base = dict(db_by_level.get(lv, {}))
        for k, v in er.items():
            if _cell_blank(v):
                continue
            base[k] = v
        merged.append(base)
    return merged


def _last_resort_level_float(key: str, is_enemy: bool) -> float:
    ## 表数据全空时的兜底：刻意避开 LevelBaseStatsEntry 的危险默认（speed=300、能量全 0）。
    if key == "speed":
        return 50.0 if is_enemy else 100.0
    if key in ("energy_max", "energy_current"):
        return 0.0 if is_enemy else 100.0
    if key == "max_health":
        return 200.0 if is_enemy else 100.0
    if key == "attack_power":
        return 10.0
    if key == "attack_speed":
        return 1.0
    if key in ("defense", "crit_rate"):
        return 0.0
    if key == "crit_damage":
        return 1.5
    if key in (
        "shield_max",
        "shield_current",
        "shield_regen_per_second",
        "shield_unbroken_recovery_delay",
        "shield_broken_recovery_delay",
    ):
        return 0.0
    if key == "energy_regen_per_second":
        return 0.0 if is_enemy else 10.0
    if key in ("stamina_max", "stamina_current"):
        return 0.0 if is_enemy else 100.0
    if key == "stamina_regen_per_second":
        return 0.0 if is_enemy else 10.0
    if key == "health_regen_per_second":
        return 0.0
    if key == "attack_range_points":
        return 0.0
    if key == "magazine_max":
        return 0.0 if is_enemy else 30.0
    if key == "reserve_ammo_max":
        return 0.0 if is_enemy else 120.0
    if key == "reload_time_seconds":
        return 0.0 if is_enemy else 2.0
    if key == "jam_chance":
        return 0.0
    if key == "jam_auto_reload_delay_seconds":
        return 0.0 if is_enemy else 2.0
    return 0.0


def _merge_level_entry_row(
    row: dict,
    carry_float: dict[str, float],
    carry_int: dict[str, int],
    is_enemy: bool,
) -> dict[str, float | int]:
    merged: dict[str, float | int] = {}
    for key in LEVEL_ENTRY_FLOAT_KEYS:
        vf = _coerce_float_cell(row.get(key))
        if vf is None:
            vf = carry_float.get(key)
        if vf is None:
            vf = _last_resort_level_float(key, is_enemy)
        vf = float(vf)
        merged[key] = vf
        carry_float[key] = vf
    for key in LEVEL_ENTRY_INT_KEYS:
        vi_raw = row.get(key)
        if _cell_blank(vi_raw):
            vi = int(carry_int.get(key, 0))
        else:
            vi = _safe_int(vi_raw, 0)
        merged[key] = vi
        carry_int[key] = vi
    return merged


def _build_level_entry_block(ext_id: str, level: int, merged: dict[str, float | int], required_exp: int = 0) -> str:
    lines = [
        f'[sub_resource type="Resource" id="LevelEntry_{level}"]',
        f'script = ExtResource("{ext_id}")',
        f"level = {level}",
        f"required_exp = {required_exp}",
    ]
    for key in LEVEL_ENTRY_FLOAT_KEYS:
        lines.append(f"{key} = {_fmt_float(merged[key])}")
    for key in LEVEL_ENTRY_INT_KEYS:
        lines.append(f"{key} = {int(merged[key])}")
    return "\n".join(lines)


def _sync_level_entries_from_rows(
    path: Path,
    rows: list[dict],
    level_key: str,
    required_exp_by_level: dict[int, int] | None = None,
    *,
    is_enemy: bool = True,
) -> bool:
    if not rows:
        return False
    original = path.read_text(encoding="utf-8", errors="ignore")
    text = original
    text, ext_id = _ensure_level_entry_ext_resource(text)
    text = re.sub(
        r"\n\[sub_resource type=\"Resource\" id=\"LevelEntry_\d+\"\][\s\S]*?(?=\n\[sub_resource|\n\[resource\])",
        "",
        text,
    )
    sorted_rows = sorted(rows, key=lambda x: _safe_int(x.get(level_key, 1), 1))
    blocks: list[str] = []
    refs: list[str] = []
    carry_float: dict[str, float] = {}
    carry_int: dict[str, int] = {}
    for row in sorted_rows:
        level = _safe_int(row.get(level_key, 1), 1)
        req_exp = 0
        if required_exp_by_level:
            req_exp = _safe_int(required_exp_by_level.get(level, 0), 0)
        merged_row = _merge_level_entry_row(row, carry_float, carry_int, is_enemy)
        blocks.append(_build_level_entry_block(ext_id, level, merged_row, req_exp))
        refs.append(f'SubResource("LevelEntry_{level}")')
    resource_idx = text.find("\n[resource]\n")
    if resource_idx < 0:
        return False
    text = text[:resource_idx] + "\n" + "\n\n".join(blocks) + "\n" + text[resource_idx:]
    arr = f'Array[ExtResource("{ext_id}")]([{", ".join(refs)}])'
    if re.search(r"^level_entries\s*=.*$", text, flags=re.MULTILINE):
        text = re.sub(r"^level_entries\s*=.*$", f"level_entries = {arr}", text, flags=re.MULTILINE)
    else:
        text = text.replace("[resource]\n", f"[resource]\nlevel_entries = {arr}\n", 1)
    text = _ensure_script_before_custom_fields(text)
    if text != original:
        path.write_text(text, encoding="utf-8")
        return True
    return False


def _sync_stats_tres(path: Path, row: dict, extra_int_fields: list[str] | None = None) -> bool:
    original = path.read_text(encoding="utf-8", errors="ignore")
    updated = _ensure_script_before_custom_fields(original)
    has_level_entry_blocks: bool = _LEVEL_ENTRY_SUBRESOURCE_HEADER_RE.search(original) is not None
    float_fields = [
        "max_health",
        "speed",
        "attack_power",
        "attack_speed",
        "defense",
        "crit_rate",
        "crit_damage",
        "footstep_interval",
        "shield_max",
        "shield_current",
        "shield_regen_per_second",
        "shield_unbroken_recovery_delay",
        "shield_broken_recovery_delay",
        "energy_max",
        "energy_current",
        "energy_regen_per_second",
        "stamina_max",
        "stamina_current",
        "stamina_regen_per_second",
        "health_regen_per_second",
        "attack_range_points",
        "magazine_max",
        "reserve_ammo_max",
        "reload_time_seconds",
        "jam_chance",
        "jam_auto_reload_delay_seconds",
        "corruption_value",
    ]
    ## 有 LevelEntry_* 时：max_health/speed 等只应由 _sync_level_entries_from_rows 整段写入子资源。
    ## 若仍对全文做 _replace_line(..., count=1)，会命中「第一个」LevelEntry 块，其它等级条不落笔或反复被半更新，
    ## 再叠加在 Godot 里打开 .tres 另存，极易出现子资源缺行 → 运行时落回 level_base_stats_entry.gd 默认 speed=300。
    if has_level_entry_blocks:
        skip_floats = frozenset(LEVEL_ENTRY_FLOAT_KEYS)
        float_fields = [k for k in float_fields if k not in skip_floats]
    for key in float_fields:
        if key in row:
            updated = _replace_line(updated, key, _fmt_float(row.get(key, 0.0)))
    anchor_key: str | None = None
    if "enemy_scene_path" in row:
        anchor_key = "enemy_scene_path"
    elif "character_scene_path" in row:
        anchor_key = "character_scene_path"
    if extra_int_fields:
        for key in extra_int_fields:
            if key not in row:
                continue
            updated = _sync_int_field_in_resource(
                updated,
                key,
                int(row.get(key, 0)),
                anchor_key,
                only_resource_body=has_level_entry_blocks,
            )
    if "enemy_scene_path" in row:
        updated = _replace_line(updated, "enemy_scene_path", f"\"{str(row.get('enemy_scene_path', ''))}\"")
        updated = _sync_gd_quoted_string_in_resource(
            updated, "monster_display_name", str(row.get("monster_display_name", "")), "enemy_scene_path"
        )
    if "character_scene_path" in row:
        updated = _replace_line(updated, "character_scene_path", f"\"{str(row.get('character_scene_path', ''))}\"")
    if "profession_name" in row:
        updated = _replace_line(updated, "profession_id", f'&"{str(row.get("profession_name", ""))}"')
    ## 同上：全文第一个 `level =` 在 LevelEntry_1 子资源内，会误改等级条；根上的 monster_level/角色 level 已由 extra_int_fields 维护。
    if not has_level_entry_blocks:
        if "level" in row:
            updated = _replace_line(updated, "level", str(int(row.get("level", 1))))
        elif "monster_level" in row:
            updated = _replace_line(updated, "level", str(int(row.get("monster_level", 1))))
    if updated != original:
        path.write_text(updated, encoding="utf-8")
        return True
    return False


def _sync_level_config(path: Path, row: dict, wave_count: int) -> bool:
    original = path.read_text(encoding="utf-8", errors="ignore")
    updated = original
    updated = _replace_line(updated, "level_name", f"\"{str(row.get('level_name', ''))}\"")
    if "total_waves" in updated:
        updated = re.sub(r"^total_waves\s*=.*\n?", "", updated, flags=re.MULTILINE)
    map_scene_path = str(row.get("map_scene", "")).strip()
    if map_scene_path.startswith("res://"):
        map_scene_ref_match = re.search(r'map_scene\s*=\s*ExtResource\("([^"]+)"\)', updated)
        if map_scene_ref_match:
            map_scene_ref_id = re.escape(map_scene_ref_match.group(1))
            ext_pattern = rf'^(\[ext_resource type="PackedScene"[^\n]*path=")([^"]*)("[^\n]*id="{map_scene_ref_id}"[^\n]*\])$'
            updated = re.sub(ext_pattern, rf'\g<1>{map_scene_path}\3', updated, count=1, flags=re.MULTILINE)
    for key in [
        "x_min",
        "x_max",
        "y_min",
        "y_max",
        "global_spawn_warning_seconds",
        "global_min_face_distance",
        "global_min_monster_spacing",
        "global_safe_zone_radius",
        "global_face_adjust_range",
        "global_spawn_timeout_seconds",
    ]:
        updated = _replace_line(updated, key, _fmt_float(row.get(key, 0.0)))
    updated = _replace_line(updated, "global_screen_hard_limit", str(int(row.get("global_screen_hard_limit", 60))))
    if "spawn_interval_seconds" in row:
        updated = _replace_line(updated, "spawn_interval_seconds", _fmt_float(row.get("spawn_interval_seconds", 5.0)))
    if "auto_complete_after_seconds" in row:
        updated = _replace_line(updated, "auto_complete_after_seconds", _fmt_float(row.get("auto_complete_after_seconds", 0.0)))
    if updated != original:
        path.write_text(updated, encoding="utf-8")
        return True
    return False


def _upsert_line_in_block_lines(block_lines: list[str], key: str, value: str) -> list[str]:
    replacement = f"{key} = {value}\n"
    key_prefix = f"{key} ="
    for idx, line in enumerate(block_lines):
        if line.startswith(key_prefix):
            block_lines[idx] = replacement
            return block_lines
    insert_idx = 1 if len(block_lines) >= 1 else 0
    block_lines.insert(insert_idx, replacement)
    return block_lines


def _build_level_detail_blocks(waves: list[dict], batches: list[dict], groups: list[dict]) -> str:
    wave_rows = sorted(waves, key=lambda x: int(x.get("wave_index", 0)))
    batches_by_wave_id: dict[int, list[dict]] = {}
    for row in batches:
        wave_id = int(row.get("wave_id", 0))
        batches_by_wave_id.setdefault(wave_id, []).append(row)
    for rows in batches_by_wave_id.values():
        rows.sort(key=lambda x: (int(x.get("batch_order", 0)), int(x.get("batch_id", 0))))

    groups_by_batch_id: dict[int, list[dict]] = {}
    for row in groups:
        batch_id = int(row.get("batch_id", 0))
        groups_by_batch_id.setdefault(batch_id, []).append(row)
    for rows in groups_by_batch_id.values():
        rows.sort(key=lambda x: int(x.get("group_id", 0)))

    lines: list[str] = []
    ## Godot 解析 .tres 时要求 SubResource 先于引用出现：按波次顺序，对每个批次先写其 Group 再写 Batch。
    emitted_group_ids: set[int] = set()
    batches_seen: set[int] = set()

    def _emit_group_block(row: dict) -> None:
        group_id = int(row.get("group_id", 0))
        if group_id in emitted_group_ids:
            return
        emitted_group_ids.add(group_id)
        lines.append(f'[sub_resource type="Resource" id="Group{group_id}"]')
        lines.append('script = ExtResource("4_group")')
        lines.append(f'monster_type_id = {int(row.get("monster_id", 0))}')
        lines.append(f'monster_level = {int(row.get("monster_level", 1))}')
        lines.append(f'spawn_count = {int(row.get("spawn_count", 1))}')
        lines.append("")

    def _emit_batch_block(row: dict) -> None:
        batch_id = int(row.get("batch_id", 0))
        if batch_id in batches_seen:
            return
        batches_seen.add(batch_id)
        group_rows = groups_by_batch_id.get(batch_id, [])
        group_refs = ", ".join([f'SubResource("Group{int(g.get("group_id", 0))}")' for g in group_rows])
        lines.append(f'[sub_resource type="Resource" id="Batch{batch_id}"]')
        lines.append('script = ExtResource("3_batch")')
        lines.append(f'trigger_time_seconds = {_fmt_float(row.get("trigger_time_seconds", 0.0))}')
        lines.append(f'monster_groups = Array[ExtResource("4_group")]([{group_refs}])')
        lines.append("")

    for wave in wave_rows:
        wave_id = int(wave.get("wave_id", 0))
        for batch_row in batches_by_wave_id.get(wave_id, []):
            bid = int(batch_row.get("batch_id", 0))
            for g in groups_by_batch_id.get(bid, []):
                _emit_group_block(g)
            _emit_batch_block(batch_row)

    batch_ids_all = {int(b.get("batch_id", 0)) for b in batches}
    orphan_batch_ids = sorted(batch_ids_all - batches_seen)
    for bid in orphan_batch_ids:
        brow = next((b for b in batches if int(b.get("batch_id", 0)) == bid), None)
        if brow is None:
            continue
        for g in groups_by_batch_id.get(bid, []):
            _emit_group_block(g)
        _emit_batch_block(brow)

    for row in sorted(groups, key=lambda x: int(x.get("group_id", 0))):
        _emit_group_block(row)

    # Wave blocks
    for row in wave_rows:
        wave_id = int(row.get("wave_id", 0))
        wave_index = int(row.get("wave_index", 0))
        timeline_mode_text = str(row.get("timeline_mode", "FIXED_INTERVAL")).strip().upper()
        timeline_mode_val = 1 if timeline_mode_text == "CUSTOM_TIMELINE" else 0
        wave_batches = batches_by_wave_id.get(wave_id, [])
        batch_refs = ", ".join([f'SubResource("Batch{int(b.get("batch_id", 0))}")' for b in wave_batches])
        lines.append(f'[sub_resource type="Resource" id="Wave{wave_index}"]')
        lines.append('script = ExtResource("2_wave")')
        lines.append(f'wave_index = {wave_index}')
        lines.append(f'survival_duration_seconds = {_fmt_float(row.get("survival_duration_seconds", 30.0))}')
        lines.append(f'timeline_mode = {timeline_mode_val}')
        lines.append(f'fixed_interval_seconds = {_fmt_float(row.get("fixed_interval_seconds", 5.0))}')
        lines.append(f'fixed_interval_spawn_count = {int(row.get("fixed_interval_spawn_count", -1))}')
        if timeline_mode_val == 1:
            lines.append(f'custom_timeline_batches = Array[ExtResource("3_batch")]([{batch_refs}])')
        else:
            lines.append(f'fixed_interval_batches = Array[ExtResource("3_batch")]([{batch_refs}])')
        lines.append("")

    return "\n".join(lines).rstrip() + "\n\n"


def _rebuild_level_detail_config_if_missing(path: Path, text: str, waves: list[dict], batches: list[dict], groups: list[dict]) -> str:
    if '[sub_resource type="Resource" id="Wave' in text:
        return text
    updated = text
    # Ensure required ext resources exist.
    required_exts = [
        '[ext_resource type="Script" uid="uid://cj24ob7p5t2vp" path="res://src/framework/level/wave_config.gd" id="2_wave"]\n',
        '[ext_resource type="Script" uid="uid://bmrwygv34amme" path="res://src/framework/level/batch_config.gd" id="3_batch"]\n',
        '[ext_resource type="Script" uid="uid://soyw2iiriotg" path="res://src/framework/level/monster_group_config.gd" id="4_group"]\n',
    ]
    ext_insert_anchor = '[ext_resource type="Script" uid="uid://dlugfbotg4l23" path="res://src/framework/level/level_config.gd" id="1_level"]\n'
    if ext_insert_anchor in updated:
        insert_pos = updated.find(ext_insert_anchor) + len(ext_insert_anchor)
        for ext_line in required_exts:
            if ext_line.strip() not in updated:
                updated = updated[:insert_pos] + ext_line + updated[insert_pos:]
                insert_pos += len(ext_line)

    # Inject missing Wave/Batch/Group sub_resources before [resource].
    detail_blocks = _build_level_detail_blocks(waves, batches, groups)
    resource_idx = updated.find("[resource]\n")
    if resource_idx >= 0:
        updated = updated[:resource_idx] + detail_blocks + updated[resource_idx:]
    else:
        updated = updated + "\n" + detail_blocks

    # Rebuild waves array in [resource].
    wave_rows = sorted(waves, key=lambda x: int(x.get("wave_index", 0)))
    wave_refs = ", ".join([f'SubResource("Wave{int(w.get("wave_index", 0))}")' for w in wave_rows])
    updated = _replace_line(updated, "waves", f'Array[Resource]([{wave_refs}])')
    return updated


def _upsert_batch_monster_groups_line(block_lines: list[str], group_subresource_refs: str) -> list[str]:
    ## 更新 Batch 子资源内的 monster_groups 行，保留原有 ExtResource("…") 的 id（多为 4_group）。
    ext_id = "4_group"
    new_lines: list[str] = []
    replaced = False
    for bl in block_lines:
        m = re.match(r'^monster_groups\s*=\s*Array\[ExtResource\("([^"]+)"\)\]\(', bl)
        if m:
            ext_id = m.group(1)
            new_lines.append(f'monster_groups = Array[ExtResource("{ext_id}")]([{group_subresource_refs}])\n')
            replaced = True
        else:
            new_lines.append(bl)
    if not replaced and group_subresource_refs:
        insert_at = 0
        for idx, bl in enumerate(new_lines):
            if bl.startswith("script ="):
                insert_at = idx + 1
                break
        new_lines.insert(
            insert_at,
            f'monster_groups = Array[ExtResource("{ext_id}")]([{group_subresource_refs}])\n',
        )
    return new_lines


def _sync_level_detail_config(path: Path, waves: list[dict], batches: list[dict], groups: list[dict]) -> bool:
    original = path.read_text(encoding="utf-8", errors="ignore")
    healed = _rebuild_level_detail_config_if_missing(path, original, waves, batches, groups)
    if healed != original:
        original = healed
        path.write_text(original, encoding="utf-8")
    lines = original.splitlines(keepends=True)
    if not lines:
        return False

    wave_by_index = {int(item.get("wave_index", 0)): item for item in waves}
    group_by_id: dict[int, dict] = {}
    for item in groups:
        gid = int(item.get("group_id", 0))
        if gid in group_by_id:
            print(
                "[WARN] sync_stats_json_to_tres: duplicate group_id %d in level_monster_groups; "
                "group_id 应在关卡内全局唯一，否则 .tres 的 SubResource(Group…) 会互相覆盖。"
                % gid
            )
        group_by_id[gid] = item
    groups_by_batch_id: dict[int, list[dict]] = {}
    for item in groups:
        bid = int(item.get("batch_id", 0))
        groups_by_batch_id.setdefault(bid, []).append(item)
    for bid_key in groups_by_batch_id:
        groups_by_batch_id[bid_key].sort(key=lambda x: int(x.get("group_id", 0)))
    changed = False

    i = 0
    while i < len(lines):
        line = lines[i]
        wave_match = re.match(r'^\[sub_resource type="Resource" id="Wave(\d+)"\]\s*$', line)
        group_match = re.match(r'^\[sub_resource type="Resource" id="Group(\d+)"\]\s*$', line)
        if not wave_match and not group_match:
            i += 1
            continue

        start = i
        end = i + 1
        while end < len(lines) and not lines[end].startswith("["):
            end += 1
        block_lines = lines[start:end]
        before = "".join(block_lines)

        if wave_match:
            wave_index = int(wave_match.group(1))
            row = wave_by_index.get(wave_index)
            if row:
                block_lines = _upsert_line_in_block_lines(
                    block_lines,
                    "survival_duration_seconds",
                    _fmt_float(row.get("survival_duration_seconds", 30.0)),
                )
                block_lines = _upsert_line_in_block_lines(
                    block_lines,
                    "fixed_interval_seconds",
                    _fmt_float(row.get("fixed_interval_seconds", 5.0)),
                )
                block_lines = _upsert_line_in_block_lines(
                    block_lines,
                    "fixed_interval_spawn_count",
                    str(int(row.get("fixed_interval_spawn_count", -1))),
                )
        elif group_match:
            group_id = int(group_match.group(1))
            row = group_by_id.get(group_id)
            if row is None:
                i = end
                continue
            block_lines = _upsert_line_in_block_lines(
                block_lines,
                "monster_type_id",
                str(int(row.get("monster_id", 0))),
            )
            block_lines = _upsert_line_in_block_lines(
                block_lines,
                "monster_level",
                str(int(row.get("monster_level", 1))),
            )
            block_lines = _upsert_line_in_block_lines(
                block_lines,
                "spawn_count",
                str(int(row.get("spawn_count", 1))),
            )

        after = "".join(block_lines)
        if after != before:
            changed = True
            lines[start:end] = block_lines
            i = start + len(block_lines)
        else:
            i = end

    i = 0
    while i < len(lines):
        line = lines[i]
        batch_match = re.match(r'^\[sub_resource type="Resource" id="Batch(\d+)"\]\s*$', line)
        if not batch_match:
            i += 1
            continue
        batch_id = int(batch_match.group(1))
        start = i
        i += 1
        end = i
        while end < len(lines) and not lines[end].startswith("["):
            end += 1
        block_lines = lines[start:end]
        before_blk = "".join(block_lines)
        grow = groups_by_batch_id.get(batch_id, [])
        if grow:
            refs = ", ".join([f'SubResource("Group{int(g.get("group_id", 0))}")' for g in grow])
            block_lines = _upsert_batch_monster_groups_line(block_lines, refs)
        after_blk = "".join(block_lines)
        if after_blk != before_blk:
            changed = True
            lines[start:end] = block_lines
            i = start + len(block_lines)
        else:
            i = end

    if not changed:
        return False
    path.write_text("".join(lines), encoding="utf-8")
    return True


def _sync_global_gameplay_config_tres(repo_root: Path, characters_db: dict) -> bool:
    raw = characters_db.get("gameplay_constants")
    if not isinstance(raw, dict):
        return False
    path = repo_root / "resources" / "stats" / "global_gameplay_config.tres"
    if not path.exists():
        return False
    text = path.read_text(encoding="utf-8", errors="ignore")
    original = text
    if "pickup_range" in raw:
        text = _replace_line(text, "pickup_range", _fmt_float(raw.get("pickup_range")))
    if "move_target_tolerance" in raw:
        text = _replace_line(text, "move_target_tolerance", _fmt_float(raw.get("move_target_tolerance")))
    if text != original:
        path.write_text(text, encoding="utf-8")
        return True
    return False


_AI_SKILL_PRIO_EXT_ID: str = "ai_skill_prio"
_ENEMY_SKILL_PROFILE_SCRIPT_UID: str = "uid://dr5jgxv5uit26"
_ENEMY_SKILL_ENTRY_SCRIPT_UID: str = "uid://djqhf57lt8emw"


def _enemy_skill_priority_res_path(monster_id: int) -> str:
    return f"res://resources/stats/enemies/ai/{int(monster_id)}_skill_priority.tres"


def _write_enemy_skill_priority_profile_tres(repo_root: Path, monster_id: int, entries: list[dict]) -> bool:
    out_dir = repo_root / "resources" / "stats" / "enemies" / "ai"
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"{int(monster_id)}_skill_priority.tres"
    lines: list[str] = [
        '[gd_resource type="Resource" script_class="EnemySkillPriorityProfile" format=3]',
        "",
        (
            f'[ext_resource type="Script" uid="{_ENEMY_SKILL_PROFILE_SCRIPT_UID}" '
            'path="res://src/framework/entities/enemy_ai/enemy_skill_priority_profile.gd" id="1_profile"]'
        ),
        (
            f'[ext_resource type="Script" uid="{_ENEMY_SKILL_ENTRY_SCRIPT_UID}" '
            'path="res://src/framework/entities/enemy_ai/enemy_skill_priority_entry.gd" id="2_entry"]'
        ),
        "",
    ]
    sub_refs: list[str] = []
    sub_idx = 0
    for e in entries:
        sid = str(e.get("skill_id", "")).strip()
        if sid == "":
            continue
        rid = f"Entry_{sub_idx}"
        sub_idx += 1
        sub_refs.append(f'SubResource("{rid}")')
        prio = _safe_int(e.get("priority", 0), 0)
        en_raw = e.get("enabled", True)
        if isinstance(en_raw, str):
            en = str(en_raw).strip().lower() in ("1", "true", "yes", "y")
        else:
            en = bool(en_raw)
        lines.append(f'[sub_resource type="Resource" id="{rid}"]')
        lines.append('script = ExtResource("2_entry")')
        lines.append(f'skill_id = &"{sid}"')
        lines.append(f"priority = {prio}")
        lines.append(f"enabled = {str(en).lower()}")
        lines.append("")
    lines.append("[resource]")
    lines.append('script = ExtResource("1_profile")')
    lines.append(f"monster_id = {int(monster_id)}")
    if sub_refs:
        lines.append(f"entries = [{', '.join(sub_refs)}]")
    else:
        lines.append("entries = []")
    lines.append("")
    new_text = "\n".join(lines)
    if path.exists():
        old = path.read_text(encoding="utf-8", errors="ignore")
        if old == new_text:
            return False
    path.write_text(new_text, encoding="utf-8")
    return True


def _sync_enemy_skill_priority_tres_files(repo_root: Path, enemies_db: dict) -> int:
    raw = enemies_db.get("enemy_skill_priorities")
    if not isinstance(raw, dict):
        return 0
    updated = 0
    for mid_str, lst in raw.items():
        try:
            mid = int(mid_str)
        except Exception:
            continue
        if mid <= 0:
            continue
        if not isinstance(lst, list):
            lst = []
        if _write_enemy_skill_priority_profile_tres(repo_root, mid, lst):
            updated += 1
    return updated


def _sync_monster_drop_catalog(repo_root: Path, enemies_db: dict) -> bool:
    raw = enemies_db.get("monster_drop_packages")
    if not isinstance(raw, list):
        raw = []
    path = repo_root / "resources" / "stats" / "enemies" / "monster_drop_catalog.tres"
    lines: list[str] = [
        '[gd_resource type="Resource" script_class="MonsterDropCatalog" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/stats/monster_drop_catalog.gd" id="1_cat"]',
        '[ext_resource type="Script" path="res://src/framework/stats/monster_drop_link_entry.gd" id="2_lnk"]',
        "",
    ]
    sorted_rows = sorted(
        raw,
        key=lambda r: (_safe_int(r.get("monster_id", 0), 0), _safe_int(r.get("package_id", 0), 0)),
    )
    sub_refs: list[str] = []
    idx = 0
    for row in sorted_rows:
        if not isinstance(row, dict):
            continue
        mid = _safe_int(row.get("monster_id", 0), 0)
        pkg = _safe_int(row.get("package_id", 0), 0)
        if mid <= 0 or pkg <= 0:
            continue
        sub_id = f"mdl_{idx}"
        idx += 1
        sub_refs.append(f'SubResource("{sub_id}")')
        lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        lines.append('script = ExtResource("2_lnk")')
        lines.append(f"monster_id = {mid}")
        lines.append(f"package_id = {pkg}")
        lines.append("")
    lines.append("[resource]")
    lines.append('script = ExtResource("1_cat")')
    inner = ", ".join(sub_refs)
    lines.append(f"entries = Array[Resource]([{inner}])")
    lines.append("")
    new_text = "\n".join(lines)
    old_text = path.read_text(encoding="utf-8", errors="ignore") if path.exists() else ""
    if old_text != new_text:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(new_text, encoding="utf-8")
        return True
    return False


def _ensure_enemy_stats_skill_priority_profile_ref(stats_path: Path, monster_id: int) -> bool:
    if monster_id <= 0:
        return False
    desired_path = _enemy_skill_priority_res_path(monster_id)
    text = stats_path.read_text(encoding="utf-8", errors="ignore")
    original = text

    m_prof = re.search(
        r"^skill_priority_profile\s*=\s*ExtResource\(\"([^\"]+)\"\)\s*$",
        text,
        flags=re.MULTILINE,
    )
    if m_prof:
        ext_id = m_prof.group(1)
        ext_block = re.search(
            rf'^\[ext_resource[^\]]*id="{re.escape(ext_id)}"[^\]]*\]\s*$',
            text,
            flags=re.MULTILINE,
        )
        if ext_block and desired_path in ext_block.group(0) and 'uid="' not in ext_block.group(0):
            return False
        text = re.sub(r"^skill_priority_profile\s*=\s*ExtResource\(\"[^\"]+\"\)\s*\n?", "", text, count=1, flags=re.MULTILINE)
        if ext_block:
            text = re.sub(
                rf'^\[ext_resource[^\]]*id="{re.escape(ext_id)}"[^\]]*\]\s*\n?',
                "",
                text,
                count=1,
                flags=re.MULTILINE,
            )
    else:
        text = re.sub(r"^skill_priority_profile\s*=\s*ExtResource\(\"[^\"]+\"\)\s*\n?", "", text, count=1, flags=re.MULTILINE)

    new_ext = f'[ext_resource type="Resource" path="{desired_path}" id="{_AI_SKILL_PRIO_EXT_ID}"]'
    text = re.sub(
        rf"^\[ext_resource[^\]]*id=\"{re.escape(_AI_SKILL_PRIO_EXT_ID)}\"[^\]]*\]\s*\n?",
        "",
        text,
        flags=re.MULTILINE,
    )
    ext_matches = list(re.finditer(r"^\[ext_resource .*\]$", text, flags=re.MULTILINE))
    if ext_matches:
        ins_at = ext_matches[-1].end()
        text = text[:ins_at] + "\n" + new_ext + text[ins_at:]
    else:
        text = new_ext + "\n" + text

    line_prof = f'skill_priority_profile = ExtResource("{_AI_SKILL_PRIO_EXT_ID}")'
    anchor_pat = r"^(monster_id\s*=\s*.*)$"
    m_anchor = re.search(anchor_pat, text, flags=re.MULTILINE)
    if m_anchor:
        pos = m_anchor.end()
        insert = "\n" + line_prof
        text = text[:pos] + insert + text[pos:]
    else:
        text = text + "\n" + line_prof + "\n"

    if text != original:
        stats_path.write_text(text, encoding="utf-8")
        return True
    return False


def _build_character_runtime_catalog_text(hero_entries: list[dict]) -> str:
    lines: list[str] = [
        '[gd_resource type="Resource" script_class="CharacterRuntimeCatalog" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/stats/character_runtime_catalog.gd" id="1_cat"]',
        '[ext_resource type="Script" path="res://src/framework/stats/character_runtime_entry.gd" id="2_entry"]',
        "",
    ]

    sub_ids: list[str] = []
    for index, row in enumerate(hero_entries):
        sub_id = f"hero_{index}"
        sub_ids.append(sub_id)
        lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        lines.append('script = ExtResource("2_entry")')
        lines.append(f'hero_id = &"{_escape_gd_string(row.get("hero_id", ""))}"')
        lines.append(f'stats_path = "{_escape_gd_string(row.get("stats_path", ""))}"')
        lines.append("")

    lines.append("[resource]")
    lines.append('script = ExtResource("1_cat")')
    lines.append("hero_entries = [%s]" % ", ".join(f'SubResource("{sub_id}")' for sub_id in sub_ids))
    lines.append('global_gameplay_config_path = "res://resources/stats/global_gameplay_config.tres"')
    lines.append("")
    return "\n".join(lines)


def _sync_character_runtime_catalog(repo_root: Path, character_rows_by_path: dict[str, list[dict]]) -> bool:
    hero_entries: list[dict] = []
    for stats_path_text, rows in character_rows_by_path.items():
        if not stats_path_text.startswith("res://"):
            continue
        if not rows:
            continue
        sorted_rows = sorted(rows, key=lambda x: _safe_int(x.get("level", 1), 1))
        hero_id = str(sorted_rows[0].get("profession_name", "")).strip()
        if hero_id == "":
            continue
        hero_entries.append({"hero_id": hero_id, "stats_path": stats_path_text})
    hero_entries.sort(key=lambda row: str(row["hero_id"]).lower())

    catalog_path = repo_root / "resources" / "stats" / "characters" / "character_runtime_catalog.tres"
    new_text = _build_character_runtime_catalog_text(hero_entries)
    old_text = catalog_path.read_text(encoding="utf-8", errors="ignore") if catalog_path.exists() else ""
    if new_text != old_text:
        catalog_path.write_text(new_text, encoding="utf-8")
        return True
    return False


def _sync_world_drop_config_tres(repo_root: Path, item_db: dict) -> bool:
    raw = item_db.get("world_constants")
    if not isinstance(raw, dict):
        return False
    path = repo_root / "resources" / "stats" / "world_drop_config.tres"
    if not path.exists():
        return False
    text = path.read_text(encoding="utf-8", errors="ignore")
    original = text
    for key in ("drop_radius_min", "drop_radius_max", "drop_clearance_radius"):
        if key in raw:
            text = _replace_line(text, key, _fmt_float(raw.get(key)))
    if "drop_scatter_attempts" in raw:
        text = _replace_line(text, "drop_scatter_attempts", str(int(raw.get("drop_scatter_attempts", 0))))
    if text != original:
        path.write_text(text, encoding="utf-8")
        return True
    return False


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    config_dir = repo_root / "resources" / "luban_json"
    characters_db_path = config_dir / "characters_db.json"
    enemies_db_path = config_dir / "enemies_db.json"
    levels_db_path = config_dir / "levels_db.json"
    required_paths = [characters_db_path, enemies_db_path, levels_db_path]
    missing_paths = [p.as_posix() for p in required_paths if not p.exists()]
    if missing_paths:
        print("[ERROR] missing split db files:")
        for p in missing_paths:
            print(f"        {p}")
        return 1
    characters_db = _load_json(characters_db_path)
    enemies_db = _load_json(enemies_db_path)
    levels_db = _load_json(levels_db_path)
    character_rows_from_excel = _load_rows_from_excel(repo_root / "tables" / "characters" / "characters_base.xlsx", "level")
    character_exp_map_from_excel = _load_character_level_exp_from_excel(
        repo_root / "tables" / "characters" / "characters_level_exp.xlsx"
    )
    enemy_rows_from_excel = _load_rows_from_excel(repo_root / "tables" / "enemies" / "monster_base.xlsx", "monster_level")

    updated = 0
    updated += _sync_enemy_skill_priority_tres_files(repo_root, enemies_db)
    if _sync_monster_drop_catalog(repo_root, enemies_db):
        updated += 1

    ## 与怪物一致：优先用合并后的 characters_db（与 Luban 导出一致），避免仅读 Excel 时与 JSON 脱节导致 .tres 缺字段。
    ## LevelBaseStatsEntry 脚本默认 speed=300、energy_max=0；子资源若缺显式行，运行时会出现移速过快、蓝量 0/0。
    character_rows_by_path: dict[str, list[dict]] = {}
    if isinstance(characters_db.get("professions_by_level", {}), dict):
        for row in characters_db.get("professions_by_level", {}).values():
            stats_path_text = str(row.get("stats_path", ""))
            if stats_path_text.startswith("res://"):
                character_rows_by_path.setdefault(stats_path_text, []).append(row)
    for stats_path_text, excel_rows in character_rows_from_excel.items():
        db_rows = character_rows_by_path.get(stats_path_text, [])
        if len(excel_rows) > len(db_rows):
            character_rows_by_path[stats_path_text] = excel_rows
    exp_map_by_profession: dict[str, dict[int, int]] = character_exp_map_from_excel
    for stats_path_text, rows in character_rows_by_path.items():
        stats_path = repo_root / stats_path_text.replace("res://", "")
        if not stats_path.exists():
            continue
        sorted_rows = sorted(rows, key=lambda x: _safe_int(x.get("level", 1), 1))
        profession_name = str(sorted_rows[0].get("profession_name", ""))
        if _sync_level_entries_from_rows(
            stats_path,
            sorted_rows,
            "level",
            required_exp_by_level=exp_map_by_profession.get(profession_name, {}),
            is_enemy=False,
        ):
            updated += 1
        base_row = next((r for r in sorted_rows if _safe_int(r.get("level", 1), 1) == 1), sorted_rows[0])
        if _sync_stats_tres(
            stats_path,
            base_row,
            extra_int_fields=["level", "shield_type", "shield_priority"],
        ):
            updated += 1

    if _sync_character_runtime_catalog(repo_root, character_rows_by_path):
        updated += 1

    monster_rows_by_path: dict[str, list[dict]] = {}
    if isinstance(enemies_db.get("monsters_by_level", {}), dict):
        for row in enemies_db.get("monsters_by_level", {}).values():
            stats_path_text = str(row.get("stats_path", ""))
            if stats_path_text.startswith("res://"):
                monster_rows_by_path.setdefault(stats_path_text, []).append(row)
    if not monster_rows_by_path and isinstance(enemies_db.get("monsters", {}), dict):
        for row in enemies_db.get("monsters", {}).values():
            stats_path_text = str(row.get("stats_path", ""))
            if stats_path_text.startswith("res://"):
                monster_rows_by_path.setdefault(stats_path_text, []).append(row)
    for stats_path_text, excel_rows in enemy_rows_from_excel.items():
        db_rows = monster_rows_by_path.get(stats_path_text, [])
        if len(excel_rows) > len(db_rows):
            monster_rows_by_path[stats_path_text] = _merge_monster_excel_rows_with_db(excel_rows, db_rows)
    for stats_path_text, rows in monster_rows_by_path.items():
        stats_path = repo_root / stats_path_text.replace("res://", "")
        if not stats_path.exists():
            continue
        sorted_rows = sorted(rows, key=lambda x: _safe_int(x.get("monster_level", 1), 1))
        base_row = next((r for r in sorted_rows if _safe_int(r.get("monster_level", 1), 1) == 1), sorted_rows[0])
        mid = _safe_int(base_row.get("monster_id", 0), 0)
        ## 先插 AI 引用、再整段重写 LevelEntry，最后只改根 [resource]；避免 `level` 等整型字段误匹配子资源导致导表后移速落回默认。
        if _ensure_enemy_stats_skill_priority_profile_ref(stats_path, mid):
            updated += 1
        if _sync_level_entries_from_rows(stats_path, sorted_rows, "monster_level"):
            updated += 1
        if _sync_stats_tres(
            stats_path,
            base_row,
            extra_int_fields=[
                "level",
                "exp_reward",
                "monster_id",
                "monster_level",
                "movement_type",
                "shield_type",
                "shield_priority",
            ],
        ):
            updated += 1

    if _sync_global_gameplay_config_tres(repo_root, characters_db):
        updated += 1

    item_db_path = config_dir / "item_db.json"
    if item_db_path.exists():
        item_db = _load_json(item_db_path)
        if _sync_world_drop_config_tres(repo_root, item_db):
            updated += 1

    level_waves = levels_db.get("level_waves", [])
    level_pool_entries = levels_db.get("level_monster_pool_entries", [])
    level_groups = levels_db.get("level_monster_groups", [])
    level_spawn_points = levels_db.get("level_spawn_points", [])
    level_chest_spawn_points = levels_db.get("level_chest_spawn_points", [])
    level_chest_schedules = levels_db.get("level_chest_schedules", [])
    level_performance_defaults: dict = levels_db.get("level_performance_defaults") or {}
    use_level_pipeline_v2: bool = bool(level_pool_entries) or (
        bool(level_waves) and "priority" in level_waves[0]
    )

    for level_id, row in levels_db.get("levels", {}).items():
        cfg_path_text = str(row.get("level_config_path", ""))
        if not cfg_path_text.startswith("res://"):
            continue
        cfg_path = repo_root / cfg_path_text.replace("res://", "")
        level_id_int = int(level_id)
        level_wave_rows = [w for w in level_waves if int(w.get("level_id", 0)) == level_id_int]
        if use_level_pipeline_v2:
            pool_ids = {int(w.get("pool_id", 0)) for w in level_wave_rows}
            pool_ids.discard(0)
            level_pool_rows = [p for p in level_pool_entries if int(p.get("pool_id", 0)) in pool_ids]
            group_ids = {int(p.get("group_id", 0)) for p in level_pool_rows}
            group_ids.discard(0)
            level_group_rows = [g for g in level_groups if int(g.get("group_id", 0)) in group_ids]
            spawn_rows = [s for s in level_spawn_points if int(s.get("level_id", 0)) == level_id_int]
            chest_spawn_rows = [s for s in level_chest_spawn_points if int(s.get("level_id", 0)) == level_id_int]
            chest_sched_rows = [s for s in level_chest_schedules if int(s.get("level_id", 0)) == level_id_int]
            if _write_level_tres_pipeline_v2(
                cfg_path,
                row,
                level_wave_rows,
                level_pool_rows,
                level_group_rows,
                spawn_rows,
                chest_spawn_rows,
                chest_sched_rows,
                performance_defaults=level_performance_defaults if level_performance_defaults else None,
            ):
                updated += 1
            continue

        level_batches = levels_db.get("level_batches", [])
        wave_count_by_level: dict[str, int] = {}
        for item in level_waves:
            lid = str(item.get("level_id", ""))
            wave_count_by_level[lid] = wave_count_by_level.get(lid, 0) + 1
        wave_ids = {int(w.get("wave_id", 0)) for w in level_wave_rows}
        level_batch_rows = [b for b in level_batches if int(b.get("wave_id", 0)) in wave_ids]
        batch_ids = {int(b.get("batch_id", 0)) for b in level_batch_rows}
        level_group_rows_legacy = [g for g in level_groups if int(g.get("batch_id", 0)) in batch_ids]

        if cfg_path.exists():
            if _sync_level_config(cfg_path, row, wave_count_by_level.get(level_id, 0)):
                updated += 1
            if _sync_level_detail_config(cfg_path, level_wave_rows, level_batch_rows, level_group_rows_legacy):
                updated += 1

    print(f"[DONE] synced stats .tres from excel/json. updated={updated}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
