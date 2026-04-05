## 对账：合并后的 characters_db / enemies_db 与 resources/stats/**/\d+.tres 中各 LevelEntry 的 speed、max_health 一致。
## 防止「子资源有行但数值与 JSON 不一致」静默进库。

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

_TOOLS_LUBAN_DIR = Path(__file__).resolve().parent
if str(_TOOLS_LUBAN_DIR) not in sys.path:
    sys.path.insert(0, str(_TOOLS_LUBAN_DIR))

from stats_level_entry_contract import iter_level_entry_blocks, parse_block_float, parse_block_int

_STAT_TRES_NAME_RE = re.compile(r"^\d+\.tres$")
_FLOAT_EPS = 1e-4


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _fclose(a: float, b: float) -> bool:
    return abs(a - b) <= _FLOAT_EPS


def _index_monsters_by_level(db: dict) -> dict[tuple[str, int], dict]:
    out: dict[tuple[str, int], dict] = {}
    raw = db.get("monsters_by_level")
    if not isinstance(raw, dict):
        return out
    for row in raw.values():
        if not isinstance(row, dict):
            continue
        sp = str(row.get("stats_path", "")).strip()
        if not sp.startswith("res://"):
            continue
        lv = int(float(row.get("monster_level", 1)))
        out[(sp, lv)] = row
    return out


def _index_professions_by_level(db: dict) -> dict[tuple[str, int], dict]:
    out: dict[tuple[str, int], dict] = {}
    raw = db.get("professions_by_level")
    if not isinstance(raw, dict):
        return out
    for row in raw.values():
        if not isinstance(row, dict):
            continue
        sp = str(row.get("stats_path", "")).strip()
        if not sp.startswith("res://"):
            continue
        lv = int(float(row.get("level", 1)))
        out[(sp, lv)] = row
    return out


def _res_path_for_stats_file(repo_root: Path, path: Path) -> str:
    rel = path.resolve().relative_to(repo_root.resolve())
    return "res://" + rel.as_posix()


def _validate_enemy_tres(path: Path, repo_root: Path, index: dict[tuple[str, int], dict]) -> list[str]:
    errs: list[str] = []
    sp = _res_path_for_stats_file(repo_root, path)
    text = path.read_text(encoding="utf-8", errors="ignore")
    blocks = iter_level_entry_blocks(text)
    if not blocks:
        return errs
    for bi, block in enumerate(blocks, start=1):
        lv = parse_block_int(block, "level")
        if lv is None:
            errs.append(f"[ERROR] {path.as_posix()}: block #{bi} missing parsable level")
            continue
        row = index.get((sp, lv))
        if row is None:
            errs.append(
                f"[ERROR] {path.as_posix()}: LevelEntry level={lv} has no matching "
                f"enemies_db monsters_by_level row for stats_path + monster_level"
            )
            continue
        sp_t = parse_block_float(block, "speed")
        mh_t = parse_block_float(block, "max_health")
        if sp_t is None or mh_t is None:
            errs.append(f"[ERROR] {path.as_posix()}: block #{bi} missing speed or max_health")
            continue
        sp_j = float(row.get("speed", 0.0))
        mh_j = float(row.get("max_health", 0.0))
        if not _fclose(sp_t, sp_j):
            errs.append(
                f"[ERROR] {path.as_posix()}: level={lv} speed .tres={sp_t} != json={sp_j}"
            )
        if not _fclose(mh_t, mh_j):
            errs.append(
                f"[ERROR] {path.as_posix()}: level={lv} max_health .tres={mh_t} != json={mh_j}"
            )
    return errs


def _validate_character_tres(path: Path, repo_root: Path, index: dict[tuple[str, int], dict]) -> list[str]:
    errs: list[str] = []
    sp = _res_path_for_stats_file(repo_root, path)
    text = path.read_text(encoding="utf-8", errors="ignore")
    blocks = iter_level_entry_blocks(text)
    if not blocks:
        return errs
    for bi, block in enumerate(blocks, start=1):
        lv = parse_block_int(block, "level")
        if lv is None:
            errs.append(f"[ERROR] {path.as_posix()}: block #{bi} missing parsable level")
            continue
        row = index.get((sp, lv))
        if row is None:
            errs.append(
                f"[ERROR] {path.as_posix()}: LevelEntry level={lv} has no matching "
                f"characters_db professions_by_level row for stats_path + level"
            )
            continue
        sp_t = parse_block_float(block, "speed")
        mh_t = parse_block_float(block, "max_health")
        if sp_t is None or mh_t is None:
            errs.append(f"[ERROR] {path.as_posix()}: block #{bi} missing speed or max_health")
            continue
        sp_j = float(row.get("speed", 0.0))
        mh_j = float(row.get("max_health", 0.0))
        if not _fclose(sp_t, sp_j):
            errs.append(
                f"[ERROR] {path.as_posix()}: level={lv} speed .tres={sp_t} != json={sp_j}"
            )
        if not _fclose(mh_t, mh_j):
            errs.append(
                f"[ERROR] {path.as_posix()}: level={lv} max_health .tres={mh_t} != json={mh_j}"
            )
    return errs


def main() -> int:
    repo_root = _repo_root()
    enemies_path = repo_root / "resources" / "luban_json" / "enemies_db.json"
    chars_path = repo_root / "resources" / "luban_json" / "characters_db.json"
    missing = [p for p in (enemies_path, chars_path) if not p.is_file()]
    if missing:
        print("[ERROR] missing merged db json:")
        for p in missing:
            print(f"        {p.as_posix()}")
        return 1

    enemies_db = _load_json(enemies_path)
    chars_db = _load_json(chars_path)
    m_index = _index_monsters_by_level(enemies_db)
    p_index = _index_professions_by_level(chars_db)

    all_errs: list[str] = []
    enemy_dir = repo_root / "resources" / "stats" / "enemies"
    char_dir = repo_root / "resources" / "stats" / "characters"
    if enemy_dir.is_dir():
        for path in sorted(enemy_dir.glob("*.tres")):
            if not _STAT_TRES_NAME_RE.match(path.name):
                continue
            all_errs.extend(_validate_enemy_tres(path, repo_root, m_index))
    if char_dir.is_dir():
        for path in sorted(char_dir.glob("*.tres")):
            if not _STAT_TRES_NAME_RE.match(path.name):
                continue
            all_errs.extend(_validate_character_tres(path, repo_root, p_index))

    if all_errs:
        for line in all_errs:
            print(line)
        print(f"[ERROR] stats .tres vs merged db parity failed ({len(all_errs)} issue(s))")
        return 1
    print("[INFO] stats .tres vs merged db parity passed (speed / max_health).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
