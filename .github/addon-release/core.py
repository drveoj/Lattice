"""Reading a project: release.toml, the .toc version and the notes.

Standard library only, with no imports from the rest of the package: `sync`
copies this file and announce.py into each project so the release workflow can
run them without installing anything.
"""

import os
import pathlib
import re
import sys
import tomllib

CONFIG = "release.toml"
VERSION_RE = re.compile(rb"^(##\s*Version:\s*)(\S+)\s*$", re.MULTILINE)
ENTRY_RE = re.compile(r"^## (\S+) - (\S+)\s*$")


def fail(msg: str) -> None:
    sys.exit("addon-release: " + msg)


class Project:
    """One addon, as its release.toml describes it."""

    def __init__(self, root: pathlib.Path, cfg: dict):
        self.root = root
        self.cfg = cfg
        self.name = cfg.get("name") or fail("release.toml has no name")
        self.toc = root / cfg.get("toc", self.name + ".toc")
        self.markdown = root / cfg.get("markdown", "CHANGELOG.md")
        lua = cfg.get("lua_notes")
        self.lua_notes = root / lua["file"] if lua else None
        self.lua_anchor = lua.get("anchor") if lua else None
        self.check = cfg.get("check", {})
        self.github = cfg.get("github", {})
        self.discord = cfg.get("discord", {})
        self.workflow = cfg.get("workflow", {})

    def version(self) -> str:
        m = VERSION_RE.search(self.toc.read_bytes())
        if not m:
            fail("no '## Version:' line in %s" % self.toc)
        return m.group(2).decode("ascii")

    def toc_field(self, key: str) -> str | None:
        m = re.search(r"^##\s*%s:\s*(.+?)\s*$" % re.escape(key),
                      self.toc.read_text(encoding="utf-8"), re.MULTILINE)
        return m.group(1) if m else None

    def entries(self) -> list[tuple[str, str, list[str]]]:
        """CHANGELOG.md as (version, date, lines), newest first."""
        if not self.markdown.exists():
            return []
        out = []
        for line in self.markdown.read_text(encoding="utf-8").splitlines():
            m = ENTRY_RE.match(line)
            if m:
                out.append((m.group(1), m.group(2), []))
            elif out and line.startswith("- "):
                out[-1][2].append(line[2:])
        return out


def load(start: str | os.PathLike | None = None) -> Project:
    """The nearest release.toml at or above `start` (default: the cwd)."""
    here = pathlib.Path(start or os.getcwd()).resolve()
    for d in [here, *here.parents]:
        path = d / CONFIG
        if path.is_file():
            with open(path, "rb") as fh:
                return Project(d, tomllib.load(fh))
    fail("no %s here or above %s" % (CONFIG, here))
