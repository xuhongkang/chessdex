#!/usr/bin/env python3
"""Build the landing page: copy docs/ to OUT and bake in the latest release.

The version line, per-platform download buttons and the release-data JSON in
docs/index.html are filled from the latest GitHub release (via `gh`), the
version goes into the page's schema.org data, and a release.json is written
next to the page. With no release (or no `gh`), the page is copied unchanged
and its links stay on the Releases page. A sitemap.xml is always written.

    python3 tool/build_site.py _site
"""

import datetime
import html
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE = "https://xuhongkang.github.io/ChessDex/"


def latest_release():
    try:
        out = subprocess.run(
            ["gh", "release", "view", "--json", "tagName,publishedAt,url,assets"],
            cwd=ROOT, capture_output=True, text=True, check=True,
        ).stdout
    except (OSError, subprocess.CalledProcessError) as e:
        print(f"No release info ({getattr(e, 'stderr', e) or e}); keeping default links.")
        return None
    data = json.loads(out)
    published = data.get("publishedAt") or ""
    return {
        "version": data["tagName"].removeprefix("v"),
        "published": published[:10],
        "url": data["url"],
        "assets": [{"name": a["name"], "url": a["url"]} for a in data.get("assets", [])],
    }


def bake(page, release):
    date = datetime.date.fromisoformat(release["published"]) if release["published"] else None
    meta = f"Latest release: v{release['version']}"
    if date:
        meta += f" · {date.strftime('%b')} {date.day}, {date.year}"
    page, n = re.subn(
        r'(<p class="meta" id="release-meta">)[^<]*(</p>)',
        lambda m: m[1] + html.escape(meta) + m[2], page)
    assert n == 1, "release-meta not found"

    page = page.replace(
        'id="download-primary" href="https://github.com/xuhongkang/ChessDex/releases/latest"',
        f'id="download-primary" href="{html.escape(release["url"])}"')

    def button(m):
        suffix = m["suffix"]
        hit = next((a for a in release["assets"] if a["name"].endswith(suffix)), None)
        if not hit:
            return m[0]
        label = f'{m["label"]} · v{release["version"]}'
        return f'{m["open"]}href="{html.escape(hit["url"])}">{html.escape(label)}</a>'

    page = re.sub(
        r'(?P<open><a [^>]*data-suffix="(?P<suffix>[^"]+)"[^>]*?)href="[^"]*">(?P<label>[^<]*)</a>',
        button, page)

    data = json.dumps(release, separators=(",", ":")).replace("</", "<\\/")
    page, n = re.subn(
        r'(<script type="application/json" id="release-data">)null(</script>)',
        lambda m: m[1] + data + m[2], page)
    assert n == 1, "release-data not found"

    facts = f'"softwareVersion": {json.dumps(release["version"])},'
    if release["published"]:
        facts += f' "datePublished": {json.dumps(release["published"])},'
    page, n = re.subn(
        r'(<script type="application/ld\+json" id="structured-data">\s*\{)',
        lambda m: f"{m[1]}\n    {facts}", page)
    assert n == 1, "structured-data not found"
    return page


def sitemap(lastmod):
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        f"  <url><loc>{SITE}</loc><lastmod>{lastmod}</lastmod></url>\n"
        "</urlset>\n"
    )


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "_site")
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(ROOT / "docs", out)
    release = latest_release()
    if release:
        index = out / "index.html"
        index.write_text(bake(index.read_text(encoding="utf-8"), release), encoding="utf-8")
        (out / "release.json").write_text(json.dumps(release, indent=2) + "\n", encoding="utf-8")
        print(f"Baked v{release['version']} with {len(release['assets'])} downloads into {out}/")
    else:
        print(f"Copied docs/ to {out}/")
    (out / "sitemap.xml").write_text(sitemap(datetime.date.today().isoformat()), encoding="utf-8")


if __name__ == "__main__":
    main()
