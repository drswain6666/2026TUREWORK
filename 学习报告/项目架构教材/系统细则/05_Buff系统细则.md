# Buff 系统细则

## 类型
交互驱动型（中等重量）。

## 核心目标
在不接管战斗主状态机的前提下，统一管理实体受控状态（Buff）的申请、仲裁、生命周期与效果执行，保证入口一致、结果可观测、规则与表现分离。

## 核心链路
`触发源(技能/事件) -> BuffRuntimeGateway -> BuffComponent -> BuffInstance/BuffEffect`

## 架构节点职责（不看代码版）
- 触发源（技能/事件）：只提交“申请添加/移除 Buff”的意图，不直接改 Buff 运行时状态。
- BuffRuntimeGateway（入口仲裁层）：
  - 主要仲裁：目标是否有效、是否具备 BuffComponent、BuffData 或 buff_id 是否合法。
  - 主要产出：统一结果结构（`ok/reason/instance/component`），让上层可观测失败原因。
- BuffComponent（权威状态容器）：
  - 主要职责：维护实体当前 Buff 集合、处理新增/移除、推进持续时间、按来源批量清理。
  - 主要仲裁：重复应用时的重入策略（刷新/延长/叠层/独立实例/拒绝）。
- BuffInstance（单实例生命周期）：
  - 主要职责：维护单个 Buff 的层数、剩余时间、过期与移除流程。
  - 关键保证：效果实例隔离，避免多个 Buff 实例共享可变状态。
- BuffEffect（执行层）：
  - 主要职责：执行具体效果（属性、持续、视觉等）的 `apply/tick/remove`。
  - 边界约束：不反向接管战斗主状态机，不承担仲裁决策。

## 关键代码
- 网关：`src/framework/buffs/buff_runtime_gateway.gd`
- 组件：`src/framework/buffs/buff_component.gd`
- 实例：`src/framework/buffs/buff_instance.gd`
- 效果基类：`src/framework/buffs/buff_effect.gd`

## 关键函数
- `BuffRuntimeGateway.try_apply()`
- `BuffRuntimeGateway.try_remove()`
- `BuffRuntimeGateway.remove_by_source()`
- `BuffComponent.apply_buff()`
- `BuffComponent.remove_buff()`

## 逻辑步骤
1. 技能或事件发起 Buff 变更意图（apply/remove）。  
2. Gateway 先做入口仲裁（目标/组件/数据合法性），并返回结构化结果。  
3. BuffComponent 受理通过的请求，维护权威运行时状态，并处理重入策略。  
4. BuffInstance 推进生命周期（初始化、逐帧、过期、强制移除）。  
5. BuffEffect 执行具体效果并在结束时清理。  

## 当前仲裁重点
- 入口合法性仲裁：目标有效、组件存在、数据完整。  
- 重复应用仲裁：按 `stack_behavior` 决定刷新、延长、叠层、独立或拒绝。  
- 清理仲裁：按 `buff_id` 或 `source` 精准移除，避免旁路改状态。  

## 常见改动注意
- 业务层尽量走 `BuffRuntimeGateway`，不要到处直调 `BuffComponent`。  
- 新增 Buff 效果时，先确认是否影响主控制链路，再决定是否入门禁场景。  
- 新增“能否施加/能否驱散”规则时，优先放在 Gateway/Component 的仲裁路径，不要塞进表现层。  
