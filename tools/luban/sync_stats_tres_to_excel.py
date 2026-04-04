from __future__ import annotations

import re
import sys
from pathlib import Path

## 保证可导入同目录模块（PYTHONSAFEPATH/-P 时脚本目录可能不在 sys.path）。
_luban_dir = str(Path(__file__).resolve().parent)
if _luban_dir not in sys.path:
    sys.path.insert(0, _luban_dir)

from openpyxl import load_workbook

from sync_level_tres_pipeline_v2_to_excel import is_level_config_pipeline_v2, sync_level_pipeline_v2_from_tres


def _pick(text: str, pattern: str, default: str = "") -> str:
    m = re.search(pattern, text, re.MULTILINE)
    return m.group(1) if m else default


def _header_map(ws) -> dict[str, int]:
    return {
        str(ws.cell(row=1, column=col).value): col
        for col in range(2, ws.max_column + 1)
        if ws.cell(row=1, column=col).value
    }


def _safe_float(value: str, default: float = 0.0) -> float:
    try:
        return float(value)
    except Exception:
        return default


def _safe_int(value: object, default: int = 0) -> int:
    try:
        return int(float(value))
    except Exception:
        return default


def _sync_table_by_path(excel_path: Path, id_col: str, path_col: str, parser) -> int:
    wb = load_workbook(excel_path)
    ws = wb.active
    cols = _header_map(ws)
    updated = 0
    level_col_name: str | None = None
    if "level" in cols:
        level_col_name = "level"
    elif "monster_level" in cols:
        level_col_name = "monster_level"

    for row in range(5, ws.max_row + 1):
        path_val = ws.cell(row=row, column=cols[path_col]).value
        if not path_val:
            continue
        tres_path = Path(str(path_val).replace("res://", str(excel_path.parents[2]) + "/"))
        if not tres_path.exists():
            continue
        row_level = 0
        if level_col_name:
            row_level = _safe_int(ws.cell(row=row, column=cols[level_col_name]).value, 0)
        data = parser(tres_path.read_text(encoding="utf-8", errors="ignore"), row_level)

        # 若表中存在等级列且 .tres 解析出了等级，则只回写匹配等级的行，避免同一路径覆盖全等级。
        if level_col_name and "level" in data:
            data_level = _safe_int(data.get("level", 0), 0)
            if row_level > 0 and data_level > 0 and row_level != data_level:
                continue

        for k, v in data.items():
            if k in cols:
                ws.cell(row=row, column=cols[k], value=v)
        updated += 1
    wb.save(excel_path)
    return updated


def _parse_character_all_levels(text: str) -> dict[int, dict]:
    entry_blocks = _parse_level_entry_blocks(text)
    out: dict[int, dict] = {}
    if entry_blocks:
        for level, block in entry_blocks.items():
            out[level] = {
                "level": level,
                **_parse_stat_values(block),
                "footstep_interval": _safe_float(_pick(text, r"footstep_interval\s*=\s*([-\d.]+)", "0.3")),
            }
        return out
    level = _safe_int(_pick(text, r"level\s*=\s*([-\d.]+)", "1"), 1)
    out[level] = _parse_character(text, level)
    return out


def _parse_enemy_all_levels(text: str) -> dict[int, dict]:
    entry_blocks = _parse_level_entry_blocks(text)
    out: dict[int, dict] = {}
    cv_root = _safe_float(_pick(text, r"corruption_value\s*=\s*([-\d.]+)", "0"), 0.0)
    if entry_blocks:
        for level, block in entry_blocks.items():
            out[level] = {
                "monster_level": level,
                "level": level,
                **_parse_stat_values(block),
                "exp_reward": int(_safe_float(_pick(text, r"exp_reward\s*=\s*([-\d.]+)", "0"), 0.0)),
                "corruption_value": cv_root,
            }
        return out
    level = _safe_int(_pick(text, r"monster_level\s*=\s*([-\d.]+)", "1"), 1)
    out[level] = _parse_enemy(text, level)
    return out


## 与 sync_stats_json_to_tres._write_enemy_skill_priority_profile_tres 产出的子资源格式一致
_ENTRY_BLOCK_RE = re.compile(
    r'\[sub_resource type="Resource" id="Entry_\d+"\]\s*\n'
    r'script = ExtResource\("2_entry"\)\s*\n'
    r'skill_id = &"([^"]+)"\s*\n'
    r'priority = ([-\d.]+)\s*\n'
    r'enabled = (true|false)\s*',
    re.MULTILINE,
)


def _parse_enemy_skill_priority_profile_tres(text: str) -> tuple[int, list[dict[str, object]]]:
    mid = _safe_int(_pick(text, r"monster_id\s*=\s*([-\d.]+)", "0"), 0)
    entries: list[dict[str, object]] = []
    for m in _ENTRY_BLOCK_RE.finditer(text):
        sid = str(m.group(1)).strip()
        if sid == "":
            continue
        entries.append(
            {
                "skill_id": sid,
                "priority": _safe_int(m.group(2), 0),
                "enabled": m.group(3) == "true",
            }
        )
    return mid, entries


def _enemy_skill_priority_rows_from_excel(ws, cols: dict[str, int]) -> list[tuple[int, str, int, bool]]:
    need = ("monster_id", "skill_id", "priority", "enabled")
    if not all(k in cols for k in need):
        return []
    out: list[tuple[int, str, int, bool]] = []
    for row in range(5, ws.max_row + 1):
        mid_raw = ws.cell(row=row, column=cols["monster_id"]).value
        if mid_raw is None or str(mid_raw).strip() == "":
            continue
        mid = _safe_int(mid_raw, 0)
        if mid <= 0:
            continue
        sk = ws.cell(row=row, column=cols["skill_id"]).value
        if sk is None or str(sk).strip() == "":
            continue
        pr = _safe_int(ws.cell(row=row, column=cols["priority"]).value, 0)
        en_cell = ws.cell(row=row, column=cols["enabled"]).value
        if isinstance(en_cell, str):
            en = str(en_cell).strip().lower() in ("1", "true", "yes", "y")
        else:
            en = bool(en_cell)
        out.append((mid, str(sk).strip(), pr, en))
    out.sort(key=lambda t: (t[0], t[1]))
    return out


def _sync_enemy_skill_priority_ai_tres_to_excel(repo_root: Path) -> int:
    """将 resources/stats/enemies/ai/{{monster_id}}_skill_priority.tres 回写到 enemy_skill_priority.xlsx（与怪物 .tres 数值回写同一入口）。"""
    ai_dir = repo_root / "resources" / "stats" / "enemies" / "ai"
    excel_path = repo_root / "tables" / "enemies" / "enemy_skill_priority.xlsx"
    if not excel_path.exists():
        return 0

    parsed_by_mid: dict[int, list[dict[str, object]]] = {}
    if ai_dir.is_dir():
        for p in sorted(ai_dir.glob("*_skill_priority.tres")):
            m = re.match(r"^(\d+)_skill_priority\.tres$", p.name)
            if not m:
                continue
            mid_from_name = int(m.group(1))
            text = p.read_text(encoding="utf-8", errors="ignore")
            mid_tres, entries = _parse_enemy_skill_priority_profile_tres(text)
            mid = mid_tres if mid_tres > 0 else mid_from_name
            if mid != mid_from_name:
                print(
                    f"[WARN] enemy skill priority tres monster_id mismatch file={p.name} "
                    f"tres_monster_id={mid_tres} using_filename={mid_from_name}"
                )
                mid = mid_from_name
            parsed_by_mid[mid] = entries

    wb = load_workbook(excel_path)
    ws = wb.active
    cols = _header_map(ws)
    need_cols = ("monster_id", "skill_id", "priority", "enabled")
    if not all(k in cols for k in need_cols):
        wb.close()
        return 0

    rebuilt: list[tuple[int, str, int, bool]] = []
    for row in range(5, ws.max_row + 1):
        mid_raw = ws.cell(row=row, column=cols["monster_id"]).value
        if mid_raw is None or str(mid_raw).strip() == "":
            continue
        mid = _safe_int(mid_raw, 0)
        if mid in parsed_by_mid:
            continue
        sk = ws.cell(row=row, column=cols["skill_id"]).value
        if sk is None or str(sk).strip() == "":
            continue
        pr = _safe_int(ws.cell(row=row, column=cols["priority"]).value, 0)
        en_cell = ws.cell(row=row, column=cols["enabled"]).value
        if isinstance(en_cell, str):
            en = str(en_cell).strip().lower() in ("1", "true", "yes", "y")
        else:
            en = bool(en_cell)
        rebuilt.append((mid, str(sk).strip(), pr, en))

    for mid in sorted(parsed_by_mid.keys()):
        for e in parsed_by_mid[mid]:
            rebuilt.append(
                (
                    mid,
                    str(e["skill_id"]).strip(),
                    int(e["priority"]) if isinstance(e["priority"], (int, float)) else _safe_int(e["priority"], 0),
                    bool(e["enabled"]),
                )
            )

    rebuilt.sort(key=lambda t: (t[0], t[1]))
    before = _enemy_skill_priority_rows_from_excel(ws, cols)
    if before == rebuilt:
        wb.close()
        return 0

    for row in range(5, ws.max_row + 1):
        for col in cols.values():
            ws.cell(row=row, column=col, value=None)

    r = 5
    for mid, sid, pr, en in rebuilt:
        ws.cell(row=r, column=cols["monster_id"], value=mid)
        ws.cell(row=r, column=cols["skill_id"], value=sid)
        ws.cell(row=r, column=cols["priority"], value=int(pr))
        ws.cell(row=r, column=cols["enabled"], value=en)
        r += 1

    wb.save(excel_path)
    return len(rebuilt)


def _sync_level_rows_from_tres_with_append(
    excel_path: Path,
    path_col: str,
    level_col_name: str,
    parser,
    parse_all_levels,
) -> int:
    wb = load_workbook(excel_path)
    ws = wb.active
    cols = _header_map(ws)
    if path_col not in cols or level_col_name not in cols:
        return 0

    rows_by_path_level: dict[tuple[str, int], int] = {}
    template_row_by_path: dict[str, int] = {}
    max_row_seen = ws.max_row
    for row in range(5, ws.max_row + 1):
        path_val = ws.cell(row=row, column=cols[path_col]).value
        if not path_val:
            continue
        path_res = str(path_val).strip()
        level = _safe_int(ws.cell(row=row, column=cols[level_col_name]).value, 0)
        if level > 0:
            rows_by_path_level[(path_res, level)] = row
        if path_res not in template_row_by_path:
            template_row_by_path[path_res] = row

    updated = 0
    has_changes = False
    next_row = max(5, max_row_seen + 1)
    for path_res, template_row in template_row_by_path.items():
        if not path_res.startswith("res://"):
            continue
        tres_path = Path(path_res.replace("res://", str(excel_path.parents[2]) + "/"))
        if not tres_path.exists():
            continue
        text = tres_path.read_text(encoding="utf-8", errors="ignore")
        all_levels = parse_all_levels(text)
        for level, data in sorted(all_levels.items(), key=lambda item: item[0]):
            target_row = rows_by_path_level.get((path_res, level))
            if target_row is None:
                target_row = next_row
                next_row += 1
                # 复制模板行（保留 profession_id/profession_name/stats_path 等列）
                for col in range(2, ws.max_column + 1):
                    ws.cell(row=target_row, column=col, value=ws.cell(row=template_row, column=col).value)
                ws.cell(row=target_row, column=cols[path_col], value=path_res)
                ws.cell(row=target_row, column=cols[level_col_name], value=level)
                rows_by_path_level[(path_res, level)] = target_row
                has_changes = True
                updated += 1

            row_data = parser(text, level)
            for key, value in row_data.items():
                if key in cols:
                    cell = ws.cell(row=target_row, column=cols[key])
                    if cell.value != value:
                        cell.value = value
                        has_changes = True
            updated += 1

    if has_changes:
        wb.save(excel_path)
    return updated


def _parse_level_entry_blocks(text: str) -> dict[int, str]:
    out: dict[int, str] = {}
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        m = re.match(r'^\[sub_resource type="Resource" id="LevelEntry_(\d+)"\]$', line)
        if not m:
            i += 1
            continue
        level = _safe_int(m.group(1), 0)
        start = i + 1
        end = start
        while end < len(lines) and not lines[end].startswith("["):
            end += 1
        out[level] = "\n".join(lines[start:end])
        i = end
    return out


def _parse_level_entry_required_exp(text: str) -> dict[int, int]:
    blocks = _parse_level_entry_blocks(text)
    out: dict[int, int] = {}
    for level, block in blocks.items():
        out[level] = _safe_int(_pick(block, r"required_exp\s*=\s*([-\d.]+)", "0"), 0)
    return out


def _parse_stat_values(block: str) -> dict:
    return {
        "max_health": _safe_float(_pick(block, r"max_health\s*=\s*([-\d.]+)", "100.0")),
        "speed": _safe_float(_pick(block, r"speed\s*=\s*([-\d.]+)", "300.0")),
        "attack_power": _safe_float(_pick(block, r"attack_power\s*=\s*([-\d.]+)", "10.0")),
        "attack_speed": _safe_float(_pick(block, r"attack_speed\s*=\s*([-\d.]+)", "1.0")),
        "defense": _safe_float(_pick(block, r"defense\s*=\s*([-\d.]+)", "0.0")),
        "crit_rate": _safe_float(_pick(block, r"crit_rate\s*=\s*([-\d.]+)", "0.0")),
        "crit_damage": _safe_float(_pick(block, r"crit_damage\s*=\s*([-\d.]+)", "1.5")),
        "shield_max": _safe_float(_pick(block, r"shield_max\s*=\s*([-\d.]+)", "0.0")),
        "shield_current": _safe_float(_pick(block, r"shield_current\s*=\s*([-\d.]+)", "0.0")),
        "shield_regen_per_second": _safe_float(_pick(block, r"shield_regen_per_second\s*=\s*([-\d.]+)", "0.0")),
        "shield_unbroken_recovery_delay": _safe_float(
            _pick(block, r"shield_unbroken_recovery_delay\s*=\s*([-\d.]+)", "0.0")
        ),
        "shield_broken_recovery_delay": _safe_float(_pick(block, r"shield_broken_recovery_delay\s*=\s*([-\d.]+)", "0.0")),
        "shield_type": _safe_int(_pick(block, r"shield_type\s*=\s*([-\d.]+)", "0"), 0),
        "shield_priority": _safe_int(_pick(block, r"shield_priority\s*=\s*([-\d.]+)", "0"), 0),
        "energy_max": _safe_float(_pick(block, r"energy_max\s*=\s*([-\d.]+)", "0.0")),
        "energy_current": _safe_float(_pick(block, r"energy_current\s*=\s*([-\d.]+)", "0.0")),
        "energy_regen_per_second": _safe_float(_pick(block, r"energy_regen_per_second\s*=\s*([-\d.]+)", "0.0")),
        "health_regen_per_second": _safe_float(_pick(block, r"health_regen_per_second\s*=\s*([-\d.]+)", "0.0")),
        "attack_range_points": _safe_float(_pick(block, r"attack_range_points\s*=\s*([-\d.]+)", "0.0")),
    }


def _parse_character(text: str, target_level: int = 0) -> dict:
    entry_blocks = _parse_level_entry_blocks(text)
    if target_level > 0 and target_level in entry_blocks:
        data = _parse_stat_values(entry_blocks[target_level])
        data["level"] = target_level
        data["footstep_interval"] = _safe_float(_pick(text, r"footstep_interval\s*=\s*([-\d.]+)", "0.3"))
        return data
    return {
        "level": _safe_int(_pick(text, r"level\s*=\s*([-\d.]+)", "1"), 1),
        **_parse_stat_values(text),
        "footstep_interval": _safe_float(_pick(text, r"footstep_interval\s*=\s*([-\d.]+)", "0.3")),
    }


def _parse_enemy(text: str, target_level: int = 0) -> dict:
    entry_blocks = _parse_level_entry_blocks(text)
    if target_level > 0 and target_level in entry_blocks:
        data = _parse_stat_values(entry_blocks[target_level])
        data["monster_level"] = target_level
        data["level"] = target_level
        data["exp_reward"] = int(_safe_float(_pick(text, r"exp_reward\s*=\s*([-\d.]+)", "0"), 0.0))
        data["monster_display_name"] = _pick(text, r'monster_display_name\s*=\s*"([^"]*)"', "")
        data["corruption_value"] = _safe_float(_pick(text, r"corruption_value\s*=\s*([-\d.]+)", "0"), 0.0)
        return data
    parsed_level = _safe_int(_pick(text, r"monster_level\s*=\s*([-\d.]+)", ""), 0)
    if parsed_level <= 0:
        parsed_level = _safe_int(_pick(text, r"level\s*=\s*([-\d.]+)", "1"), 1)
    return {
        "monster_level": parsed_level,
        "level": parsed_level,
        **_parse_stat_values(text),
        "exp_reward": int(_safe_float(_pick(text, r"exp_reward\s*=\s*([-\d.]+)", "0"), 0.0)),
        "monster_display_name": _pick(text, r'monster_display_name\s*=\s*"([^"]*)"', ""),
        "corruption_value": _safe_float(_pick(text, r"corruption_value\s*=\s*([-\d.]+)", "0"), 0.0),
    }


def _parse_level_waves(text: str) -> dict[int, dict]:
    lines = text.splitlines()
    wave_map: dict[int, dict] = {}
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        m = re.match(r'^\[sub_resource type="Resource" id="Wave(\d+)"\]$', line)
        if not m:
            i += 1
            continue
        wave_index = int(m.group(1))
        start = i + 1
        end = start
        while end < len(lines) and not lines[end].startswith("["):
            end += 1
        block = "\n".join(lines[start:end])
        parsed_wave_index = _safe_int(_pick(block, r"wave_index\s*=\s*(\d+)", str(wave_index)), wave_index)
        wave_map[parsed_wave_index] = {
            "survival_duration_seconds": _safe_float(
                _pick(block, r"survival_duration_seconds\s*=\s*([-\d.]+)", "30.0"),
                30.0,
            ),
            "fixed_interval_seconds": _safe_float(
                _pick(block, r"fixed_interval_seconds\s*=\s*([-\d.]+)", "5.0"),
                5.0,
            ),
            "fixed_interval_spawn_count": _safe_int(
                _pick(block, r"fixed_interval_spawn_count\s*=\s*([-\d.]+)", "-1"),
                -1,
            ),
        }
        i = end
    return wave_map


def _sync_level_wave_from_tres(level_base_excel: Path, level_wave_excel: Path) -> int:
    wb_level_base = load_workbook(level_base_excel)
    ws_level_base = wb_level_base.active
    base_cols = _header_map(ws_level_base)

    level_to_tres_path: dict[int, Path] = {}
    for row in range(5, ws_level_base.max_row + 1):
        level_id_raw = ws_level_base.cell(row=row, column=base_cols["level_id"]).value
        cfg_path_raw = ws_level_base.cell(row=row, column=base_cols["level_config_path"]).value
        level_id = _safe_int(level_id_raw, 0)
        if level_id <= 0 or not cfg_path_raw:
            continue
        cfg_text = str(cfg_path_raw)
        if not cfg_text.startswith("res://"):
            continue
        cfg_path = Path(cfg_text.replace("res://", str(level_base_excel.parents[2]) + "/"))
        if cfg_path.exists():
            level_to_tres_path[level_id] = cfg_path

    wb_wave = load_workbook(level_wave_excel)
    ws_wave = wb_wave.active
    wave_cols = _header_map(ws_wave)
    if "wave_index" not in wave_cols:
        wb_wave.close()
        wb_level_base.close()
        return 0

    _SKIP_V2 = object()
    cached_wave_data: dict[Path, object] = {}
    updated_rows = 0
    has_changes = False
    for row in range(5, ws_wave.max_row + 1):
        level_id = _safe_int(ws_wave.cell(row=row, column=wave_cols["level_id"]).value, 0)
        wave_index = _safe_int(ws_wave.cell(row=row, column=wave_cols["wave_index"]).value, 0)
        cfg_path = level_to_tres_path.get(level_id)
        if not cfg_path or wave_index <= 0:
            continue
        if cfg_path not in cached_wave_data:
            text = cfg_path.read_text(encoding="utf-8", errors="ignore")
            if is_level_config_pipeline_v2(text):
                cached_wave_data[cfg_path] = _SKIP_V2
            else:
                cached_wave_data[cfg_path] = _parse_level_waves(text)
        if cached_wave_data[cfg_path] is _SKIP_V2:
            continue
        wave_map: dict[int, dict] = cached_wave_data[cfg_path]  # type: ignore[assignment]
        wave_data = wave_map.get(wave_index)
        if not wave_data:
            continue

        row_changed = False
        for key in ["survival_duration_seconds", "fixed_interval_seconds", "fixed_interval_spawn_count"]:
            if key not in wave_cols:
                continue
            cell = ws_wave.cell(row=row, column=wave_cols[key])
            old_val = cell.value
            new_val = wave_data[key]
            if old_val != new_val:
                cell.value = new_val
                row_changed = True
        if row_changed:
            has_changes = True
            updated_rows += 1

    if has_changes:
        wb_wave.save(level_wave_excel)
    return updated_rows


def _sync_character_level_exp_from_tres(characters_base_excel: Path, characters_exp_excel: Path) -> int:
    wb_base = load_workbook(characters_base_excel)
    ws_base = wb_base.active
    base_cols = _header_map(ws_base)

    path_by_profession: dict[int, Path] = {}
    for row in range(5, ws_base.max_row + 1):
        profession_id = _safe_int(ws_base.cell(row=row, column=base_cols.get("profession_id", 0)).value, 0)
        level = _safe_int(ws_base.cell(row=row, column=base_cols.get("level", 0)).value, 0)
        path_raw = ws_base.cell(row=row, column=base_cols.get("stats_path", 0)).value
        if profession_id <= 0 or level != 1 or not path_raw:
            continue
        path_text = str(path_raw)
        if not path_text.startswith("res://"):
            continue
        tres_path = Path(path_text.replace("res://", str(characters_base_excel.parents[2]) + "/"))
        if tres_path.exists():
            path_by_profession[profession_id] = tres_path

    wb_exp = load_workbook(characters_exp_excel)
    ws_exp = wb_exp.active
    exp_cols = _header_map(ws_exp)

    cache_required_exp: dict[Path, dict[int, int]] = {}
    updated_rows = 0
    has_changes = False
    template_by_profession: dict[int, int] = {}
    for row in range(5, ws_exp.max_row + 1):
        profession_id = _safe_int(ws_exp.cell(row=row, column=exp_cols.get("profession_id", 0)).value, 0)
        if profession_id > 0 and profession_id not in template_by_profession:
            template_by_profession[profession_id] = row
        level = _safe_int(ws_exp.cell(row=row, column=exp_cols.get("level", 0)).value, 0)
        if profession_id <= 0 or level <= 0:
            continue
        tres_path = path_by_profession.get(profession_id, None)
        if tres_path is None:
            continue
        if tres_path not in cache_required_exp:
            text = tres_path.read_text(encoding="utf-8", errors="ignore")
            cache_required_exp[tres_path] = _parse_level_entry_required_exp(text)
        required_exp = cache_required_exp[tres_path].get(level, None)
        if required_exp is None:
            continue
        cell = ws_exp.cell(row=row, column=exp_cols["required_exp"])
        if _safe_int(cell.value, -1) != required_exp:
            cell.value = required_exp
            has_changes = True
            updated_rows += 1

    # 若 .tres 里新增了等级条目，自动补到 characters_level_exp.xlsx
    next_row = max(5, ws_exp.max_row + 1)
    existing_keys: set[tuple[int, int]] = set()
    for row in range(5, ws_exp.max_row + 1):
        pid = _safe_int(ws_exp.cell(row=row, column=exp_cols.get("profession_id", 0)).value, 0)
        lv = _safe_int(ws_exp.cell(row=row, column=exp_cols.get("level", 0)).value, 0)
        if pid > 0 and lv > 0:
            existing_keys.add((pid, lv))

    profession_name_by_id: dict[int, str] = {}
    for row in range(5, ws_base.max_row + 1):
        pid = _safe_int(ws_base.cell(row=row, column=base_cols.get("profession_id", 0)).value, 0)
        pname = str(ws_base.cell(row=row, column=base_cols.get("profession_name", 0)).value or "").strip()
        if pid > 0 and pname and pid not in profession_name_by_id:
            profession_name_by_id[pid] = pname

    for profession_id, tres_path in path_by_profession.items():
        if tres_path not in cache_required_exp:
            text = tres_path.read_text(encoding="utf-8", errors="ignore")
            cache_required_exp[tres_path] = _parse_level_entry_required_exp(text)
        for level, required_exp in sorted(cache_required_exp[tres_path].items(), key=lambda item: item[0]):
            if (profession_id, level) in existing_keys:
                continue
            template_row = template_by_profession.get(profession_id)
            if template_row is not None:
                for col in range(2, ws_exp.max_column + 1):
                    ws_exp.cell(row=next_row, column=col, value=ws_exp.cell(row=template_row, column=col).value)
            if "profession_id" in exp_cols:
                ws_exp.cell(row=next_row, column=exp_cols["profession_id"], value=profession_id)
            if "profession_name" in exp_cols:
                ws_exp.cell(
                    row=next_row,
                    column=exp_cols["profession_name"],
                    value=profession_name_by_id.get(profession_id, ""),
                )
            ws_exp.cell(row=next_row, column=exp_cols["level"], value=level)
            ws_exp.cell(row=next_row, column=exp_cols["required_exp"], value=required_exp)
            existing_keys.add((profession_id, level))
            next_row += 1
            has_changes = True
            updated_rows += 1

    if has_changes:
        wb_exp.save(characters_exp_excel)
    return updated_rows


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    characters_dir = repo_root / "tables" / "characters"
    enemies_dir = repo_root / "tables" / "enemies"
    levels_dir = repo_root / "tables" / "levels"
    p_updated = _sync_level_rows_from_tres_with_append(
        characters_dir / "characters_base.xlsx",
        "stats_path",
        "level",
        _parse_character,
        _parse_character_all_levels,
    )
    e_updated = _sync_character_level_exp_from_tres(
        characters_dir / "characters_base.xlsx",
        characters_dir / "characters_level_exp.xlsx",
    )
    m_updated = _sync_level_rows_from_tres_with_append(
        enemies_dir / "monster_base.xlsx",
        "stats_path",
        "monster_level",
        _parse_enemy,
        _parse_enemy_all_levels,
    )
    l_updated = _sync_level_wave_from_tres(levels_dir / "level_base.xlsx", levels_dir / "level_wave.xlsx")
    lv2_touches = sync_level_pipeline_v2_from_tres(repo_root)
    esp_updated = _sync_enemy_skill_priority_ai_tres_to_excel(repo_root)
    print(
        f"[DONE] synced stats .tres to excel: profession_rows={p_updated}, exp_rows={e_updated}, "
        f"monster_rows={m_updated}, level_wave_rows={l_updated}, "
        f"level_pipeline_v2_touches={lv2_touches}, enemy_skill_priority_rows={esp_updated}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
