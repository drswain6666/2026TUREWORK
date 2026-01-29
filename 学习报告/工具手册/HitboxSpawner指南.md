# 工具手册：HitboxSpawner 使用指南

## 1. 概述
`HitboxSpawner` 是战斗系统的核心组件，负责在运行时动态生成伤害判定盒（Hitbox）。它将"物理形状绘制"与"战斗逻辑结算"进行了解耦，并支持"意图驱动"的阵营识别机制。

### 核心优势
*   **可视化编辑**: 在编辑器中实时预览碰撞区域，无需盲调坐标
*   **意图识别**: 配置一次"敌对任务"，即可自动适应玩家或怪物施法的不同场景
*   **动态生成**: 运行时动态创建物理节点，避免资源冲突

## 2. 核心参数

### Combat Config（战斗配置）
| 参数 | 说明 |
|------|------|
| 伤害 | 由技能侧的 **AbilityStats.damage_strategy**（DamageCalculationStrategy）或 Hitbox 的 damage_strategy 提供；Spawner 不再单独配置基础伤害 |
| `Knockback` | 击退力度 |
| `Target Team Mode` | 触发阵营模式 |

**Target Team Mode 选项**:
*   `OPPONENT`（敌对）: **推荐**。自动攻击与施法者相反的阵营
*   `ALLY`（友方）: 攻击相同阵营（用于治疗或辅助逻辑）
*   `ALL`（全部）: 无差别攻击

### Shape Config（形状配置）
| 参数 | 说明 |
|------|------|
| `Shape Type` | 形状类型 |
| `Center Offset` | 相对于父节点的坐标偏移（X轴正方向为前方） |
| `Rotation Offset Deg` | 形状的旋转角度修正 |

**Shape Type 选项**:
*   `SECTOR`（扇形）: 适用于近战挥砍、波形攻击
*   `CIRCLE`（圆形）: 适用于爆炸、光环、法术落点
*   `RECTANGLE`（矩形）: 适用于冲刺、激光、飞行道具

### Dimensions（尺寸参数）
| 参数 | 说明 |
|------|------|
| `Radius` | 扇形和圆形的半径 |
| `Sector Angle` | 扇形张开的角度（0-360度） |
| `Rect Size` | 矩形的长度和宽度 |

## 3. 使用流程

### 步骤一：场景挂载
在技能的表现层预制体（如 `fireball_manifest.tscn`）中，添加一个 `HitboxSpawner` 节点。

### 步骤二：编辑器调节
在 Inspector 面板中调整形状和大小。场景中会出现**青色透明**的预览区域，根据美术特效的范围精确匹配。

### 步骤三：代码触发

```gdscript
@onready var spawner = $HitboxSpawner

func _activate(context: AbilityContext):
    # 识别施法者阵营并生成
    var caster_team = _get_team(context.caster)
    spawner.spawn_hitbox(caster_team)
```

## 4. 关键文件

| 文件 | 职责 |
|------|------|
| `src/framework/components/combat/hitbox_spawner.gd` | Hitbox 生成器 |
| `src/framework/components/combat/hitbox.gd` | Hitbox 实体 |
| `src/framework/components/combat/hurtbox.gd` | Hurtbox 受击盒 |
| `src/framework/components/combat/damage_component.gd` | 伤害组件 |

## 5. 注意事项

*   **节点层级**: `HitboxSpawner` 生成的 `Hitbox` 会作为其子节点，请确保挂载在会随特效一起移动的节点下
*   **预览与实战**: 编辑器中的青色区域仅为辅助线，不参与物理检测。只有运行时生成的区域才是真实的物理判定
*   **Visible Collision Shapes**: 若要在测试时看到判定区域，必须在 Godot 调试菜单中开启"显示碰撞形状"

## 6. 常见问题

### Q: 编辑器预览正常但运行时不触发伤害？
*   检查 `Target Team Mode` 是否正确配置
*   检查施法者是否有正确的 `team` 属性

### Q: 伤害数值与配置不符？
*   检查 `DamageComponent.damage_amount` 的值
*   确保 DamageComponent 正确挂载在技能场景中
