"""Start a new IFEC season pack: its own repo, beside Lattice.

    python Tools/newpack.py Spring "Spring Soundtracks"

Makes ../Lattice_IFEC_<Name> as a git repo with the masters in LFS, a
pack.json at version 0.0.0, the release settings and the release workflow. The
pack is its own addon with its own CurseForge, Wago and WoWInterface projects:
a season is tens of megabytes of audio that won't compress, and the sites cap
an upload, so seasons can't share one. drveoj/Lattice_IFEC_Vanilla is the
first, and the pattern.

Then:
  1. Put the masters in Source/Music and fill in pack.json (notes, credits).
  2. python Tools/content.py ../Lattice_IFEC_<Name>       (needs ffmpeg)
  3. Make the GitHub repo and push; add its secrets (CF_API_KEY, WOWI_API_KEY,
     WAGO_API_KEY, DISCORD_WEBHOOK).
  4. Make the site projects. Their ids go in pack.json (curseProjectId,
     wagoId, wowiId); run content.py again so the .toc has them.
  5. addon-release bump --major "New: ..."   then   addon-release release
"""

import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
LATTICE = os.path.dirname(HERE)

GITATTRIBUTES = """\
# Authored with LF endings and copied verbatim into the WoW AddOns folder, so
# git leaves line endings alone.
* -text

# The masters go through LFS: a season is tens of megabytes of ogg, and plain
# git keeps every version of a binary forever.
*.ogg filter=lfs diff=lfs merge=lfs -text
*.tga filter=lfs diff=lfs merge=lfs -text
*.png filter=lfs diff=lfs merge=lfs -text
"""

GITIGNORE = """\
# The cut audio is derived and not reproducible: ffmpeg's Ogg muxer stamps a
# random stream serial into every piece, so a rebuild from the same masters is
# byte-different. Lattice's Tools/content.py rebuilds it; the release workflow
# builds it on GitHub and packages it from there.
Media/Audio/

# Lattice, cloned by the release workflow for Tools/content.py.
.lattice/
"""

PKGMETA = """\
package-as: {pack}

manual-changelog:
    filename: CHANGELOG.md
    markup-type: markdown

ignore:
    - Source
    - docs
    - .github
    - .claude
    - .lattice
    - pack.json
    - release.toml
    # Developer notes, not for someone looking in their AddOns folder.
    - README.md
    - .gitattributes
    - .gitignore

enable-nolib-creation: no
"""

RELEASE = """\
# Release settings for addon-release (drveoj/addon-release).
# `addon-release sync` writes .github/workflows/release.yml from this.

name = "{display}"
toc = "{pack}.toc"
markdown = "CHANGELOG.md"
# The .toc is generated from pack.json, so bump writes the version into both.
version_json = "pack.json"

[github]
repo = "drveoj/{pack}"
account = "drveoj"
branch = "main"

[workflow]
file = "release.yml"
# As Lattice: -l skips @localization@ replacement. There are no translations.
packager_args = "-l"
# The masters are in git-lfs; the cut audio is built from them on GitHub.
lfs = true
build = [
    "sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null",
    "git clone -q --depth 1 https://github.com/drveoj/Lattice .lattice",
    "python3 .lattice/Tools/content.py .",
    # Content.lua, the .toc and CREDITS.txt are generated too. Built here, they
    # must match what was committed, or the release isn't what was tagged.
    "git diff --exit-code --stat",
]
ship = ["Media/Audio"]

# Public text: Joe approves the wording. The bug channel is Lattice's.
[discord]
heading = "**Lattice: {{name}} {{version}} - {{date}} is out**"
footer = [
    "CurseForge, Wago and WoWInterface can take a while to approve and publish a new version. If you can't wait, grab it from GitHub: <https://github.com/drveoj/{pack}/releases/tag/v{{version}}>",
    "",
    "Found a bug? Type /lattice errors in game, copy what it shows and post it in <#1539206693756604466>.",
]
"""

README = """\
# Lattice IFEC: {display}

Music for the in-flight console of
[Lattice](https://github.com/drveoj/Lattice). This repository is the addon
folder itself: it deploys to `Interface\\AddOns\\{pack}`. Made with Lattice's
`Tools/newpack.py`; drveoj/Lattice_IFEC_Vanilla is the first of these.

## Building

    python <Lattice>/Tools/content.py .

`pack.json` is the only file written by hand. `Content.lua`, the `.toc` and
`CREDITS.txt` are generated from it, and so is everything under `Media/Audio`.
That needs ffmpeg on PATH.

`Source/` holds the masters, in git-lfs. `Media/Audio/` is git-ignored: the
cut audio is derived, and ffmpeg stamps a random serial into every piece, so a
rebuild is byte-different from the same masters.

## Releasing

With [addon-release](https://github.com/drveoj/addon-release):

    addon-release bump --minor "Changed: ..."
    addon-release release --publish

`bump` writes the version into `pack.json` and the `.toc` together. The
release workflow fetches the masters, builds the audio on GitHub with Lattice's
`content.py`, checks the generated files match what was committed, and uploads
to every site named in `pack.json` (`curseProjectId`, `wagoId`, `wowiId`).
"""


def pack_json(pack, display, season):
    return {
        "packId": pack,
        "displayName": display,
        "seasonIndex": season,
        "apiVersion": 1,
        "version": "0.0.0",
        "interface": "11509, 16001",
        "author": "DrVeoj",
        "curseProjectId": "",
        "wagoId": "",
        "wowiId": "",
        "notes": "%s for the in-flight console." % display,
        "credits": {
            "summary": "",
            "sections": [
                {
                    "title": "The addon itself",
                    "lines": [
                        "Lattice is by DrVeoj and is required to play any of this.",
                        "This pack carries no code beyond its own manifest.",
                    ],
                },
            ],
        },
        "music": {"source": "Source/Music", "chunk": 3, "overlap": 0.25},
    }


def git(repo, *args):
    subprocess.run(["git", "-C", repo] + list(args), check=True)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def main(argv):
    if len(argv) != 3:
        raise SystemExit(__doc__)
    name, display = argv[1], argv[2]
    if not re.fullmatch(r"[A-Z][A-Za-z0-9]*", name):
        raise SystemExit("the name goes in the folder: letters and digits, capitalised (Spring)")
    pack = "Lattice_IFEC_" + name
    repo = os.path.join(os.path.dirname(LATTICE), pack)
    if os.path.exists(repo):
        raise SystemExit("%s already exists" % repo)

    # Seasons are numbered in the order they were made. Counted before the
    # folder exists, or the new pack counts itself.
    season = 1 + sum(1 for d in os.listdir(os.path.dirname(repo))
                     if d.startswith("Lattice_IFEC_"))

    fill = {"pack": pack, "display": display}
    write(os.path.join(repo, ".gitattributes"), GITATTRIBUTES)
    write(os.path.join(repo, ".gitignore"), GITIGNORE)
    write(os.path.join(repo, ".pkgmeta"), PKGMETA.format(**fill))
    write(os.path.join(repo, "release.toml"), RELEASE.format(**fill))
    write(os.path.join(repo, "README.md"), README.format(**fill))
    write(os.path.join(repo, "CHANGELOG.md"), "# %s\n" % display)
    write(os.path.join(repo, "pack.json"),
          json.dumps(pack_json(pack, display, season), indent=2) + "\n")
    write(os.path.join(repo, "Source", "Music", ".gitkeep"), "")

    git(repo, "init", "-q", "-b", "main")
    git(repo, "lfs", "install", "--local")
    # Pushes run as drveoj whatever gh's active account is, as in every repo here.
    git(repo, "config", "credential.https://github.com.username", "drveoj")
    git(repo, "config", "--add", "credential.https://github.com.helper", "")
    git(repo, "config", "--add", "credential.https://github.com.helper",
        '!f() { test "$1" = get && gh auth token -u drveoj | sed s/^/password=/; }; f')

    if shutil.which("addon-release"):
        subprocess.run(["addon-release", "sync"], cwd=repo, check=True)
    else:
        print("  addon-release isn't on PATH: run `addon-release sync` in the repo")

    print("  made %s" % repo)
    print(__doc__[__doc__.index("Then:"):].replace("<Name>", name))


if __name__ == "__main__":
    main(sys.argv)
