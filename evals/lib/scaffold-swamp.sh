# Sourced by each case's setup.sh. Makes the workspace a Swamp repo the way a
# user would, with `swamp repo init --tool claude`. The tool comes from
# /tmp/eval-swamp-tool (entry.sh writes it), since EVAL_* variables do not reach
# a scaffold. A `claude plugin eval` run does not load the skills or CLAUDE.md
# this writes; they are there so the workspace looks like a real one.
swamp_scaffold() {
  local tool
  tool=${EVAL_SWAMP_TOOL:-$(cat /tmp/eval-swamp-tool 2>/dev/null || echo claude)}
  git init -q
  swamp repo init --tool "$tool" >/dev/null
  echo "$tool" > .git/eval-swamp-tool
}
