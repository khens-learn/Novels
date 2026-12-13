---
name: scene-drafter
description: >-
  Draft a space opera scene or chapter in first-person POV from the outline beat sheet,
  character sheets, and world bible. Use when the user asks to draft, write, or continue
  a chapter or scene in the manuscript.
---

# Scene Drafter

Follow this procedure whenever drafting or continuing a scene in `manuscript/`.

## Steps

1. **Gather Context (Read Only What Is Needed)**
   - Read the target scene's entry in `outline/beat-sheet.md`.
   - Read `characters/narrator.md` and any other character sheets appearing in the scene.
   - Read relevant files in `bible/` (ship specs, tech constraints, faction politics, location details).
   - If continuing a sequence, read the last ~60 lines of the preceding chapter/scene in `manuscript/`.
2. **Verify First-Person Constraints**
   - Confirm what the narrator knows, feels, and physically carries entering this scene.
   - Check that no off-screen information leaks into the narration.
3. **Draft the Scene**
   - Write directly to the target file in `manuscript/` (or propose the scene if the user asked for options first).
   - Hit every beat's goal, conflict, and turn while letting the narrator's voice drive the rhythm.
4. **Log New Canon**
   - If the draft invented a new name, location, ship detail, injury, or timeline fact, update `bible/` or `characters/` and report those canon additions to the user.
