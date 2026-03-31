"""将 skill_bindings 中 passive_ability 槽对应的 skill_base 行 skill_type 改为 hero_passive_skill。"""
from __future__ import annotations

import sys
from pathlib import Path

from openpyxl import load_workbook

_REPO = Path(__file__).resolve().parents[2]


def _col_map(ws) -> dict[str, int]:
    headers = [ws.cell(row=1, column=c).value for c in range(2, ws.max_column + 1)]
    return {str(n).strip(): i + 2 for i, n in enumerate(headers) if n}


def _passive_skill_ids() -> set[str]:
    p = _REPO / "tables" / "abilities" / "skill_bindings.xlsx"
    wb = load_workbook(p, read_only=True, data_only=True)
    ws = wb.active
    cm = _col_map(ws)
    out: set[str] = set()
    for r in range(5, ws.max_row + 1):
        if str(ws.cell(r, cm["slot_name"]).value or "").strip() == "passive_ability":
            out.add(str(ws.cell(r, cm["skill_id"]).value or "").strip())
    wb.close()
    return {x for x in out if x}


def main() -> int:
    base = _REPO / "tables" / "abilities" / "skill_base.xlsx"
    wb = load_workbook(base)
    ws = wb.active
    cm = _col_map(ws)
    need = _passive_skill_ids()
    st_c = cm["skill_type"]
    id_c = cm["skill_id"]
    changed = 0
    for r in range(5, ws.max_row + 1):
        sid = str(ws.cell(r, id_c).value or "").strip()
        if sid not in need:
            continue
        cur = str(ws.cell(r, st_c).value or "").strip()
        if cur == "passive_ability":
            ws.cell(r, st_c, "hero_passive_skill")
            changed += 1
    wb.save(base)
    print(f"[DONE] hero_passive_skill rows updated: {changed} (passive slot ids: {sorted(need)})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
