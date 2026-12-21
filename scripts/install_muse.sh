#!/usr/bin/env bash
# Install the skills into Muse (muse.ai), Meta's personal agent.
#
# Muse loads skills from ~/workspace/skills/<folder>/SKILL.md on its own
# computer. It reads a narrower frontmatter than Claude Code or Codex: the
# name must use underscores, and both values must be one-line quoted strings.
# This script copies every skill folder under skills/ there and rewrites each
# frontmatter into that shape. The rest of each folder is copied unchanged and
# keeps its folder name, so the narrow skills' ../building-with-swampclub/
# links still resolve.
#
# Run it inside Muse's computer (ask Muse to run the command in the README):
#
#   curl -fsSL https://raw.githubusercontent.com/aaddrick/building-with-swampclub/main/scripts/install_muse.sh | bash
#
# Environment:
#   MUSE_SKILLS_DIR     where Muse reads skills (default: ~/workspace/skills)
#   MUSE_SKILL_SOURCE   a local skills/ folder to install instead of
#                       downloading the latest release
#
# Run it again to update. It replaces the installed copies.

set -euo pipefail

REPO=aaddrick/building-with-swampclub
DEST_ROOT="${MUSE_SKILLS_DIR:-$HOME/workspace/skills}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if [ -n "${MUSE_SKILL_SOURCE:-}" ]; then
  root="$MUSE_SKILL_SOURCE"
else
  curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/main" | tar -xz -C "$work"
  root="$work/${REPO#*/}-main/skills"
fi

skills=()
for d in "$root"/*/; do
  [ -f "$d/SKILL.md" ] && skills+=("$(basename "$d")")
done
if [ "${#skills[@]}" = 0 ]; then
  echo "error: no SKILL.md folders under $root" >&2
  exit 1
fi

# The bodies name each other ("Use judging-swamp-fit"). Muse knows them by
# their underscore names, so rename those mentions. Folder paths such as
# ../building-with-swampclub/ and URLs keep the hyphens: the folders do.
rename_refs() {
  local args=() s
  for s in "${skills[@]}"; do
    args+=(-e "s#(^|[^/[:alnum:]_-])$s([^/[:alnum:]_-]|\$)#\\1${s//-/_}\\2#g")
  done
  # Run twice: a match consumes the character after it, so back-to-back names need a second pass.
  sed -E "${args[@]}" | sed -E "${args[@]}"
}

install_one() {
  local skill="$1"
  local src="$root/$skill"
  local dest="$DEST_ROOT/$skill"
  local stage="$work/stage/$skill"

  mkdir -p "$(dirname "$stage")"
  cp -R "$src" "$stage"
  rm -rf "$stage/__pycache__"

  # Rewrite the frontmatter. Keep the description, drop every other key, and
  # quote both values. The body below the closing --- is copied as is.
  local skill_md="$stage/SKILL.md"
  if [ "$(head -n 1 "$skill_md")" != "---" ]; then
    echo "error: $skill_md has no frontmatter" >&2
    exit 1
  fi
  local end
  end="$(awk 'NR > 1 && $0 == "---" { print NR; exit }' "$skill_md")"
  if [ -z "$end" ]; then
    echo "error: $skill_md frontmatter never closes" >&2
    exit 1
  fi
  local desc
  desc="$(sed -n "2,$((end - 1))p" "$skill_md" | sed -n 's/^description:[[:space:]]*//p')"
  if [ -z "$desc" ]; then
    echo "error: $skill_md has no one-line description" >&2
    exit 1
  fi
  desc="${desc//\\/\\\\}"
  desc="${desc//\"/\\\"}"
  local name="${skill//-/_}"

  {
    printf -- '---\nname: "%s"\ndescription: "%s"\n---\n' "$name" "$desc"
    tail -n "+$((end + 1))" "$skill_md" | rename_refs
  } > "$work/SKILL.md"
  mv "$work/SKILL.md" "$skill_md"

  mkdir -p "$DEST_ROOT"
  rm -rf "$dest"
  mv "$stage" "$dest"
  echo "Installed $name into $dest"
}

for s in "${skills[@]}"; do
  install_one "$s"
done

echo "Start a new Muse chat so it picks up the skills."
