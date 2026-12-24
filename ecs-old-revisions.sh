#!/usr/bin/env bash
# List ECS task definition revisions that look safe to deregister.
# Read-only: it prints commands and changes nothing. Needs AWS CLI and jq.
# Usage: ./ecs-old-revisions.sh [how many newest revisions to keep, default 10]
set -euo pipefail
keep=${1:-10}
used=$(mktemp); trap 'rm -f "$used"' EXIT

for c in $(aws ecs list-clusters --output json | jq -r '.clusterArns[]'); do
  # Services: the current revision and every deployment still in progress
  aws ecs list-services --cluster "$c" --output json | jq -r '.serviceArns[]' |
    xargs -n 10 sh -c '[ $# -eq 0 ] || aws ecs describe-services --cluster "$0" --services "$@" --output json' "$c" |
    jq -r '.services[] | .taskDefinition, (.deployments[]?.taskDefinition), (.taskSets[]?.taskDefinition)
           | select(. != null)' >> "$used"
  # Tasks that run now, including the ones started by hand
  aws ecs list-tasks --cluster "$c" --output json | jq -r '.taskArns[]' |
    xargs -n 100 sh -c '[ $# -eq 0 ] || aws ecs describe-tasks --cluster "$0" --tasks "$@" --output json' "$c" |
    jq -r '.tasks[].taskDefinitionArn' >> "$used"
done

# EventBridge rules (default event bus) and EventBridge Scheduler
for r in $(aws events list-rules --output json | jq -r '.Rules[].Name'); do
  aws events list-targets-by-rule --rule "$r" --output json |
    jq -r '.Targets[].EcsParameters.TaskDefinitionArn // empty' >> "$used"
done
aws scheduler list-schedules --output json | jq -r '.Schedules[] | "\(.GroupName) \(.Name)"' |
while read -r group name; do
  aws scheduler get-schedule --group-name "$group" --name "$name" --output json < /dev/null |
    jq -r '.Target.EcsParameters.TaskDefinitionArn // empty' >> "$used"
done

for f in $(aws ecs list-task-definition-families --status ACTIVE --output json | jq -r '.families[]'); do
  # Sort by revision number here, newest first, and skip the ones to keep
  aws ecs list-task-definitions --family-prefix "$f" --status ACTIVE --output json |
    jq -r --arg f "$f" --argjson keep "$keep" '[.taskDefinitionArns[]
      | select((split("/")[-1] | split(":")[0]) == $f)]
      | sort_by(split(":")[-1] | tonumber) | reverse | .[$keep:][]' |
  while read -r arn; do
    grep -qxF "$arn" "$used" || echo "aws ecs deregister-task-definition --task-definition ${arn##*/}"
  done
done
