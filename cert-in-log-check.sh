#!/usr/bin/env bash
# Check the AWS settings behind CERT-In's 180-day log rule.
# Read-only. Needs AWS CLI and jq. It checks settings, it does not certify you.
# Usage: ./cert-in-log-check.sh
set -euo pipefail
export AWS_DEFAULT_OUTPUT=json
india() { [ "$1" = ap-south-1 ] || [ "$1" = ap-south-2 ]; }

echo "== CloudTrail"
trails=""
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  trails+=$(aws cloudtrail describe-trails --no-include-shadow-trails --region "$r" | jq -c '.trailList[]')$'\n'
done
[ -n "$(echo "$trails" | tr -d '[:space:]')" ] || echo "FAIL  no trail found"

echo "$trails" | while read -r t; do
  [ -n "$t" ] || continue
  name=$(jq -r .Name <<< "$t"); home=$(jq -r .HomeRegion <<< "$t"); bucket=$(jq -r .S3BucketName <<< "$t")
  echo "-- trail $name ($home)"
  on=$(aws cloudtrail get-trail-status --name "$(jq -r .TrailARN <<< "$t")" --region "$home" < /dev/null | jq -r .IsLogging)
  [ "$on" = true ] && echo "ok    logging is on" || echo "FAIL  logging is off"
  [ "$(jq -r .IsMultiRegionTrail <<< "$t")" = true ] && echo "ok    covers all regions" || echo "FAIL  covers one region only"
  [ "$(jq -r .LogFileValidationEnabled <<< "$t")" = true ] && echo "ok    log file validation on" || echo "WARN  log file validation off"

  loc=$(aws s3api get-bucket-location --bucket "$bucket" < /dev/null 2>/dev/null | jq -r '.LocationConstraint // "us-east-1"') ||
    { echo "WARN  cannot read bucket $bucket (another account?)"; continue; }
  india "$loc" && echo "ok    bucket $bucket is in India ($loc)" || echo "WARN  bucket $bucket is in $loc, outside India"
  short=$(aws s3api get-bucket-lifecycle-configuration --bucket "$bucket" < /dev/null 2>/dev/null |
    jq -r '[.Rules[] | select(.Status == "Enabled") | .Expiration.Days // empty | select(. < 180)] | min // empty') || short=""
  [ -z "$short" ] && echo "ok    no lifecycle rule deletes logs before 180 days" ||
    echo "FAIL  a lifecycle rule deletes objects after $short days"
done

echo "== CloudWatch log groups in India kept for less than 180 days"
for r in ap-south-1 ap-south-2; do
  aws logs describe-log-groups --region "$r" 2>/dev/null |
    jq -r --arg r "$r" '.logGroups[] | select(.retentionInDays and .retentionInDays < 180) | "\($r)  \(.logGroupName)  \(.retentionInDays) days"' || true
done
