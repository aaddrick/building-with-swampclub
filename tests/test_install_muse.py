"""install_muse.sh rewrites the frontmatter, so pin the shape Muse loads.

Muse only loads a skill whose name uses underscores and whose name and
description are one-line quoted strings. Nothing else checks the installed copy.
"""

import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts" / "install_muse.sh"
SKILLS = ROOT / "skills"
SKILL = SKILLS / "building-with-swampclub"


NAMES = sorted(d.name for d in SKILLS.iterdir() if (d / "SKILL.md").exists())
MENTION = re.compile(r"(?<![/\w-])(%s)(?![/\w-])" % "|".join(map(re.escape, NAMES)))
LINK = re.compile(r"\]\(([^)#\s]+\.md)(?:#[^)]*)?\)")


def rename(text: str) -> str:
    return MENTION.sub(lambda m: m.group(1).replace("-", "_"), text)


def install(source: Path, dest: Path) -> subprocess.CompletedProcess:
    env = {**os.environ, "MUSE_SKILL_SOURCE": str(source), "MUSE_SKILLS_DIR": str(dest)}
    return subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True)


class InstallMuse(unittest.TestCase):
    def setUp(self):
        self.dest = Path(tempfile.mkdtemp()) / "skills"

    def test_installs_the_skill_with_muse_frontmatter(self):
        result = install(SKILLS, self.dest)
        self.assertEqual(0, result.returncode, result.stderr)
        installed = (self.dest / SKILL.name / "SKILL.md").read_text(encoding="utf-8")
        head, body = installed.split("\n---\n", 1)
        lines = head.split("\n")
        self.assertEqual("---", lines[0])
        self.assertEqual('name: "building_with_swampclub"', lines[1])
        self.assertTrue(lines[2].startswith('description: "Use when '), lines[2])
        self.assertTrue(lines[2].endswith('"'))
        self.assertEqual(3, len(lines))
        source_body = (SKILL / "SKILL.md").read_text(encoding="utf-8").split("\n---\n", 1)[1]
        self.assertEqual(rename(source_body), body)

    def test_copies_every_file_beside_the_skill(self):
        self.assertEqual(0, install(SKILLS, self.dest).returncode)
        expected = {p.relative_to(SKILL) for p in SKILL.rglob("*")
                    if p.is_file() and "__pycache__" not in p.parts}
        found = {p.relative_to(self.dest / SKILL.name) for p in (self.dest / SKILL.name).rglob("*") if p.is_file()}
        self.assertEqual(expected, found)

    def test_installs_every_skill_folder_side_by_side(self):
        self.assertEqual(0, install(SKILLS, self.dest).returncode)
        expected = {d.name for d in SKILLS.iterdir() if (d / "SKILL.md").exists()}
        self.assertEqual(expected, {d.name for d in self.dest.iterdir()})
        for name in expected:
            head = (self.dest / name / "SKILL.md").read_text(encoding="utf-8").split("\n")[1]
            self.assertEqual(f'name: "{name.replace("-", "_")}"', head)
        # The narrow skills link into each other's folders.
        self.assertTrue((self.dest / "judging-swamp-fit" / "../swamp-prior-art/bad-fits.md").exists())

    def test_renames_skill_mentions_but_not_paths(self):
        self.assertEqual(0, install(SKILLS, self.dest).returncode)
        for name in NAMES:
            body = (self.dest / name / "SKILL.md").read_text(encoding="utf-8").split("\n---\n", 1)[1]
            self.assertIsNone(MENTION.search(body), f"{name}: {MENTION.search(body)}")
        fit = (self.dest / "judging-swamp-fit" / "SKILL.md").read_text(encoding="utf-8")
        self.assertIn("../swamp-prior-art/bad-fits.md", fit)

    def test_every_relative_link_resolves_after_install(self):
        self.assertEqual(0, install(SKILLS, self.dest).returncode)
        broken = []
        for md in self.dest.rglob("*.md"):
            for target in LINK.findall(md.read_text(encoding="utf-8")):
                if "://" not in target and not (md.parent / target).resolve().exists():
                    broken.append(f"{md.relative_to(self.dest)} -> {target}")
        self.assertEqual([], broken)

    def test_escapes_quotes_and_drops_other_keys(self):
        source = Path(tempfile.mkdtemp()) / SKILL.name
        source.mkdir()
        (source / "SKILL.md").write_text(
            '---\nname: building-with-swampclub\ndescription: Say "yes" to C:\\path\nlicense: MIT\n---\n\n# Body\n',
            encoding="utf-8")
        self.assertEqual(0, install(source.parent, self.dest).returncode)
        installed = (self.dest / SKILL.name / "SKILL.md").read_text(encoding="utf-8")
        self.assertEqual('---\nname: "building_with_swampclub"\n'
                         'description: "Say \\"yes\\" to C:\\\\path"\n---\n\n# Body\n', installed)

    def test_a_second_run_replaces_the_installed_copy(self):
        self.assertEqual(0, install(SKILLS, self.dest).returncode)
        stale = self.dest / SKILL.name / "stale.md"
        stale.write_text("old", encoding="utf-8")
        self.assertEqual(0, install(SKILLS, self.dest).returncode)
        self.assertFalse(stale.exists())

    def test_refuses_a_folder_without_frontmatter(self):
        source = Path(tempfile.mkdtemp()) / SKILL.name
        source.mkdir()
        (source / "SKILL.md").write_text("# No frontmatter\n", encoding="utf-8")
        result = install(source.parent, self.dest)
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.dest / SKILL.name).exists())


if __name__ == "__main__":
    unittest.main()
