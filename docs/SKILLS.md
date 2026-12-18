# Project skills

Project-scoped Freebuff / Codebuff Agent Skills live in
`.agents/skills/<name>/SKILL.md`. There are 121 skills in three groups: the
83-skill `gamedev-skills/awesome-gamedev-agent-skills` pack, 28 ForgeSkills
skills, and 10 WORLDSEED skills. Project-owned docs and checks live in `docs/`
and `tools/`, outside the installer-managed folder.

## Router-first rule

`AGENTS.md` at the project root contains this line:

> For any game-development task, load the `router` skill first and follow the skill it points to.

Freebuff is neither Claude Code nor Gemini CLI, and the project has no
`CLAUDE.md` or `GEMINI.md`, so `AGENTS.md` is the instruction file. The line
was added once. `tools/verify_skills.sh` checks it.

## Router pack (83 skills)

Installed with:

```sh
npx skills add gamedev-skills/awesome-gamedev-agent-skills -y
```

- Source: `gamedev-skills/awesome-gamedev-agent-skills`
- Commit: `70affc740b0922045f13f673e582c9605b3e7069`
- Lockfile: `skills-lock.json` (83 entries with source, commit, path and hash)
- Entry point: `router`, with `references/routing-table.md`,
  `references/engine-detection.md` and `references/custom-engines.md`

The installer put the 83 skills in `.agents/skills/`, made `.claude/skills/`
symlinks to them, and copied them into `agent/skills/`. Do not edit pack skills
by hand. Use the installer or `npx skills update` so the lockfile and copies
stay in sync.

## ForgeSkills (28 skills)

Cloned from `https://github.com/sekaikx/ForgeSkills.git` at commit
`cefbba0720b58b110a2e8ab36e71e46246ea1e29` (Apache-2.0) and installed by copy,
as its README describes:

```sh
cp -r ForgeSkills/skills/gamedev-* .agents/skills/
```

- All 28 `gamedev-*` folders are in `.agents/skills/`; each one also has a copy
  of the ForgeSkills `LICENSE`.
- The 28 skills cover six groups: direction, workflow, assets, motion, world
  and presentation, and systems/shipping. Common entry points are
  `gamedev-orchestrator`, `gamedev-verification`, `gamedev-godot-pipeline`,
  `gamedev-debugging` and `gamedev-game-testing`.
- Provenance lock: `tools/forge-skills-lock.json` records the source, commit,
  license, all 28 skill names, and the copied tool files.
- Tooling path: skill bodies call `tools/refmatch/...`, `tools/texture/...`,
  `tools/godot/...` and `tools/blender/...` from the project root. Those four
  folders were copied from the ForgeSkills `tools/` folder into this project's
  `tools/`. The Apache-2.0 license for those copies is
  `tools/FORGESKILLS-LICENSE`. The rest of the temporary clone was not kept in
  the project.
- Python packages: `tools/requirements.txt` asks for `pillow>=10` and
  `numpy>=1.24`, as ForgeSkills does. Pillow and numpy are installed for the
  default `python3` in this VM under the user site
  (`~/.local/lib/python3.12/site-packages`). The versions at setup were
  Pillow 13.0.0 and numpy 2.5.5; `tools/verify_skills.sh` prints the current
  ones. System pip is externally managed, so the install command here is
  `python3 -m pip install --user --break-system-packages -r tools/requirements.txt`.
  User-site packages do not move with the project; run that command again in a
  new environment. The Blender scripts need Blender's `bpy` module, which is
  not installed.
- Local patches to the copied tools, recorded in `tools/forge-skills-lock.json`:
  `tools/refmatch/compare.py` casts `height_px` to plain `int` so JSON output
  and `--out` work; `tools/texture/tile_seam_check.py` prints `flat` when the
  step ratio is undefined on a flat image. The other copied files match the
  upstream commit.

## godot-mcp (MCP server, not a skill)

`npx mdskills install tugcantopaloglu/godot-mcp` was run in the project
(exit 0). `mdskills` classifies the entry as an **MCP Server**, so it prints
client setup commands and writes no files. No skill was installed by it, and
this project has no local MCP configuration from that command.

`mdskills` printed `npx -y godot-mcp`. That npm name is not the maintained
server (`godot-mcp` resolves to an old 0.1.0 package). The official repository
`tugcantopaloglu/godot-mcp` publishes `@tugcantopaloglu/godot-mcp` (the README
shows 3.5.0; npm reported 3.4.0 here) and configures clients with:

```json
{"command": "npx", "args": ["--yes", "@tugcantopaloglu/godot-mcp@latest"]}
```

Freebuff custom MCP servers are set up in Freebuff settings (Desktop's
"This computer" or Integrations), not in this folder. To use the server, add a
local MCP server with command `npx` and args `--yes`,
`@tugcantopaloglu/godot-mcp@latest`; set `GODOT_PATH` if Freebuff cannot find
the Godot binary. Nothing was added to the project for godot-mcp.

## WORLDSEED skills (10)

These were installed before the router pack and ForgeSkills from MIT-licensed
sources. Each folder has its upstream files, a `LICENSE`, and a
`WORLDSEED fit` section.

| Skill | Source | Use in WORLDSEED |
| --- | --- | --- |
| `godot-performance-workflows` | TheMarco/godot-game-skills | Measured performance work and benchmarks |
| `godot-game-verification` | TheMarco/godot-game-skills | Headless test runs and reports |
| `godot-game-architecture` | pbzona/godot-skills | State ownership, saves, scene flow |
| `godot-programming-patterns` | pbzona/godot-skills | Focused refactors, signals, pooling |
| `godot-procedural-generation` | pbzona/godot-skills | Seeded generation and determinism |
| `godot-ui` | pbzona/godot-skills | HUD, dialogs, layout, focus |
| `godot-desktop-apps` | pbzona/godot-skills | Windows export and persistence checks |
| `game-systems-design` | pbzona/godot-skills | Simulation boundaries and feedback loops |
| `game-balance` | pbzona/godot-skills | Economy and population balance methods |
| `godot-gdscript-standards` | shihabshahrier/Godot-Skill | GDScript 4 syntax, typing and style |

`godot-gdscript-standards` was renamed from `godot` and rewritten to cover
syntax and style only. Its overlapping architecture reference file was left
out, and its pooling/UI material is marked as API reference only.
`godot-desktop-apps` targets desktop utilities; only its release export and
persistence checks apply to WORLDSEED. References to skills that were not
installed were trimmed.

### Earlier sources not installed

- `MarcoPaoletta/godot-game-dev-skill`: the URL returned HTTP 404.
- pbzona `godot-fundamentals`, `gamedev-math`, `godot-2d-gameplay`,
  `godot-3d-gameplay`, `godot-mobile`, `godot-navigation-ai`,
  `game-mechanics-design`, `game-design-vocabulary`; TheMarco
  `godot-procedural-worlds`, `godot-dev-director`, `godot-3d-prop-integration`,
  `godot-analog-presentation`, `godot-environment-wear`, `godot-horror-pacing`:
  skipped as duplicates, 3D-specific, or outside the project's needs.

## How they load

Freebuff and Codebuff load project skills from `<project>/.agents/skills/`.
The loader scans `.claude/skills/` first, then `.agents/skills/`; later entries
override earlier ones, so `.agents/skills/` wins when a name exists in both.
Each skill needs a folder whose `SKILL.md` has YAML frontmatter with `name`
(equal to the folder name) and `description`. The `@codebuff/sdk`
`loadSkills({ cwd })` loader is the Freebuff loader used by the CLI, Desktop
and the SDK. Freebuff Cloud runs in a sandbox and injects a loader that reads
the repository. Its in-chat `cloud_read_skill` tool did not list project skills
in the authoring run, so Cloud loading of this folder was not observed
directly.

Account skills (Settings -> Skills) are a separate, account-wide library. This
project uses project skills only and does not duplicate them there.

## Overlap between groups

Three groups now cover some of the same ground. The router pack has
`godot-gdscript`, `godot-ui-control`, `godot-export`, `performance-optimization`
and `procedural-gen`; ForgeSkills has `gamedev-debugging`,
`gamedev-game-testing`, `gamedev-performance`, `gamedev-godot-pipeline`,
`gamedev-godot-visual-polish` and others; WORLDSEED has its 10 skills. Neither
the router list nor the ForgeSkills index names the 10 WORLDSEED skills, and
the router does not list ForgeSkills.

For game-development tasks, load `router` first and follow the pack skill it
selects. Use a ForgeSkills `gamedev-*` skill by name when the task matches its
description (Blender, 3D art, visual gates, verification, orchestration). When
the task also touches WORLDSEED-specific rules (tests, benchmarks, save format,
exact simulation results, Windows packaging), apply the matching WORLDSEED
skill for those project rules.

## Verify

From the project root, with Node 18+ and npm:

```sh
bash tools/verify_skills.sh
```

The script installs `@codebuff/sdk` in a temporary folder and calls
`loadSkills({ cwd })` against this project. It checks:

- all 121 expected skills load: 10 WORLDSEED skills, the 83 names in
  `skills-lock.json`, and the 28 ForgeSkills `gamedev-*` names
- each `name` matches its folder and the path is under `.agents/skills/`
- descriptions are present and at most 1024 characters
- every `references/...`, `scripts/...` or `assets/...` link exists
- each pack skill has a working `.claude/skills/<name>` symlink and an
  `agent/skills/<name>/SKILL.md` copy
- `router` is present
- the 10 WORLDSEED skills have a `LICENSE` file and `license: MIT` frontmatter
- each ForgeSkills skill has a `LICENSE` with the Apache License text, and its
  names match `tools/forge-skills-lock.json`
- the copied ForgeSkills tools listed in `tools/forge-skills-lock.json` exist,
  and `tools/FORGESKILLS-LICENSE` has the Apache License text
- `.agents/skills` has no folder that fails to load and no expected skill is
  missing (folder listing equals the loaded set)
- `tools/requirements.txt` exists and the default `python3` can import Pillow
  and numpy
- `AGENTS.md` has the router-first line

Checked for this install: `loadSkills()` returned all 121 skills with no
missing links, name mismatches or unloaded folders; `npx skills list` lists
all 121 entries (83 sourced from the pack lockfile, 38 untracked from earlier
installs); the pack lockfile has 83 entries; `.claude/skills` has 83 working
symlinks; the router files and all 83 router-listed skills exist; ForgeSkills
scripts pass `py_compile`, and the eight Python helpers ran on sample data in a
temporary folder: `compare.py` (text, `--json` and `--out`), `overlay.py`,
`palette_report.py` (extract and compare), `measure_sheet.py`,
`tex_to_maps.py`, `tile_seam_check.py` (seam exit 1, seamless exit 0, flat
image), `uv_density.py` and `ablation_report.py`. Not checked: loading inside a
fresh Freebuff Cloud chat, or in Freebuff Desktop/CLI, which were not available
in the authoring environment; Blender scripts (no `bpy`) and
`tools/godot/ablation_capture.gd` (needs a Godot scene) were not executed.
