---
name: continuity-check
description: >-
  Audit drafted chapters or scenes against the story bible, character sheets, and prior
  chapters for timeline, tech-rule, knowledge-state, and POV consistency. Use when the
  user asks to check continuity, review lore consistency, or audit a chapter/act.
---

# Continuity Check

Use this workflow to catch plot holes, POV leaks, and world-rule drift before revisions pile up.

## Steps

1. **Read the Target Chapter(s)** in `manuscript/`.
2. **Cross-Check Against Canon**
   - **POV Integrity:** Flag any moment where the first-person narrator observes or knows something impossible from their vantage point.
   - **Timeline & Travel:** Verify elapsed time, FTL/comms delays, shift cycles, and travel durations against `bible/`.
   - **Tech & World Rules:** Check weapons, propulsion, life support, injuries, and costs against established constraints.
   - **Character State:** Confirm injuries, gear, relationships, and secrets match `characters/` and prior scenes.
3. **Report Findings**
   - List each issue with exact file + line/scene reference, what conflicts, and 1-2 clean ways to resolve it (either fixing the manuscript or updating canon).
