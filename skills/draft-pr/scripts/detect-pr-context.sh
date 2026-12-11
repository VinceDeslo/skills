#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat >&2 <<'USAGE'
usage: detect-pr-context.sh [path]

Classifies the git repository at [path] (default: current directory) and looks
for a ticket identifier on the current branch. Prints:

  location=<work|personal|unknown>
  repo_root=<absolute path>
  branch=<current branch>
  base=<default branch>
  ticket=<ABC-123, or empty>
  ticket_source=<branch|commits|none>

Location roots default to ~/repos/work and ~/repos/personal; override them with
DRAFT_PR_WORK_ROOT and DRAFT_PR_PERSONAL_ROOT.
USAGE
  exit 2
}

[ $# -le 1 ] || usage
target=${1:-.}

repo_root=$(git -C "$target" rev-parse --show-toplevel 2>/dev/null) || { echo "not a git repository: $target" >&2; exit 1; }

resolve() { (cd "$1" 2>/dev/null && pwd -P) || printf '%s' "$1"; }
repo_root_real=$(resolve "$repo_root")
work_root=$(resolve "${DRAFT_PR_WORK_ROOT:-$HOME/repos/work}")
personal_root=$(resolve "${DRAFT_PR_PERSONAL_ROOT:-$HOME/repos/personal}")

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
case "$(lower "$repo_root_real")/" in
  "$(lower "$work_root")"/*) location=work ;;
  "$(lower "$personal_root")"/*) location=personal ;;
  *) location=unknown ;;
esac

branch=$(git -C "$repo_root" symbolic-ref --quiet --short HEAD || echo "")
base=$(git -C "$repo_root" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##' || true)
[ -n "$base" ] || base=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name 2>/dev/null || echo main)

ticket=""
ticket_source=none

from_branch=$(printf '%s' "$branch" | grep -oE '(^|/)[A-Za-z][A-Za-z0-9]*-[0-9]+([-_/]|$)' | head -n1 | sed -E 's#^/##; s#[-_/]$##' || true)
if [ -n "$from_branch" ]; then
  ticket=$(printf '%s' "$from_branch" | tr '[:lower:]' '[:upper:]')
  ticket_source=branch
else
  from_commits=$(git -C "$repo_root" log --format='%s%n%b' "origin/$base..HEAD" 2>/dev/null | grep -oE '\b[A-Z][A-Z0-9]+-[0-9]+\b' | sort -u || true)
  if [ "$(printf '%s' "$from_commits" | grep -c . || true)" = 1 ]; then
    ticket=$from_commits
    ticket_source=commits
  fi
fi

printf 'location=%s\nrepo_root=%s\nbranch=%s\nbase=%s\nticket=%s\nticket_source=%s\n' \
  "$location" "$repo_root" "$branch" "$base" "$ticket" "$ticket_source"
