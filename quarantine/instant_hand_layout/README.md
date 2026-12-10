# Instant hand layout — quarantined

Status: retired at the user's request on 2026-12-10. Hand cards now move with
the damped spring system: `set_motion_target()` / `_advance_motion()` in
`scripts/ui/VisualCard.gd` and the pose carry-over in
`scripts/Other/CombatMockGame.gd` `draw_hand()` / `_layout_fan()`. No active
scene or script references this folder.

This archive preserves two things:

- `instant_hand_layout.snippet.gd.quarantined`: the pre-spring "old way".
  `_layout_fan()` wrote `position` / `rotation_degrees` directly, hit bands
  were anchored to the live position, and a hand hover showed only the large
  preview popup (no lift, no z-order change). Every relayout and fan rebuild
  popped cards into place.
- `ab_test_toggle.snippet.gd.quarantined`: the A/B harness that was used to
  compare instant vs. spring side by side — a practice-mode "Card Motion:
  Instant / Spring" corner button, `user://settings.cfg` persistence, and the
  static gate in `VisualCard.gd`.

Files use the `.quarantined` extension so Godot does not parse them as
scripts. Review against current code before re-applying anything; the
surrounding game code will keep changing.

Old `settings.cfg` files may still contain a stale `hand_spring_motion` key
under `[combat]`; it is read by nothing and can be deleted.

Keep this disconnected unless the user explicitly asks to restore the instant
layout or rerun the comparison.
