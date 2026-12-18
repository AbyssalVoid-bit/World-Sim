#!/usr/bin/env bash
# Check that Freebuff's project skill loader discovers and reads the project skills.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if [ ! -f "$root/tools/requirements.txt" ]; then
  echo "FAIL: tools/requirements.txt is missing" >&2
  exit 1
fi
if ! python3 -c 'import PIL, numpy' 2>/dev/null; then
  echo "FAIL: Pillow and numpy are missing for the ForgeSkills tools. Run: python3 -m pip install -r tools/requirements.txt (see docs/SKILLS.md if pip is externally managed)" >&2
  exit 1
fi
python3 -c 'import PIL, numpy; print(f"Python tools: Pillow {PIL.__version__} / numpy {numpy.__version__}")'
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
npm install --no-audit --no-fund --silent @codebuff/sdk
cat > check.mjs <<'JS'
import fs from 'node:fs'
import path from 'node:path'
import { loadSkills } from '@codebuff/sdk'

const cwd = process.argv[2]
const worldseed = [
  'game-balance', 'game-systems-design', 'godot-desktop-apps',
  'godot-game-architecture', 'godot-game-verification',
  'godot-gdscript-standards', 'godot-performance-workflows',
  'godot-procedural-generation', 'godot-programming-patterns', 'godot-ui',
]
const pack = Object.keys(JSON.parse(fs.readFileSync(path.join(cwd, 'skills-lock.json'), 'utf8')).skills).sort()
const forgeLock = JSON.parse(fs.readFileSync(path.join(cwd, 'tools/forge-skills-lock.json'), 'utf8'))
const forge = [...forgeLock.skills].sort()
const expected = [...new Set(['router', ...worldseed, ...pack, ...forge])].sort()
const fail = (msg) => { ok = false; console.error('FAIL', msg) }
let ok = true

const skills = await loadSkills({ cwd, verbose: true })
const names = Object.keys(skills).sort()
if (JSON.stringify(names) !== JSON.stringify(expected)) {
  fail(`loaded set != expected: expected ${expected.length}, loaded ${names.length}; missing ${expected.filter(n => !names.includes(n)).join(', ') || 'none'}; extra ${names.filter(n => !expected.includes(n)).join(', ') || 'none'}`)
}
const dirs = fs.readdirSync(path.join(cwd, '.agents/skills'), { withFileTypes: true })
  .filter(d => d.isDirectory()).map(d => d.name).sort()
if (JSON.stringify(dirs) !== JSON.stringify(expected)) {
  fail(`.agents/skills folders != expected: folders ${dirs.length}; unloaded ${dirs.filter(n => !names.includes(n)).join(', ') || 'none'}; missing ${expected.filter(n => !dirs.includes(n)).join(', ') || 'none'}`)
}
for (const name of names) {
  const s = skills[name]
  const dir = path.dirname(s.filePath)
  const rel = path.relative(cwd, s.filePath).split(path.sep).join('/')
  if (!rel.startsWith('.agents/skills/')) fail(`path ${rel}`)
  if (s.name !== name || path.basename(dir) !== name) fail(`name/dir ${name}`)
  if (!s.description || s.description.length > 1024) fail(`description ${name}`)
  const body = fs.readFileSync(s.filePath, 'utf8')
  for (const m of body.matchAll(/\]\(((?:references|scripts|assets)\/[^)#]+)\)/g)) {
    if (!fs.existsSync(path.join(dir, m[1]))) fail(`link ${name} ${m[1]}`)
  }
  if (worldseed.includes(name)) {
    if (!fs.existsSync(path.join(dir, 'LICENSE'))) fail(`license file ${name}`)
    if (!/^license:\s*MIT\s*$/m.test(body)) fail(`license frontmatter ${name}`)
  }
  if (forge.includes(name)) {
    const lic = path.join(dir, 'LICENSE')
    if (!fs.existsSync(lic) || !fs.readFileSync(lic, 'utf8').includes('Apache License')) fail(`ForgeSkills license ${name}`)
  }
}
for (const name of pack) {
  const link = path.join(cwd, '.claude/skills', name)
  const copy = path.join(cwd, 'agent/skills', name, 'SKILL.md')
  try {
    if (!fs.statSync(link).isDirectory() || !fs.existsSync(path.join(link, 'SKILL.md'))) fail(`.claude/skills link ${name}`)
  } catch { fail(`.claude/skills link ${name}`) }
  if (!fs.existsSync(copy)) fail(`agent/skills copy ${name}`)
}
for (const f of forgeLock.tools) {
  if (!fs.existsSync(path.join(cwd, f))) fail(`ForgeSkills tool missing ${f}`)
}
const toolLic = path.join(cwd, 'tools/FORGESKILLS-LICENSE')
if (!fs.existsSync(toolLic) || !fs.readFileSync(toolLic, 'utf8').includes('Apache License')) fail('tools/FORGESKILLS-LICENSE')
const agentsFile = path.join(cwd, 'AGENTS.md')
const agents = fs.existsSync(agentsFile) ? fs.readFileSync(agentsFile, 'utf8') : ''
if (!agents.includes('load the `router` skill first and follow the skill it points to')) fail('AGENTS.md router line')
if (!names.includes('router')) fail('router skill missing')
if (!ok) process.exit(1)
console.log(`OK: ${names.length} project skills loaded from .agents/skills (${worldseed.length} WORLDSEED + ${pack.length} router pack + ${forge.length} ForgeSkills)`)
JS
node check.mjs "$root"
