## 项目清理记录

### 2026-03-14

- 删除废代码：
  - 移除 `src/framework/entities/enemy.gd` 中未使用的 `last_position` 字段及初始化。
  - 移除 `src/framework/abilities/base/projectile_manifest.gd` 中未被连接/调用的旧 `Area2D` 命中分支（`_on_area_2d_area_entered`、`_handle_impact`）。
- 命名规范化：
  - 将 `src/content/entities/character/states/character_idle.gd` 的私有缓存变量统一为 `_` 前缀（如 `_command_receiver`、`_sensor`、`_ability_controller`）。
  - 将 `src/content/entities/character/states/character_attack.gd` 的私有缓存变量统一为 `_` 前缀（如 `_command_receiver`、`_ability_controller`）。
  - 将 `character_idle.gd` 中泛化局部名 `type` 调整为 `command_type`，增强可读性。
- 注释与记录补充：
  - 为上述改动点补充职责、兼容性、状态机流程说明。
  - 在 `projectile_manifest.gd` 保留 `target_group` 作为“已弃用兼容字段”，避免旧场景属性失配。

### 2026-03-14（第 2 轮）

- 删除废代码：
  - 删除 `src/framework/components/combat/knockback_component.gd`（全仓库无代码与场景引用，且功能已迁移到 `HitEffectData/HitEffectComponent` 链路）。
- 命名规范化：
  - `src/content/entities/vayne/vayne_visual.gd`
    - `vel` -> `velocity`
    - `flip_target` -> `facing_x`
    - `cmd` -> `command_receiver`
    - `fsm` -> `state_machine`
    - `dir` -> `direction`
  - `src/content/entities/garen/garen_visual.gd`
    - `vel` -> `velocity`
    - `flip_target` -> `facing_x`
- 注释与记录补充：
  - 为 `vayne_visual.gd` 与 `garen_visual.gd` 增补方法职责注释、行为意图注释。
  - 修正 `src/framework/abilities/ability_stats.gd` 中 `knockback_force` 参数说明，标注旧组件链路已弃用。

### 2026-03-14（第 3 轮）

- 命名规范化：
  - `src/framework/entities/entity_visual.gd`
    - `cmd` -> `command_receiver`
    - `fsm` -> `state_machine`
    - `target` -> `target_entity`
    - `anim/frame` -> `anim_name/frame_index`
  - `src/content/entities/character/character_visual.gd`
    - `vel` -> `velocity`
    - `flip_target` -> `facing_x`
  - `src/content/entities/character/states/character_move.gd`
    - 组件缓存统一 `_` 前缀（如 `_command_receiver`、`_pathfinding`、`_mover`）
    - `cmd` -> `current_command`
  - `src/content/entities/character/states/character_chase.gd`
    - 组件缓存统一 `_` 前缀（如 `_command_receiver`、`_ability_controller`、`_mover`）
    - `cmd` -> `current_command`
  - `src/content/entities/character/states/character_attack.gd`
    - `cmd` -> `current_command`
- 注释与可维护性补充：
  - `entity_visual.gd`：补充高优先级动画状态注释，移除无效调试注释分支，统一通过 `get_sprite_node()` 获取精灵节点。
  - 多处局部变量补全显式类型标注（`Vector2`、`Tween`、`Dictionary` 等）。

### 2026-03-14（第 4 轮）

- 删除废代码：
  - 删除 `src/content/scenes/play_scene/play_scene.gd` 中未使用的 `_level_started` 状态字段。
- 命名规范化：
  - `src/content/scenes/play_scene/play_scene.gd`
    - 局部变量 `battle_hud_node/battle_hud` 统一为 `hud_node`，避免与成员 `_battle_hud` 语义混淆。
  - `src/ui/battle_hud/components/spell_button/spell_button.gd`
    - 内部键位变量统一为 `bound_key` 命名。
    - 保留 `binded_key` 兼容别名，避免旧调用点失效。
  - `src/ui/battle_hud/components/spell_bar/spell_bar.gd`
    - 优先使用 `bound_key`，同时兼容旧字段 `binded_key`。
- 注释与可维护性补充：
  - `src/ui/battle_hud/battle_hud.gd` 将施放失败分支中的魔法数字 `3` 替换为 `AbilityController.CastFailReason.COOLDOWN`，提升可读性与重构安全性。

### 2026-03-14（第 5 轮）

- 删除废代码：
  - 删除 `src/framework/entities/entity.gd` 中未被调用的 `_update_z_index()` 兼容遗留函数（当前项目已统一采用父层 `YSort`）。
- 命名规范化：
  - `src/framework/entities/entity.gd`
    - `get_component(type)` 参数名改为 `get_component(component_type)`，避免语义歧义。
    - `initialize_progression_from_entity()` 中成员 `_profession_id` 收敛为局部变量 `profession_id`。
- 注释与记录补充：
  - 新增 `CARRY_OVERFLOW_EXP` 常量（固定为 `false`），替代从未被外部修改的 `_carry_overflow_exp` 字段，显式表达当前“升级后经验清零”规则。

### 2026-03-14（第 6 轮）

- 删除/收敛冗余逻辑：
  - `src/core/autoload/float_text.gd` 将重复的“场景未加载/实例化失败”分支收敛到 `_instantiate_text_instance()` 统一处理。
- 命名与兼容性优化：
  - `src/ui/battle_hud/components/spell_button/spell_button.gd`
    - `bound_key` 命名继续沿用；保留 `binded_key` 兼容别名不变。
    - 在 `_set_bound_key_internal()` 中先清空 `shortcut`，避免键位清空后残留旧快捷键。
  - `src/ui/battle_hud/components/spell_bar/spell_bar.gd`
    - `EventBus.character_ready` 连接增加 `is_connected` 防重保护，避免重复绑定。
- 注释与行为一致性补充：
  - `src/core/autoload/float_text.gd`：`show_buff()` 将 `_custom_animation` 透传给 `show()`，确保旧调用中的自定义动画参数不被静默忽略。

### 2026-03-14（第 7 轮）

- 生命周期清理（信号解绑）：
  - `src/ui/battle_hud/battle_hud.gd`
    - 新增 `_exit_tree()`，断开 EventBus 连接。
    - 增加 `_tracked_ability_controller` 缓存与 `_disconnect_tracked_cast_failed_signal()`，在角色切换/节点退出时断开 `cast_failed`，避免悬挂连接。
  - `src/ui/battle_hud/components/spell_button/spell_button.gd`
    - `_exit_tree()` 断开 `character_energy_changed` 与 `character_ready`。
  - `src/ui/battle_hud/components/spell_bar/spell_bar.gd`
    - 新增 `_exit_tree()`，断开 `character_ready` 与 `skill_upgrade_state_changed`。
  - `src/ui/battle_hud/components/target_info/target_info_panel.gd`
    - 新增 `_exit_tree()`，断开选中事件并清理目标信号绑定。

### 2026-03-14（第 8 轮）

- 生命周期清理（表现层主干）：
  - `src/framework/entities/entity_visual.gd`
    - 新增 `_exit_tree()`，统一执行信号断连。
    - 新增 `_disconnect_entity_signals()`：断开与 `Entity` 的动态连接（受击/死亡/动画请求/FSM变化等）。
    - 新增 `_disconnect_visual_node_signals()`：断开 `AnimatedSprite2D` 与 `WeaponAnimation` 的回调连接。

### 2026-03-14（第 9 轮）

- 生命周期清理（跨系统事件）：
  - `src/framework/components/follow_camera.gd`
    - `screen_shake` 连接增加 `is_connected` 防重保护。
    - 新增 `_exit_tree()` 断开 `screen_shake`。
  - `src/framework/abilities/components/ability_target_searcher.gd`
    - `entity_selected/entity_deselected` 连接增加防重保护。
    - 新增 `_exit_tree()` 断开对应事件。
  - `src/content/entities/character/character.gd`
  - `src/content/entities/garen/garen.gd`
  - `src/content/entities/vayne/vayne.gd`
    - 新增 `_exit_tree()`，断开 `play_cast_ability/request_upgrade_skill` 以及 `health_changed` 的总线同步连接，避免对象释放后残留回调。

### 2026-03-14（第 10 轮）

- 删除废代码（角色实体遗留）：
  - `src/content/entities/character/character.gd`
  - `src/content/entities/garen/garen.gd`
  - `src/content/entities/vayne/vayne.gd`
    - 删除无引用字段 `spawn_location`。
    - 删除无引用空实现 `_handle_input()`（Legacy WASD 占位）。
