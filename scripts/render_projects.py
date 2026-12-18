#!/usr/bin/env python3
"""Render project rows from data/projects.json into HTML fragments.

Fields per project:
  title, kicker, year, summary (home), description (work page),
  highlights (list, work page), tags (list), image, links ([{label, url}]),
  url (fallback link), category (robotics | ml), featured (bool).

  --home-out  featured projects, compact rows (summary only)
  --work-out  every project, grouped by category, with highlights
"""
import argparse
import html
import json
from pathlib import Path

CATEGORIES = [
    ("robotics", "Robotics", "Robots, perception and planning, in simulation and on hardware"),
    ("ml", "Machine learning", "ML systems, MLOps and applied models"),
]


def esc(s) -> str:
    return html.escape(str(s or ""))


def links_html(p: dict) -> str:
    links = p.get("links") or [{"label": "Code", "url": p.get("url", "#")}]
    return " ".join(
        f'<a href="{html.escape(l["url"], quote=True)}" target="_blank" rel="noopener noreferrer">{esc(l["label"])}</a>'
        for l in links
    )


def row(p: dict, detailed: bool) -> str:
    thumb = ""
    if p.get("image"):
        thumb = (
            f'<a class="proj-thumb" href="{html.escape(p.get("url", "#"), quote=True)}" target="_blank" '
            f'rel="noopener noreferrer" tabindex="-1" aria-hidden="true">'
            f'<img src="/{html.escape(p["image"].lstrip("/"), quote=True)}" alt="" loading="lazy"></a>'
        )
    text = p.get("description") if detailed else (p.get("summary") or p.get("description"))
    points = ""
    if detailed and p.get("highlights"):
        points = '<ul class="row-points">' + "".join(f"<li>{esc(h)}</li>" for h in p["highlights"]) + "</ul>"
    tags = " · ".join(esc(t) for t in p.get("tags", []))
    return f"""\
            <li class="row proj">
                {thumb}
                <div class="proj-body">
                    <div class="row-top"><h3>{esc(p.get("title"))}</h3><span class="row-date">{esc(p.get("year"))}</span></div>
                    <p class="row-meta">{esc(p.get("kicker"))}</p>
                    <p class="proj-desc">{esc(text)}</p>
                    {points}
                    <p class="proj-tags">{tags}</p>
                    <p class="proj-links">{links_html(p)}</p>
                </div>
            </li>
"""


def render_home(projects: list[dict]) -> str:
    featured = [p for p in projects if p.get("featured")]
    return '        <ul class="rows proj-rows">\n' + "".join(row(p, False) for p in featured) + "        </ul>\n"


def render_work(projects: list[dict]) -> str:
    out = []
    for slug, title, sub in CATEGORIES:
        group = [p for p in projects if (p.get("category") or "").lower() == slug]
        if not group:
            continue
        group.sort(key=lambda p: (not p.get("featured"), -int(p.get("year") or 0)))
        out.append(f"""\
    <section id="{slug}" class="sec">
        <div class="sec-head">
            <div>
                <h2>{esc(title)}</h2>
                <p class="sec-sub">{esc(sub)}</p>
            </div>
        </div>
        <ul class="rows proj-rows">
{"".join(row(p, True) for p in group)}        </ul>
    </section>
""")
    return "".join(out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--home-out", required=True)
    ap.add_argument("--work-out", required=True)
    args = ap.parse_args()
    projects = json.loads(Path(args.input).read_text())
    Path(args.home_out).write_text(render_home(projects))
    Path(args.work_out).write_text(render_work(projects))


if __name__ == "__main__":
    main()
