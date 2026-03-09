from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _load_json_or_default(path: Path, default):
    if not path.exists():
        return default
    return _load_json(path)


def _to_keyed(rows: list[dict], key_field: str) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for row in rows:
        row = _sanitize_row(row)
        key = str(row[key_field])
        out[key] = row
    return out


def _to_composite_keyed(rows: list[dict], first: str, second: str) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for row in rows:
        row = _sanitize_row(row)
        key = f"{row[first]}:{row[second]}"
        out[key] = row
    return out


def _sanitize_row(row: dict) -> dict:
    clean: dict = {}
    for k, v in row.items():
        key_text = str(k)
        if key_text.startswith("##"):
            continue
        clean[key_text] = v
    return clean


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
    level_exp_rows = _load_json_or_default(generated_dir / "tb_character_level_exp.json", [])
    level_const_rows = _load_json_or_default(generated_dir / "tb_character_level_constants.json", [])
    level_base_rows = _load_json(generated_dir / "tb_level_base.json")
    level_wave_rows = _load_json(generated_dir / "tb_level_wave.json")
    level_batch_rows = _load_json(generated_dir / "tb_level_batch.json")
    level_monster_group_rows = _load_json(generated_dir / "tb_level_monster_group.json")
    level_spawn_point_rows = _load_json(generated_dir / "tb_level_spawn_point.json")

    generated_at = datetime.now(timezone.utc).isoformat()
    clean_profession_rows = [_sanitize_row(r) for r in profession_rows]
    clean_monster_rows = [_sanitize_row(r) for r in monster_rows]
    clean_level_exp_rows = [_sanitize_row(r) for r in level_exp_rows]
    clean_level_const_rows = [_sanitize_row(r) for r in level_const_rows]
    clean_level_base_rows = [_sanitize_row(r) for r in level_base_rows]
    clean_level_wave_rows = [_sanitize_row(r) for r in level_wave_rows]
    clean_level_batch_rows = [_sanitize_row(r) for r in level_batch_rows]
    clean_level_monster_group_rows = [_sanitize_row(r) for r in level_monster_group_rows]
    clean_level_spawn_point_rows = [_sanitize_row(r) for r in level_spawn_point_rows]

    characters_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "professions": _to_keyed(clean_profession_rows, "profession_id"),
        "professions_by_level": _to_composite_keyed(clean_profession_rows, "profession_id", "level"),
        "level_exp_relations": clean_level_exp_rows,
        "level_constants": _to_keyed(clean_level_const_rows, "profession_id"),
    }
    enemies_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "monsters": _to_keyed(clean_monster_rows, "monster_id"),
        "monsters_by_level": _to_composite_keyed(clean_monster_rows, "monster_id", "monster_level"),
    }
    levels_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "levels": _to_keyed(clean_level_base_rows, "level_id"),
        "level_waves": clean_level_wave_rows,
        "level_batches": clean_level_batch_rows,
        "level_monster_groups": clean_level_monster_group_rows,
        "level_spawn_points": clean_level_spawn_point_rows,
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
