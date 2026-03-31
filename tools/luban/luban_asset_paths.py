## 导表链路与 Excel 预检共用的资源路径约定（避免散落魔法字符串）。
from __future__ import annotations

## 已废弃：图标包曾放在 `textures/icon/` 或 `textures/Free - Raven Fantasy Icons/` 下，现统一为 `assets/icon/`。
DEPRECATED_RAVEN_ICON_SEGMENT: str = "/textures/icon/Free - Raven Fantasy Icons"
DEPRECATED_RAVEN_TEXTURES_SEGMENT: str = "/textures/Free - Raven Fantasy Icons"

## 推荐前缀（Raven 免费图标包，64×64 单图）。
RAVEN_ICON_PREFIX: str = "res://assets/icon/Separated Files/64x64/"


def validate_res_icon_path(value: str, *, allow_empty: bool, field_label: str) -> list[str]:
    """校验 `res://` 图标路径；非空时禁止已废弃的 Raven 路径段。"""
    text: str = value.strip() if value else ""
    if text == "":
        if allow_empty:
            return []
        return [f"{field_label} cannot be empty"]
    if not text.startswith("res://"):
        return [f"{field_label} must start with res:// (got {text!r})"]
    norm: str = text.replace("\\", "/")
    if DEPRECATED_RAVEN_ICON_SEGMENT in norm:
        return [
            f"{field_label} uses deprecated path segment {DEPRECATED_RAVEN_ICON_SEGMENT!r}; "
            f"use {RAVEN_ICON_PREFIX}fcXXXX.png"
        ]
    if DEPRECATED_RAVEN_TEXTURES_SEGMENT in norm:
        return [
            f"{field_label} uses deprecated path segment {DEPRECATED_RAVEN_TEXTURES_SEGMENT!r}; "
            f"use {RAVEN_ICON_PREFIX}fcXXXX.png"
        ]
    return []
