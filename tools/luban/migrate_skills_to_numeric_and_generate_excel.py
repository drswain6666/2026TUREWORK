from __future__ import annotations

import json
import re
from pathlib import Path

from openpyxl import Workbook


SKILL_ID_MAP = {
    "resources/stats/abilities/fireball.tres": "resources/stats/abilities/20001.tres",
    "resources/stats/abilities/skeleton_stash.tres": "resources/stats/abilities/20002.tres",
    "resources/stats/abilities/weapon_throw.tres": "resources/stats/abilities/20003.tres",
    "resources/stats/abilities/garen/passive_perseverance.tres": "resources/stats/abilities/garen/20004.tres",
    "resources/stats/abilities/garen/1005.tres": "resources/stats/abilities/garen/20004.tres",
    "resources/stats/abilities/garen/decisive_strike.tres": "resources/stats/abilities/garen/20005.tres",
    "resources/stats/abilities/garen/courage.tres": "resources/stats/abilities/garen/20006.tres",
    "resources/stats/abilities/garen/judgment.tres": "resources/stats/abilities/garen/20007.tres",
    "resources/stats/abilities/garen/demacian_justice.tres": "resources/stats/abilities/garen/20008.tres",
    "resources/stats/abilities/garen/slash_lv1.tres": "resources/stats/abilities/garen/20009.tres",
    "resources/stats/abilities/vayne/passive_night_hunter.tres": "resources/stats/abilities/vayne/20010.tres",
    "resources/stats/abilities/vayne/1007.tres": "resources/stats/abilities/vayne/20010.tres",
    "resources/stats/abilities/vayne/vayne_attack.tres": "resources/stats/abilities/vayne/20011.tres",
    "resources/stats/abilities/vayne/tumble.tres": "resources/stats/abilities/vayne/20012.tres",
    "resources/stats/abilities/vayne/silver_bolts.tres": "resources/stats/abilities/vayne/20013.tres",
    "resources/stats/abilities/vayne/condemn.tres": "resources/stats/abilities/vayne/20014.tres",
    "resources/stats/abilities/vayne/final_hour.tres": "resources/stats/abilities/vayne/20015.tres",
}

BASE_COLUMNS = [
    "skill_id",
    "skill_name",
    "description",
    "is_passive",
    "cooldown",
    "windup_duration",
    "active_duration",
    "recovery_duration",
    "can_move_during_recovery",
    "energy_cost",
    "tracking_range",
    "ability_range",
    "icon_path",
    "stats_path",
    "ability_scene_path",
    "damage_strategy_json",
    "parameters_json",
]

BASE_TYPES = [
    "string",
    "string",
    "string",
    "bool",
    "float",
    "float",
    "float",
    "float",
    "bool",
    "float",
    "float",
    "float",
    "string",
    "string",
    "string",
    "string",
    "string",
]

BASE_COMMENTS = {
    "skill_id": "技能主ID（数值字符串，从20001开始）。",
    "skill_name": "技能显示名。",
    "description": "技能描述。",
    "is_passive": "TRUE/FALSE，被动技能。",
    "cooldown": "冷却时间（秒）。",
    "windup_duration": "前摇时长（秒）。",
    "active_duration": "触发伤害时长（秒）。",
    "recovery_duration": "后摇时长（秒）。",
    "can_move_during_recovery": "后摇期间是否可移动。",
    "energy_cost": "能量消耗值。",
    "tracking_range": "追踪范围。",
    "ability_range": "释放范围。",
    "icon_path": "图标路径（必填 res://；Raven 包用 textures/Free - Raven Fantasy Icons/Separated Files/64x64/，禁止 textures/icon/Free - Raven）。",
    "stats_path": "AbilityStats资源路径（res://）。",
    "ability_scene_path": "技能场景路径（res://）。",
    "damage_strategy_json": "伤害策略JSON（可空）。",
    "parameters_json": "参数JSON（可空，默认{}）。",
}

BIND_COLUMNS = ["owner_id", "owner_scene_path", "slot_name", "skill_id", "skill_scene_path"]
BIND_TYPES = ["string", "string", "string", "string", "string"]
BIND_COMMENTS = {
    "owner_id": "持有者ID（如garen/vayne/character）。",
    "owner_scene_path": "持有者场景路径（res://）。",
    "slot_name": "basic_attack/passive_ability/slot_1..slot_4。",
    "skill_id": "技能主ID。",
    "skill_scene_path": "技能场景路径（res://）。",
}


def _res_path_from_abs(repo_root: Path, abs_path: Path) -> str:
    rel = abs_path.resolve().relative_to(repo_root.resolve()).as_posix()
    return f"res://{rel}"


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _pick(text: str, pattern: str, default: str = "") -> str:
    m = re.search(pattern, text, re.MULTILINE)
    return m.group(1) if m else default


def _extract_ability_scene_by_stats(repo_root: Path) -> dict[str, str]:
    instance_root = repo_root / "src" / "content" / "abilities" / "instances"
    result: dict[str, str] = {}
    for scene in instance_root.rglob("*.tscn"):
        text = scene.read_text(encoding="utf-8", errors="ignore")
        for old_rel, new_rel in SKILL_ID_MAP.items():
            old_res = f"res://{old_rel}"
            new_res = f"res://{new_rel}"
            if old_res in text or new_res in text:
                result[new_res] = _res_path_from_abs(repo_root, scene)
    return result


def _extract_bindings(repo_root: Path, scene_by_stats: dict[str, str]) -> list[dict]:
    owner_paths = [
        repo_root / "src" / "content" / "entities" / "garen" / "garen.tscn",
        repo_root / "src" / "content" / "entities" / "vayne" / "vayne.tscn",
        repo_root / "src" / "content" / "entities" / "character" / "character.tscn",
    ]
    bindings: list[dict] = []
    ext_re = re.compile(r'^\[ext_resource type="PackedScene".*path="([^"]+)".*id="([^"]+)"\]$', re.MULTILINE)
    slot_re = re.compile(r'^\s*(basic_attack|passive_ability|slot_[1-4])\s*=\s*NodePath\("([^"]+)"\)\s*$', re.MULTILINE)
    node_re = re.compile(r'^\[node name="([^"]+)".*instance=ExtResource\("([^"]+)"\)\]$', re.MULTILINE)

    scene_by_ability_scene: dict[str, str] = {}
    for stats_path, ability_scene_path in scene_by_stats.items():
        scene_by_ability_scene[ability_scene_path] = stats_path

    for owner_scene in owner_paths:
        if not owner_scene.exists():
            continue
        text = owner_scene.read_text(encoding="utf-8", errors="ignore")
        ext_map = {id_: path for path, id_ in ext_re.findall(text)}
        node_map = {name: id_ for name, id_ in node_re.findall(text)}
        slot_map = {slot: node_name for slot, node_name in slot_re.findall(text)}
        owner_id = owner_scene.stem
        owner_scene_path = _res_path_from_abs(repo_root, owner_scene)
        for slot_name, node_name in slot_map.items():
            ext_id = node_map.get(node_name, "")
            ability_scene_path = ext_map.get(ext_id, "")
            if not ability_scene_path:
                continue
            stats_path = scene_by_ability_scene.get(ability_scene_path)
            if not stats_path:
                continue
            skill_id = Path(stats_path).stem
            bindings.append(
                {
                    "owner_id": owner_id,
                    "owner_scene_path": owner_scene_path,
                    "slot_name": slot_name,
                    "skill_id": skill_id,
                    "skill_scene_path": ability_scene_path,
                }
            )
    return bindings


def _write_luban_sheet(path: Path, columns: list[str], types: list[str], comments: dict[str, str], rows: list[dict]) -> None:
    wb = Workbook()
    ws = wb.active
    ws.cell(row=1, column=1, value="##var")
    ws.cell(row=2, column=1, value="##type")
    ws.cell(row=3, column=1, value="##group")
    ws.cell(row=4, column=1, value="##comment")
    for idx, col in enumerate(columns, start=2):
        ws.cell(row=1, column=idx, value=col)
        ws.cell(row=2, column=idx, value=types[idx - 2])
        ws.cell(row=4, column=idx, value=comments.get(col, ""))
    row_idx = 5
    for row in rows:
        for idx, col in enumerate(columns, start=2):
            ws.cell(row=row_idx, column=idx, value=row.get(col, ""))
        row_idx += 1
    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]

    # 1) Rename stats files to numeric IDs.
    for old_rel, new_rel in SKILL_ID_MAP.items():
        old_path = repo_root / old_rel
        new_path = repo_root / new_rel
        if not old_path.exists():
            continue
        new_path.parent.mkdir(parents=True, exist_ok=True)
        old_path.replace(new_path)

    # 2) Replace path references across common text files.
    target_roots = [repo_root / "src", repo_root / "resources", repo_root / "tools", repo_root / "学习报告"]
    suffixes = {".gd", ".tscn", ".tres", ".py", ".md", ".json", ".cfg", ".godot", ".txt"}
    replace_pairs = [(f"res://{old}", f"res://{new}") for old, new in SKILL_ID_MAP.items()]
    for root in target_roots:
        if not root.exists():
            continue
        for path in root.rglob("*"):
            if not path.is_file() or path.suffix.lower() not in suffixes:
                continue
            text = path.read_text(encoding="utf-8", errors="ignore")
            new_text = text
            for old, new in replace_pairs:
                new_text = new_text.replace(old, new)
            if new_text != text:
                path.write_text(new_text, encoding="utf-8")

    # 3) Build base rows and inject skill_id into stats resources.
    scene_by_stats = _extract_ability_scene_by_stats(repo_root)
    base_rows: list[dict] = []
    for new_rel in sorted(set(SKILL_ID_MAP.values())):
        stats_abs = repo_root / new_rel
        if not stats_abs.exists():
            continue
        text = stats_abs.read_text(encoding="utf-8", errors="ignore")
        skill_id = Path(new_rel).stem
        text = _replace_line(text, "skill_id", f"&\"{skill_id}\"")
        stats_abs.write_text(text, encoding="utf-8")

        icon_path = _pick(text, r'^\[ext_resource type="Texture2D".*path="([^"]+)".*id="([^"]+)"\]$', "",)
        # The pattern above may miss when there are multiple ext resources.
        if not icon_path:
            m_icon = re.search(r'^\[ext_resource type="Texture2D".*path="([^"]+)".*\]$', text, re.MULTILINE)
            icon_path = m_icon.group(1) if m_icon else ""
        base_rows.append(
            {
                "skill_id": skill_id,
                "skill_name": _pick(text, r'ability_name\s*=\s*"([^"]*)"', ""),
                "description": _pick(text, r'description\s*=\s*"([^"]*)"', ""),
                "is_passive": _pick(text, r"is_passive\s*=\s*(true|false)", "false").lower() == "true",
                "cooldown": float(_pick(text, r"cooldown\s*=\s*([-\d.]+)", "1")),
                "windup_duration": float(_pick(text, r"windup_duration\s*=\s*([-\d.]+)", "0")),
                "active_duration": float(_pick(text, r"active_duration\s*=\s*([-\d.]+)", "0")),
                "recovery_duration": float(_pick(text, r"recovery_duration\s*=\s*([-\d.]+)", "0")),
                "can_move_during_recovery": _pick(text, r"can_move_during_recovery\s*=\s*(true|false)", "true").lower() == "true",
                "energy_cost": float(_pick(text, r"energy_cost\s*=\s*([-\d.]+)", "0")),
                "tracking_range": float(_pick(text, r"tracking_range\s*=\s*([-\d.]+)", "300")),
                "ability_range": float(_pick(text, r"ability_range\s*=\s*([-\d.]+)", "100")),
                "icon_path": icon_path,
                "stats_path": f"res://{new_rel}",
                "ability_scene_path": scene_by_stats.get(f"res://{new_rel}", ""),
                "damage_strategy_json": "{}",
                "parameters_json": _pick(text, r"parameters\s*=\s*(\{.*\})", "{}"),
            }
        )

    base_rows.sort(key=lambda it: int(it["skill_id"]))
    binding_rows = _extract_bindings(repo_root, {it["stats_path"]: it["ability_scene_path"] for it in base_rows})

    # 4) Generate skill excel files.
    skills_dir = repo_root / "tables" / "skills"
    _write_luban_sheet(skills_dir / "skill_base.xlsx", BASE_COLUMNS, BASE_TYPES, BASE_COMMENTS, base_rows)
    _write_luban_sheet(skills_dir / "skill_bindings.xlsx", BIND_COLUMNS, BIND_TYPES, BIND_COMMENTS, binding_rows)

    print("[DONE] migrated skills to numeric IDs and generated tables/abilities excels.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
