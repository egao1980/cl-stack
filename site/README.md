# The cl-stack site

Notes and dated progress reports about the cl-stack: <https://egao1980.github.io/cl-stack/>. Built with [cl-blog](https://github.com/egao1980/cl-blog) from GHCR.

```text
posts/                  notes and reports (markdown; fields: cl-blog's README)
data/YYYY-MM-DD.json    the snapshot a report was rendered from
static/images/          diagrams; progress/ holds each report's charts
bin/progress.py         collect a snapshot from GitHub, render a report
bin/build               cl-repo run -> (cl-blog:build-site) -> _site/
site.yaml               title, nav, feeds
```

## A new progress report

```sh
bin/progress.py report                       # today's snapshot, charts and post
bin/progress.py report --queue queue.json    # with the queue and work-stream sections
bin/build                                    # then open _site/index.html
```

`report` is `collect` then `render`:

- `collect` reads GitHub into `data/D.json`. It needs an authenticated `gh` and takes about two minutes (the search API allows 30 calls a minute).
- `render` turns `data/D.json` into `static/images/progress/D-*.svg` and `posts/D-progress.md`. On its own it rebuilds a report from its committed snapshot, without GitHub.

`--queue` takes a JSON export of the priority queue. Without it the report has the weekly activity and upstream sections only.

Only public repositories reach `data/`. The charts are static SVG on a light surface, drawn by the script. `bin/progress.py flow` redraws the process diagram.

Commit the post, its snapshot and its charts together. `.github/workflows/site.yml` builds every PR that touches `site/` and deploys `main` to GitHub Pages.
