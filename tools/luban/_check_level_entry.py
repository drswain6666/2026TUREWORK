import re, pathlib
root = pathlib.Path("resources/stats/enemies")
bad = []
for f in sorted(root.glob("*.tres")):
    text = f.read_text(encoding="utf-8", errors="ignore")
    pat = re.compile(r'id="LevelEntry_1"\](.*?)(?=\[sub_resource|\[resource\])', re.DOTALL)
    for m in pat.finditer(text):
        b = m.group(1)
        if not re.search(r"level\s*=\s*1", b):
            bad.append(f.name)
if bad:
    print("LevelEntry_1 missing explicit level=1 (%d files):" % len(bad))
    for n in bad:
        print(" ", n)
else:
    print("OK: all LevelEntry_1 have explicit level=1")
