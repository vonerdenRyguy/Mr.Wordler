# Bugs to fix

Small bugs found while playing, kept here so they aren't lost. Each one waits
for Ryan before the fix starts. Remove an entry when its fix is merged.

## Open

### A second family member's GARDEN didn't build (2026-12-11)

- **What happened:** Ryan spelled GARDEN, saw the new-building moment and got
  a Garden. Right after, a friend in the same online family spelled GARDEN on
  their own phone and got no Garden and no message at all.
- **Expected:** they get their own Garden and the moment, or at least a note
  saying why not (for example "GARDEN is a Meadow building. Spell it in the
  Meadow to build it.").
- **Places to look first (not checked yet):**
  - The region rule (spec-22 E): GARDEN builds only in the Meadow. Outside it
    the word stays plain, and the only message is on the word card, so nothing
    pops up.
  - Shared land (spec-19): something that is "only the first time" being
    worked out across the family instead of per player, such as the
    first-building coins (`village_rewards.dart`) or building names on
    `land/{uid}`.
  - The word may have gone through one of Ryan's letters, which are fixed
    and held (`settle(fixed:, held:)`).
- **To get from the friend:** a screenshot of where they spelled it, and
  whether the letters looked settled or unsure.
