# Combat Behavior Gate Checklist

This checklist is the behavior track of the combat dual-gate.

## Scenario A: Auto Attack
- Character stays idle with no manual input.
- Valid enemy enters basic-attack range.
- Expect: auto chase/attack chain starts and lands hits.

## Scenario B: Active Cast
- Trigger a skill from UI or bound key.
- Expect: request flows through Intent -> Arbiter -> Command -> Executor.

## Scenario C: Enemy Chase Cast
- Enemy senses target and locks a skill.
- Expect: enemy submits AI cast intent and executes after arbitration.

## Scenario D: Command Residue Recovery
- Trigger STOP/CAST/RECOVERY transitions.
- Expect: command can return to idle-decision state, no permanent lock.

## Scenario E: Reject Reason Observable
- Trigger a rejected intent (cooldown/invalid target/resource shortage).
- Expect: reject reason is visible in event stream and blackboard snapshot.

## Scenario F: Stun Payload Ownership
- Configure one skill/manifest `HitEffectComponent.stun_duration = 1.0`.
- Keep its `HitEffectData` at the same reaction tier but with no stun field.
- Expect: target enters stun for configured duration, and changing only visual hit-effect resource does not alter stun duration.
