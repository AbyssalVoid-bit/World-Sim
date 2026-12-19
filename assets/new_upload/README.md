# New asset uploads

This folder is the drop folder for new WORLDSEED assets (images, audio, 3D models, and so on).

## How to upload on GitHub

1. Open the repository on GitHub: `AbyssalVoid-bit/World-Sim`.
2. Open this folder: `assets/new_upload`.
3. Click **Add file** then **Upload files**.
4. Drag all your files here, or drag in a ZIP file.
5. Set the commit message, select **Commit directly to the main branch**, then click
   **Commit changes**.

## Rules

- Keep folders inside this folder so the asset type stays clear, for example
  `assets/new_upload/images/`, `assets/new_upload/models/`, or `assets/new_upload/audio/`.
- GitHub limits one upload to 100 files through the web page.
- GitHub rejects any single file larger than 100 MB.
- For many files, make one ZIP and upload the ZIP instead.
- Do not put `.gdignore` here. Godot then skips this folder, so editor opens and tests stay
  fast while it holds thousands of files.
- The game does not use this folder yet. Files here are not packaged into the game build
  (`export_presets.cfg` excludes `assets/new_upload/*`). Ask the agent to move and wire
  used files into the game later.
