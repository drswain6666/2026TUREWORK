from __future__ import annotations

import re
import sys
from pathlib import Path

_TOOLS_LUBAN_DIR = Path(__file__).resolve().parent
if str(_TOOLS_LUBAN_DIR) not in sys.path:
    sys.path.insert(0, str(_TOOLS_LUBAN_DIR))

from stats_level_entry_contract import (
    LEVEL_ENTRY_FLOAT_KEYS,
    LEVEL_ENTRY_INT_KEYS,
    LEVEL_ENTRY_META_INT_KEYS,
    block_has_assignment,
    iter_level_entry_blocks,
)

## 仅校验「职业/怪物按 ID 命名的数值 .tres」，跳过 catalog 等非 LevelEntry 资源
_STAT_TRES_NAME_RE = re.compile(r"^\d+\.tres$")


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _validate_tres(path: Path) -> list[str]:
    errs: list[str] = []
    text = path.read_text(encoding="utf-8", errors="ignore")
    blocks = iter_level_entry_blocks(text)
    if not blocks:
        errs.append(f"[ERROR] {path.as_posix()}: no LevelEntry_* sub_resources found")
        return errs
    for bi, block in enumerate(blocks, start=1):
        for key in LEVEL_ENTRY_META_INT_KEYS:
            if not block_has_assignment(block, key):
                errs.append(
                    f"[ERROR] {path.as_posix()}: LevelEntry block #{bi} missing `{key} =` "
                    f"(avoid relying on level_base_stats_entry.gd defaults)"
                )
        for key in LEVEL_ENTRY_FLOAT_KEYS:
            if not block_has_assignment(block, key):
                errs.append(
                    f"[ERROR] {path.as_posix()}: LevelEntry block #{bi} missing `{key} =` "
                    f"(avoid relying on level_base_stats_entry.gd defaults)"
                )
        for key in LEVEL_ENTRY_INT_KEYS:
            if not block_has_assignment(block, key):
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
    for d in (char_dir, enemy_dir):
        if not d.is_dir():
            continue
        for path in sorted(d.glob("*.tres")):
            if not _STAT_TRES_NAME_RE.match(path.name):
                continue
            all_errs.extend(_validate_tres(path))
    if all_errs:
        for line in all_errs:
            print(line)
        print(f"[ERROR] stats .tres level entry validation failed ({len(all_errs)} issue(s))")
        return 1
    print("[INFO] stats .tres level entry validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
