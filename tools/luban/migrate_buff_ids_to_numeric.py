from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook


ID_MAP = {
    "1001": "1001",
    "1002": "1002",
    "1003": "1003",
    "1004": "1004",
    "1005": "1005",
    "1006": "1006",
    "1007": "1007",
    "1008": "1008",
    "1009": "1009",
    "1010": "1010",
}

PATH_MAP = {
    "res://resources/stats/buffs/1001.tres": "res://resources/stats/buffs/1001.tres",
    "res://resources/stats/buffs/1002.tres": "res://resources/stats/buffs/1002.tres",
    "res://resources/stats/buffs/1003.tres": "res://resources/stats/buffs/1003.tres",
    "res://resources/stats/buffs/1004.tres": "res://resources/stats/buffs/1004.tres",
    "res://resources/stats/buffs/1005.tres": "res://resources/stats/buffs/1005.tres",
    "res://resources/stats/buffs/1006.tres": "res://resources/stats/buffs/1006.tres",
    "res://resources/stats/buffs/1007.tres": "res://resources/stats/buffs/1007.tres",
    "res://resources/stats/buffs/1008.tres": "res://resources/stats/buffs/1008.tres",
    "res://resources/stats/buffs/1009.tres": "res://resources/stats/buffs/1009.tres",
    "res://resources/stats/buffs/1010.tres": "res://resources/stats/buffs/1010.tres",
}

FILE_MOVE_MAP = {
    "resources/stats/buffs/debuffs/poison.tres": "resources/stats/buffs/1001.tres",
    "resources/stats/buffs/debuffs/slow.tres": "resources/stats/buffs/1002.tres",
    "resources/stats/buffs/garen/courage.tres": "resources/stats/buffs/1003.tres",
    "resources/stats/buffs/garen/decisive_strike.tres": "resources/stats/buffs/1004.tres",
    "resources/stats/buffs/garen/perseverance.tres": "resources/stats/buffs/1005.tres",
    "resources/stats/buffs/vayne/final_hour.tres": "resources/stats/buffs/1006.tres",
    "resources/stats/buffs/vayne/night_hunter.tres": "resources/stats/buffs/1007.tres",
    "resources/stats/buffs/vayne/silver_bolts_mark.tres": "resources/stats/buffs/1008.tres",
    "resources/stats/buffs/vayne/tumble_empower.tres": "resources/stats/buffs/1009.tres",
    "resources/stats/buffs/speed_boost.tres": "resources/stats/buffs/1010.tres",
}


def migrate_excel_ids(repo_root: Path) -> None:
    buffs_dir = repo_root / "tables" / "buffs"
    for name in ["buff_base.xlsx", "buff_effects.xlsx"]:
        path = buffs_dir / name
        if not path.exists():
            continue
        wb = load_workbook(path)
        ws = wb.active
        headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
        col_map = {str(v): i + 2 for i, v in enumerate(headers) if v}
        id_col = col_map.get("buff_id")
        if not id_col:
            continue
        for row in range(5, ws.max_row + 1):
            val = ws.cell(row=row, column=id_col).value
            if val is None:
                continue
            val_str = str(val)
            if val_str in ID_MAP:
                ws.cell(row=row, column=id_col, value=ID_MAP[val_str])
        wb.save(path)


def replace_in_text_files(repo_root: Path) -> None:
    target_roots = [repo_root / "src", repo_root / "resources", repo_root / "tools", repo_root / "学习报告"]
    suffixes = {".gd", ".tscn", ".tres", ".py", ".md", ".json", ".cfg", ".godot", ".txt"}

    replace_pairs: list[tuple[str, str]] = []
    replace_pairs.extend(PATH_MAP.items())
    replace_pairs.extend(ID_MAP.items())
    for old_id, new_id in ID_MAP.items():
        replace_pairs.append((f'&"{old_id}"', f'&"{new_id}"'))

    for root in target_roots:
        if not root.exists():
            continue
        for path in root.rglob("*"):
            if not path.is_file() or path.suffix.lower() not in suffixes:
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except Exception:
                continue
            new_text = text
            for old, new in replace_pairs:
                new_text = new_text.replace(old, new)
            if new_text != text:
                path.write_text(new_text, encoding="utf-8")


def move_tres_files(repo_root: Path) -> None:
    for old_rel, new_rel in FILE_MOVE_MAP.items():
        old_path = repo_root / old_rel
        new_path = repo_root / new_rel
        if not old_path.exists():
            continue
        new_path.parent.mkdir(parents=True, exist_ok=True)
        old_path.replace(new_path)

    for empty_dir in ["resources/stats/buffs/debuffs", "resources/stats/buffs/garen", "resources/stats/buffs/vayne"]:
        p = repo_root / empty_dir
        if p.exists() and p.is_dir():
            try:
                p.rmdir()
            except OSError:
                pass


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    migrate_excel_ids(repo_root)
    replace_in_text_files(repo_root)
    move_tres_files(repo_root)
    print("[DONE] migrated buff IDs to numeric and flattened .tres layout.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
