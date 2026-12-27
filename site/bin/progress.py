#!/usr/bin/env python3
"""Progress reports for the cl-stack site.

  progress.py collect [--date D] [--queue FILE]   GitHub -> data/D.json
  progress.py render  [--date D]                  data/D.json -> static/images/progress/D-*.svg
                                                  and posts/D-progress.md
  progress.py report  [--date D] [--queue FILE]   collect, then render
  progress.py flow                                static/images/process-flow.svg

D is YYYY-MM-DD (default: today, UTC). `collect` needs an authenticated `gh`.
--queue FILE is an optional JSON export of the priority queue (a list of
objects with repo, url, title, status, tier, kind, track, lane, created, pr);
without it the report has no queue or work-stream sections.

Only public repositories are written to data/: items of any other repository
are dropped before anything is saved. A snapshot is committed with its report,
so `render` reproduces the report without GitHub. The charts are drawn by
canvas-backend-svg: `render` runs charts.lisp through `cl-repo run`.
"""
import argparse
import collections
import datetime as dt
import html
import json
import pathlib
import shutil
import subprocess
import sys
import time

OWNER = "egao1980"
UPSTREAM_SINCE = "2026-11-01"   # the cl-stack era of upstream work
WEEKS = 8                       # weekly activity window
STREAM_DAYS = 14                # a lane is a current work stream if it got items this recently
STREAMS = 18                    # work streams in the chart and its table
SITE = pathlib.Path(__file__).resolve().parent.parent

# ---------------------------------------------------------------- collect


def gh(*args):
    out = subprocess.run(["gh", *args], check=True, capture_output=True, text=True, encoding="utf-8")
    return out.stdout


def search_count(query):
    """Total hits of an issue/PR search. The search API allows 30 calls a minute."""
    time.sleep(2.2)
    return int(gh("api", "-X", "GET", "search/issues", "-f", "q=" + query, "-f", "per_page=1",
                  "--jq", ".total_count"))


def week_starts(day):
    monday = day - dt.timedelta(days=day.weekday())
    return [monday - dt.timedelta(weeks=n) for n in range(WEEKS - 1, -1, -1)]


def collect(day, queue_file):
    public = {r["name"] for r in json.loads(
        gh("repo", "list", OWNER, "--visibility", "public", "--limit", "4000", "--json", "name"))}
    snap = {"date": day.isoformat(), "owner": OWNER, "public_repos": len(public)}

    weekly = []
    for start in week_starts(day):
        end = min(start + dt.timedelta(days=6), day)
        span = f"{start.isoformat()}..{end.isoformat()}"
        base = f"user:{OWNER} is:public"
        weekly.append({
            "week": start.isoformat(),
            "partial": end < start + dt.timedelta(days=6),
            "prs_merged": search_count(f"{base} is:pr is:merged merged:{span}"),
            "issues_opened": search_count(f"{base} is:issue created:{span}"),
            "issues_closed": search_count(f"{base} is:issue is:closed closed:{span}"),
        })
    snap["weekly"] = weekly
    snap["open_issues"] = search_count(f"user:{OWNER} is:public is:issue is:open")
    snap["open_prs"] = search_count(f"user:{OWNER} is:public is:pr is:open")

    def upstream(kind):
        fields = "repository,number,title,state,createdAt,closedAt,url"
        rows = json.loads(gh("search", kind, "--author", OWNER, "--created", ">=" + UPSTREAM_SINCE,
                             "--json", fields, "--limit", "1000", "--", f"-user:{OWNER}"))
        return sorted(({"repo": r["repository"]["nameWithOwner"], "number": r["number"],
                        "title": r["title"], "state": r["state"].lower(),
                        "created": r["createdAt"][:10], "closed": (r.get("closedAt") or "")[:10],
                        "url": r["url"]} for r in rows if not r["repository"].get("isPrivate")),
                      key=lambda r: (r["repo"].lower(), r["number"]))
    time.sleep(2.2)
    snap["upstream_prs"] = upstream("prs")
    time.sleep(2.2)
    snap["upstream_issues"] = upstream("issues")

    if queue_file:
        items = json.loads(pathlib.Path(queue_file).read_text(encoding="utf-8-sig"))
        items = [i for i in items if i["repo"].split("/")[-1] in public and i["repo"].startswith(OWNER + "/")]
        snap["queue"] = summarize_queue(items, day)
    return snap


def summarize_queue(items, day):
    status = {"Done": "done", "In Progress": "claimed", "Todo": "ready"}
    tracks = collections.defaultdict(collections.Counter)
    for i in items:
        tracks[i.get("track") or "stack"][status.get(i["status"], "ready")] += 1
    opened = [i for i in items if i["status"] != "Done"]
    backlog = collections.defaultdict(collections.Counter)
    for i in opened:
        backlog[i.get("kind") or "other"][i.get("tier") or "P3"] += 1

    recent = (day - dt.timedelta(days=STREAM_DAYS)).isoformat()
    lanes = collections.defaultdict(lambda: {"done": 0, "claimed": 0, "ready": 0, "repos": set(), "last": ""})
    for i in items:
        if not i.get("lane"):
            continue
        lane = lanes[i["lane"]]
        lane[status.get(i["status"], "ready")] += 1
        lane["repos"].add(i["repo"].split("/")[-1])
        lane["last"] = max(lane["last"], i["created"][:10])
    streams = [{"lane": name, "done": l["done"], "claimed": l["claimed"], "ready": l["ready"],
                "repos": len(l["repos"]), "last": l["last"]}
               for name, l in lanes.items() if l["last"] >= recent]
    streams.sort(key=lambda s: (-(s["done"] + s["claimed"] + s["ready"]), s["lane"]))

    claimed = [{"repo": i["repo"].split("/")[-1], "number": i["number"], "title": i["title"],
                "url": i["url"], "lane": i.get("lane") or "", "tier": i.get("tier") or ""}
               for i in items if i["status"] == "In Progress"]
    return {"items": len(items),
            "tracks": {t: dict(c) for t, c in sorted(tracks.items())},
            "backlog": {k: dict(c) for k, c in sorted(backlog.items())},
            "streams": streams,
            "claimed": sorted(claimed, key=lambda c: (c["lane"], c["repo"], c["number"]))}


# ---------------------------------------------------------------- charts


def draw_charts(day):
    """Draw the charts of data/D.json with charts.lisp.

    The forms hold no double quotes: cl-repo.cmd on Windows would lose them.
    """
    call = (f"(cl-stack-site:draw-charts :{day} :stream-days {STREAM_DAYS} :streams {STREAMS}"
            f" :upstream-since :{UPSTREAM_SINCE})")
    subprocess.run([shutil.which("cl-repo") or "cl-repo", "run", "--",
                    "sbcl", "--non-interactive", "--no-userinit", "--eval", "(require :asdf)",
                    "--eval", "(asdf:load-system :cl-stack-site)", "--eval", call],
                   check=True, cwd=SITE)


# The process diagram (`flow`): static SVG on one light surface.

INK, INK2, SURFACE = "#191919", "#666666", "#ffffff"
BLUE, ORANGE, AQUA = "#257de0", "#f47230", "#00b894"
FONT = "font-family=\"system-ui, -apple-system, 'Segoe UI', sans-serif\""


def esc(text):
    return html.escape(str(text), quote=True)


def svg_open(width, height, title, desc):
    return [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" '
            f'height="{height}" role="img" {FONT}>',
            f"<title>{esc(title)}</title><desc>{esc(desc)}</desc>",
            f'<rect width="{width}" height="{height}" rx="8" fill="{SURFACE}"/>',
            f'<text x="20" y="30" font-size="16" font-weight="600" fill="{INK}">{esc(title)}</text>']


def flow_chart():
    """The working process: one issue through the queue, and the upstream path."""
    width, height = 760, 430
    p = svg_open(width, height, "How a change moves", "Flow of one change: queue, lane, PR, publish, demo; and the upstream path with the owner's approval.")
    p.append('<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" '
             f'orient="auto"><path d="M0 0L10 5L0 10z" fill="{INK2}"/></marker></defs>')

    def box(x, y, w, head, sub, colour=BLUE, h=54):
        p.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="6" fill="{SURFACE}" stroke="{colour}" stroke-width="2"/>')
        p.append(f'<text x="{x + w / 2}" y="{y + 22}" font-size="13" font-weight="600" fill="{INK}" text-anchor="middle">{esc(head)}</text>')
        p.append(f'<text x="{x + w / 2}" y="{y + 40}" font-size="11" fill="{INK2}" text-anchor="middle">{esc(sub)}</text>')

    def arrow(x1, y1, x2, y2):
        p.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{INK2}" stroke-width="1.5" marker-end="url(#a)"/>')

    def band(y, label):
        p.append(f'<text x="20" y="{y}" font-size="12" font-weight="600" fill="{INK2}">{esc(label)}</text>')

    band(64, "FIRST-PARTY REPOSITORIES")
    xs, w = [20, 168, 316, 464, 612], 128
    row1 = [("Issue", "filed and ranked"), ("Queue", "top item, claimed"), ("Lane", "one agent, one item"),
            ("PR", "tests, CI green"), ("Merge", "no human review")]
    for x, (head, sub) in zip(xs, row1):
        box(x, 76, w, head, sub)
    for x in xs[:-1]:
        arrow(x + w, 103, x + w + 20, 103)
    row2 = [("Report", "names queue items"), ("Demo", "runs on the release"), ("Publish", "OCI package, GHCR")]
    for x, (head, sub) in zip(xs[2:], row2):
        box(x, 170, w, head, sub, AQUA)
    arrow(676, 130, 676, 170)
    p.append(f'<text x="666" y="154" font-size="11" fill="{INK2}" text-anchor="end">then, when it ships a package</text>')
    arrow(612, 197, 592, 197)
    arrow(464, 197, 444, 197)
    p.append(f'<path d="M316 197 H84 V132" fill="none" stroke="{INK2}" stroke-width="1.5" stroke-dasharray="4 4" marker-end="url(#a)"/>')
    p.append(f'<text x="96" y="189" font-size="11" fill="{INK2}">findings are filed, not fixed in passing</text>')

    band(276, "UPSTREAM (THIRD-PARTY) PROJECTS")
    row3 = [("Failure", "found by a sweep"), ("Repro", "minimal, vanilla upstream"), ("Fork carry", "fix lives in our fork"),
            ("Draft", "owner approves the text"), ("Posted", "PR or issue upstream")]
    for x, (head, sub) in zip(xs, row3):
        box(x, 288, w, head, sub, ORANGE)
    for x in xs[:-1]:
        arrow(x + w, 315, x + w + 20, 315)
    box(464, 366, 276, "Review round", "maintainer asks, new draft, approval, reply", ORANGE, 48)
    arrow(676, 342, 676, 366)
    p.append(f'<text x="20" y="396" font-size="11" fill="{INK2}">Until upstream merges, the stack installs the fork through a pinned import.</text>')
    p.append(f'<text x="20" y="412" font-size="11" fill="{INK2}">Agents never post upstream on their own.</text>')
    p.append("</svg>")
    return "\n".join(p)


# ---------------------------------------------------------------- report


def short_week(iso):
    day = dt.date.fromisoformat(iso)
    return day.strftime("%b ") + str(day.day)


def render(day):
    snap = json.loads((SITE / "data" / f"{day}.json").read_text(encoding="utf-8"))
    draw_charts(day)

    def chart(name):
        return f"images/progress/{day}-{name}.svg"

    weekly = snap["weekly"]
    done_weeks = [w for w in weekly if not w["partial"]] or weekly
    last = done_weeks[-1]
    prs = snap["upstream_prs"]
    by_state = collections.Counter(p["state"] for p in prs)
    open_prs = [p for p in prs if p["state"] == "open"]
    md = []
    add = md.append
    add("---")
    add(f"title: Progress report, {day}")
    add(f"date: {day} 12:00")
    add("tags: [progress]")
    add(f"slug: progress-{day}")
    add("---")
    add("")
    add(f"In the week of {short_week(last['week'])} the public cl-stack repositories merged "
        f"**{last['prs_merged']}** pull requests and closed **{last['issues_closed']}** issues. "
        f"Upstream, **{by_state['merged']}** of our {len(prs)} pull requests since {UPSTREAM_SINCE} are merged "
        f"and **{by_state['open']}** wait for a maintainer.")
    add("")
    add("<!--more-->")
    add("")
    add("| | |")
    add("|---|---|")
    add(f"| Public repositories | {snap['public_repos']} |")
    add(f"| Open issues / open PRs | {snap['open_issues']} / {snap['open_prs']} |")
    add(f"| PRs merged, last {len(done_weeks)} full weeks | {sum(w['prs_merged'] for w in done_weeks)} |")
    add(f"| Upstream PRs since {UPSTREAM_SINCE} | {len(prs)}: {by_state['merged']} merged, {by_state['open']} open, {by_state['closed']} closed |")
    add(f"| Upstream issues since {UPSTREAM_SINCE} | {len(snap['upstream_issues'])} |")
    add("")

    add("## Weekly activity")
    add("")
    add(f"![Weekly activity: PRs merged, issues opened and closed]({chart('weekly')})")
    add("")
    add("| Week of | PRs merged | Issues opened | Issues closed |")
    add("|---|---:|---:|---:|")
    for w in weekly:
        add(f"| {w['week']}{' (partial)' if w['partial'] else ''} | {w['prs_merged']} | {w['issues_opened']} | {w['issues_closed']} |")
    add("")

    queue = snap.get("queue")
    if queue:
        add("## Work streams")
        add("")
        add(f"A work stream is a lane: one agent session working queue items on one topic. "
            f"These lanes took items in the last {STREAM_DAYS} days.")
        add("")
        streams = queue["streams"][:STREAMS]
        if streams:
            add(f"![Work streams: queue items per lane by status]({chart('streams')})")
            add("")
            add("| Lane | Repos | Done | In progress | Ready | Last item |")
            add("|---|---:|---:|---:|---:|---|")
            for s in streams:
                add(f"| {s['lane']} | {s['repos']} | {s['done']} | {s['claimed']} | {s['ready']} | {s['last']} |")
            add("")
        if queue["claimed"]:
            add("In progress now:")
            add("")
            for c in queue["claimed"]:
                add(f"- [{c['repo']}#{c['number']}]({c['url']}) {c['title']} ({c['lane']}, {c['tier']})")
            add("")
        add("## Backlog")
        add("")
        add(f"![Open queue items by kind and priority tier]({chart('backlog')})")
        add("")
        add("| Track | Done | In progress | Ready |")
        add("|---|---:|---:|---:|")
        for track, c in queue["tracks"].items():
            add(f"| {track} | {c.get('done', 0)} | {c.get('claimed', 0)} | {c.get('ready', 0)} |")
        add("")

    add("## Upstream pull requests")
    add("")
    add(f"![Upstream pull requests per project by state]({chart('upstream')})")
    add("")
    if open_prs:
        add("Waiting for a maintainer, oldest first:")
        add("")
        add("| Pull request | Title | Opened | Days |")
        add("|---|---|---|---:|")
        for p in sorted(open_prs, key=lambda p: p["created"]):
            age = (dt.date.fromisoformat(str(day)) - dt.date.fromisoformat(p["created"])).days
            title = p["title"].replace("|", "\\|")
            add(f"| [{p['repo']}#{p['number']}]({p['url']}) | {title} | {p['created']} | {age} |")
        add("")
    recent = [p for p in prs if p["state"] == "merged" and p["closed"] >= (dt.date.fromisoformat(str(day)) - dt.timedelta(days=14)).isoformat()]
    if recent:
        add("Merged in the last 14 days:")
        add("")
        for p in sorted(recent, key=lambda p: p["closed"], reverse=True):
            add(f"- [{p['repo']}#{p['number']}]({p['url']}) {p['title']} ({p['closed']})")
        add("")
    add("## About this report")
    add("")
    add(f"Generated by `site/bin/progress.py` from GitHub on {day}; the numbers are in "
        f"`site/data/{day}.json`. Public repositories only. Upstream means any repository outside "
        f"`{OWNER}`, counted from {UPSTREAM_SINCE}.")
    post = SITE / "posts" / f"{day}-progress.md"
    post.parent.mkdir(exist_ok=True)
    post.write_text("\n".join(md) + "\n", encoding="utf-8", newline="\n")
    return post


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["collect", "render", "report", "flow"])
    ap.add_argument("--date", default=dt.datetime.now(dt.timezone.utc).date().isoformat())
    ap.add_argument("--queue")
    args = ap.parse_args()
    day = dt.date.fromisoformat(args.date)
    if args.command == "flow":
        out = SITE / "static" / "images" / "process-flow.svg"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(flow_chart() + "\n", encoding="utf-8", newline="\n")
        print(out)
        return
    if args.command in ("collect", "report"):
        snap = collect(day, args.queue)
        data = SITE / "data"
        data.mkdir(exist_ok=True)
        (data / f"{day}.json").write_text(json.dumps(snap, indent=1, ensure_ascii=False) + "\n",
                                          encoding="utf-8", newline="\n")
        print(data / f"{day}.json")
    if args.command in ("render", "report"):
        print(render(day))


if __name__ == "__main__":
    sys.exit(main())
