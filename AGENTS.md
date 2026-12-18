For any game-development task, load the `router` skill first and follow the skill it points to.

## Project memory: master directive

The user's standing master directive for this project is saved in
`docs/MASTER_DIRECTIVE.md`. Read it before planning any work, and keep it up to date.

Standing instructions from the user that apply to every session:

- Keep `docs/MASTER_DIRECTIVE.md` current as the long-term memory of what the project is
  aiming for.
- Commit each working milestone and **push it to GitHub** (branch `main`) as soon as it is
  verified. Do not leave verified work uncommitted.
- Report only what was actually measured or observed. This cloud VM has no GPU or display,
  so never claim a frame rate that was not measured on real hardware; software WebGL
  screenshots (headless Chromium, SwiftShader) are a paint check only.
