#!/usr/bin/env bash
# List ACM, IAM and RDS certificates and Route 53 domains that expire soon.
# Read-only. Needs AWS CLI and jq.
# Usage: ./aws-expiring-certs.sh [days, default 45] [regions, default: all enabled]
set -euo pipefail
days=${1:-45}
regions=${2:-$(aws ec2 describe-regions --query 'Regions[].RegionName' --output text)}
limit=$(( $(date +%s) + days * 86400 ))

# Reads "date <tab> what" lines and prints the ones before the limit
soon() {
  jq -rR --argjson limit "$limit" 'split("\t")
    | (.[0] | if test("^[0-9.]+$") then tonumber   # CLI v1 prints seconds, v2 prints ISO dates
        else sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | fromdateiso8601 end) as $t
    | select($t < $limit) | "\($t | strftime("%Y-%m-%d"))  \(.[1])"'
}
export AWS_DEFAULT_OUTPUT=json TZ=UTC

{
  for r in $regions; do
    # Without keyTypes, ACM leaves out ECDSA and larger RSA certificates
    aws acm list-certificates --region "$r" \
      --includes keyTypes=RSA_1024,RSA_2048,RSA_3072,RSA_4096,EC_prime256v1,EC_secp384r1,EC_secp521r1 |
      jq -r --arg r "$r" '.CertificateSummaryList[] | select(.NotAfter)
        | "\(.NotAfter)\tACM \($r) \(.DomainName) (\(.Type), \(if .InUse then "in use" else "not in use" end))"'
    aws rds describe-db-instances --region "$r" |
      jq -r --arg r "$r" '.DBInstances[] | select(.CertificateDetails.ValidTill)
        | "\(.CertificateDetails.ValidTill)\tRDS \($r) \(.DBInstanceIdentifier) (\(.CertificateDetails.CAIdentifier))"'
  done
  aws iam list-server-certificates |
    jq -r '.ServerCertificateMetadataList[] | "\(.Expiration)\tIAM server certificate \(.ServerCertificateName)"'
  aws route53domains list-domains --region us-east-1 |
    jq -r '.Domains[] | "\(.Expiry)\tDomain \(.DomainName) (auto-renew \(if .AutoRenew then "on" else "off" end))"'
} | soon | sort
