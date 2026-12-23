#!/bin/bash
# Open an issue assigned to the repo owner about a failed run, or comment on
# the one that is already open.
#
# Usage: report-failure.sh <what failed>   (needs GH_TOKEN with issues: write)
set -euo pipefail

title="Nightly cask update is failing"
body="$1

Run: $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"

export GH_REPO="$GITHUB_REPOSITORY"
issue="$(gh issue list --state open --author "app/github-actions" --limit 100 --json number,title \
  --jq "map(select(.title == \"$title\"))[0].number // empty")"

if [ -n "$issue" ]; then
  gh issue comment "$issue" --body "$body"
else
  gh issue create --title "$title" --body "$body" --assignee "$GITHUB_REPOSITORY_OWNER"
fi
