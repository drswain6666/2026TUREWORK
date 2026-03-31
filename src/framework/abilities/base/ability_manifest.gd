## 技能表现层基类 (Ability Manifest)
##
## 技能在场景中的表现体（特效、弹道、斩击等）的基类。
## [br]由 [Ability] 或 [AbilitySpawnManifest] 等组件在激活时实例化，并传入 [AbilityContext]。
## [br][br]
## [b]数据准则（与项目 Excel → .tres 管线一致）：[/b]
## [br]• [b]技能本体[/b]（冷却、射程、能量、[member AbilityStats.damage_strategy]、部分非投射物 [code]parameters[/code] 等）以 [AbilityStats] .tres 为权威，Excel 导表同步。
## [br]• [b]子弹 / 抛物线手雷等表现体[/b]：飞行时间、速度、爆炸范围、溅射几何、贴图等由[b]各自 Manifest 场景[/b] [code]@export[/code] 配置，[b]不得[/b]从技能 [code]parameters[/code] 覆盖（[ProjectileManifest]、[ThrownBombManifest]、[ProjectileSplashKnockbackManifest]）。技能只负责绑定 [code]manifest_scene[/code]。
## [br]• [AbilitySpawnManifest] 的持续时间等技能生命周期仍可读 [code]parameters.duration[/code]（与投射物运动参数区分）。
## [br]• Buff 见 [BuffRepository]（[code]resources/stats/buffs/**/*.tres[/code]）。
## [br][br]
## [b]职责：[/b]
## [br]• 持有 context，供 HitboxSpawner 等子节点获取施法者与目标
## [br]• 子类重写 _activate() 实现具体表现（播放动画、生成 Hitbox 等）
## [br][br]
## [b]调用时机：[/b]
## [br]Ability 或 AbilitySpawnManifest 在技能激活时调用 [method activate]，
## [br]传入当前 [AbilityContext]，子类在 _activate 中完成表现逻辑。
class_name AbilityManifest
extends Node2D

## 当前技能上下文（施法者、目标、技能引用等），由 activate() 传入，供子节点使用
var context: AbilityContext

## 由技能系统调用，传入上下文并执行表现逻辑
func activate(p_context: AbilityContext):
	self.context = p_context
	_activate(p_context)

## 子类重写以实现具体表现（动画、Hitbox 生成等）
func _activate(_context: AbilityContext):
	pass
