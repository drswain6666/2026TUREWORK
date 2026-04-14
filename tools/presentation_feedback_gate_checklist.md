# Presentation Feedback Gate Checklist

Scenario A: Hero Select and Home UI Audio Path
- Enter `Home` and hover/click menu buttons.
- Enter `HeroSelect` and hover/click hero buttons.
- Confirm UI sounds are audible and emitted through `AudioEventBus`.

Scenario B: Battle HUD UI Audio Path
- In battle, open next-wave confirm and press confirm/cancel.
- Hover and click skill buttons.
- Confirm button UI sounds are routed through `AudioEventBus`.

Scenario C: FloatText Semantic Audio
- Trigger cast fail hints (`cooldown`, `energy`, `no target`).
- Trigger item pickup and inventory full.
- Trigger level up float text.
- Confirm semantic float-text audio plays with no rapid-fire spam.

Scenario D: Combat SFX Path
- Trigger hurt/death/projectile hit/footstep sounds.
- Confirm SFX still plays after routing to `AudioEventBus`.

Scenario E: Player Hit Feedback Path
- Let the player receive `LIGHT`, `MEDIUM`, and `HEAVY` hits.
- Verify `HitEffectData` inspector focuses on semantic tier (legacy shake/flash compatibility fields stay hidden).
- Confirm white flash count changes with the hit reaction tier.
- Confirm hurt SFX is not double-played and respects cooldown under multi-hit pressure.
- Confirm screen shake is applied only for the player camera and fully recenters after each hit.
- Confirm the red peripheral vignette flashes on enemy hits and fades without persisting tint; resize the window and confirm the clear center stays circular (no aspect stretch).
- Trigger a DoT / sustained damage case with `suppress_hit_particles = true`.
- Confirm DoT does not trigger the extra player flash/shake path when the profile ignores DoT.
- Temporarily use an AUTO-tier `HitEffectData` in debug and confirm it still maps to a sensible player reaction.
