# Player 重命名为 Character 重构计划

## 概述

将项目中原本想表达"character"（角色）的名称从"player"改为"character"，以更准确地反映其含义。在MOBA游戏中，"player"通常指玩家本身，而"character"指玩家控制的角色实体。

---

## 命名规范

**新命名规范**：
- `Player` → `Character`
- `player` → `character`
- `PLAYER` → `CHARACTER`
- `"player"` 组 → `"character"` 组
- `LAYER_PLAYER` → `LAYER_CHARACTER`

**保留"player"的情况**：
- `PlayerInputController` → `CharacterInputController`（因为确实是玩家输入，但可以重命名以保持一致性）
- `PlayerCommand` → `CharacterCommand`（或保留，因为确实是玩家指令）

---

## 需要修改的文件清单

### 1. 类名和文件重命名

#### 1.1 核心类文件

| 原文件路径 | 新文件路径 | 类名变更 |
|-----------|-----------|---------|
| `src/content/entities/player/player.gd` | `src/content/entities/character/character.gd` | `Player` → `Character` |
| `src/content/entities/player/player.tscn` | `src/content/entities/character/character.tscn` | - |
| `src/content/entities/player/player_visual.gd` | `src/content/entities/character/character_visual.gd` | `PlayerVisual` → `CharacterVisual` |
| `src/framework/stats/player_stats.gd` | `src/framework/stats/character_stats.gd` | `PlayerStats` → `CharacterStats` |
| `src/framework/abilities/components/ability_target_player.gd` | `src/framework/abilities/components/ability_target_character.gd` | `AbilityTargetPlayer` → `AbilityTargetCharacter` |
| `src/ui/hud/player_health_bar.gd` | `src/ui/hud/character_health_bar.gd` | `PlayerHealthBar` → `CharacterHealthBar` |
| `src/ui/hud/player_health_bar.tscn` | `src/ui/hud/character_health_bar.tscn` | - |

#### 1.2 状态类文件

| 原文件路径 | 新文件路径 | 类名变更 |
|-----------|-----------|---------|
| `src/content/entities/player/states/player_attack.gd` | `src/content/entities/character/states/character_attack.gd` | `PlayerAttackState` → `CharacterAttackState` |
| `src/content/entities/player/states/player_idle.gd` | `src/content/entities/character/states/character_idle.gd` | `PlayerIdleState` → `CharacterIdleState` |
| `src/content/entities/player/states/player_move.gd` | `src/content/entities/character/states/character_move.gd` | `PlayerMoveState` → `CharacterMoveState` |
| `src/content/entities/player/states/player_chase.gd` | `src/content/entities/character/states/character_chase.gd` | `PlayerChaseState` → `CharacterChaseState` |

#### 1.3 组件文件（可选重命名）

| 原文件路径 | 新文件路径 | 类名变更 | 说明 |
|-----------|-----------|---------|------|
| `src/content/entities/player/components/player_input_controller.gd` | `src/content/entities/character/components/character_input_controller.gd` | `PlayerInputController` → `CharacterInputController` | 可选：保留PlayerInputController也可以 |

#### 1.4 命令类文件（可选重命名）

| 原文件路径 | 新文件路径 | 类名变更 | 说明 |
|-----------|-----------|---------|------|
| `src/core/command/player_command.gd` | `src/core/command/character_command.gd` | `PlayerCommand` → `CharacterCommand` | 可选：保留PlayerCommand也可以 |

---

### 2. 目录结构变更

#### 2.1 实体目录

```
原结构：
src/content/entities/player/
  ├── components/
  │   └── player_input_controller.gd
  ├── states/
  │   ├── player_attack.gd
  │   ├── player_idle.gd
  │   ├── player_move.gd
  │   └── player_chase.gd
  ├── player.gd
  ├── player.tscn
  └── player_visual.gd

新结构：
src/content/entities/character/
  ├── components/
  │   └── character_input_controller.gd (或保留player_input_controller.gd)
  ├── states/
  │   ├── character_attack.gd
  │   ├── character_idle.gd
  │   ├── character_move.gd
  │   └── character_chase.gd
  ├── character.gd
  ├── character.tscn
  └── character_visual.gd
```

#### 2.2 资源目录

```
原结构：
resources/stats/players/
  ├── garen.tres
  ├── vayne.tres
  └── player_basic.tres

新结构：
resources/stats/characters/
  ├── garen.tres
  ├── vayne.tres
  └── character_basic.tres (可选重命名)
```

---

### 3. 代码修改清单

#### 3.1 类名引用修改

**文件：`src/content/entities/garen/garen.gd`**
```gdscript
# 修改前
var garen_stats: PlayerStats:
    get: return stats as PlayerStats

# 修改后
var garen_stats: CharacterStats:
    get: return stats as CharacterStats
```

**文件：`src/content/entities/vayne/vayne.gd`**
```gdscript
# 修改前
var vayne_stats: PlayerStats:
    get: return stats as PlayerStats

# 修改后
var vayne_stats: CharacterStats:
    get: return stats as CharacterStats
```

**文件：`src/content/entities/player/player.gd` → `src/content/entities/character/character.gd`**
```gdscript
# 修改前
class_name Player
extends Entity

var player_stats: PlayerStats:
    get: return stats as PlayerStats

# 修改后
class_name Character
extends Entity

var character_stats: CharacterStats:
    get: return stats as CharacterStats
```

#### 3.2 组名修改

**需要修改的文件**：
- `src/content/entities/character/character.gd`（原player.gd）
- `src/content/entities/garen/garen.gd`
- `src/content/entities/vayne/vayne.gd`

```gdscript
# 修改前
add_to_group("player")

# 修改后
add_to_group("character")
```

**查找"player"组的代码**：
- `src/ui/hud/debug_stat_panel.gd`
- `src/ui/hud/spell_bar/spell_bar.gd`
- `src/framework/entities/enemy.gd`
- `src/content/scenes/play_scene/play_scene.gd`
- `src/ui/hud/buff_bar/buff_bar.gd`
- `src/ui/hud/player_health_bar.gd`（将改为character_health_bar.gd）
- `src/framework/abilities/components/ability_target_player.gd`（将改为ability_target_character.gd）

```gdscript
# 修改前
var player = get_tree().get_first_node_in_group("player")

# 修改后
var character = get_tree().get_first_node_in_group("character")
```

#### 3.3 碰撞层常量修改

**文件：`src/core/collision_config.gd`**
```gdscript
# 修改前
const LAYER_PLAYER = 2         # 第 2 格：英雄实体

# 修改后
const LAYER_CHARACTER = 2      # 第 2 格：角色实体
```

**需要更新所有引用 `LAYER_PLAYER` 的文件**：
- `src/content/entities/character/character.gd`
- `src/content/entities/garen/garen.gd`
- `src/content/entities/vayne/vayne.gd`
- `src/framework/entities/enemy.gd`
- `src/framework/components/combat/hitbox.gd`
- `src/framework/components/combat/hurtbox.gd`
- `src/framework/components/combat/hitbox_spawner.gd`
- `src/framework/components/range_indicator.gd`
- `src/content/entities/character/components/character_input_controller.gd`（原player_input_controller.gd）

```gdscript
# 修改前
collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_PLAYER)
collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_PLAYER, ...])

# 修改后
collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_CHARACTER, ...])
```

#### 3.4 变量名修改

**文件：`src/framework/entities/enemy.gd`**
```gdscript
# 修改前
var player: Node2D
player = get_tree().get_first_node_in_group("player") as Node2D

# 修改后
var character: Node2D
character = get_tree().get_first_node_in_group("character") as Node2D
```

**文件：`src/content/scenes/play_scene/play_scene.gd`**
```gdscript
# 修改前
var _current_player: Node = null
var existing_player = get_tree().get_first_node_in_group("player")
_current_player = existing_player
_current_player.name = "player"

# 修改后
var _current_character: Node = null
var existing_character = get_tree().get_first_node_in_group("character")
_current_character = existing_character
_current_character.name = "character"
```

**文件：`src/ui/hud/spell_bar/spell_bar.gd`**
```gdscript
# 修改前
var _last_player: Entity = null
func _on_player_ready(player: Entity) -> void:
    _last_player = player

# 修改后
var _last_character: Entity = null
func _on_character_ready(character: Entity) -> void:
    _last_character = character
```

**文件：`src/ui/hud/debug_stat_panel.gd`**
```gdscript
# 修改前
var _player: Node = null
func _on_player_ready(player: Node) -> void:
    _player = player

# 修改后
var _character: Node = null
func _on_character_ready(character: Node) -> void:
    _character = character
```

**文件：`src/ui/hud/buff_bar/buff_bar.gd`**
```gdscript
# 修改前
var _player: Node = null
func _on_player_ready(player: Node) -> void:
    _player = player

# 修改后
var _character: Node = null
func _on_character_ready(character: Node) -> void:
    _character = character
```

**文件：`src/framework/components/range_indicator.gd`**
```gdscript
# 修改前
@onready var player: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
var input = NodeUtils.get_child_of_type(player, PlayerInputController, true)

# 修改后
@onready var character: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
var input = NodeUtils.get_child_of_type(character, CharacterInputController, true)
```

**文件：`src/content/entities/character/components/character_input_controller.gd`**（原player_input_controller.gd）
```gdscript
# 修改前
@onready var player: Node = owner
command_receiver = player.get_component(CommandReceiverComponent)

# 修改后
@onready var character: Node = owner
command_receiver = character.get_component(CommandReceiverComponent)
```

#### 3.5 EventBus 信号修改

**文件：`src/core/autoload/event_bus.gd`**
```gdscript
# 修改前
# ========== 玩家相关信号 ==========
signal player_ready(player: Node)
signal player_health_changed(current_health: float, max_health: float)
signal player_stat_changed(stat_type: int, old_value: float, new_value: float)

# 修改后
# ========== 角色相关信号 ==========
signal character_ready(character: Node)
signal character_health_changed(current_health: float, max_health: float)
signal character_stat_changed(stat_type: int, old_value: float, new_value: float)
```

**需要更新所有监听这些信号的文件**：
- `src/content/entities/character/character.gd`
- `src/content/entities/garen/garen.gd`
- `src/content/entities/vayne/vayne.gd`
- `src/ui/hud/debug_stat_panel.gd`
- `src/ui/hud/spell_bar/spell_bar.gd`
- `src/ui/hud/buff_bar/buff_bar.gd`
- `src/ui/hud/character_health_bar.gd`（原player_health_bar.gd）

```gdscript
# 修改前
EventBus.player_ready.connect(_on_player_ready)
EventBus.player_ready.emit(self)
EventBus.player_health_changed.emit(curr, m)

# 修改后
EventBus.character_ready.connect(_on_character_ready)
EventBus.character_ready.emit(self)
EventBus.character_health_changed.emit(curr, m)
```

#### 3.6 字符串常量修改（team="Player"）

**需要修改的文件**：
- `src/content/entities/character/character.tscn`
- `src/content/entities/garen/garen.tscn`
- `src/content/entities/vayne/vayne.tscn`
- `src/framework/components/combat/hitbox.gd`
- `src/framework/components/combat/hurtbox.gd`
- `src/framework/components/combat/hitbox_spawner.gd`
- `src/content/manifestation/slash/slash_manifest.gd`
- `src/content/manifestation/judgment_sword/judgment_sword_manifest.gd`
- `src/framework/abilities/base/projectile_manifest.gd`

```gdscript
# 修改前
team = "Player"
if team == "Player":
    hitbox.team = "Enemy" if caster_team == "Player" else "Player"

# 修改后
team = "Character"
if team == "Character":
    hitbox.team = "Enemy" if caster_team == "Character" else "Character"
```

#### 3.7 资源文件路径修改

**需要修改的场景文件**（.tscn）：
- `src/content/entities/garen/garen.tscn`
- `src/content/entities/vayne/vayne.tscn`
- `src/content/entities/character/character.tscn`（原player.tscn）
- `src/content/scenes/play_scene/play_scene.tscn`

**资源路径变更**：
```gdscript
# 修改前
path="res://resources/stats/players/garen.tres"
path="res://resources/stats/players/vayne.tres"
path="res://src/content/entities/player/states/player_attack.gd"
path="res://src/content/entities/player/components/player_input_controller.gd"

# 修改后
path="res://resources/stats/characters/garen.tres"
path="res://resources/stats/characters/vayne.tres"
path="res://src/content/entities/character/states/character_attack.gd"
path="res://src/content/entities/character/components/character_input_controller.gd"
```

#### 3.8 注释和文档修改

**需要更新的文档**：
- `学习报告/架构设计/实体系统架构.md`
- `学习报告/架构设计/数据驱动架构.md`
- `学习报告/英雄案例/盖伦实现指南.md`
- `学习报告/英雄案例/薇恩实现指南.md`
- `学习报告/规范协议/物理碰撞规范.md`

**代码注释修改**：
- 所有文件中的注释提到"玩家实体"的地方改为"英雄实体"
- 所有文件中的注释提到"Player"的地方改为"Character"

---

## 修改优先级

### 高优先级（核心功能）

1. **类名和文件重命名**
   - `Player` → `Character`
   - `PlayerStats` → `CharacterStats`
   - 状态类重命名

2. **组名修改**
   - `"player"` → `"character"`

3. **碰撞层常量**
   - `LAYER_PLAYER` → `LAYER_CHARACTER`

4. **EventBus 信号**
   - `player_ready` → `character_ready`
   - `player_health_changed` → `character_health_changed`
   - `player_stat_changed` → `character_stat_changed`

### 中优先级（变量和引用）

5. **变量名修改**
   - `player` → `character`
   - `_current_player` → `_current_character`
   - `player_stats` → `character_stats`

6. **字符串常量**
   - `team = "Player"` → `team = "Character"`

### 低优先级（可选）

7. **组件和命令类重命名**
   - `PlayerInputController` → `CharacterInputController`（可选）
   - `PlayerCommand` → `CharacterCommand`（可选）

8. **目录结构重组**
   - `src/content/entities/player/` → `src/content/entities/character/`
   - `resources/stats/players/` → `resources/stats/characters/`

9. **文档更新**
   - 更新所有相关文档

---

## 实施步骤

### 阶段一：核心类重命名（必须）

1. 重命名 `Player` 类为 `Character`
   - 修改 `player.gd` → `character.gd`
   - 更新类名和所有引用

2. 重命名 `PlayerStats` 为 `CharacterStats`
   - 修改 `player_stats.gd` → `character_stats.gd`
   - 更新所有类型引用

3. 更新组名
   - 将所有 `add_to_group("player")` 改为 `add_to_group("character")`
   - 将所有 `get_first_node_in_group("player")` 改为 `get_first_node_in_group("character")`

4. 更新碰撞层常量
   - `LAYER_PLAYER` → `LAYER_CHARACTER`
   - 更新所有引用

### 阶段二：信号和变量（必须）

5. 更新 EventBus 信号
   - 重命名信号
   - 更新所有监听和发送

6. 更新变量名
   - 将所有 `player` 变量改为 `character`
   - 更新所有引用

### 阶段三：状态类和组件（必须）

7. 重命名状态类
   - `PlayerAttackState` → `CharacterAttackState`
   - `PlayerIdleState` → `CharacterIdleState`
   - `PlayerMoveState` → `CharacterMoveState`
   - `PlayerChaseState` → `CharacterChaseState`

8. 重命名组件类
   - `AbilityTargetPlayer` → `AbilityTargetCharacter`
   - `PlayerHealthBar` → `CharacterHealthBar`
   - `PlayerInputController` → `CharacterInputController`（可选）

### 阶段四：目录和资源（建议）

9. 重组目录结构
   - 移动 `player/` 目录到 `character/`
   - 移动 `resources/stats/players/` 到 `resources/stats/characters/`

10. 更新资源文件路径
    - 更新所有 .tscn 文件中的资源路径引用

### 阶段五：文档和清理（可选）

11. 更新文档
    - 更新所有相关文档

12. 清理和测试
    - 运行游戏测试
    - 检查是否有遗漏的引用

---

## 注意事项

### 1. 保留"player"的情况

以下情况可以保留"player"命名：
- `play_scene.gd`：游戏场景，可以保留
- `PlayerInputController`：可选重命名为 `CharacterInputController`（保持一致性）
- `PlayerCommand`：可选重命名为 `CharacterCommand`（保持一致性）

### 2. 向后兼容

如果需要保持向后兼容，可以考虑：
- 保留旧的组名一段时间
- 同时支持新旧命名
- 逐步迁移

### 3. Git 操作

**建议使用 Git 的重命名功能**：
```bash
# 重命名文件（Git会识别为重命名）
git mv src/content/entities/player/player.gd src/content/entities/character/character.gd
git mv src/framework/stats/player_stats.gd src/framework/stats/character_stats.gd
```

### 4. 测试检查清单

- [ ] 游戏可以正常启动
- [ ] 角色可以正常生成
- [ ] UI可以正常显示角色信息
- [ ] 敌人可以找到角色
- [ ] 技能可以正常释放
- [ ] 碰撞检测正常
- [ ] 信号连接正常

---

## 影响范围统计

### 文件数量

- **类文件**：约 15 个文件需要重命名
- **场景文件**：约 5 个文件需要更新路径
- **资源文件**：约 3 个目录需要移动
- **代码文件**：约 49 个文件需要修改引用

### 代码行数

- **类名修改**：约 10 处
- **组名修改**：约 10 处
- **变量名修改**：约 30 处
- **信号修改**：约 15 处
- **碰撞层修改**：约 20 处
- **字符串常量修改**：约 10 处

---

## 风险评估

### 高风险项

1. **组名修改**：如果遗漏某个查找"player"组的地方，会导致功能失效
2. **信号重命名**：如果遗漏某个信号监听，会导致UI不更新
3. **碰撞层修改**：如果遗漏某个碰撞层引用，会导致碰撞检测失效

### 中风险项

1. **变量名修改**：如果遗漏某个变量引用，会导致编译错误（容易发现）
2. **类名修改**：如果遗漏某个类型引用，会导致编译错误（容易发现）

### 低风险项

1. **目录结构重组**：主要是路径更新，不影响功能
2. **文档更新**：不影响代码功能

---

## 建议

1. **分阶段实施**：先完成核心类重命名，再逐步修改引用
2. **使用IDE重构功能**：使用Godot的重构功能可以自动更新大部分引用
3. **充分测试**：每个阶段完成后都要测试
4. **保留备份**：在Git中创建分支进行重构

---

**文档版本**：v2.0  
**创建日期**：2026年1月27日  
**更新日期**：2026年1月27日  
**更新说明**：将命名从"Hero"改为"Character"，使用更中性的命名
