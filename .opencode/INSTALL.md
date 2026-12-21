# Installing building-with-swampclub for OpenCode

This repository ships five skills that link to each other's folders. OpenCode finds skills on its own in
`~/.config/opencode/skills/<name>/SKILL.md`, so no plugin or config entry is needed.

## Install

Clone the repository and link every skill folder into OpenCode's global skills directory, side by side:

```bash
git clone https://github.com/aaddrick/building-with-swampclub.git ~/.local/share/building-with-swampclub
mkdir -p ~/.config/opencode/skills
for s in ~/.local/share/building-with-swampclub/skills/*/; do ln -s "$s" ~/.config/opencode/skills/$(basename "$s"); done
```

On Windows, or anywhere symlinks are awkward, copy the folders instead of linking them:

```bash
cp -r ~/.local/share/building-with-swampclub/skills/* ~/.config/opencode/skills/
```

To install for one project only, put the folders in that project's `.opencode/skills/` instead.

## Check it installed

```bash
opencode debug skill | grep '"name": "building-with-swampclub"'
```

Restart OpenCode. It loads the skill when the task matches. To load it by hand, ask:

```
use the skill tool to load building-with-swampclub
```

The skill links to files beside it (`reference/workflows.md`, `../swamp-prior-art/INDEX.md`, and so on). OpenCode tells the
agent the skill's base directory when it loads, so the agent reads them from there.

## Update

```bash
git -C ~/.local/share/building-with-swampclub pull
```

If you copied the folders, copy them again after pulling. A pull that adds or renames a skill needs the link loop run again.

## Uninstall

Delete the five links (or copied folders) from `~/.config/opencode/skills/`: `building-with-swampclub`, `judging-swamp-fit`, `swamp-prior-art`, `wiring-swamp-workflows` and `swamp-failure-modes`,
then delete the clone at `~/.local/share/building-with-swampclub`.
