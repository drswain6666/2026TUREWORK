## 为 characters_base.xlsx 追加 jam_chance / jam_auto_reload_delay_seconds 列并填默认（0 / 2）。
## 策划可在 Excel 中再改；与 validate_stats_tables CHARACTER_LEVEL_STAT_COLUMNS 一致。
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook


def main() -> int:
	repo = Path(__file__).resolve().parents[2]
	wbpath = repo / "tables" / "characters" / "characters_base.xlsx"
	if not wbpath.is_file():
		print(f"[ERROR] missing {wbpath}")
		return 1

	wb = load_workbook(wbpath)
	ws = wb.active
	cols: dict[str, int] = {}
	for col in range(2, ws.max_column + 1):
		val = ws.cell(row=1, column=col).value
		if val:
			cols[str(val)] = col

	new_headers = [
		("jam_chance", 0.0),
		("jam_auto_reload_delay_seconds", 2.0),
	]
	next_col = ws.max_column + 1
	for h, _typ in new_headers:
		if h not in cols:
			ws.cell(row=1, column=next_col, value=h)
			ws.cell(row=2, column=next_col, value="float")
			cols[h] = next_col
			next_col += 1
		elif ws.cell(row=2, column=cols[h]).value in (None, ""):
			ws.cell(row=2, column=cols[h], value="float")

	updated = 0
	for h, default_val in new_headers:
		col = cols[h]
		for r in range(5, ws.max_row + 1):
			cell = ws.cell(row=r, column=col)
			if cell.value is None or cell.value == "":
				cell.value = default_val
				updated += 1

	wb.save(wbpath)
	print(f"[DONE] jam columns ok, cells filled={updated}")
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
