from __future__ import annotations

import json
import re
from pathlib import Path


def _load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _fmt_float(value: object, default: float = 0.0) -> str:
    try:
        return format(float(value), "g")
    except Exception:
        return format(default, "g")


def _sync_stats_tres(path: Path, row: dict, extra_int_fields: list[str] | None = None) -> bool:
    original = path.read_text(encoding="utf-8", errors="ignore")
    updated = original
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
    ]
    for key in float_fields:
        if key in row:
            updated = _replace_line(updated, key, _fmt_float(row.get(key, 0.0)))
    if extra_int_fields:
        for key in extra_int_fields:
            if key in row:
                updated = _replace_line(updated, key, str(int(row.get(key, 0))))
    if "enemy_scene_path" in row:
        updated = _replace_line(updated, "enemy_scene_path", f"\"{str(row.get('enemy_scene_path', ''))}\"")
    if updated != original:
        path.write_text(updated, encoding="utf-8")
        return True
    return False


def _sync_level_config(path: Path, row: dict, wave_count: int) -> bool:
    original = path.read_text(encoding="utf-8", errors="ignore")
    updated = original
    updated = _replace_line(updated, "level_name", f"\"{str(row.get('level_name', ''))}\"")
    updated = _replace_line(updated, "total_waves", str(wave_count))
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
    # Group blocks
    all_group_rows = sorted(groups, key=lambda x: int(x.get("group_id", 0)))
    for row in all_group_rows:
        group_id = int(row.get("group_id", 0))
        lines.append(f'[sub_resource type="Resource" id="Group{group_id}"]')
        lines.append('script = ExtResource("4_group")')
        lines.append(f'monster_type_id = {int(row.get("monster_id", 0))}')
        lines.append(f'spawn_count = {int(row.get("spawn_count", 1))}')
        lines.append("")

    # Batch blocks
    all_batch_rows = sorted(batches, key=lambda x: int(x.get("batch_id", 0)))
    for row in all_batch_rows:
        batch_id = int(row.get("batch_id", 0))
        group_rows = groups_by_batch_id.get(batch_id, [])
        group_refs = ", ".join([f'SubResource("Group{int(g.get("group_id", 0))}")' for g in group_rows])
        lines.append(f'[sub_resource type="Resource" id="Batch{batch_id}"]')
        lines.append('script = ExtResource("3_batch")')
        lines.append(f'trigger_time_seconds = {_fmt_float(row.get("trigger_time_seconds", 0.0))}')
        lines.append(f'monster_groups = Array[ExtResource("4_group")]([{group_refs}])')
        lines.append("")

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
        '[ext_resource type="Script" uid="uid://cj24ob7p5t2vp" path="res://src/content/scenes/play_scene/levels/configs/wave_config.gd" id="2_wave"]\n',
        '[ext_resource type="Script" uid="uid://bmrwygv34amme" path="res://src/content/scenes/play_scene/levels/configs/batch_config.gd" id="3_batch"]\n',
        '[ext_resource type="Script" uid="uid://soyw2iiriotg" path="res://src/content/scenes/play_scene/levels/configs/monster_group_config.gd" id="4_group"]\n',
    ]
    ext_insert_anchor = '[ext_resource type="Script" uid="uid://dlugfbotg4l23" path="res://src/content/scenes/play_scene/levels/configs/level_config.gd" id="1_level"]\n'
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
    sorted_groups = sorted(groups, key=lambda x: int(x.get("group_id", 0)))
    group_idx = 0
    changed = False

    i = 0
    while i < len(lines):
        line = lines[i]
        wave_match = re.match(r'^\[sub_resource type="Resource" id="Wave(\d+)"\]\s*$', line)
        group_match = re.match(r'^\[sub_resource type="Resource" id="Group[^"]*"\]\s*$', line)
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
        elif group_match and group_idx < len(sorted_groups):
            row = sorted_groups[group_idx]
            group_idx += 1
            block_lines = _upsert_line_in_block_lines(
                block_lines,
                "monster_type_id",
                str(int(row.get("monster_id", 0))),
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

    if not changed:
        return False
    path.write_text("".join(lines), encoding="utf-8")
    return True


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    config_dir = repo_root / "resources" / "config"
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

    updated = 0

    for row in characters_db.get("professions", {}).values():
        stats_path_text = str(row.get("stats_path", ""))
        if not stats_path_text.startswith("res://"):
            continue
        stats_path = repo_root / stats_path_text.replace("res://", "")
        if stats_path.exists() and _sync_stats_tres(
            stats_path,
            row,
            extra_int_fields=["shield_type", "shield_priority"],
        ):
            updated += 1

    for row in enemies_db.get("monsters", {}).values():
        stats_path_text = str(row.get("stats_path", ""))
        if not stats_path_text.startswith("res://"):
            continue
        stats_path = repo_root / stats_path_text.replace("res://", "")
        if stats_path.exists() and _sync_stats_tres(
            stats_path,
            row,
            extra_int_fields=["gold_reward", "monster_id", "shield_type", "shield_priority"],
        ):
            updated += 1

    level_waves = levels_db.get("level_waves", [])
    level_batches = levels_db.get("level_batches", [])
    level_groups = levels_db.get("level_monster_groups", [])
    wave_count_by_level: dict[str, int] = {}
    for item in level_waves:
        level_id = str(item.get("level_id", ""))
        wave_count_by_level[level_id] = wave_count_by_level.get(level_id, 0) + 1

    for level_id, row in levels_db.get("levels", {}).items():
        cfg_path_text = str(row.get("level_config_path", ""))
        if not cfg_path_text.startswith("res://"):
            continue
        cfg_path = repo_root / cfg_path_text.replace("res://", "")
        level_id_int = int(level_id)
        level_wave_rows = [w for w in level_waves if int(w.get("level_id", 0)) == level_id_int]
        wave_ids = {int(w.get("wave_id", 0)) for w in level_wave_rows}
        level_batch_rows = [b for b in level_batches if int(b.get("wave_id", 0)) in wave_ids]
        batch_ids = {int(b.get("batch_id", 0)) for b in level_batch_rows}
        level_group_rows = [g for g in level_groups if int(g.get("batch_id", 0)) in batch_ids]

        if cfg_path.exists():
            if _sync_level_config(cfg_path, row, wave_count_by_level.get(level_id, 0)):
                updated += 1
            if _sync_level_detail_config(cfg_path, level_wave_rows, level_batch_rows, level_group_rows):
                updated += 1

    print(f"[DONE] synced stats .tres from excel/json. updated={updated}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
