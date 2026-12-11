---
name: draft-pr
description: Push the current branch and open a draft GitHub pull request whose title follows the rules of where the repository lives — work repositories under ~/repos/work need a Linear ticket identifier in the title or a "No ticket required" line at the bottom of the body to pass the require-ticket-in-title check, while personal repositories under ~/repos/personal must never carry a ticket identifier. Use when asked to open, create, push, or raise a draft PR or pull request, or when the user says "draft-pr".
compatibility: Run from inside a git repository. Requires bash, git, and an authenticated GitHub CLI (`gh`). Checking a ticket uses a connected Linear MCP server when one is available.
---

# draft-pr

Open a draft pull request for the current branch, with a title and body that pass the checks of the repository's location.

## Instructions

### 1. Detect the context

```bash
scripts/detect-pr-context.sh
```

It prints `location` (`work`, `personal`, or `unknown`), `repo_root`, `branch`, `base`, `ticket`, and `ticket_source` (`branch`, `commits`, or `none`). Worktrees such as `~/repos/work/<repo>.<worktree>` classify like their main checkout.

- On the default branch, or detached HEAD: stop. Ask for a branch name first.
- `location=unknown`: ask the user whether to apply the work or the personal rules.

### 2. Write the title and body

Read the full diff and the commit log against `origin/<base>`. Write:

- **Title:** a Conventional Commits subject, `<type>(<scope>): <summary>`, lowercase, imperative, no trailing period. Match the style of the last merged PRs: `gh pr list --state merged -L 10 --json title`.
- **Body:** what changed and why, short. If the repository has a PR template (`.github/pull_request_template.md` or `.github/PULL_REQUEST_TEMPLATE/`), fill it in and keep its sections.

### 3. Apply the location rules

**Personal (`~/repos/personal`)**

- Never put a ticket identifier (`ABC-123`) in the title or body, even when the branch name has one.

**Work (`~/repos/work`)**

The `require-ticket-in-title` check passes when the title matches `\b[A-Z][A-Z0-9]+-[0-9]+\b`, or when the body contains the phrase `no ticket required` (any case).

1. Find the ticket, in this order:
   - `ticket` from the script.
   - A ticket identifier or Linear link the user gave in this conversation.
   - A Linear search for an issue that matches the change (title keywords, assigned to `me`, in progress), when a Linear MCP server is connected.
2. Verify the candidate in Linear when you can: it must exist, and its title must match the change. Branch names such as `release-2` look like tickets but are not. A candidate from a Linear search always needs the user's confirmation.
3. If no ticket is obvious, ask the user. Offer these choices:
   - enter a ticket identifier;
   - **No ticket required**.
4. Ticket given: append it to the title in brackets, uppercase — `feat(api): add runner settings [ENG-123]`. Link it in the body: `[ENG-123](https://linear.app/<workspace>/issue/ENG-123)`, when the workspace is known.
5. **No ticket required** chosen: keep the title without an identifier, and put this line as the last line of the body, with a one-line reason from the user or the diff:

   ```markdown
   _No ticket required — <reason>._
   ```

### 4. Push and open the draft

```bash
git push -u origin HEAD
gh pr create --draft --base <base> --title "<title>" --body-file <body file>
```

Write the body to a temporary file; do not pass multi-line bodies inline. Before the push, obey any commit-signing rules of the user (for example, every commit must be signed).

If the branch already has an open PR (`gh pr view --json url,title,body,isDraft`), do not create a second one. Show the title and body changes and apply them with `gh pr edit` after the user approves.

### 5. Report

Give the PR URL, the final title, and the ticket decision: the identifier and its source, or "No ticket required" and the reason, or "personal: no ticket".

## Edge cases

- **Several ticket identifiers in the commits:** the script gives no `ticket`. Ask the user which one the PR closes.
- **Ticket in the branch name of a personal repository:** remove it from the title and body. Do not rename the branch.
- **Title already has a ticket and the user chose "No ticket required":** remove the identifier from the title.
- **The check still fails after creation:** run `gh pr checks`, read the error, and fix the title or body with `gh pr edit`. The check runs again on the `edited` event.
- **Locations are elsewhere on this host:** set `DRAFT_PR_WORK_ROOT` and `DRAFT_PR_PERSONAL_ROOT` for the script.
