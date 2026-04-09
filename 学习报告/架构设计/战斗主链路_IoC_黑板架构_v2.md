# 战斗主链路 IoC + 黑板架构（执行版）

## 1. 非技术说明（门卫比喻 + 项目映射）
把战斗系统理解成一个“门卫大管家”：

- 玩家输入、怪物 AI、技能按钮都只能先提“我要做什么”（`CombatIntent`）。
- 门卫（`CombatArbiter`）先判定是否合法，非法就给出拒绝原因。
- 通过后进入状态机（`CombatActorStateMachine`）决定当前控制状态。
- 最后由执行器（`CombatCommandExecutor` + `AbilityController`）做具体动作。

关键点：状态机只负责“该做什么”，执行器才负责“怎么做”。

## 2. 技术总览图
![战斗主链路总览图](assets/combat_ioc_main_chain.png)
![战斗黑板读写图](assets/combat_blackboard_flow.png)
![战斗时序图](assets/combat_main_sequences.png)

统一链路：

`InputSource -> CombatIntent -> CombatArbiter -> CombatCommand -> CombatActorStateMachine -> CombatCommandExecutor -> Presentation`

## 3. 职责边界表（谁能做什么 / 禁止什么）
| 模块 | 能做什么 | 禁止什么 |
|---|---|---|
| Input/UI/AI | 仅提交 `CombatIntent` | 直调施法执行、直改控制状态 |
| CombatArbiter | 合法性、互斥、拒绝原因 | 直接执行动作 |
| CombatActorStateMachine | 唯一控制状态迁移、控制权归属 | 绕过命令直接驱动表现 |
| CombatCommandExecutor | 执行已批准命令 | 反向做策略裁决 |
| AbilityController | 底层施法执行 | 作为外部主入口 |
| CombatBlackboard | 承载共享运行时事实 | 承载策略逻辑 |
| 兼容层（CommandReceiver 等） | 只读桥接 | 重新成为权威入口 |

## 4. 兼容层退场表
| 阶段 | 状态 | 说明 |
|---|---|---|
| Phase A | 已完成 | 输入/AI/UI 统一提交 `CombatIntent`，主链路收口。 |
| Phase B | 进行中 | 旧桥接层仅只读，目标搜索器改读权威状态。 |
| Phase C | 待完成 | 删除 `PlayerCommand` 主职责、解绑 `CommandReceiverComponent` 主链路地位。 |

本轮已落地：

- `AbilityApproachRuntime` 不再直调 `trigger_ability`，改为写黑板后重新提交 cast intent。
- `Enemy.gd` legacy fallback AI 已移除，避免双协议并存。
- `CombatBlackboard` 已引入并接入目标、锁定技能、拒绝原因、阻塞时间等共享事实。

## 5. 回归验收清单
- 玩家移动、攻击移动、锁敌普攻都经过 `CombatIntent`。
- 技能按钮施法不绕过 `CombatArbiter`。
- 怪物追击施法不依赖 legacy fallback。
- `STOP/CAST/RECOVERY` 无命令残留导致卡死。
- `combat_intent_rejected` 可通过事件 + 日志 + 黑板观察。
- headless 回归仅走 `--headless --path ... --quit` 稳定路径。

## 6. 第二阶段固化补充
- 黑板契约文档：`学习报告/架构设计/专题/战斗黑板契约.md`
- 行为门禁清单：`学习报告/架构设计/专题/战斗主链路_行为门禁清单.md`
- 结构门禁脚本：`tools/verify_combat_main_chain.ps1`
- 行为门禁脚本：`tools/verify_combat_behavior_gate.ps1`
