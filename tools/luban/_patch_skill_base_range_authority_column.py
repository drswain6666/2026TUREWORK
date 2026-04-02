"""一次性：在 skill_base.xlsx 的 ability_range 后插入 range_authority 列，并填默认值。"""
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    path = repo / "tables" / "abilities" / "skill_base.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    headers: dict[str, int] = {}
    for c in range(2, ws.max_column + 1):
        h = ws.cell(1, c).value
        if h:
            headers[str(h)] = c
    if "range_authority" in headers:
        print("[SKIP] range_authority column already exists")
    else:
        if "ability_range" not in headers:
            print("[ERROR] ability_range column not found")
            return 1
        ab_col = headers["ability_range"]
        insert_at = ab_col + 1
        ws.insert_cols(insert_at, 1)
        ws.cell(1, insert_at, value="range_authority")
        ws.cell(2, insert_at, value="string")
        ws.cell(4, insert_at, value="cast=表定ability_range；hitbox=HitboxSpawner几何")
        headers = {}
        for c in range(2, ws.max_column + 1):
            h = ws.cell(1, c).value
            if h:
                headers[str(h)] = c
    ra_col = headers["range_authority"]
    sid_col = headers["skill_id"]
    for row in range(5, ws.max_row + 1):
        if ws.cell(row, sid_col).value in (None, ""):
            continue
        cur = ws.cell(row, ra_col).value
        if cur in (None, ""):
            ws.cell(row, ra_col, value="cast")
        sid = str(ws.cell(row, sid_col).value).strip()
        if sid == "20002":
            ws.cell(row, ra_col, value="hitbox")
    wb.save(path)
    print(f"[OK] patched {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
