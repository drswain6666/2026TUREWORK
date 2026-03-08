from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _json_field(raw: str):
    raw = str(raw or "").strip()
    if not raw:
        return {}
    return json.loads(raw)


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    generated_dir = repo_root / "tools" / "luban" / "generated_skill"
    output_path = repo_root / "resources" / "config" / "skill_db.json"

    base_rows = _load_json(generated_dir / "tb_skill_base.json")
    binding_rows = _load_json(generated_dir / "tb_skill_bindings.json")

    skills: dict[str, dict] = {}
    for row in base_rows:
        skill_id = str(row["skill_id"])
        energy_cost: float = float(row.get("energy_cost", 0.0))
        skills[skill_id] = {
            "skill_id": skill_id,
            "skill_name": str(row.get("skill_name", "")),
            "description": str(row.get("description", "")),
            "is_passive": bool(row.get("is_passive", False)),
            "cooldown": float(row.get("cooldown", 0.0)),
            "energy_cost": energy_cost,
            "tracking_range": float(row.get("tracking_range", 0.0)),
            "ability_range": float(row.get("ability_range", 0.0)),
            "icon_path": str(row.get("icon_path", "")),
            "stats_path": str(row.get("stats_path", "")),
            "ability_scene_path": str(row.get("ability_scene_path", "")),
            "damage_strategy": _json_field(row.get("damage_strategy_json", "")),
            "parameters": _json_field(row.get("parameters_json", "")),
        }

    bindings: list[dict] = []
    for row in binding_rows:
        bindings.append(
            {
                "owner_id": str(row.get("owner_id", "")),
                "owner_scene_path": str(row.get("owner_scene_path", "")),
                "slot_name": str(row.get("slot_name", "")),
                "skill_id": str(row.get("skill_id", "")),
                "skill_scene_path": str(row.get("skill_scene_path", "")),
            }
        )

    output_obj = {
        "schema_version": "1.0.0",
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "skills": skills,
        "bindings": bindings,
    }
    output_path.write_text(json.dumps(output_obj, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[DONE] generated skill db: {output_path.as_posix()}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] failed to merge Luban JSON to skill_db.json")
        print(f"        {exc}")
        raise SystemExit(1)
