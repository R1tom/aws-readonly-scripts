# AWS read-only scripts

Five small Bash scripts that answer common AWS questions. They need the AWS CLI and `jq` (the Amplify one also needs `curl`). They only read: no script creates, changes or deletes anything in your account.

| Script | Question it answers | Guide |
|---|---|---|
| `ecs-why-stopped.sh <cluster> <service>` | Why do my ECS tasks keep stopping? | [Guide](https://puzaricloud.in/apps/aws/ecs-crashloop-alerts/how-to-find-why-ecs-tasks-keep-stopping) |
| `ecs-old-revisions.sh [keep]` | Which old task definition revisions look safe to remove? | [Guide](https://puzaricloud.in/apps/aws/ecs-task-definition-cleanup/how-to-deregister-and-delete-old-ecs-task-definitions) |
| `aws-expiring-certs.sh [days] [regions]` | Which ACM, IAM and RDS certificates and Route 53 domains expire soon? | [Guide](https://puzaricloud.in/apps/aws/certificate-expiry-calendar/how-to-get-alerts-before-aws-certificates-expire) |
| `cert-in-log-check.sh` | Do my CloudTrail and CloudWatch settings fit India's CERT-In 180-day log rule? | [Guide](https://puzaricloud.in/apps/aws/india-cloud-compliance/how-to-check-cert-in-log-retention-on-aws) |
| `amplify-last-failures.sh [lines]` | Which Amplify branches fail to build, and why? | [Guide](https://puzaricloud.in/apps/aws/amplify-build-alerts/how-to-find-why-an-amplify-build-failed) |

## Limits

- `ecs-old-revisions.sh` prints commands and runs none of them. It does not see Step Functions, custom event buses, other Regions, or revisions named in your own code. Check those first.
- `aws-expiring-certs.sh` does not cover SAML providers, Client VPN, KMS imported keys, AppSync keys or Private CA.
- `cert-in-log-check.sh` checks settings. It does not certify you and is not legal advice.

## How they were tested

With the real AWS CLI against [moto](https://github.com/getmoto/moto), a local AWS simulator. Where moto has no data (stopped tasks, Amplify jobs, RDS certificates, domains), with sample answers written by hand. They have not been run on a real AWS account yet, so please open an issue if one misbehaves.

## Licence

MIT, see [LICENSE](LICENSE).

Made by [PuzariCloud](https://puzaricloud.in/apps/aws/), which also sells AWS tools for the same jobs.
