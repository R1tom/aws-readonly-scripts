#!/usr/bin/env bash
# Why do my ECS tasks keep stopping? Read-only. Needs AWS CLI and jq.
# Usage: ./ecs-why-stopped.sh <cluster> <service>
set -euo pipefail
cluster=$1; service=$2
out="stopped-$service-$(date +%Y%m%d-%H%M%S).json"

arns=$(aws ecs list-tasks --cluster "$cluster" --service-name "$service" \
  --desired-status STOPPED --output json | jq -r '.taskArns[:100][]')
if [ -z "$arns" ]; then
  echo "No stopped tasks. ECS shows them for about an hour only."; exit 0
fi

# Keep the full detail: ECS will drop it soon.
# shellcheck disable=SC2086
aws ecs describe-tasks --cluster "$cluster" --tasks $arns --output json > "$out"

echo "count | revision | stop code | container=exit code | reason"
jq -r '.tasks[] | [
    (.taskDefinitionArn | split("/")[-1]),
    (.stopCode // "-"),
    ([.containers[]? | "\(.name)=\(.exitCode // "none")"] | join(",")),
    ([.stoppedReason, (.containers[]?.reason)] | map(select(. != null)) | unique | join("; "))
  ] | join(" | ")' "$out" | sort | uniq -c | sort -rn
echo "Full detail saved to $out"
