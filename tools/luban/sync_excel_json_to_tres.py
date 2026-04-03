from __future__ import annotations

import json
import re
import sys
from pathlib import Path

_luban_dir = Path(__file__).resolve().parent
if str(_luban_dir) not in sys.path:
    sys.path.insert(0, str(_luban_dir))

from sync_buff_effects_to_tres import merge_buff_effects_into_tres_text
from tres_texture_icon_sync import sync_texture_icon_in_tres


BUFF_TYPE_TO_INT = {
    "BUFF": 0,
    "DEBUFF": 1,
    "HIDDEN": 2,
}

STACK_BEHAVIOR_TO_INT = {
    "REFRESH": 0,
    "EXTEND": 1,
    "STACK": 2,
    "INDEPENDENT": 3,
    "DENY": 4,
}


def _parse_tres_buff_id(text: str) -> str | None:
    match = re.search(r'buff_id\s*=\s*&"([^"]+)"', text)
    if not match:
        return None
    return match.group(1)


def _format_float(value: object, default_value: float = 0.0) -> str:
    try:
        return format(float(value), "g")
    except (TypeError, ValueError):
        return format(default_value, "g")


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _remove_line(text: str, key: str) -> str:
    pattern = rf"^\s*{re.escape(key)}\s*=.*(?:\r?\n)?"
    return re.sub(pattern, "", text, flags=re.MULTILINE)


def _escape_gd_string(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"')


def _is_float_text(value: str) -> bool:
    try:
        float(value)
        return True
    except (TypeError, ValueError):
        return False


def _format_color_expr(value: object) -> str:
    text = str(value or "").strip()
    if text == "":
        # Match BuffData.has_custom_float_text_color() sentinel.
        return "Color(-1, -1, -1, -1)"
    if text.startswith("Color(") and text.endswith(")"):
        return text
    if "," in text:
        parts = [p.strip() for p in text.split(",")]
        if len(parts) in (3, 4) and all(_is_float_text(p) for p in parts):
            if len(parts) == 3:
                parts.append("1")
            formatted = ", ".join(format(float(p), "g") for p in parts)
            return f"Color({formatted})"
    return f"Color(\"{_escape_gd_string(text)}\")"


def _format_vector2_expr(x_value: object, y_value: object, default_x: float, default_y: float) -> str:
    x = _format_float(x_value, default_x)
    y = _format_float(y_value, default_y)
    return f"Vector2({x}, {y})"


def _sync_one_tres(tres_path: Path, buff: dict) -> bool:
    original = tres_path.read_text(encoding="utf-8", errors="ignore")
    updated = original

    updated = _replace_line(updated, "buff_name", f"\"{_escape_gd_string(str(buff.get('buff_name', '')))}\"")
    updated = _replace_line(updated, "description", f"\"{_escape_gd_string(str(buff.get('description', '')))}\"")
    updated = _replace_line(updated, "icon_path", f"\"{_escape_gd_string(str(buff.get('icon_path', '')))}\"")
    updated = sync_texture_icon_in_tres(updated, str(buff.get("icon_path", "")))
    updated = _replace_line(updated, "buff_type", str(BUFF_TYPE_TO_INT.get(str(buff.get("buff_type", "BUFF")), 0)))
    updated = _replace_line(updated, "duration", _format_float(buff.get("duration", 0.0)))
    updated = _replace_line(updated, "max_stacks", str(int(buff.get("max_stacks", 1))))
    updated = _replace_line(
        updated,
        "stack_behavior",
        str(STACK_BEHAVIOR_TO_INT.get(str(buff.get("stack_behavior", "REFRESH")), 0)),
    )
    updated = _replace_line(updated, "is_dispellable", "true" if bool(buff.get("is_dispellable", True)) else "false")
    updated = _replace_line(updated, "show_float_text", "true" if bool(buff.get("show_float_text", True)) else "false")
    updated = _replace_line(
        updated,
        "float_text_content",
        f"\"{_escape_gd_string(str(buff.get('float_text_content', '')))}\"",
    )
    updated = _replace_line(
        updated,
        "float_text_animation",
        f"\"{_escape_gd_string(str(buff.get('float_text_animation', '')))}\"",
    )
    updated = _replace_line(
        updated,
        "float_text_color",
        _format_color_expr(buff.get("float_text_color", "")),
    )

    vfx_scene = str(buff.get("vfx_scene", ""))
    updated = _replace_line(updated, "vfx_scene", f"\"{_escape_gd_string(vfx_scene)}\"")
    updated = _replace_line(updated, "vfx_scene_path", f"\"{_escape_gd_string(vfx_scene)}\"")

    vfx_offset = buff.get("vfx_offset", {})
    if isinstance(vfx_offset, dict):
        updated = _replace_line(
            updated,
            "vfx_offset",
            _format_vector2_expr(vfx_offset.get("x", 0.0), vfx_offset.get("y", 0.0), 0.0, 0.0),
        )
        # 清理历史遗留字段，避免误导。
        updated = _remove_line(updated, "vfx_offset_x")
        updated = _remove_line(updated, "vfx_offset_y")

    vfx_scale = buff.get("vfx_scale", {})
    if isinstance(vfx_scale, dict):
        updated = _replace_line(
            updated,
            "vfx_scale",
            _format_vector2_expr(vfx_scale.get("x", 1.0), vfx_scale.get("y", 1.0), 1.0, 1.0),
        )
        # 清理历史遗留字段，避免误导。
        updated = _remove_line(updated, "vfx_scale_x")
        updated = _remove_line(updated, "vfx_scale_y")

    updated = _replace_line(
        updated,
        "sfx_apply",
        f"\"{_escape_gd_string(str(buff.get('sfx_apply', '')))}\"",
    )
    updated = _replace_line(
        updated,
        "sfx_remove",
        f"\"{_escape_gd_string(str(buff.get('sfx_remove', '')))}\"",
    )

    updated, _effects_changed = merge_buff_effects_into_tres_text(updated, buff)

    if updated != original:
        tres_path.write_text(updated, encoding="utf-8")
        return True
    return False


def _build_buff_runtime_catalog_text(buff_entries: list[dict]) -> str:
    lines: list[str] = [
        '[gd_resource type="Resource" script_class="BuffRuntimeCatalog" format=3]',
        "",
        '[ext_resource type="Script" path="res://src/framework/stats/buff_runtime_catalog.gd" id="1_cat"]',
        '[ext_resource type="Script" path="res://src/framework/stats/buff_runtime_entry.gd" id="2_entry"]',
        "",
    ]

    sub_ids: list[str] = []
    for index, row in enumerate(buff_entries):
        sub_id = f"buff_{index}"
        sub_ids.append(sub_id)
        lines.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        lines.append('script = ExtResource("2_entry")')
        lines.append(f'buff_id = &"{_escape_gd_string(str(row.get("buff_id", "")))}"')
        lines.append(f'data_path = "{_escape_gd_string(str(row.get("resource_path", "")))}"')
        lines.append("")

    lines.append("[resource]")
    lines.append('script = ExtResource("1_cat")')
    lines.append("buff_entries = [%s]" % ", ".join(f'SubResource("{sub_id}")' for sub_id in sub_ids))
    lines.append("")
    return "\n".join(lines)


def _collect_buff_catalog_entries(repo_root: Path, tres_root: Path) -> list[dict]:
    entries: list[dict] = []
    for tres_path in sorted(tres_root.rglob("*.tres")):
        text = tres_path.read_text(encoding="utf-8", errors="ignore")
        if 'script_class="BuffData"' not in text:
            continue
        buff_id = _parse_tres_buff_id(text)
        if not buff_id:
            continue
        try:
            resource_path = "res://" + tres_path.resolve().relative_to(repo_root.resolve()).as_posix()
        except ValueError:
            continue
        entries.append({"buff_id": buff_id, "resource_path": resource_path})
    entries.sort(key=lambda row: str(row["buff_id"]))
    return entries


def _sync_buff_runtime_catalog(repo_root: Path, tres_root: Path) -> bool:
    catalog_path = tres_root / "buff_runtime_catalog.tres"
    new_text = _build_buff_runtime_catalog_text(_collect_buff_catalog_entries(repo_root, tres_root))
    old_text = catalog_path.read_text(encoding="utf-8", errors="ignore") if catalog_path.exists() else ""
    if new_text != old_text:
        catalog_path.write_text(new_text, encoding="utf-8")
        return True
    return False


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    db_path = repo_root / "resources" / "luban_json" / "buff_db.json"
    tres_root = repo_root / "resources" / "stats" / "buffs"

    if not db_path.exists():
        raise SystemExit(f"[ERROR] missing buff_db.json: {db_path}")

    db = json.loads(db_path.read_text(encoding="utf-8"))
    buffs: dict = db.get("buffs", {})

    updated_count = 0
    checked_count = 0
    for tres_path in sorted(tres_root.rglob("*.tres")):
        text = tres_path.read_text(encoding="utf-8", errors="ignore")
        if "script_class=\"BuffData\"" not in text:
            continue
        buff_id = _parse_tres_buff_id(text)
        if not buff_id:
            continue
        if buff_id not in buffs:
            continue
        checked_count += 1
        if _sync_one_tres(tres_path, buffs[buff_id]):
            updated_count += 1

    if _sync_buff_runtime_catalog(repo_root, tres_root):
        updated_count += 1

    print(f"[DONE] synced buff .tres from excel/json. checked={checked_count}, updated={updated_count}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
