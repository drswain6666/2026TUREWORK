# HitboxSpawner 使用指南

## 1. 系统概述
`HitboxSpawner` 是本项目战斗系统的核心组件之一，负责在运行时动态生成伤害判定盒（Hitbox）。它将“物理形状绘制”与“战斗逻辑结算”进行了解耦，并支持“意图驱动”的阵营识别机制。

### 核心优势
*   **可视化编辑**：在编辑器中实时预览碰撞区域，无需盲调坐标。
*   **意图识别**：配置一次“敌对任务”，即可自动适应玩家或怪物施法的不同场景。
*   **动态生成**：运行时动态创建物理节点，避免资源冲突，支持数据驱动的参数覆盖。

---

## 2. 核心参数说明

### Combat Config (战斗配置)
*   **Damage (伤害)**: 基础伤害值。若关联了 `AbilityStats`，会被配置表数值覆盖。
*   **Knockback (击退)**: 击退力度。
*   **Target Team Mode (触发阵营模式)**:
    *   `OPPONENT` (敌对)：**推荐**。自动攻击与施法者相反的阵营（玩家打怪，怪打玩家）。
    *   `ALLY` (友方)：攻击相同阵营（常用于治疗或辅助逻辑）。
    *   `ALL` (全部)：无差别攻击，所有带 Hurtbox 的单位都会被击中。

### Shape Config (形状配置)
*   **Shape Type**:
    *   `SECTOR` (扇形)：适用于近战挥砍、波形攻击。
    *   `CIRCLE` (圆形)：适用于爆炸、光环、法术落点。
    *   `RECTANGLE` (矩形)：适用于冲刺、激光、飞行道具。
*   **Center Offset**: 相对于父节点的坐标偏移（X轴正方向为前方）。
*   **Rotation Offset Deg**: 形状的旋转角度修正。

### Dimensions (尺寸参数)
*   **Radius**: 扇形和圆形的半径。
*   **Sector Angle**: 扇形张开的角度（0-360度）。
*   **Rect Size**: 矩形的长度和宽度。

---

## 3. 工作流指南

### 第一步：场景挂载
在技能的表现层预制体（如 `fireball_manifest.tscn`）中，添加一个 `HitboxSpawner` 节点。

### 第二步：编辑器调节
在 Inspector 面板中调整形状和大小。此时你会看到场景中出现**青色透明**的预览区域。根据美术特效的范围精确匹配这个预览区域。

### 第三步：代码触发
在 Manifest 的脚本中，获取引用并调用 `spawn_hitbox` 方法：

```gdscript
@onready var spawner = $HitboxSpawner

func _activate(context: AbilityContext):
    # 1. (可选) 从 Stats 同步最新的伤害数值
    spawner.damage = context.ability.stats.parameters.get("damage", 10.0)
    
    # 2. 识别施法者阵营并生成
    var caster_team = _get_team(context.caster)
    spawner.spawn_hitbox(caster_team)
```

---

## 4. 注意事项
1.  **节点层级**：`HitboxSpawner` 本身不具备位移逻辑，它生成的 `Hitbox` 会作为它的子节点。因此，请确保 `HitboxSpawner` 挂载在会随特效一起移动的节点下。
2.  **预览与实战**：编辑器中的青色区域仅为辅助线，不参与物理检测。只有运行时生成的红色/蓝色（取决于 Debug 菜单设置）区域才是真实的物理判定。
3.  **Visible Collision Shapes**：若要在测试时看到判定区域，必须在 Godot 调试菜单中开启“显示碰撞形状”。
