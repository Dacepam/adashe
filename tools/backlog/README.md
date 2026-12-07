# Adashe backlog loader

Creates the Adashe product backlog on GitHub from the Product and Build Document v2.1 (Section 15):

- **61 issues**, one per user story, titled by ID (for example `US-101: Register a group`)
- **Labels:** one per epic (EP-01 to EP-14), plus priority (Must/Should/Could), phase (1/2), `user-story`, `open-question`, `dependency-flag`
- **Milestones:** Increments A to I from the release plan (Section 14.7)
- **Board:** a GitHub Project named "Adashe Backlog" with every issue added

Each issue has the user story, acceptance criteria as a checklist, business rules, the Definition of Done, and a suggested branch name.

## Prerequisites

```bash
sudo apt install gh            # or see https://cli.github.com
gh auth login                  # GitHub.com, HTTPS, log in with the browser
gh auth refresh -s project     # lets the script create the board
```

## Run

```bash
python3 create_backlog.py --dry-run     # preview only, nothing is created
python3 create_backlog.py               # creates everything on Dacepam/adashe
```

Options: `--repo OWNER/REPO`, `--project-title "Name"`, `--no-project` (skip the board).

The script is safe to run twice: existing issues (matched by title) are skipped and labels are updated.

## After it runs

1. Open the board, add a **Sprint** iteration field (two weeks) and set the Status columns.
2. Change the board view to group by **Milestone** to see Increments A to I.
3. Filter by label `open-question` to see stories blocked by an undecided question (Section 23).
4. Filter by label `dependency-flag` for the three stories whose sequencing should be confirmed at refinement: US-201 and US-202 (need an Experience Cloud site, which is planned in Increment E) and US-204 (needs a cycle, which arrives in Increment B).

## Editing the backlog

`stories.json` holds the data. Edit it and re-run to add stories. Changed text in existing issues is not overwritten; edit those on GitHub.
