"""Post the current release's notes to Discord.

    addon-release announce --dry-run     print the post, send nothing

The notes are the newest entry in the project's CHANGELOG.md, and it must be
the version in the .toc or nothing is sent. The webhook comes from the
environment variable named in release.toml (DISCORD_WEBHOOK by default) and is
never written into a repo: anyone holding it can post to the channel.

Standard library only. `sync` copies this file and core.py into the project, and
the release workflow runs that copy after the uploads succeed.
"""

import argparse
import json
import os
import sys
import urllib.request

try:
    from . import core
except ImportError:  # run as a copied script by the release workflow
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import core  # type: ignore[no-redef]

DISCORD_LIMIT = 2000
DEFAULT_HEADING = "**{name} {version} - {date} is out**"


def message(p: "core.Project") -> str:
    cur = p.version()
    entries = p.entries()
    if not entries or entries[0][0] != cur:
        core.fail("the newest changelog entry is not %s" % cur)
    version, date, lines = entries[0]
    fill = {"name": p.name, "version": version, "date": date}
    heading = p.discord.get("heading", DEFAULT_HEADING)
    footer = p.discord.get("footer", [])
    text = "\n".join([heading.format(**fill), ""] + ["- " + ln for ln in lines]
                     + ([""] + [ln.format(**fill) for ln in footer] if footer else []))
    if len(text) > DISCORD_LIMIT:
        core.fail("the post is %d characters, over Discord's %d"
                  % (len(text), DISCORD_LIMIT))
    return text


def send(url: str, text: str, agent: str) -> None:
    body = json.dumps({
        "content": text,
        # No pings, whatever the notes happen to contain.
        "allowed_mentions": {"parse": []},
    }).encode("utf-8")
    req = urllib.request.Request(url, data=body, method="POST", headers={
        "Content-Type": "application/json",
        "User-Agent": agent,
    })
    with urllib.request.urlopen(req, timeout=30) as resp:
        if resp.status >= 300:
            core.fail("Discord answered %d" % resp.status)


def run(dry_run: bool) -> None:
    p = core.load()
    text = message(p)
    if dry_run:
        print(text)
        return
    # Missing is an error. An unset secret reads as "", and a step that skipped
    # quietly would go green having announced nothing.
    var = p.discord.get("webhook_env", "DISCORD_WEBHOOK")
    url = os.environ.get(var, "").strip()
    if not url:
        core.fail("%s is not set" % var)
    send(url, text, p.name + "-release")
    print("announce: posted %s %s" % (p.name, p.version()))


def main() -> None:
    ap = argparse.ArgumentParser(description="Post the release notes to Discord.")
    ap.add_argument("--dry-run", action="store_true")
    run(ap.parse_args().dry_run)


if __name__ == "__main__":
    main()
