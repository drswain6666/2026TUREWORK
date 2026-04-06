## 将 LevelConfig 管线 v2（条件波次 + 怪物池 + 组）从 .tres 回写到 tables/levels/*.xlsx
from __future__ import annotations

import os
import re
import tempfile
from pathlib import Path

from openpyxl import load_workbook
from openpyxl.workbook import Workbook

## 与 level_performance_defaults.xlsx / LevelPerformanceDefaultsRow 一致；回写时写入该表而非 level_base
PERFORMANCE_SYNC_KEYS: tuple[str, ...] = (
    "max_alive_enemies",
    "max_active_enemies",
    "inactive_enemy_interval",
    "enemy_near_radius",
    "enemy_medium_radius",
    "enemy_near_interval",
    "enemy_medium_interval",
    "enemy_far_interval",
    "enemy_crowd_collision_radius",
    "enemy_visual_range_margin",
    "enemy_full_detail_radius",
    "enemy_max_full_detail_visible",
    "enemy_max_medium_detail_visible",
    "enemy_max_collision_visible",
    "enemy_visual_medium_interval",
    "enemy_visual_crowd_interval",
    "freeze_inactive_enemy_motion",
    "disable_inactive_enemy_sensor",
)


def _pick(text: str, pattern: str, default: str = "") -> str:
    m = re.search(pattern, text, re.MULTILINE)
    return m.group(1) if m else default


def _safe_float(value: str, default: float = 0.0) -> float:
    try:
        v = float(value)
        if v != v:
            return default
        return v
    except Exception:
        return default


def _safe_int(value: object, default: int = 0) -> int:
    try:
        return int(float(value))
    except Exception:
        return default


def _safe_bool(value: str, default: bool = False) -> bool:
    text = str(value).strip().lower()
    if text == "":
        return default
    if text in ("1", "true", "yes", "y", "on"):
        return True
    if text in ("0", "false", "no", "n", "off"):
        return False
    return default


def _header_map(ws) -> dict[str, int]:
    return {
        str(ws.cell(row=1, column=col).value): col
        for col in range(2, ws.max_column + 1)
        if ws.cell(row=1, column=col).value
    }


def _atomic_workbook_save(wb: Workbook, path: Path) -> None:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(suffix=".xlsx.tmp", dir=str(path.parent))
    os.close(fd)
    tmp_path = Path(tmp_name)
    try:
        wb.save(tmp_path)
        os.replace(tmp_path, path)
    except BaseException:
        if tmp_path.exists():
            try:
                tmp_path.unlink()
            except OSError:
                pass
        raise


def _split_subresource_blocks(text: str) -> dict[str, str]:
    lines = text.splitlines()
    blocks: dict[str, str] = {}
    i = 0
    while i < len(lines):
        line = lines[i]
        m = re.match(r'^\[sub_resource type="Resource" id="([^"]+)"\]\s*$', line)
        if not m:
            i += 1
            continue
        sid = m.group(1)
        i += 1
        start = i
        while i < len(lines) and not lines[i].startswith("["):
            i += 1
        blocks[sid] = "\n".join(lines[start:i])
    return blocks


def _parse_resource_section(text: str) -> dict[str, object]:
    m = re.search(r"\[resource\]\s*\n(.*)\Z", text, re.DOTALL)
    if not m:
        return {}
    block = m.group(1)
    return {
        "level_name": _pick(block, r'level_name\s*=\s*"([^"]*)"', ""),
        "spawn_interval_seconds": _safe_float(_pick(block, r"spawn_interval_seconds\s*=\s*([-\d.eE+]+)", "5"), 5.0),
        "auto_complete_after_seconds": _safe_float(
            _pick(block, r"auto_complete_after_seconds\s*=\s*([-\d.eE+]+)", "0"), 0.0
        ),
        "global_screen_hard_limit": _safe_int(_pick(block, r"global_screen_hard_limit\s*=\s*([-\d.]+)", "80"), 80),
        "global_spawn_warning_seconds": _safe_float(
            _pick(block, r"global_spawn_warning_seconds\s*=\s*([-\d.]+)", "1.5"), 1.5
        ),
        "global_min_face_distance": _safe_float(_pick(block, r"global_min_face_distance\s*=\s*([-\d.]+)", "320"), 320.0),
        "global_min_monster_spacing": _safe_float(
            _pick(block, r"global_min_monster_spacing\s*=\s*([-\d.]+)", "48"), 48.0
        ),
        "global_safe_zone_radius": _safe_float(_pick(block, r"global_safe_zone_radius\s*=\s*([-\d.]+)", "110"), 110.0),
        "global_face_adjust_range": _safe_float(_pick(block, r"global_face_adjust_range\s*=\s*([-\d.]+)", "160"), 160.0),
        "global_spawn_timeout_seconds": _safe_float(
            _pick(block, r"global_spawn_timeout_seconds\s*=\s*([-\d.]+)", "0.08"), 0.08
        ),
        "x_min": _safe_float(_pick(block, r"x_min\s*=\s*([-\d.]+)", "-500"), -500.0),
        "x_max": _safe_float(_pick(block, r"x_max\s*=\s*([-\d.]+)", "500"), 500.0),
        "y_min": _safe_float(_pick(block, r"y_min\s*=\s*([-\d.]+)", "-500"), -500.0),
        "y_max": _safe_float(_pick(block, r"y_max\s*=\s*([-\d.]+)", "500"), 500.0),
        "max_alive_enemies": _safe_int(_pick(block, r"max_alive_enemies\s*=\s*([-\d.]+)", "100"), 100),
        "max_active_enemies": _safe_int(_pick(block, r"max_active_enemies\s*=\s*([-\d.]+)", "60"), 60),
        "inactive_enemy_interval": _safe_int(_pick(block, r"inactive_enemy_interval\s*=\s*([-\d.]+)", "24"), 24),
        "enemy_near_radius": _safe_float(_pick(block, r"enemy_near_radius\s*=\s*([-\d.eE+]+)", "500"), 500.0),
        "enemy_medium_radius": _safe_float(
            _pick(block, r"enemy_medium_radius\s*=\s*([-\d.eE+]+)", "1200"),
            1200.0,
        ),
        "enemy_near_interval": _safe_int(_pick(block, r"enemy_near_interval\s*=\s*([-\d.]+)", "1"), 1),
        "enemy_medium_interval": _safe_int(_pick(block, r"enemy_medium_interval\s*=\s*([-\d.]+)", "4"), 4),
        "enemy_far_interval": _safe_int(_pick(block, r"enemy_far_interval\s*=\s*([-\d.]+)", "16"), 16),
        "enemy_crowd_collision_radius": _safe_float(
            _pick(block, r"enemy_crowd_collision_radius\s*=\s*([-\d.eE+]+)", "260"),
            260.0,
        ),
        "enemy_visual_range_margin": _safe_float(
            _pick(block, r"enemy_visual_range_margin\s*=\s*([-\d.eE+]+)", "320"),
            96.0,
        ),
        "enemy_full_detail_radius": _safe_float(
            _pick(block, r"enemy_full_detail_radius\s*=\s*([-\d.eE+]+)", "200"),
            200.0,
        ),
        "enemy_max_full_detail_visible": _safe_int(
            _pick(block, r"enemy_max_full_detail_visible\s*=\s*([-\d.]+)", "12"),
            12,
        ),
        "enemy_max_medium_detail_visible": _safe_int(
            _pick(block, r"enemy_max_medium_detail_visible\s*=\s*([-\d.]+)", "24"),
            24,
        ),
        "enemy_max_collision_visible": _safe_int(
            _pick(block, r"enemy_max_collision_visible\s*=\s*([-\d.]+)", "8"),
            8,
        ),
        "enemy_visual_medium_interval": _safe_int(
            _pick(block, r"enemy_visual_medium_interval\s*=\s*([-\d.]+)", "2"),
            2,
        ),
        "enemy_visual_crowd_interval": _safe_int(
            _pick(block, r"enemy_visual_crowd_interval\s*=\s*([-\d.]+)", "6"),
            6,
        ),
        "freeze_inactive_enemy_motion": _safe_bool(
            _pick(block, r"freeze_inactive_enemy_motion\s*=\s*(true|false)", "true"),
            True,
        ),
        "disable_inactive_enemy_sensor": _safe_bool(
            _pick(block, r"disable_inactive_enemy_sensor\s*=\s*(true|false)", "true"),
            True,
        ),
    }


def _parse_subresource_refs_array(line: str) -> list[str]:
    ## Godot 4 常见：entries = Array[Resource]([SubResource("Mg1_1"), ...])
    ## 若只取首个 [...]，会误匹配 Array[Resource] 且 inner 中无 SubResource，导致 groups 为空、回写删光组表。
    return re.findall(r'SubResource\("([^"]+)"\)', line)


def is_level_config_pipeline_v2(text: str) -> bool:
    if "progress_min" not in text:
        return False
    if 'pool = SubResource("Pool' not in text:
        return False
    return "wave_condition_config.gd" in text


def parse_level_pipeline_v2_tres(text: str) -> dict | None:
    if not is_level_config_pipeline_v2(text):
        return None
    blocks = _split_subresource_blocks(text)
    resource = _parse_resource_section(text)

    mg: dict[tuple[int, int], dict] = {}
    for sid, body in blocks.items():
        m = re.match(r"^Mg(\d+)_(\d+)$", sid)
        if not m:
            continue
        gid = int(m.group(1))
        eid = int(m.group(2))
        mid = _safe_int(_pick(body, r"monster_type_id\s*=\s*(\d+)", "0"), 0)
        if mid <= 0:
            mid = _safe_int(_pick(body, r"monster_id\s*=\s*(\d+)", "0"), 0)
        mg[(gid, eid)] = {
            "group_id": gid,
            "entry_id": eid,
            "monster_id": mid,
            "monster_level": _safe_int(_pick(body, r"monster_level\s*=\s*(\d+)", "1"), 1),
            "spawn_count": _safe_int(_pick(body, r"spawn_count\s*=\s*(\d+)", "1"), 1),
        }

    groups: dict[int, list[dict]] = {}
    for sid, body in blocks.items():
        m = re.match(r"^Grp(\d+)$", sid)
        if not m:
            continue
        gid = int(m.group(1))
        g_id_line = _pick(body, r"group_id\s*=\s*(\d+)", str(gid))
        gid = _safe_int(g_id_line, gid)
        eline = ""
        for ln in body.splitlines():
            if ln.strip().startswith("entries ="):
                eline = ln
                break
        refs = _parse_subresource_refs_array(eline)
        rows: list[dict] = []
        for ref in refs:
            mm = re.match(r"^Mg(\d+)_(\d+)$", ref)
            if not mm:
                continue
            key = (int(mm.group(1)), int(mm.group(2)))
            if key in mg:
                rows.append(mg[key])
        groups[gid] = rows

    pool_entries: dict[int, list[dict]] = {}
    for sid, body in blocks.items():
        m = re.match(r"^Pe(\d+)_(\d+)$", sid)
        if not m:
            continue
        pid = int(m.group(1))
        eid = int(m.group(2))
        w = _safe_int(_pick(body, r"weight\s*=\s*(\d+)", "1"), 1)
        gref = _pick(body, r'monster_group = SubResource\("([^"]+)"\)', "")
        gnum = 0
        if gref.startswith("Grp"):
            gnum = _safe_int(gref[3:], 0)
        elif gref:
            m2 = re.search(r"(\d+)", gref)
            gnum = _safe_int(m2.group(1), 0) if m2 else 0
        pool_entries.setdefault(pid, []).append(
            {"pool_id": pid, "entry_id": eid, "weight": w, "group_id": gnum}
        )
    for pid in pool_entries:
        pool_entries[pid].sort(key=lambda r: int(r["entry_id"]))

    waves: list[dict] = []
    for sid, body in blocks.items():
        if not sid.startswith("Wave") or not sid[4:].isdigit():
            continue
        if "progress_min" not in body:
            continue
        wid = _safe_int(_pick(body, r"wave_id\s*=\s*(\d+)", sid[4:]), 0)
        pref = _pick(body, r'pool = SubResource\("Pool(\d+)"\)', "0")
        pool_id = _safe_int(pref, 0)
        waves.append(
            {
                "wave_id": wid,
                "priority": _safe_int(_pick(body, r"priority\s*=\s*(\d+)", "0"), 0),
                "progress_min": _safe_float(_pick(body, r"progress_min\s*=\s*([-\d.eE+]+)", "0"), 0.0),
                "progress_max": _safe_float(_pick(body, r"progress_max\s*=\s*([-\d.eE+]+)", "0"), 0.0),
                "corruption_min": _safe_float(_pick(body, r"corruption_min\s*=\s*([-\d.eE+]+)", "0"), 0.0),
                "corruption_max": _safe_float(_pick(body, r"corruption_max\s*=\s*([-\d.eE+]+)", "0"), 0.0),
                "pool_id": pool_id,
                "draw_count": _safe_int(_pick(body, r"draw_count\s*=\s*(\d+)", "1"), 1),
            }
        )
    waves.sort(key=lambda w: w["wave_id"])

    spawn_points: list[dict] = []
    for sid, body in blocks.items():
        if not sid.startswith("Spawn_"):
            continue
        if "point_id" not in body:
            continue
        pid = _pick(body, r'point_id\s*=\s*"([^"]*)"', "")
        pos_m = re.search(r"position\s*=\s*Vector2\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)", body)
        if not pos_m:
            continue
        spawn_points.append(
            {
                "point_id": pid,
                "x": _safe_float(pos_m.group(1), 0.0),
                "y": _safe_float(pos_m.group(2), 0.0),
            }
        )
    spawn_points.sort(key=lambda s: s["point_id"])

    group_ids_used: set[int] = set()
    for lst in pool_entries.values():
        for r in lst:
            if int(r.get("group_id", 0)) > 0:
                group_ids_used.add(int(r["group_id"]))

    return {
        "resource": resource,
        "waves": waves,
        "pool_entries": pool_entries,
        "groups": groups,
        "spawn_points": spawn_points,
        "group_ids_used": group_ids_used,
        "pool_ids_used": set(pool_entries.keys()),
    }


def _pool_ids_referenced_by_other_levels(
    ws_wave,
    cols: dict[str, int],
    skip_level_id: int,
) -> set[int]:
    protected: set[int] = set()
    if "level_id" not in cols or "pool_id" not in cols:
        return protected
    for row in range(5, ws_wave.max_row + 1):
        lid = _safe_int(ws_wave.cell(row=row, column=cols["level_id"]).value, 0)
        pid = _safe_int(ws_wave.cell(row=row, column=cols["pool_id"]).value, 0)
        if lid > 0 and lid != skip_level_id and pid > 0:
            protected.add(pid)
    return protected


def _delete_rows_where(ws, cols: dict[str, int], col_name: str, value: int) -> None:
    c = cols.get(col_name, 0)
    if c <= 0:
        return
    to_del: list[int] = []
    for row in range(5, ws.max_row + 1):
        if _safe_int(ws.cell(row=row, column=c).value, 0) == value:
            to_del.append(row)
    for row in reversed(to_del):
        ws.delete_rows(row, 1)


def _append_row(ws, cols: dict[str, int], data: dict[str, object]) -> None:
    row = ws.max_row + 1
    ws.cell(row=row, column=2, value=None)
    for k, v in data.items():
        if k in cols:
            ws.cell(row=row, column=cols[k], value=v)


def _collect_group_ids_for_pools(ws_pool, pool_cols: dict[str, int], pool_ids: set[int]) -> set[int]:
    out: set[int] = set()
    if "pool_id" not in pool_cols or "group_id" not in pool_cols:
        return out
    pc = pool_cols["pool_id"]
    gc = pool_cols["group_id"]
    for row in range(5, ws_pool.max_row + 1):
        pid = _safe_int(ws_pool.cell(row=row, column=pc).value, 0)
        if pid in pool_ids:
            gid = _safe_int(ws_pool.cell(row=row, column=gc).value, 0)
            if gid > 0:
                out.add(gid)
    return out


def sync_level_pipeline_v2_from_tres(repo_root: Path) -> int:
    levels_dir = repo_root / "tables" / "levels"
    level_base_path = levels_dir / "level_base.xlsx"
    wave_path = levels_dir / "level_wave.xlsx"
    pool_path = levels_dir / "level_monster_pool_entry.xlsx"
    group_path = levels_dir / "level_monster_group.xlsx"
    spawn_path = levels_dir / "level_spawn_point.xlsx"

    if not level_base_path.exists():
        return 0

    wb_base = load_workbook(level_base_path)
    ws_base = wb_base.active
    base_cols = _header_map(ws_base)
    if "level_id" not in base_cols or "level_config_path" not in base_cols:
        wb_base.close()
        return 0

    level_jobs: list[tuple[int, Path]] = []
    for row in range(5, ws_base.max_row + 1):
        lid = _safe_int(ws_base.cell(row=row, column=base_cols["level_id"]).value, 0)
        cfg_raw = ws_base.cell(row=row, column=base_cols["level_config_path"]).value
        if lid <= 0 or not cfg_raw:
            continue
        cfg_text = str(cfg_raw).strip()
        if not cfg_text.startswith("res://"):
            continue
        cfg_path = Path(cfg_text.replace("res://", str(repo_root) + "/"))
        if cfg_path.is_file():
            level_jobs.append((lid, cfg_path))

    if not level_jobs:
        wb_base.close()
        return 0

    base_keys = [
        "level_name",
        "spawn_interval_seconds",
        "auto_complete_after_seconds",
        "global_screen_hard_limit",
        "global_spawn_warning_seconds",
        "global_min_face_distance",
        "global_min_monster_spacing",
        "global_safe_zone_radius",
        "global_face_adjust_range",
        "global_spawn_timeout_seconds",
        "x_min",
        "x_max",
        "y_min",
        "y_max",
    ]
    touch_count = 0
    base_dirty = False
    perf_master: dict[str, object] | None = None

    for level_id, cfg_path in level_jobs:
        text = cfg_path.read_text(encoding="utf-8", errors="ignore")
        parsed = parse_level_pipeline_v2_tres(text)
        if parsed is None:
            continue

        row_found = 0
        for row in range(5, ws_base.max_row + 1):
            if _safe_int(ws_base.cell(row=row, column=base_cols["level_id"]).value, 0) == level_id:
                row_found = row
                break
        if row_found <= 0:
            continue

        res = parsed["resource"]
        perf_slice = {k: res[k] for k in PERFORMANCE_SYNC_KEYS if k in res}
        if perf_master is None:
            perf_master = perf_slice
        else:
            for pk, pv in perf_slice.items():
                if pk in perf_master and perf_master[pk] != pv:
                    print(
                        f"[WARN] level {level_id} performance field {pk}={pv!r} differs from first level "
                        f"({perf_master[pk]!r}); Excel 将保留首个关卡的性能参数"
                    )

        for key in base_keys:
            if key not in base_cols or key not in res:
                continue
            nv = res[key]
            cell = ws_base.cell(row=row_found, column=base_cols[key])
            if cell.value != nv:
                cell.value = nv
                base_dirty = True

        wb_wave = load_workbook(wave_path)
        ws_wave = wb_wave.active
        wave_cols = _header_map(ws_wave)
        protected_pools = _pool_ids_referenced_by_other_levels(ws_wave, wave_cols, level_id)

        old_pool_ids: set[int] = set()
        if "level_id" in wave_cols and "pool_id" in wave_cols:
            for row in range(5, ws_wave.max_row + 1):
                if _safe_int(ws_wave.cell(row=row, column=wave_cols["level_id"]).value, 0) == level_id:
                    op = _safe_int(ws_wave.cell(row=row, column=wave_cols["pool_id"]).value, 0)
                    if op > 0:
                        old_pool_ids.add(op)

        wb_pool_pre = load_workbook(pool_path)
        ws_pool_pre = wb_pool_pre.active
        pool_cols_pre = _header_map(ws_pool_pre)
        pools_to_touch = (old_pool_ids | parsed["pool_ids_used"]) - protected_pools
        old_group_ids = _collect_group_ids_for_pools(
            ws_pool_pre, pool_cols_pre, old_pool_ids - protected_pools
        )
        ## 受保护池在 Excel 中不随本关 .tres 重写；其 group_id 不得从 level_monster_group 删除，
        ## 否则 pool_entry 仍引用已删组，validate_stats_tables 会报 group_id 不存在。
        parsed_nonprotected_group_ids: set[int] = set()
        for pid, lst in parsed["pool_entries"].items():
            if pid in protected_pools:
                continue
            for r in lst:
                g = int(r.get("group_id", 0))
                if g > 0:
                    parsed_nonprotected_group_ids.add(g)
        wb_pool_pre.close()

        overlap = protected_pools & (old_pool_ids | parsed["pool_ids_used"])
        if overlap:
            print(
                f"[WARN] level {level_id}: pool_id(s) {sorted(overlap)} referenced by other levels — "
                "skip rewriting pool_entry / monster_group rows for those pools; only level_wave + level_base updated."
            )

        _delete_rows_where(ws_wave, wave_cols, "level_id", level_id)
        for w in parsed["waves"]:
            _append_row(
                ws_wave,
                wave_cols,
                {
                    "level_id": level_id,
                    "wave_id": w["wave_id"],
                    "priority": w["priority"],
                    "progress_min": w["progress_min"],
                    "progress_max": w["progress_max"],
                    "corruption_min": w["corruption_min"],
                    "corruption_max": w["corruption_max"],
                    "pool_id": w["pool_id"],
                    "draw_count": w["draw_count"],
                },
            )
        _atomic_workbook_save(wb_wave, wave_path)
        wb_wave.close()
        touch_count += 1

        wb_pool = load_workbook(pool_path)
        ws_pool = wb_pool.active
        pool_cols = _header_map(ws_pool)
        for pid in sorted(pools_to_touch):
            if pid in protected_pools:
                continue
            _delete_rows_where(ws_pool, pool_cols, "pool_id", pid)
        for pid in sorted(parsed["pool_ids_used"]):
            if pid in protected_pools:
                continue
            for r in parsed["pool_entries"].get(pid, []):
                _append_row(ws_pool, pool_cols, r)
        _atomic_workbook_save(wb_pool, pool_path)
        wb_pool.close()
        touch_count += 1

        groups_to_clear = set(old_group_ids) | parsed_nonprotected_group_ids
        wb_group = load_workbook(group_path)
        ws_group = wb_group.active
        group_cols = _header_map(ws_group)
        for gid in sorted(groups_to_clear):
            _delete_rows_where(ws_group, group_cols, "group_id", gid)
        for gid in sorted(parsed["groups"].keys()):
            if gid not in parsed_nonprotected_group_ids:
                continue
            for grow in parsed["groups"][gid]:
                _append_row(ws_group, group_cols, grow)
        _atomic_workbook_save(wb_group, group_path)
        wb_group.close()
        touch_count += 1

        if spawn_path.exists() and parsed["spawn_points"]:
            wb_sp = load_workbook(spawn_path)
            ws_sp = wb_sp.active
            sp_cols = _header_map(ws_sp)
            if "level_id" in sp_cols:
                _delete_rows_where(ws_sp, sp_cols, "level_id", level_id)
                for sp in parsed["spawn_points"]:
                    _append_row(
                        ws_sp,
                        sp_cols,
                        {"level_id": level_id, "point_id": sp["point_id"], "x": sp["x"], "y": sp["y"]},
                    )
                try:
                    _atomic_workbook_save(wb_sp, spawn_path)
                except OSError as exc:
                    print(f"[WARN] level_spawn_point.xlsx save failed ({exc}); wave/pool/group 已保存，请关闭占用该文件的程序后重试回写")
                else:
                    touch_count += 1
            wb_sp.close()

    perf_path = levels_dir / "level_performance_defaults.xlsx"
    if perf_master is not None and perf_path.is_file():
        wb_perf = load_workbook(perf_path)
        ws_perf = wb_perf.active
        pcols = _header_map(ws_perf)
        prow = 5
        perf_row_dirty = False
        if "config_key" in pcols:
            cell_ck = ws_perf.cell(row=prow, column=pcols["config_key"])
            if cell_ck.value is None or str(cell_ck.value).strip() == "":
                cell_ck.value = "default"
                perf_row_dirty = True
        for key in PERFORMANCE_SYNC_KEYS:
            if key not in pcols or key not in perf_master:
                continue
            c = ws_perf.cell(row=prow, column=pcols[key])
            if c.value != perf_master[key]:
                c.value = perf_master[key]
                perf_row_dirty = True
        if perf_row_dirty:
            _atomic_workbook_save(wb_perf, perf_path)
            touch_count += 1
        wb_perf.close()
    elif perf_master is not None:
        print("[WARN] level_performance_defaults.xlsx 不存在，已跳过将性能参数写回 Excel")

    if base_dirty:
        _atomic_workbook_save(wb_base, level_base_path)
        touch_count += 1
    wb_base.close()
    return touch_count


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    n = sync_level_pipeline_v2_from_tres(repo_root)
    print(f"[DONE] level pipeline v2 .tres -> excel touches={n}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
