# Combat Legacy Retirement Plan

## Scope
- `AbilityController.trigger_ability_by_idx`
- `AbilityController.trigger_ability_by_slot`
- `AbilityController.trigger_ability`

These APIs are migration-compatible only. The authoritative path remains:
`Intent -> Arbiter -> Command -> Executor`.

## Timeline
- Marked deprecated: 2026-04-09
- Remove after: 2026-06-30

## Gate requirement
- Main-chain verification must ensure:
  - deprecation flag exists in `AbilityController`
  - removal date exists in `AbilityController`
  - this retirement plan exists
