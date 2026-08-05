# Issue tracker: GitHub

Issues and PRDs for this repo live as GitHub issues. Use the `gh` CLI for all operations.

## Repository and authentication

The canonical repository is `neivoalves/Fantasy-MMORPG`, configured as the `origin` remote. The `gh` CLI must be installed and authenticated before using issue-tracker operations; once authenticated, it infers the repository from `git remote -v`.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body "..."`. Use a heredoc for multi-line bodies.
- **Read an issue**: `gh issue view <number> --comments`, filtering comments with `jq` and also fetching labels.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'` with appropriate `--label` and `--state` filters.
- **Comment on an issue**: `gh issue comment <number> --body "..."`
- **Apply or remove labels**: `gh issue edit <number> --add-label "..."` or `--remove-label "..."`
- **Close an issue**: `gh issue close <number> --comment "..."`

## Pull requests as a triage surface

**PRs as a request surface: no.**

External pull requests do not enter the issue-triage queue.

## Wayfinding operations

- **Create the map**: create an issue with `gh issue create --label "wayfinder:map"`.
- **Create a child ticket**: create it with `gh issue create --parent <map-number-or-url> --label "wayfinder:<type>"`.
- **Wire a blocking edge**: run `gh issue edit <ticket> --add-blocked-by <blocker>` after both issues exist.
- **Read the map and its children**: run `gh issue view <map> --json number,title,body,subIssues,url`.
- **Find the frontier**: inspect the map's open sub-issues and keep those with no assignee and no open entries in `blockedBy`.
- **Claim a ticket**: run `gh issue edit <ticket> --add-assignee "@me"` before working it.
- **Resolve a ticket**: post the resolution with `gh issue comment`, then close it with `gh issue close`.

Always refer to maps and tickets by their linked titles in human-facing text, never by bare issue numbers.

## When a skill says “publish to the issue tracker”

Create a GitHub issue.

## When a skill says “fetch the relevant ticket”

Run `gh issue view <number> --comments`.
