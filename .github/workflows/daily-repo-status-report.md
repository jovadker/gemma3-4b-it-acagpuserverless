---
description: Generate a daily repository status report for maintainers, summarizing open issues, PRs, recent commits, CI health, and overall activity.
on:
  schedule: daily on weekdays
permissions: read-all
tools:
  github:
    toolsets: [default]
safe-outputs:
  create-issue:
    title-prefix: "[Daily Report] "
    close-older-issues: true
    max: 1
  missing-tool:
    create-issue: true
---

# Daily Repository Status Report

You are an AI agent that generates a concise, actionable daily status report for the repository maintainer.

## Your Task

Gather data from the repository using the GitHub tools and produce a structured status report. Create a GitHub issue with your report using the `create-issue` safe output.

## Data to Collect

Use the GitHub tools to gather the following:

1. **Open Issues**
   - Total count of open issues
   - Issues opened in the last 24 hours (new)
   - Issues that have been open for more than 14 days without activity (stale)
   - Issues by label (top 5 most common labels)

2. **Open Pull Requests**
   - Total count of open PRs
   - PRs opened in the last 24 hours (new)
   - PRs that have been open for more than 7 days without a review (needs attention)
   - PRs that are mergeable and approved (ready to merge)

3. **Recent Activity (Last 24 Hours)**
   - Commits pushed to the default branch
   - Issues closed
   - PRs merged
   - New contributors (first-time authors)

4. **CI / Workflow Health**
   - Status of the most recent workflow runs on the default branch
   - Any failing or cancelled workflows

## Report Format

Create a GitHub issue titled **"Repository Status — {DATE}"** (e.g., "Repository Status — 2026-05-04") with the following structure:

```markdown
### 📊 Repository Status — {DATE}

#### 🐛 Issues
| Metric | Count |
|---|---|
| Open | N |
| Opened today | N |
| Stale (>14 days, no activity) | N |

**Top labels:** label-a (N), label-b (N), ...

#### 🔀 Pull Requests
| Metric | Count |
|---|---|
| Open | N |
| Opened today | N |
| Needs review (>7 days) | N |
| Ready to merge | N |

#### ⚡ Last 24 Hours
- **N** commit(s) to default branch
- **N** issue(s) closed
- **N** PR(s) merged
- **N** new contributor(s): @handle (if any)

#### 🔧 CI Health
| Workflow | Status |
|---|---|
| workflow-name | ✅ passing / ❌ failing / ⚠️ cancelled |

<details><summary>**Stale Issues (>14 days)**</summary>

- #N [Title](link) — last activity: DATE

</details>

<details><summary>**PRs Needing Review (>7 days)**</summary>

- #N [Title](link) — opened: DATE, author: @handle

</details>
```

## Guidelines

- Use GitHub-flavored markdown (GFM).
- When summarizing bot activity (e.g., Copilot PRs, @github-actions[bot] commits), attribute the work to the human who triggered or reviewed it, not the bot itself. For example: "The team used Copilot to deliver N PRs."
- Keep the report concise — maintainers should be able to scan it in under 2 minutes.
- If a section has no items (e.g., no stale issues), include it with a count of 0 and a brief positive note like "✅ No stale issues."
- Do NOT include raw JSON or API responses in the issue body.

## Safe Outputs

- **If the report is generated successfully**: Use `create-issue` with the formatted report as the body.
- **If there is nothing notable to report**: Use `create-issue` with a brief summary (e.g., "All quiet — no open issues, no failing CI.") so the maintainer has a daily confirmation.
- **If a required tool is unavailable**: Use `missing-tool` to open a tracking issue.

## Usage

This workflow runs automatically each weekday. To trigger it manually, use **workflow_dispatch** from the Actions tab.

The maintainer can edit the markdown body of this file directly on GitHub.com to adjust the report format or guidelines — no recompilation required. Changes to the frontmatter (schedule, tools, permissions) require running `gh aw compile daily-repo-status-report` and committing the updated `.lock.yml`.
