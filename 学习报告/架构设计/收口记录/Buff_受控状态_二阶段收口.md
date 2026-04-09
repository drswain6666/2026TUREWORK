# Buff / 受控状态 二阶段收口

## 系统判型
- 类型：事务型系统（Request -> Validate -> Service -> RuntimeState/Event -> UI）。
- 结论：不强制引入完整状态机，先收口入口与共享状态边界。

## 当前收口策略
- 新增统一入口：`BuffRuntimeGateway`。
- 适配调用方：技能组件、投射物命中、消耗品、装备同步，统一经网关申请应用/移除 Buff。
- 保持运行时权威：`BuffComponent` 仍是实际状态持有者，网关只做入口与校验。

## 边界约束
- 外部调用方不再直接 `get_component(BuffComponent)` 后操作。
- 外部调用方不再直接 `apply_buff/remove_buff/remove_buffs_by_source`。
- `BuffComponent` 只承担状态管理，不承担跨系统参数校验。

## 与战斗主链路的关系
- 战斗链路是交互驱动重链路（Intent/Arbiter/StateMachine/Executor）。
- Buff 链路是事务型轻链路（Gateway + Component）。
- 两者共享统一规则：控制边界清晰、数据单向、表现层只消费事实。

## 门禁
- `tools/verify_buff_chain.ps1`
- `tools/buff_chain_gate_checklist.md`
