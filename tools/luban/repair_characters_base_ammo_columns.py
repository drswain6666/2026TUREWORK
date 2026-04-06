## 一次性/可重复：为 characters_base.xlsx 补齐弹药三列，并从 resources/luban_json/characters_db.json 填数。
## [br]用于表头落后于 validate_stats_tables / Luban schema 时恢复可导状态（勿与「权威源在 Excel」冲突：填完请提交 xlsx）。
from __future__ import annotations

import json
from pathlib import Path

from openpyxl import load_workbook


def main() -> int:
	repo = Path(__file__).resolve().parents[2]
	jpath = repo / "resources/luban_json" / "characters_db.json"
	wbpath = repo / "tables" / "characters" / "characters_base.xlsx"
	if not jpath.is_file():
		print(f"[ERROR] missing {jpath}")
		return 1
	if not wbpath.is_file():
		print(f"[ERROR] missing {wbpath}")
		return 1

	db = json.loads(jpath.read_text(encoding="utf-8"))
	ammo_by_key: dict[tuple[int, int], tuple[float, float, float]] = {}
	for k, v in db.items():
		if ":" not in str(k):
			continue
		parts = str(k).split(":", 1)
		if not parts[0].isdigit() or not parts[1].isdigit():
			continue
		pid = int(parts[0])
		lv = int(parts[1])
		if not isinstance(v, dict):
			continue
		ammo_by_key[(pid, lv)] = (
			float(v.get("magazine_max") or 0),
			float(v.get("reserve_ammo_max") or 0),
			float(v.get("reload_time_seconds") or 0),
		)

	wb = load_workbook(wbpath)
	ws = wb.active
	cols: dict[str, int] = {}
	for col in range(2, ws.max_column + 1):
		val = ws.cell(row=1, column=col).value
		if val:
			cols[str(val)] = col

	new_headers = ["magazine_max", "reserve_ammo_max", "reload_time_seconds"]
	next_col = ws.max_column + 1
	for h in new_headers:
		if h not in cols:
			ws.cell(row=1, column=next_col, value=h)
			ws.cell(row=2, column=next_col, value="float")
			cols[h] = next_col
			next_col += 1
		elif ws.cell(row=2, column=cols[h]).value in (None, ""):
			ws.cell(row=2, column=cols[h], value="float")

	updated = 0
	for r in range(5, ws.max_row + 1):
		pid_cell = ws.cell(row=r, column=cols["profession_id"]).value
		lv_cell = ws.cell(row=r, column=cols["level"]).value
		if pid_cell is None or lv_cell is None:
			continue
		try:
			key = (int(pid_cell), int(lv_cell))
		except (TypeError, ValueError):
			continue
		mag, res, rel = ammo_by_key.get(key, (0.0, 0.0, 0.0))
		ws.cell(row=r, column=cols["magazine_max"], value=mag)
		ws.cell(row=r, column=cols["reserve_ammo_max"], value=res)
		ws.cell(row=r, column=cols["reload_time_seconds"], value=rel)
		updated += 1

	wb.save(wbpath)
	print(f"[DONE] characters_base.xlsx ammo columns ok, rows touched={updated}")
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
