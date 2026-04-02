from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path


BUFF_TYPE_MAP = {
    0: "BUFF",
    1: "DEBUFF",
    2: "HIDDEN",
}

STACK_BEHAVIOR_MAP = {
    0: "REFRESH",
    1: "EXTEND",
    2: "STACK",
    3: "INDEPENDENT",
    4: "DENY",
}


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _convert_param_value(param_type: str, raw_value: str):
    if param_type == "json":
        return json.loads(raw_value)
    return raw_value


def _normalize_float_text_color(raw) -> str:
    """与 BuffData 哨兵一致：空串表示使用主题默认色。"""
    text = str(raw).strip()
    if text in ("", "0", "0.0", "Color(-1, -1, -1, -1)"):
        return ""
    return text


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    generated_dir = repo_root / "tools" / "luban" / "generated"
    output_path = repo_root / "resources" / "luban_json" / "buff_db.json"

    base_rows = _load_json(generated_dir / "tb_buff_base.json")
    effect_rows = _load_json(generated_dir / "tb_buff_effects.json")

    effects_by_buff: dict[str, list[dict]] = {}
    for row in effect_rows:
        effects_by_buff.setdefault(str(row["buff_id"]), []).append(row)

    buffs: dict[str, dict] = {}
    for base in base_rows:
        buff_id = base["buff_id"]

        merged_effects: dict[tuple[int, str], dict] = {}
        for row in sorted(effects_by_buff.get(buff_id, []), key=lambda it: int(it["effect_order"])):
            effect_order = int(row["effect_order"])
            effect_type = str(row["effect_type"])
            effect_key = (effect_order, effect_type)
            if effect_key not in merged_effects:
                merged_effects[effect_key] = {
                    "effect_order": effect_order,
                    "effect_type": effect_type,
                    "enabled": bool(row["enabled"]),
                    "params": {},
                }

            param_key = str(row.get("param_key", "") or "").strip()
            param_type = str(row.get("param_type", "") or "").strip()
            param_value_raw = str(row.get("param_value", "") or "")
            if param_key and param_type:
                if param_key in merged_effects[effect_key]["params"]:
                    raise ValueError(
                        "duplicate param_key in buff_effects.xlsx: "
                        f"buff_id={buff_id}, effect_order={effect_order}, "
                        f"effect_type={effect_type}, param_key={param_key}"
                    )
                merged_effects[effect_key]["params"][param_key] = {
                    "type": param_type,
                    "value": _convert_param_value(param_type, param_value_raw),
                }

        effects: list[dict] = list(merged_effects.values())

        buffs[buff_id] = {
            "buff_id": buff_id,
            "buff_name": str(base["buff_name"]),
            "description": str(base["description"]),
            "icon_path": str(base.get("icon_path", "")),
            "buff_type": BUFF_TYPE_MAP[int(base["buff_type"])],
            "duration": float(base["duration"]),
            "max_stacks": int(base["max_stacks"]),
            "stack_behavior": STACK_BEHAVIOR_MAP[int(base["stack_behavior"])],
            "is_dispellable": bool(base["is_dispellable"]),
            "show_float_text": bool(base["show_float_text"]),
            "float_text_content": str(base["float_text_content"]),
            "float_text_animation": str(base["float_text_animation"]),
            "float_text_color": _normalize_float_text_color(base.get("float_text_color", "")),
            "vfx_scene": str(base["vfx_scene"]),
            "vfx_scene_path": str(base.get("vfx_scene", "")),
            "vfx_offset": {
                "x": float(base["vfx_offset_x"]),
                "y": float(base["vfx_offset_y"]),
            },
            "vfx_scale": {
                "x": float(base["vfx_scale_x"]),
                "y": float(base["vfx_scale_y"]),
            },
            "sfx_apply": str(base["sfx_apply"]),
            "sfx_remove": str(base["sfx_remove"]),
            "effects": effects,
        }

    output_obj = {
        "schema_version": "1.0.0",
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "buffs": buffs,
    }
    output_path.write_text(json.dumps(output_obj, ensure_ascii=False, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] failed to merge Luban JSON to buff_db.json")
        print(f"        {exc}")
        raise SystemExit(1)
