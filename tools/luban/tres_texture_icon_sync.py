## 将表里的 `icon_path`（res:// 纹理）同步进 `.tres` 的 `Texture2D` ext_resource + `icon = ExtResource(...)`。
## 供技能 / 物品 / Buff 等导表脚本共用；运行时优先读嵌套 `icon`，与 `icon_path` 字符串双轨一致。
from __future__ import annotations

import re


def insert_line_before_subresources(text: str, line_full: str) -> str:
    """在首个 [sub_resource] 之前插入一行；若其前已有 ext_resource，则紧接在最后一个 ext 之后。无 sub 时在 [resource] 前插入。"""
    first_sub = re.search(r"^\[sub_resource", text, re.MULTILINE)
    if not first_sub:
        res_m = re.search(r"^\[resource\]", text, re.MULTILINE)
        if not res_m:
            return text + line_full
        return text[: res_m.start()] + line_full + text[res_m.start() :]
    head = text[: first_sub.start()]
    tail = text[first_sub.start() :]
    ext_positions = list(re.finditer(r"^\[ext_resource [^\]]+\]\s*$", head, flags=re.MULTILINE))
    if ext_positions:
        pos = ext_positions[-1].end()
        return head[:pos] + "\n" + line_full + head[pos:] + tail
    return line_full + head + tail


def fix_icon_texture_ext_before_subresources(text: str) -> str:
    """将 icon 引用的 Texture2D ext_resource 移到「最后一个位于 sub 之前的 ext」之后、首个 sub 之前。"""
    m = re.search(r'^icon\s*=\s*ExtResource\("([^"]+)"\)\s*$', text, re.MULTILINE)
    if not m:
        return text
    icon_id = m.group(1)
    tex_line_re = re.compile(
        rf'^(\[ext_resource type="Texture2D"[^\]]*\bid="{re.escape(icon_id)}"[^\]]*\])\s*\n?',
        re.MULTILINE,
    )
    tex_m = tex_line_re.search(text)
    if not tex_m:
        return text
    first_sub = re.search(r"^\[sub_resource", text, re.MULTILINE)
    if not first_sub or tex_m.start() < first_sub.start():
        return text
    line_full = tex_m.group(1) + "\n"
    text_wo = text[: tex_m.start()] + text[tex_m.end() :]
    return insert_line_before_subresources(text_wo, line_full)


# 在 [resource] 块内插入 `icon =` 时，按顺序找锚点字段（技能/物品/Buff 通用）
_ANCHOR_FIELDS_FOR_ICON: tuple[str, ...] = (
    "ability_name",
    "item_name",
    "buff_name",
    "skill_id",
    "item_id",
    "buff_id",
)


def _insert_icon_into_resource_body(body: str, new_id: str) -> str:
    if re.search(r"^icon\s*=", body, re.MULTILINE):
        return body
    for field in _ANCHOR_FIELDS_FOR_ICON:
        m = re.search(rf"^{re.escape(field)}\s*=.*$", body, re.MULTILINE)
        if m:
            return body[: m.end()] + f'\nicon = ExtResource("{new_id}")' + body[m.end() :]
    m_script = re.search(r"^script\s*=.*$", body, re.MULTILINE)
    if m_script:
        return body[: m_script.end()] + f'\nicon = ExtResource("{new_id}")' + body[m_script.end() :]
    return f'icon = ExtResource("{new_id}")\n' + body


def sync_texture_icon_in_tres(text: str, icon_path: str) -> str:
    """根据 res:// 路径更新或新增 Texture2D 与 icon 字段。"""
    raw = str(icon_path or "").strip()
    if not raw.startswith("res://"):
        return text
    norm_path = raw.replace("\\", "/")

    icon_line_m = re.search(r'^icon\s*=\s*ExtResource\("([^"]+)"\)\s*$', text, re.MULTILINE)
    if icon_line_m:
        icon_id = icon_line_m.group(1)
        line_re = re.compile(
            rf'^\[ext_resource type="Texture2D"[^\]]*\bid="{re.escape(icon_id)}"[^\]]*\]\s*$',
            re.MULTILINE,
        )
        new_line = f'[ext_resource type="Texture2D" path="{norm_path}" id="{icon_id}"]'
        if line_re.search(text):
            text = line_re.sub(new_line, text, count=1)
        else:
            text = insert_line_before_subresources(text, new_line + "\n")
        return fix_icon_texture_ext_before_subresources(text)

    used_ids = set(re.findall(r'\bid="([^"]+)"', text))
    new_id = "0_icon"
    if new_id in used_ids:
        n = 0
        while True:
            cand = f"_sync_icon_tex_{n}"
            if cand not in used_ids:
                new_id = cand
                break
            n += 1
    new_ext = f'[ext_resource type="Texture2D" path="{norm_path}" id="{new_id}"]\n'
    text = insert_line_before_subresources(text, new_ext)

    rm = re.search(r"^\[resource\]\n", text, re.MULTILINE)
    if not rm:
        return text
    rest_start = rm.end()
    rest = text[rest_start:]
    end_m = re.search(r"^\[", rest, re.MULTILINE)
    body_end = end_m.start() if end_m else len(rest)
    body = rest[:body_end]
    tail = rest[body_end:]
    new_body = _insert_icon_into_resource_body(body, new_id)
    return fix_icon_texture_ext_before_subresources(text[:rest_start] + new_body + tail)
