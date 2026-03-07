from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _to_keyed(rows: list[dict], key_field: str) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for row in rows:
        key = str(row[key_field])
        out[key] = row
    return out


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    generated_dir = repo_root / "tools" / "luban" / "generated_stats"
    config_dir = repo_root / "resources" / "config"
    characters_output_path = config_dir / "characters_db.json"
    enemies_output_path = config_dir / "enemies_db.json"
    levels_output_path = config_dir / "levels_db.json"
    legacy_output_path = config_dir / "stats_db.json"

    profession_rows = _load_json(generated_dir / "tb_profession_base.json")
    monster_rows = _load_json(generated_dir / "tb_monster_base.json")
    level_base_rows = _load_json(generated_dir / "tb_level_base.json")
    level_wave_rows = _load_json(generated_dir / "tb_level_wave.json")
    level_batch_rows = _load_json(generated_dir / "tb_level_batch.json")
    level_monster_group_rows = _load_json(generated_dir / "tb_level_monster_group.json")
    level_spawn_point_rows = _load_json(generated_dir / "tb_level_spawn_point.json")

    generated_at = datetime.now(timezone.utc).isoformat()
    characters_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "professions": _to_keyed(profession_rows, "profession_id"),
    }
    enemies_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "monsters": _to_keyed(monster_rows, "monster_id"),
    }
    levels_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "levels": _to_keyed(level_base_rows, "level_id"),
        "level_waves": level_wave_rows,
        "level_batches": level_batch_rows,
        "level_monster_groups": level_monster_group_rows,
        "level_spawn_points": level_spawn_point_rows,
    }

    config_dir.mkdir(parents=True, exist_ok=True)
    characters_output_path.write_text(json.dumps(characters_obj, ensure_ascii=False, indent=2), encoding="utf-8")
    enemies_output_path.write_text(json.dumps(enemies_obj, ensure_ascii=False, indent=2), encoding="utf-8")
    levels_output_path.write_text(json.dumps(levels_obj, ensure_ascii=False, indent=2), encoding="utf-8")
    if legacy_output_path.exists():
        legacy_output_path.unlink()

    print(f"[DONE] generated characters db: {characters_output_path.as_posix()}")
    print(f"[DONE] generated enemies db: {enemies_output_path.as_posix()}")
    print(f"[DONE] generated levels db: {levels_output_path.as_posix()}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] failed to merge Luban JSON to split db files")
        print(f"        {exc}")
        raise SystemExit(1)
