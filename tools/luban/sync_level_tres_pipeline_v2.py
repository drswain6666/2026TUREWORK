## 将 levels_db.json（条件波次 + 怪物池 + 组 + 刷怪点）写回 LevelConfig .tres
from __future__ import annotations

import re
from pathlib import Path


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


def _safe_bool(value: object, default: bool = False) -> bool:
    if isinstance(value, bool):
        return value
    if value is None:
        return default
    text = str(value).strip().lower()
    if text in ("1", "true", "yes", "y", "on"):
        return True
    if text in ("0", "false", "no", "n", "off"):
        return False
    return default


def _fmt_bool(value: object, default: bool = False) -> str:
    return "true" if _safe_bool(value, default) else "false"


def _spawn_sub_id(point_id: str) -> str:
    t = re.sub(r"[^a-zA-Z0-9_]", "_", str(point_id).strip())
    return f"Spawn_{t}" if t else "Spawn_pt"


def _chest_spawn_sub_id(point_id: str) -> str:
    t = re.sub(r"[^a-zA-Z0-9_]", "_", str(point_id).strip())
    return f"ChestPt_{t}" if t else "ChestPt_x"


def _esc_gd_str(value: object) -> str:
    return str(value).replace("\\", "\\\\").replace('"', '\\"')


def _write_level_tres_pipeline_v2(
    path: Path,
    row: dict,
    wave_rows: list[dict],
    pool_entry_rows: list[dict],
    group_rows: list[dict],
    spawn_rows: list[dict],
    chest_spawn_rows: list[dict] | None = None,
    chest_schedule_rows: list[dict] | None = None,
    performance_defaults: dict | None = None,
) -> bool:
    map_scene = str(row.get("map_scene", "")).strip()
    if map_scene.endswith(".scn") and not map_scene.endswith(".tscn"):
        map_scene = map_scene[:-4] + ".tscn"

    uid_attr = 'uid="uid://pesaqypa406m"'
    if path.exists():
        first = path.read_text(encoding="utf-8", errors="ignore").split("\n", 1)[0]
        m = re.search(r'uid="uid://[^"]+"', first)
        if m:
            uid_attr = m.group(0)

    lines: list[str] = []
    lines.append(f"[gd_resource type=\"Resource\" script_class=\"LevelConfig\" format=3 {uid_attr}]")
    lines.append("")
    lines.append('[ext_resource type="Script" path="res://src/framework/level/level_config.gd" id="1_level"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/wave_condition_config.gd" id="2_wc"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/monster_pool_config.gd" id="3_pool"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/monster_pool_entry_config.gd" id="4_pentry"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/monster_group_config.gd" id="5_group"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/monster_group_entry_config.gd" id="6_gentry"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/spawn_point_config.gd" id="7_spawn"]')
    lines.append(f'[ext_resource type="PackedScene" path="{map_scene}" id="8_map"]')
    lines.append('[ext_resource type="Script" path="res://src/framework/level/chest_spawn_schedule_config.gd" id="9_chsch"]')
    lines.append("")

    if chest_spawn_rows is None:
        chest_spawn_rows = []
    if chest_schedule_rows is None:
        chest_schedule_rows = []

    def _perf(key: str, default):
        if performance_defaults and key in performance_defaults:
            v = performance_defaults[key]
            if v is not None:
                return v
        return default

    spawn_rows_sorted = sorted(spawn_rows, key=lambda x: str(x.get("point_id", "")))
    spawn_ref_by_point: dict[str, str] = {}
    for sp in spawn_rows_sorted:
        pid = str(sp.get("point_id", "")).strip()
        if not pid:
            continue
        sid = _spawn_sub_id(pid)
        spawn_ref_by_point[pid] = sid
        lines.append(f'[sub_resource type="Resource" id="{sid}"]')
        lines.append('script = ExtResource("7_spawn")')
        lines.append(f'point_id = "{pid}"')
        lines.append(f'position = Vector2({_fmt_float(sp.get("x", 0.0))}, {_fmt_float(sp.get("y", 0.0))})')
        lines.append("")

    chest_spawn_sorted = sorted(chest_spawn_rows, key=lambda x: str(x.get("point_id", "")))
    chest_ref_by_point: dict[str, str] = {}
    for sp in chest_spawn_sorted:
        pid = str(sp.get("point_id", "")).strip()
        if not pid:
            continue
        sid = _chest_spawn_sub_id(pid)
        chest_ref_by_point[pid] = sid
        lines.append(f'[sub_resource type="Resource" id="{sid}"]')
        lines.append('script = ExtResource("7_spawn")')
        lines.append(f'point_id = "{_esc_gd_str(pid)}"')
        lines.append(f'position = Vector2({_fmt_float(sp.get("x", 0.0))}, {_fmt_float(sp.get("y", 0.0))})')
        lines.append("")

    groups_by_id: dict[int, list[dict]] = {}
    for g in group_rows:
        gid = _safe_int(g.get("group_id", 0), 0)
        if gid <= 0:
            continue
        groups_by_id.setdefault(gid, []).append(g)
    for gid in groups_by_id:
        groups_by_id[gid].sort(key=lambda x: _safe_int(x.get("entry_id", 0), 0))

    for gid, grows in sorted(groups_by_id.items(), key=lambda x: x[0]):
        grefs: list[str] = []
        for gr in grows:
            eid = _safe_int(gr.get("entry_id", 0), 0)
            sub_id = f"Mg{gid}_{eid}"
            lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
            lines.append('script = ExtResource("6_gentry")')
            lines.append(f'monster_type_id = {_safe_int(gr.get("monster_id", 0), 0)}')
            lines.append(f'monster_level = {_safe_int(gr.get("monster_level", 1), 1)}')
            lines.append(f'spawn_count = {_safe_int(gr.get("spawn_count", 1), 1)}')
            lines.append("")
            grefs.append(f'SubResource("{sub_id}")')
        grp_id = f"Grp{gid}"
        lines.append(f'[sub_resource type="Resource" id="{grp_id}"]')
        lines.append('script = ExtResource("5_group")')
        lines.append(f"group_id = {gid}")
        lines.append(f'entries = Array[ExtResource("6_gentry")]([{", ".join(grefs)}])')
        lines.append("")

    pools_by_id: dict[int, list[dict]] = {}
    for p in pool_entry_rows:
        pid = _safe_int(p.get("pool_id", 0), 0)
        if pid <= 0:
            continue
        pools_by_id.setdefault(pid, []).append(p)
    for pid in pools_by_id:
        pools_by_id[pid].sort(key=lambda x: _safe_int(x.get("entry_id", 0), 0))

    for pid, prows in sorted(pools_by_id.items(), key=lambda x: x[0]):
        prefs: list[str] = []
        for pr in prows:
            eid = _safe_int(pr.get("entry_id", 0), 0)
            pe_id = f"Pe{pid}_{eid}"
            gid = _safe_int(pr.get("group_id", 0), 0)
            lines.append(f'[sub_resource type="Resource" id="{pe_id}"]')
            lines.append('script = ExtResource("4_pentry")')
            lines.append(f'weight = {_safe_int(pr.get("weight", 1), 1)}')
            lines.append(f'monster_group = SubResource("Grp{gid}")')
            lines.append("")
            prefs.append(f'SubResource("{pe_id}")')
        pool_sub = f"Pool{pid}"
        lines.append(f'[sub_resource type="Resource" id="{pool_sub}"]')
        lines.append('script = ExtResource("3_pool")')
        lines.append(f"pool_id = {pid}")
        lines.append(f'entries = Array[ExtResource("4_pentry")]([{", ".join(prefs)}])')
        lines.append("")

    wave_rows_sorted = sorted(wave_rows, key=lambda x: _safe_int(x.get("wave_id", 0), 0))
    wave_refs: list[str] = []
    for w in wave_rows_sorted:
        wid = _safe_int(w.get("wave_id", 0), 0)
        pool_id = _safe_int(w.get("pool_id", 0), 0)
        wsub = f"Wave{wid}"
        wave_refs.append(f'SubResource("{wsub}")')
        lines.append(f'[sub_resource type="Resource" id="{wsub}"]')
        lines.append('script = ExtResource("2_wc")')
        lines.append(f"wave_id = {wid}")
        lines.append(f'priority = {_safe_int(w.get("priority", 0), 0)}')
        lines.append(f'progress_min = {_fmt_float(w.get("progress_min", 0.0))}')
        lines.append(f'progress_max = {_fmt_float(w.get("progress_max", 0.0))}')
        lines.append(f'corruption_min = {_fmt_float(w.get("corruption_min", 0.0))}')
        lines.append(f'corruption_max = {_fmt_float(w.get("corruption_max", 0.0))}')
        lines.append(f'draw_count = {_safe_int(w.get("draw_count", 1), 1)}')
        lines.append(f'pool = SubResource("Pool{pool_id}")')
        lines.append("")

    schedule_sorted = sorted(chest_schedule_rows, key=lambda x: _safe_int(x.get("schedule_id", 0), 0))
    sched_refs: list[str] = []
    for sch in schedule_sorted:
        sid = _safe_int(sch.get("schedule_id", 0), 0)
        if sid <= 0:
            continue
        sub_id = f"ChSch_{sid}"
        sched_refs.append(f'SubResource("{sub_id}")')
        lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        lines.append('script = ExtResource("9_chsch")')
        lines.append(f"schedule_id = {sid}")
        raw_ids = str(sch.get("spawn_point_ids", "") or "").strip()
        lines.append(f'spawn_point_ids = "{_esc_gd_str(raw_ids)}"')
        lines.append(f'time_mode = {_safe_int(sch.get("time_mode", 0), 0)}')
        lines.append(f'time_value = {_fmt_float(sch.get("time_value", 0.0), 0.0)}')
        lines.append(f'spawn_mode = {_safe_int(sch.get("spawn_mode", 0), 0)}')
        lines.append(f'probability = {_fmt_float(sch.get("probability", 1.0), 1.0)}')
        cpath = str(sch.get("chest_scene_path", "") or "").strip()
        lines.append(f'chest_scene_path = "{_esc_gd_str(cpath)}"')
        lines.append("")

    lines.append("[resource]")
    lines.append('script = ExtResource("1_level")')
    lines.append(f'level_name = "{str(row.get("level_name", ""))}"')
    lines.append(f'spawn_interval_seconds = {_fmt_float(row.get("spawn_interval_seconds", 5.0), 5.0)}')
    lines.append(f'auto_complete_after_seconds = {_fmt_float(row.get("auto_complete_after_seconds", 0.0), 0.0)}')
    lines.append('map_scene = ExtResource("8_map")')
    lines.append(f'global_screen_hard_limit = {_safe_int(row.get("global_screen_hard_limit", 80), 80)}')
    lines.append(f'global_spawn_warning_seconds = {_fmt_float(row.get("global_spawn_warning_seconds", 1.5))}')
    lines.append(f'global_min_monster_spacing = {_fmt_float(row.get("global_min_monster_spacing", 50.0))}')
    lines.append(f'global_safe_zone_radius = {_fmt_float(row.get("global_safe_zone_radius", 120.0))}')
    lines.append(f'global_face_adjust_range = {_fmt_float(row.get("global_face_adjust_range", 180.0))}')
    lines.append(f'global_spawn_timeout_seconds = {_fmt_float(row.get("global_spawn_timeout_seconds", 0.08))}')
    lines.append(f'max_alive_enemies = {_safe_int(_perf("max_alive_enemies", 100), 100)}')
    lines.append(f'max_active_enemies = {_safe_int(_perf("max_active_enemies", 60), 60)}')
    lines.append(f'inactive_enemy_interval = {_safe_int(_perf("inactive_enemy_interval", 24), 24)}')
    lines.append(f'enemy_near_radius = {_fmt_float(_perf("enemy_near_radius", 500.0), 500.0)}')
    lines.append(f'enemy_medium_radius = {_fmt_float(_perf("enemy_medium_radius", 1200.0), 1200.0)}')
    lines.append(f'enemy_near_interval = {_safe_int(_perf("enemy_near_interval", 1), 1)}')
    lines.append(f'enemy_medium_interval = {_safe_int(_perf("enemy_medium_interval", 4), 4)}')
    lines.append(f'enemy_far_interval = {_safe_int(_perf("enemy_far_interval", 16), 16)}')
    lines.append(
        f'enemy_crowd_collision_radius = {_fmt_float(_perf("enemy_crowd_collision_radius", 260.0), 260.0)}'
    )
    lines.append(
        f'enemy_visual_range_margin = {_fmt_float(_perf("enemy_visual_range_margin", 320.0), 320.0)}'
    )
    lines.append(
        f'enemy_full_detail_radius = {_fmt_float(_perf("enemy_full_detail_radius", 200.0), 200.0)}'
    )
    lines.append(
        f'enemy_max_full_detail_visible = '
        f'{_safe_int(_perf("enemy_max_full_detail_visible", 12), 12)}'
    )
    lines.append(
        f'enemy_max_medium_detail_visible = '
        f'{_safe_int(_perf("enemy_max_medium_detail_visible", 24), 24)}'
    )
    lines.append(
        f'enemy_max_collision_visible = {_safe_int(_perf("enemy_max_collision_visible", 8), 8)}'
    )
    lines.append(
        f'enemy_visual_medium_interval = {_safe_int(_perf("enemy_visual_medium_interval", 2), 2)}'
    )
    lines.append(
        f'enemy_visual_crowd_interval = {_safe_int(_perf("enemy_visual_crowd_interval", 6), 6)}'
    )
    lines.append(
        f'freeze_inactive_enemy_motion = {_fmt_bool(_perf("freeze_inactive_enemy_motion", True), True)}'
    )
    lines.append(
        f'disable_inactive_enemy_sensor = {_fmt_bool(_perf("disable_inactive_enemy_sensor", True), True)}'
    )
    lines.append(f'waves = Array[Resource]([{", ".join(wave_refs)}])')
    spawn_refs = [f'SubResource("{spawn_ref_by_point[k]}")' for k in sorted(spawn_ref_by_point.keys())]
    lines.append(f'configured_spawn_points = Array[Resource]([{", ".join(spawn_refs)}])')
    chest_refs = [f'SubResource("{chest_ref_by_point[k]}")' for k in sorted(chest_ref_by_point.keys())]
    lines.append(f'configured_chest_spawn_points = Array[Resource]([{", ".join(chest_refs)}])')
    lines.append(f'chest_schedules = Array[Resource]([{", ".join(sched_refs)}])')
    lines.append(f'x_min = {_fmt_float(row.get("x_min", -500.0))}')
    lines.append(f'x_max = {_fmt_float(row.get("x_max", 500.0))}')
    lines.append(f'y_min = {_fmt_float(row.get("y_min", -500.0))}')
    lines.append(f'y_max = {_fmt_float(row.get("y_max", 500.0))}')
    lines.append(f'global_min_face_distance = {_fmt_float(row.get("global_min_face_distance", 320.0))}')
    lines.append("")

    new_text = "\n".join(lines)
    old_text = path.read_text(encoding="utf-8", errors="ignore") if path.exists() else ""
    if old_text != new_text:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(new_text, encoding="utf-8")
        return True
    return False
