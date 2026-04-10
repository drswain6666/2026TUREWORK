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
