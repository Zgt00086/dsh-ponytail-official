#!/usr/bin/env bash
# 手机 / Linux 版上游同步脚本，对应 update-from-upstream.ps1
# 用法: bash update-from-upstream.sh [tag] [upstream-path]
set -euo pipefail

PLUGIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM="${2:-$(dirname "$PLUGIN")/ponytail-upstream}"
TAG="${1:-}"

if [ ! -d "$UPSTREAM/.git" ]; then
  echo "上游仓库不存在，克隆到 $UPSTREAM"
  git clone https://github.com/DietrichGebert/ponytail.git "$UPSTREAM"
fi

git -C "$UPSTREAM" fetch --tags --force || echo "fetch 失败（可能离线），继续用本地已有 tag"

if [ -n "$TAG" ]; then
  git -C "$UPSTREAM" checkout -f "$TAG"
  echo "已检出指定 tag: $TAG"
else
  TAG="$(git -C "$UPSTREAM" tag --sort=-v:refname | head -n1)"
  [ -n "$TAG" ] || { echo "上游没有任何 tag" >&2; exit 1; }
  git -C "$UPSTREAM" checkout -f "$TAG"
  echo "已检出上游最新 tag: $TAG"
fi

[ -f "$UPSTREAM/skills/ponytail/SKILL.md" ] || { echo "上游缺少 skills/ponytail/SKILL.md，检出内容异常" >&2; exit 1; }
[ -f "$UPSTREAM/AGENTS.md" ] || { echo "上游缺少 AGENTS.md" >&2; exit 1; }

rm -rf "$PLUGIN/skills"
cp -R "$UPSTREAM/skills" "$PLUGIN/skills"
rm -f "$PLUGIN/skills/plugin.json"
echo "skills/ 已同步"

cp "$UPSTREAM/AGENTS.md" "$PLUGIN/AGENTS.md"
echo "AGENTS.md 已同步"

ver="${TAG#v}"
node - "$PLUGIN/package.json" "$ver" <<'NODE'
const fs = require('node:fs')
const [pkgPath, ver] = process.argv.slice(2)
let raw = fs.readFileSync(pkgPath, 'utf8')
raw = raw.replace(/("version"\s*:\s*")[^"]*(")/, `$1${ver}$2`)
raw = raw.replace(/(upstream tag v)[0-9A-Za-z.-]+/, `$1${ver}`)
fs.writeFileSync(pkgPath, raw)
NODE
echo "package.json version -> $ver"

if [ -f "$PLUGIN/README.md" ]; then
  sed -i -E "s/(当前对齐：\*\*v)[0-9A-Za-z.-]+/\1${ver}/" "$PLUGIN/README.md"
fi

echo "同步完成。重启 DSH 后生效。"
