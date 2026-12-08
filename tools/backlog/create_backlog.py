#!/usr/bin/env python3
"""
Create the Adashe product backlog on GitHub from stories.json.

Creates: labels (epic, priority, phase, flags), milestones (Increments A-I),
one issue per user story (titled "US-101: Register a group"), and a GitHub
Project board with every issue added.

Safe to re-run: existing labels are updated, existing milestones and issues
(matched by title) are skipped.

Usage:
  python3 create_backlog.py --dry-run             # print what would happen, touch nothing
  python3 create_backlog.py                       # create everything on Dacepam/adashe
  python3 create_backlog.py --repo OWNER/REPO --no-project
"""
import argparse, json, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
ap.add_argument("--repo", default="Dacepam/adashe")
ap.add_argument("--project-title", default="Adashe Backlog")
ap.add_argument("--no-project", action="store_true", help="skip the project board")
ap.add_argument("--dry-run", action="store_true")
args = ap.parse_args()

data = json.load(open(os.path.join(HERE, "stories.json"), encoding="utf-8"))
epics, stories, increments = data["epics"], data["stories"], data["increments"]

def gh(*a, stdin=None, check=True):
    r = subprocess.run(["gh", *a], input=stdin, capture_output=True, text=True)
    if check and r.returncode != 0:
        sys.exit(f"gh {' '.join(a[:3])} failed:\n{r.stderr.strip()}")
    return r

def slug(t):
    return re.sub(r"[^a-z0-9]+", "-", t.lower()).strip("-")[:40]

def epic_label(e):
    # commas are removed because gh splits --label values on commas
    return f"{e} {epics[e]['name']}".replace(",", "")[:50]

def inc_title(k):
    return f"Increment {k}: {increments[k]}"[:255]

LABELS = {"user-story": ("0052cc", "A user story from the product backlog"),
          "priority: must": ("d73a4a", "MoSCoW: Must"), "priority: should": ("fbca04", "MoSCoW: Should"),
          "priority: could": ("0e8a16", "MoSCoW: Could"),
          "phase: 1": ("1d76db", "Phase 1 (Salesforce)"), "phase: 2": ("5319e7", "Phase 2 (Next.js product)"),
          "open-question": ("b60205", "Blocked until a product owner decision is made"),
          "dependency-flag": ("e99695", "Sequencing to confirm at refinement")}
palette = ["c5def5", "bfdadc", "d4c5f9", "fef2c0", "f9d0c4", "c2e0c6", "bfd4f2", "ededed", "e6e6fa", "ffe4b5", "d1f0d1", "f5c6cb", "cfe2f3", "fce5cd"]
for i, e in enumerate(epics):
    LABELS[epic_label(e)] = (palette[i % len(palette)], epics[e]["goal"][:100])

def epic_rule_ids(text):
    """Turn 'BR-1 to BR-5, BR-15' into {'BR-1', ..., 'BR-5', 'BR-15'}."""
    ids = set(re.findall(r"BR-\d+", text))
    for a, b in re.findall(r"BR-(\d+) to BR-(\d+)", text):
        ids |= {f"BR-{n}" for n in range(int(a), int(b) + 1)}
    return ids

def body(s):
    L = []
    L.append(f"**Epic:** {epic_label(s['epic'])}  ")
    L.append(f"**Priority:** {s['priority']} | **Phase:** {s['phase']} | **Increment:** {s['increment']}  ")
    rules = set(s["rules"]) | epic_rule_ids(epics[s["epic"]].get("rules", ""))
    if rules:
        L.append("**Business rules:** " + ", ".join(sorted(rules, key=lambda x: int(x[3:]))))
    L += ["", "## User story", s["story"], "", "## Acceptance criteria"]
    L += [f"- [ ] {a}" for a in s["ac"]]
    if s["open_questions"]:
        L += ["", "## Open questions (resolve before this story enters a sprint)"]
        L += [f"- {q['id']}: {q['text']}" for q in s["open_questions"]]
    if s["dependency_note"]:
        L += ["", "## Refinement note", s["dependency_note"]]
    L += ["", "## Definition of Done",
          "- [ ] Every acceptance criterion checked and passing",
          "- [ ] Automated tests written and passing; CI green",
          "- [ ] Business rules touched are enforced and tested (including BR-9 access rules)",
          f"- [ ] Merged from branch `feature/{s['id']}-{slug(s['title'])}`; story ID in commit messages",
          "- [ ] Documentation updated with the code; no secrets in the repository",
          "- [ ] Deployed to the dev org and shown at the sprint review",
          "- [ ] Product Owner has accepted it",
          "", "_Source: Adashe Product and Build Document v2.1, Section 15._"]
    return "\n".join(L)

def labels_for(s):
    ls = ["user-story", epic_label(s["epic"]), f"priority: {s['priority'].lower()}", f"phase: {s['phase'][1:]}"]
    if s["open_questions"]: ls.append("open-question")
    if s["dependency_note"]: ls.append("dependency-flag")
    return ls

if args.dry_run:
    print(f"DRY RUN against {args.repo}: {len(LABELS)} labels, {len(increments)} milestones, {len(stories)} issues")
    for s in stories:
        print(f"  {s['id']}: {s['title']}  [{', '.join(labels_for(s))}]  -> {inc_title(s['increment'])[:40]}")
    print("\nSample body:\n" + body(stories[0]))
    sys.exit(0)

gh("auth", "status")
print("Creating labels...")
for name, (color, desc) in LABELS.items():
    gh("label", "create", name, "--repo", args.repo, "--color", color, "--description", desc, "--force")

print("Creating milestones...")
existing_ms = {m["title"] for m in json.loads(gh("api", f"repos/{args.repo}/milestones?state=all&per_page=100", "--paginate").stdout or "[]")}
for k in increments:
    t = inc_title(k)
    if t not in existing_ms:
        gh("api", f"repos/{args.repo}/milestones", "-f", f"title={t}", "-f", f"description={increments[k]}")

project_no = None
if not args.no_project:
    r = gh("project", "list", "--owner", "@me", "--format", "json", check=False)
    if r.returncode != 0:
        print("Project access missing. Run: gh auth refresh -s project   (continuing without a board)")
    else:
        for p in json.loads(r.stdout).get("projects", []):
            if p["title"] == args.project_title:
                project_no = p["number"]
        if project_no is None:
            project_no = json.loads(gh("project", "create", "--owner", "@me", "--title", args.project_title, "--format", "json").stdout)["number"]
            gh("project", "link", str(project_no), "--owner", args.repo.split("/")[0], "--repo", args.repo, check=False)
        print(f"Board: project #{project_no} ({args.project_title})")

print("Creating issues...")
have = {i["title"]: i["url"] for i in json.loads(gh("issue", "list", "--repo", args.repo, "--state", "all", "--limit", "1000", "--json", "title,url").stdout)}
created = skipped = 0
for s in stories:
    title = f"{s['id']}: {s['title']}"
    if title in have:
        url = have[title]; skipped += 1
    else:
        cmd = ["issue", "create", "--repo", args.repo, "--title", title, "--body-file", "-", "--milestone", inc_title(s["increment"])]
        for l in labels_for(s):
            cmd += ["--label", l]
        url = gh(*cmd, stdin=body(s)).stdout.strip().splitlines()[-1]
        created += 1
        time.sleep(1.2)
    if project_no is not None:
        gh("project", "item-add", str(project_no), "--owner", "@me", "--url", url, check=False)
    print(f"  {title}")
print(f"Done: {created} created, {skipped} already existed.")
