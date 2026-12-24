#!/usr/bin/env bash
# Show every Amplify Hosting branch whose newest build failed, and why.
# Read-only. Needs AWS CLI, jq and curl.
# Usage: ./amplify-last-failures.sh [log lines to show, default 20]
set -euo pipefail
lines=${1:-20}
aws amplify list-apps --output json | jq -r '.apps[] | "\(.appId)\t\(.name)"' |
while IFS=$'\t' read -r app name; do
  for branch in $(aws amplify list-branches --app-id "$app" --output json < /dev/null | jq -r '.branches[].branchName'); do
    job=$(aws amplify list-jobs --app-id "$app" --branch-name "$branch" --max-items 1 --output json < /dev/null |
      jq -r '.jobSummaries[0] // empty | select(.status == "FAILED") | .jobId')
    [ -n "$job" ] || continue
    echo "== $name / $branch / job $job"
    aws amplify get-job --app-id "$app" --branch-name "$branch" --job-id "$job" --output json < /dev/null |
      jq -r '.job.steps[] | select(.status == "FAILED") | "\(.stepName)\t\(.statusReason // "no reason given")\t\(.logUrl // "")"' |
    while IFS=$'\t' read -r step reason log; do
      echo "step $step: $reason"
      if [ -n "$log" ]; then curl -s "$log" < /dev/null | tail -n "$lines"; fi
    done
  done
done
