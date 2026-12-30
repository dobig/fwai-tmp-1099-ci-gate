#!/usr/bin/env bash
# Public stand-in for the private gate script: the commit of the Deploy dev that finished last
# (leaving out $GITHUB_RUN_ID), then GitHub's compare. 0 deploy, 1 skip.
set -uo pipefail
sha="$1" last="" lastrun="" at=""
for id in $(gh run list --workflow fwai-pipeline.yml --branch main --limit 100 --json databaseId,event,displayTitle \
  --jq '.[] | select(.event == "workflow_run" and (.displayTitle | test("^main [0-9a-f]{40}$"))) | .databaseId'); do
  [ "$id" != "${GITHUB_RUN_ID:-}" ] || continue
  done_at="$(gh run view "$id" --json jobs --jq '.jobs[] | select(.name == "Deploy dev" and .conclusion == "success") | .completedAt')"
  [ -n "$done_at" ] && [[ -z "$at" || "$done_at" > "$at" ]] || continue
  at="$done_at" lastrun="$id" last="$(gh run view "$id" --json displayTitle --jq '.displayTitle | ltrimstr("main ")')"
done
[ -n "$last" ] || { echo "dev never deployed: deploying ${sha:0:10}"; exit 0; }
[ "$last" != "$sha" ] || { echo "dev deployed ${sha:0:10} last (run $lastrun): deploying it again"; exit 0; }
status="$(gh api "repos/{owner}/{repo}/compare/$last...$sha" --jq .status)"
case "$status" in
  ahead | identical) echo "${sha:0:10} follows ${last:0:10}, which dev deployed last (run $lastrun): deploying" ;;
  *) echo "not deployed: ${sha:0:10} does not follow ${last:0:10}, which dev deployed last (run $lastrun; it is $status); dev keeps ${last:0:10}"; exit 1 ;;
esac
