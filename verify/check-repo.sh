#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

required=(
  DayCue_PRD.md
  README.md
  AGENTS.md
  CLAUDE.md
  LICENSE
  NOTICE.md
  CONTRIBUTING.md
  CHANGELOG.md
  design/README.md
  design/01-today-plan.png
  design/02-history.png
  design/03-reminder-storyboard.png
  design/04-character-kurisu.png
  design/05-installer-dmg.png
  design/06-app-icon.png
  docs/planning/00-master-plan.md
  docs/planning/01-architecture-and-data.md
  docs/planning/02-interface-design-motion.md
  docs/planning/03-qa-release-open-source.md
  docs/demo/README.md
)

missing=0
for file in "${required[@]}"; do
  if [[ ! -s "$file" ]]; then
    echo "missing or empty: $file"
    missing=1
  fi
done

if [[ "$missing" -ne 0 ]]; then
  exit 1
fi

python3 verify/check-links.py
echo "repository files ok: ${#required[@]} required files"
