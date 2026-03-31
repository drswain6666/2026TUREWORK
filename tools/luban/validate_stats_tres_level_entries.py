from __future__ import annotations

import re
import sys
from pathlib import Path


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _iter_level_entry_blocks(text: str) -> list[str]:
    pat = re.compile(r"\[sub_resource type=\"Resource\" id=\"LevelEntry_\d+\"\]")
    matches = list(pat.finditer(text))
    res = text.find("\n[resource]\n")
    blocks: list[str] = []
    for i, m in enumerate(matches):
        start = m.start()
        end = matches[i + 1].start() if i + 1 < len(matches) else (res if res >= 0 else len(text))
        blocks.append(text[start:end])
    return blocks


def _block_has_assignment(block: str, key: str) -> bool:
    return re.search(rf"^{re.escape(key)}\s*=", block, flags=re.MULTILINE) is not None


def _validate_tres(path: Path, *, require_energy: bool) -> list[str]:
    errs: list[str] = []
    text = path.read_text(encoding="utf-8", errors="ignore")
    blocks = _iter_level_entry_blocks(text)
    if not blocks:
        errs.append(f"[ERROR] {path.as_posix()}: no LevelEntry_* sub_resources found")
        return errs
    required = ["max_health", "speed"]
    if require_energy:
        required.extend(["energy_max", "energy_current"])
    for bi, block in enumerate(blocks, start=1):
        for key in required:
            if not _block_has_assignment(block, key):
                errs.append(
                    f"[ERROR] {path.as_posix()}: LevelEntry block #{bi} missing `{key} =` "
                    f"(avoid relying on level_base_stats_entry.gd defaults)"
                )
    return errs


def main() -> int:
    root = _repo_root()
    all_errs: list[str] = []
    char_dir = root / "resources" / "stats" / "characters"
    enemy_dir = root / "resources" / "stats" / "enemies"
    for d, need_energy in ((char_dir, True), (enemy_dir, False)):
        if not d.is_dir():
            continue
        for path in sorted(d.glob("*.tres")):
            all_errs.extend(_validate_tres(path, require_energy=need_energy))
    if all_errs:
        for line in all_errs:
            print(line)
        print(f"[ERROR] stats .tres level entry validation failed ({len(all_errs)} issue(s))")
        return 1
    print("[INFO] stats .tres level entry validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
