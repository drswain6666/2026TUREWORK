from __future__ import annotations

import re
from pathlib import Path

from openpyxl import load_workbook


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
        data["gold_reward"] = int(_safe_float(_pick(text, r"gold_reward\s*=\s*([-\d.]+)", "5"), 5.0))
        return data
    parsed_level = _safe_int(_pick(text, r"monster_level\s*=\s*([-\d.]+)", ""), 0)
    if parsed_level <= 0:
        parsed_level = _safe_int(_pick(text, r"level\s*=\s*([-\d.]+)", "1"), 1)
    return {
        "monster_level": parsed_level,
        "level": parsed_level,
        **_parse_stat_values(text),
        "gold_reward": int(_safe_float(_pick(text, r"gold_reward\s*=\s*([-\d.]+)", "5"), 5.0)),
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

    cached_wave_data: dict[Path, dict[int, dict]] = {}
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
            cached_wave_data[cfg_path] = _parse_level_waves(text)
        wave_data = cached_wave_data[cfg_path].get(wave_index)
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
    for row in range(5, ws_exp.max_row + 1):
        profession_id = _safe_int(ws_exp.cell(row=row, column=exp_cols.get("profession_id", 0)).value, 0)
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

    if has_changes:
        wb_exp.save(characters_exp_excel)
    return updated_rows


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    characters_dir = repo_root / "config" / "characters"
    enemies_dir = repo_root / "config" / "enemies"
    levels_dir = repo_root / "config" / "levels"
    p_updated = _sync_table_by_path(characters_dir / "characters_base.xlsx", "profession_id", "stats_path", _parse_character)
    e_updated = _sync_character_level_exp_from_tres(
        characters_dir / "characters_base.xlsx",
        characters_dir / "characters_level_exp.xlsx",
    )
    m_updated = _sync_table_by_path(enemies_dir / "monster_base.xlsx", "monster_id", "stats_path", _parse_enemy)
    l_updated = _sync_level_wave_from_tres(levels_dir / "level_base.xlsx", levels_dir / "level_wave.xlsx")
    print(
        f"[DONE] synced stats .tres to excel: profession_rows={p_updated}, exp_rows={e_updated}, "
        f"monster_rows={m_updated}, level_wave_rows={l_updated}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
