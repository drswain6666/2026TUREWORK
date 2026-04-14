from __future__ import annotations

import json
import re
import sys
import uuid
from pathlib import Path

_luban_dir = Path(__file__).resolve().parent
if str(_luban_dir) not in sys.path:
    sys.path.insert(0, str(_luban_dir))

from tres_texture_icon_sync import sync_texture_icon_in_tres
from skill_row_params import (
    dump_parameters_json,
    is_passive_skill_type,
    parse_parameters_dict,
    pop_sustained_from_params,
    sustained_from_flat_row,
)


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _remove_line(text: str, key: str) -> str:
    pattern = rf"^\s*{re.escape(key)}\s*=.*$\n?"
    return re.sub(pattern, "", text, flags=re.MULTILINE)


def _replace_level_stats_block(text: str, value: str) -> str:
    pattern = r"^level_stats\s*=\s*\{.*?^\}"
    replacement = f"level_stats = {value}"
    if re.search(pattern, text, flags=re.MULTILINE | re.DOTALL):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE | re.DOTALL)
    return _replace_line(text, "level_stats", value)


def _remove_level_stats_block(text: str) -> str:
    pattern = r"^level_stats\s*=\s*\{.*?^\}\n?"
    if re.search(pattern, text, flags=re.MULTILINE | re.DOTALL):
        return re.sub(pattern, "", text, flags=re.MULTILINE | re.DOTALL)
    return _remove_line(text, "level_stats")


def _escape_gd_string(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"')


def _ensure_gd_resource_uid(text: str) -> str:
    first_line_match = re.search(r"^\[gd_resource[^\n]*\]$", text, flags=re.MULTILINE)
    if not first_line_match:
        return text
    line = first_line_match.group(0)
    if 'uid="' in line:
        return text
    if "format=3" not in line:
        return text
    uid_token = f"u{uuid.uuid4().hex[:12]}"
    updated_line = line[:-1] + f' uid="uid://{uid_token}"]'
    return text[: first_line_match.start()] + updated_line + text[first_line_match.end() :]


def _normalize_skill_type(raw: str) -> str:
    value = str(raw or "").strip()
    if value in {
        "basic_attack",
        "passive_ability",
        "hero_passive_skill",
        "active_skill",
        "passive_skill",
        "sustained_skill",
    }:
        return value
    return "active_skill"


def _normalize_range_authority(raw) -> str:
    if raw is None:
        return "cast"
    if isinstance(raw, (int, float)) and abs(float(raw)) < 1e-9:
        return "cast"
    value = str(raw).strip().lower()
    if value in ("", "0", "0.0"):
        return "cast"
    if value in {"cast", "hitbox"}:
        return value
    return "cast"


def _as_bool(raw, default: bool = False) -> bool:
    if isinstance(raw, bool):
        return raw
    text = str(raw or "").strip().lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    return default


def _derive_level_stats_res_path(base_stats_res_path: str, skill_id: str, level: int) -> str:
    m = re.search(rf"^res://resources/stats/abilities/([^/]+)/{re.escape(skill_id)}\.tres$", base_stats_res_path)
    if m:
        owner = m.group(1)
        return f"res://resources/stats/abilities/levels/{owner}_{skill_id}_lv{level}.tres"
    return f"res://resources/stats/abilities/levels/{skill_id}_lv{level}.tres"


def _resolve_level_stats_res_path(base_stats_res_path: str, skill_id: str, level: int, raw_stats_path: str) -> str:
    stats_path_text = str(raw_stats_path or "").strip()
    if level == 1:
        return _derive_level_stats_res_path(base_stats_res_path, skill_id, 1)
    if stats_path_text.startswith("res://"):
        return stats_path_text
    return _derive_level_stats_res_path(base_stats_res_path, skill_id, level)


def _copy_file_if_missing(repo_root: Path, src_res_path: str, dst_res_path: str) -> bool:
    src_path = repo_root / src_res_path.replace("res://", "")
    dst_path = repo_root / dst_res_path.replace("res://", "")
    if dst_path.exists():
        return True
    if not src_path.exists():
        return False
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    dst_path.write_text(src_path.read_text(encoding="utf-8", errors="ignore"), encoding="utf-8")
    return True


def _fmt_gd_parameters_from_json(pj: dict) -> str:
    lines: list[str] = ["parameters = {"]
    for k in sorted(pj.keys()):
        v = pj[k]
        if isinstance(v, bool):
            lines.append('"%s": %s,' % (k, "true" if v else "false"))
        elif isinstance(v, int) and not isinstance(v, bool):
            lines.append('"%s": %d,' % (k, v))
        elif isinstance(v, float):
            if abs(v - int(v)) < 1e-9:
                lines.append('"%s": %s.0,' % (k, int(v)))
            else:
                lines.append('"%s": %s,' % (k, v))
        else:
            lines.append('"%s": %s,' % (k, v))
    lines.append("}")
    return "\n".join(lines)


def _replace_parameters_assignment_block(text: str, new_block: str) -> str:
    """将首个 parameters = { ... } 整段替换为 new_block（支持多行或 parameters = {}）。
    若不存在 assignment 块：仅对含 script_class=\"AbilityStats\" 的 .tres，在首个 [resource] 行之后插入，
    避免误改其它资源格式。"""
    marker = "parameters = "
    idx = text.find(marker)
    if idx >= 0:
        brace_start = idx + len(marker)
        if brace_start >= len(text) or text[brace_start] != "{":
            return text
        depth = 0
        i = brace_start
        while i < len(text):
            c = text[i]
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    end = i + 1
                    return text[:idx] + new_block + text[end:]
            i += 1
        return text

    if 'script_class="AbilityStats"' not in text:
        return text
    m = re.search(r"\[resource\]\s*\r?\n", text)
    if not m:
        return text
    insert_at = m.end()
    return text[:insert_at] + new_block + "\n" + text[insert_at:]


def _set_line_in_subresource_block(text: str, res_id: str, key: str, value: str) -> str:
    pat = rf'(\[sub_resource type="Resource" id="{re.escape(res_id)}"\]\n)(.*?)(?=\n\[sub_resource type=|\n\[resource\]|\Z)'
    m = re.search(pat, text, flags=re.DOTALL)
    if not m:
        return text
    header, body = m.group(1), m.group(2)
    key_pat = rf"^[\t ]*{re.escape(key)}\s*=.*$"
    new_line = f"{key} = {value}"
    if re.search(key_pat, body, flags=re.MULTILINE):
        new_body = re.sub(key_pat, new_line, body, count=1, flags=re.MULTILINE)
    else:
        stripped = body.lstrip("\n")
        prefix = body[: len(body) - len(stripped)]
        if not stripped:
            new_body = prefix + new_line + "\n"
        else:
            first_nl = stripped.find("\n")
            if first_nl == -1:
                new_body = prefix + stripped + "\n" + new_line + "\n"
            else:
                first_line = stripped[:first_nl]
                rest = stripped[first_nl + 1 :]
                new_body = prefix + first_line + "\n" + new_line + "\n" + rest
    return text[: m.start()] + header + new_body + text[m.end() :]


def _apply_damage_strategy_json_to_tres(text: str, dmg_raw: str) -> str:
    raw = str(dmg_raw or "").strip()
    if not raw or raw == "{}":
        return text
    try:
        dj = json.loads(raw)
    except json.JSONDecodeError:
        return text
    strat_id = str(dj.get("sub_resource_id") or "").strip()
    if strat_id and "damage_type" in dj:
        text = _set_line_in_subresource_block(text, strat_id, "damage_type", str(int(dj["damage_type"])))
    for s in dj.get("scalings", []):
        sid = str(s.get("sub_resource_id") or "").strip()
        if not sid:
            continue
        if "coefficient" in s:
            coef = float(s["coefficient"])
            coef_str = str(int(coef)) if abs(coef - int(coef)) < 1e-9 else str(coef)
            text = _set_line_in_subresource_block(text, sid, "coefficient", coef_str)
        if "source" in s:
            text = _set_line_in_subresource_block(text, sid, "source", str(int(s["source"])))
    return text


def _apply_damage_and_params_from_excel_json(text: str, row: dict) -> str:
    dmg_raw = str(row.get("damage_strategy_json", "") or "").strip()
    text = _apply_damage_strategy_json_to_tres(text, dmg_raw)
    params_raw = str(row.get("parameters_json", "") or "").strip()
    pj: dict = {}
    if params_raw and params_raw != "{}":
        try:
            parsed = json.loads(params_raw)
            if isinstance(parsed, dict):
                pj = parsed
        except json.JSONDecodeError:
            pj = {}
    if pj:
        blk = _fmt_gd_parameters_from_json(pj)
    else:
        blk = "parameters = {}"
    text = _replace_parameters_assignment_block(text, blk)
    return text


def _sync_one_stats_tres(stats_path: Path, row: dict, inspector_growth_mode: bool) -> bool:
    original = stats_path.read_text(encoding="utf-8", errors="ignore")
    if 'script_class="AbilityStats"' not in original:
        return False
    updated = original
    updated = _ensure_gd_resource_uid(updated)
    skill_type = _normalize_skill_type(row.get("skill_type", "active_skill"))
    pj = parse_parameters_dict(row.get("parameters_json", ""))
    pj = dict(pj)
    s1, s2, s3 = pop_sustained_from_params(pj)
    os1, os2, os3 = sustained_from_flat_row(row)
    s1, s2, s3 = max(s1, os1), max(s2, os2), max(s3, os3)
    row_for_params = dict(row)
    row_for_params["parameters_json"] = dump_parameters_json(pj)
    updated = _replace_line(updated, "skill_id", f"&\"{_escape_gd_string(str(row.get('skill_id', '')))}\"")
    updated = _replace_line(updated, "ability_name", f"\"{_escape_gd_string(str(row.get('skill_name', '')))}\"")
    updated = _replace_line(updated, "description", f"\"{_escape_gd_string(str(row.get('description', '')))}\"")
    updated = _replace_line(updated, "skill_type", f"&\"{_escape_gd_string(skill_type)}\"")
    updated = _replace_line(updated, "is_passive", "true" if is_passive_skill_type(skill_type) else "false")
    updated = _replace_line(updated, "cooldown", str(float(row.get("cooldown", 0.0))))
    updated = _replace_line(updated, "windup_duration", str(float(row.get("windup_duration", 0.0))))
    updated = _replace_line(updated, "active_duration", str(float(row.get("active_duration", 0.0))))
    updated = _replace_line(updated, "recovery_duration", str(float(row.get("recovery_duration", 0.0))))
    updated = _replace_line(
        updated,
        "can_move_during_recovery",
        "true" if _as_bool(row.get("can_move_during_recovery", True), True) else "false",
    )
    updated = _replace_line(updated, "energy_cost", str(float(row.get("energy_cost", 0.0))))
    updated = _replace_line(updated, "sustained_energy_drain_per_second", str(float(s1)))
    updated = _replace_line(updated, "sustained_energy_drain_per_basic_attack", str(float(s2)))
    updated = _replace_line(updated, "sustained_stamina_drain_per_second", str(float(s3)))
    updated = _remove_line(updated, "sustained_open_min_energy")
    updated = _replace_line(updated, "tracking_range", str(float(row.get("tracking_range", 0.0))))
    updated = _replace_line(updated, "ability_range", str(float(row.get("ability_range", 0.0))))
    ra = _normalize_range_authority(row.get("range_authority", "cast"))
    updated = _replace_line(updated, "range_authority", f"&\"{_escape_gd_string(ra)}\"")
    updated = _replace_line(updated, "inspector_growth_mode", "true" if inspector_growth_mode else "false")
    updated = sync_texture_icon_in_tres(updated, str(row.get("icon_path", "")))
    updated = _apply_damage_and_params_from_excel_json(updated, row_for_params)
    if not inspector_growth_mode:
        # 等级资源只承载本级数据，不保留成长映射。
        updated = _remove_line(updated, "initial_level")
        updated = _remove_line(updated, "max_level")
        updated = _remove_level_stats_block(updated)
        updated = re.sub(
            r"^\[ext_resource type=\"Resource\"(?: uid=\"[^\"]+\")? path=\"res://[^\n]*\" id=\"lvl_sync_\d+\"\]\n?",
            "",
            updated,
            flags=re.MULTILINE,
        )
    if updated != original:
        stats_path.write_text(updated, encoding="utf-8")
        return True
    return False


def _sync_base_growth_mapping(
    repo_root: Path, base_stats_path: Path, rows_sorted: list[dict]
) -> bool:
    original = base_stats_path.read_text(encoding="utf-8", errors="ignore")
    text = original

    # reset level_stats ext resources managed by this sync
    text = re.sub(
        r"^\[ext_resource type=\"Resource\"(?: uid=\"[^\"]+\")? path=\"res://[^\n]*\" id=\"lvl_sync_\d+\"\]\n?",
        "",
        text,
        flags=re.MULTILINE,
    )
    level_paths: list[str] = []
    base_stats_res_path = "res://" + base_stats_path.resolve().relative_to(repo_root.resolve()).as_posix()
    skill_id = str(rows_sorted[0].get("skill_id", ""))
    for row in rows_sorted:
        level = int(row.get("level", 1))
        stats_path_text = _resolve_level_stats_res_path(
            base_stats_res_path, skill_id, level, str(row.get("stats_path", ""))
        )
        if stats_path_text.startswith("res://"):
            level_paths.append(stats_path_text)
    if level_paths:
        unique_paths = sorted(set(level_paths), key=len, reverse=True)
        for one_path in unique_paths:
            escaped = re.escape(one_path)
            # remove legacy level ext_resource entries so only lvl_sync_* remains
            text = re.sub(
                rf"^\[ext_resource type=\"Resource\"(?: uid=\"[^\"]+\")? path=\"{escaped}\" id=\"[^\"]+\"\]\n?",
                "",
                text,
                flags=re.MULTILINE,
            )

    # find highest ext_resource insertion point
    ext_matches = list(re.finditer(r"^\[ext_resource .*\]$", text, flags=re.MULTILINE))
    insert_pos = ext_matches[-1].end() if ext_matches else 0

    level_stats_parts: list[str] = []
    ext_lines: list[str] = []
    for row in rows_sorted:
        level = int(row.get("level", 1))
        stats_path_text = _resolve_level_stats_res_path(
            base_stats_res_path, skill_id, level, str(row.get("stats_path", ""))
        )
        if not stats_path_text.startswith("res://"):
            continue
        ext_id = f"lvl_sync_{level}"
        ext_lines.append(f'\n[ext_resource type="Resource" path="{stats_path_text}" id="{ext_id}"]')
        level_stats_parts.append(f'{level}: ExtResource("{ext_id}")')

    if ext_lines:
        text = text[:insert_pos] + "".join(ext_lines) + text[insert_pos:]

    initial_level = int(rows_sorted[0].get("level", 1))
    max_level = int(rows_sorted[-1].get("level", initial_level))
    text = _replace_line(text, "initial_level", str(initial_level))
    text = _replace_line(text, "max_level", str(max_level))
    text = _replace_line(text, "inspector_growth_mode", "true")
    map_text = "{%s}" % (", ".join(level_stats_parts)) if level_stats_parts else "{}"
    text = _replace_level_stats_block(text, map_text)

    if text != original:
        base_stats_path.write_text(text, encoding="utf-8")
        return True
    return False


def _build_skill_runtime_catalog_text(
    skill_entries: list[dict],
    bindings_rows: list[dict],
    progression_rows: list[dict],
) -> str:
    initial_skill_points = 1
    skill_points_per_level = 1
    upgrade_cost_constant = 1
    attribute_select_unlock_level = 0
    if progression_rows:
        first = progression_rows[0]
        initial_skill_points = int(first.get("initial_skill_points", initial_skill_points))
        skill_points_per_level = int(first.get("skill_points_per_level", skill_points_per_level))
        upgrade_cost_constant = int(first.get("upgrade_cost_constant", upgrade_cost_constant))
        attribute_select_unlock_level = int(first.get("attribute_select_unlock_level", 0))

    lines: list[str] = [
        '[gd_resource type="Resource" script_class="SkillRuntimeCatalog" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/stats/skill_runtime_catalog.gd" id="1_cat"]',
        '[ext_resource type="Script" path="res://src/framework/stats/skill_slot_binding_entry.gd" id="2_bind"]',
        '[ext_resource type="Script" path="res://src/framework/stats/skill_runtime_entry.gd" id="3_entry"]',
        "",
    ]

    skill_subresource_ids: list[str] = []
    for index, row in enumerate(skill_entries):
        sub_id = f"skill_{index}"
        skill_subresource_ids.append(sub_id)
        lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        lines.append('script = ExtResource("3_entry")')
        lines.append(f'skill_id = &"{_escape_gd_string(str(row.get("skill_id", "")))}"')
        lines.append(f'stats_path = "{_escape_gd_string(str(row.get("stats_path", "")))}"')
        lines.append("")

    binding_subresource_ids: list[str] = []
    for index, row in enumerate(bindings_rows):
        sub_id = f"binding_{index}"
        binding_subresource_ids.append(sub_id)
        lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        lines.append('script = ExtResource("2_bind")')
        lines.append(f'owner_id = "{_escape_gd_string(str(row.get("owner_id", "")))}"')
        lines.append(f'skill_id = "{_escape_gd_string(str(row.get("skill_id", "")))}"')
        lines.append(f'skill_name = "{_escape_gd_string(str(row.get("skill_name", "")))}"')
        lines.append(f"min_learn_level = {int(row.get('min_learn_level', 0))}")
        lines.append(f"default_granted_level = {int(row.get('default_granted_level', 0))}")
        lines.append("")

    skill_entries_rhs = ", ".join(f'SubResource("{sub_id}")' for sub_id in skill_subresource_ids)
    bindings_rhs = ", ".join(f'SubResource("{sub_id}")' for sub_id in binding_subresource_ids)
    lines.append("[resource]")
    lines.append('script = ExtResource("1_cat")')
    lines.append(f"initial_skill_points = {initial_skill_points}")
    lines.append(f"skill_points_per_level = {skill_points_per_level}")
    lines.append(f"upgrade_cost_constant = {upgrade_cost_constant}")
    lines.append(f"attribute_select_unlock_level = {attribute_select_unlock_level}")
    lines.append(f"attribute_pool_db_path = \"res://resources/luban_json/attribute_pool_db.json\"")
    lines.append(f"skill_entries = [{skill_entries_rhs}]")
    lines.append(f"slot_bindings = [{bindings_rhs}]")
    lines.append("")
    return "\n".join(lines)


def _sync_skill_runtime_catalog(
    repo_root: Path,
    rows_by_skill: dict[str, list[dict]],
    bindings_rows: list[dict],
    progression_rows: list[dict],
) -> bool:
    catalog_path = repo_root / "resources" / "stats" / "abilities" / "skill_runtime_catalog.tres"
    skill_entries: list[dict] = []
    for skill_id in sorted(rows_by_skill.keys()):
        rows_sorted = sorted(rows_by_skill[skill_id], key=lambda x: int(x.get("level", 1)))
        base_row = rows_sorted[0]
        stats_path = str(base_row.get("stats_path", "")).strip()
        if not stats_path.startswith("res://"):
            continue
        skill_entries.append({"skill_id": skill_id, "stats_path": stats_path})

    bindings_sorted = sorted(
        bindings_rows,
        key=lambda row: (
            str(row.get("owner_id", "")),
            str(row.get("skill_id", "")),
        ),
    )
    new_text = _build_skill_runtime_catalog_text(skill_entries, bindings_sorted, progression_rows)
    old_text = catalog_path.read_text(encoding="utf-8", errors="ignore") if catalog_path.exists() else ""
    if new_text != old_text:
        catalog_path.write_text(new_text, encoding="utf-8")
        return True
    return False


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    generated_base_path = repo_root / "tools" / "luban" / "generated_skill" / "tb_skill_base.json"
    generated_bindings_path = repo_root / "tools" / "luban" / "generated_skill" / "tb_skill_bindings.json"
    generated_progression_path = (
        repo_root / "tools" / "luban" / "generated_skill" / "tb_skill_progression_constants.json"
    )
    if not generated_base_path.exists():
        print(f"[ERROR] missing generated skill base: {generated_base_path.as_posix()}")
        return 1

    base_rows = json.loads(generated_base_path.read_text(encoding="utf-8"))
    bindings_rows = []
    if generated_bindings_path.exists():
        bindings_rows = json.loads(generated_bindings_path.read_text(encoding="utf-8"))
    progression_rows = []
    if generated_progression_path.exists():
        progression_rows = json.loads(generated_progression_path.read_text(encoding="utf-8"))
    rows_by_skill: dict[str, list[dict]] = {}
    for row in base_rows:
        skill_id = str(row.get("skill_id", "")).strip()
        if skill_id == "":
            continue
        rows_by_skill.setdefault(skill_id, []).append(row)

    checked = 0
    updated = 0
    growth_updated = 0
    catalog_updated = 0
    for skill_id, rows in rows_by_skill.items():
        rows_sorted = sorted(rows, key=lambda x: int(x.get("level", 1)))
        base_row = rows_sorted[0]
        base_stats_path_text = str(base_row.get("stats_path", "")).strip()
        if not base_stats_path_text.startswith("res://"):
            continue
        base_stats_path = repo_root / base_stats_path_text.replace("res://", "")
        if not base_stats_path.exists():
            continue
        lv1_res_path = _derive_level_stats_res_path(base_stats_path_text, skill_id, 1)
        _copy_file_if_missing(repo_root, base_stats_path_text, lv1_res_path)
        for row in rows_sorted:
            row_level = int(row.get("level", 1))
            target_stats_res_path = _resolve_level_stats_res_path(
                base_stats_path_text, skill_id, row_level, str(row.get("stats_path", ""))
            )
            if row_level == 1:
                _copy_file_if_missing(repo_root, base_stats_path_text, target_stats_res_path)
            else:
                # 非1级缺文件时，优先从lv1复制，确保“Excel 新增等级”可自动落地为新 .tres。
                if not _copy_file_if_missing(repo_root, lv1_res_path, target_stats_res_path):
                    _copy_file_if_missing(repo_root, base_stats_path_text, target_stats_res_path)
            if not target_stats_res_path.startswith("res://"):
                continue
            stats_path = repo_root / target_stats_res_path.replace("res://", "")
            if not stats_path.exists():
                continue
            checked += 1
            if _sync_one_stats_tres(stats_path, row, False):
                updated += 1

        if _sync_base_growth_mapping(repo_root, base_stats_path, rows_sorted):
            growth_updated += 1

        # 成长型主 .tres：与第 1 行表数据对齐（含 skill_type / 冷却 / 持续技能字段等），并保留 level_stats 映射。
        base_original = base_stats_path.read_text(encoding="utf-8", errors="ignore")
        if 'script_class="AbilityStats"' in base_original:
            if _sync_one_stats_tres(base_stats_path, base_row, True):
                updated += 1

    if _sync_skill_runtime_catalog(repo_root, rows_by_skill, bindings_rows, progression_rows):
        catalog_updated = 1

    print(
        "[DONE] synced skill stats .tres from excel/json. "
        f"checked={checked}, stats_updated={updated}, growth_updated={growth_updated}, catalog_updated={catalog_updated}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
