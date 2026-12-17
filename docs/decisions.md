# Decisions

Key decisions with reasons and trade-offs. Newest at the bottom.

## 1. Terraform as the IaC tool
- **Decision:** Terraform (not OpenTofu).
- **Why:** it is the most widely used IaC tool and has the largest ecosystem of modules and docs.
- **Trade-off:** BUSL license of Terraform vs. open-source OpenTofu; irrelevant for a personal lab.

## 2. Region us-east-2
- **Decision:** all resources live in us-east-2 (Ohio).
- **Why:** low Spot prices and full coverage of the services used here.
- **Trade-off:** latency from Europe does not matter for this project.

## 3. Local hooks plus the same checks in CI
- **Decision:** pre-commit runs gitleaks, terraform fmt and basic hygiene checks locally; CI runs the same checks plus a full-history secret scan.
- **Why:** local hooks give fast feedback but can be skipped (`--no-verify`, no `pre-commit install`), so CI is the enforced layer.
- **Trade-off:** checks are defined in two places and need to stay in sync.

## 4. Protected main branch
- **Decision:** a ruleset on `main`: changes only through pull requests, required checks `pre-commit` and `gitleaks`, no force pushes or deletions. Zero required reviews.
- **Why:** nothing reaches `main` without passing checks. Reviews are not required because this is a solo project.
- **Trade-off:** in a team, at least one review would be required.

## 5. Minimal permissions in CI
- **Decision:** workflows run with `permissions: contents: read`.
- **Why:** least privilege; a compromised action cannot write to the repository.
- **Trade-off:** each new workflow that needs more access must request it explicitly.

## 6. Local access via an IAM user with a long-lived key
- **Decision:** an IAM user with administrator access and an access key in the local AWS CLI profile (never in the repo).
- **Why:** the simplest way to run Terraform locally; IAM Identity Center would require AWS Organizations, which is excluded to keep the starter credits.
- **Trade-off:** a long-lived admin key is a risk. CI will use OIDC instead of keys (stage 3), and the local key will be deleted at the end of the project.

## 7. Commit and merge conventions
- **Decision:** Conventional Commits for commits and PR titles; merge commit or rebase, no squash.
- **Why:** readable history that shows how the project was built, including fixes.
- **Trade-off:** history is less compact than with squash.


## 8. Remote state in S3 with native locking
- **Decision:** Terraform state is stored in an S3 bucket with `use_lockfile = true`; no DynamoDB lock table.
- **Why:** a shared state survives loss of the laptop and is readable by CI (stage 3); the lock prevents two runs from writing at once. Native S3 locking (Terraform 1.10+) removes one extra resource to create and pay for.
- **Trade-off:** requires Terraform >= 1.10; older setups use DynamoDB for locking.

## 9. Separate `bootstrap/` configuration for the state bucket
- **Decision:** the state bucket is created by its own configuration in `bootstrap/`, first with local state, then migrated into the bucket itself.
- **Why:** the bucket must exist before Terraform can store state in it. Keeping it apart from the main infrastructure means a `terraform destroy` of the lab does not touch the state. It also lets the CI role (stage 3) be scoped to the lab infrastructure without permission to manage the state bucket.
- **Trade-off:** a one-time manual procedure (create, then `init -migrate-state`) and one more directory to understand.

## 10. State bucket hardening
- **Decision:** versioning enabled, SSE-S3 (AES256) encryption, all four public-access blocks on, `prevent_destroy = true`.
- **Why:** versioning allows rolling back a corrupted state; state may contain sensitive values, so it is encrypted and never public; `prevent_destroy` stops an accidental delete.
- **Trade-off:** SSE-S3 gives less control than a KMS key, but KMS costs money and adds access complexity that a single-user lab does not need.

## 11. No AWS Budgets
- **Decision:** AWS Budgets are not used.
- **Why:** the account is on the AWS Free plan, which does not include Budgets (they require the Paid plan and advanced features, and the upgrade is irreversible). The Free plan limits the risk itself: it closes the account when credits run out or after six months, and AWS emails Free Tier usage alerts at 85% of limits.
- **Trade-off:** no custom threshold alerts. Mitigated by tagging resources, cost notes in the README and `terraform destroy` when the lab is idle. This deviates from the original plan and is recorded on purpose.

## 12. Pinned provider versions with a committed lock file
- **Decision:** AWS provider constrained to `~> 6.0`, and `.terraform.lock.hcl` is committed.
- **Why:** the constraint allows minor updates, the lock file fixes the exact version and checksums so local runs and CI behave the same.
- **Trade-off:** provider upgrades are a deliberate step (`terraform init -upgrade`), not automatic.

## 13. Tags through provider `default_tags`
- **Decision:** `Project` and `ManagedBy` tags are set once in the provider block.
- **Why:** every resource gets tags without repeating them, which helps with cost attribution and finding leftovers.
- **Trade-off:** resources that do not support tags (or need extra ones) still need explicit handling.

## 14. Public subnets without a NAT Gateway
- **Decision:** the node lives in a public subnet with a public IP; there is no NAT Gateway and no private subnets.
- **Why:** a NAT Gateway costs roughly $32 per month plus data processing, more than the rest of the lab. Without it the node still reaches the internet through the Internet Gateway, and its exposure is limited by the security group.
- **Trade-off:** the node has a public IPv4 address (also billed hourly). A production setup would use private subnets behind a NAT Gateway or VPC endpoints.

## 15. Two subnets in different availability zones
- **Decision:** two public subnets in two AZs, derived from the VPC CIDR with `cidrsubnet`; AZ names come from a data source, not hardcoded.
- **Why:** a Spot instance can be interrupted or unavailable in one AZ, and a second subnet lets it start in another. Subnets are free.
- **Trade-off:** only one node runs, so this is capacity flexibility, not high availability.

## 16. Security group with no inbound rules and a narrow egress
- **Decision:** the node security group has no ingress rules; egress is limited to TCP 80 and 443. Rules are separate `aws_vpc_security_group_egress_rule` resources.
- **Why:** access goes through SSM Session Manager, where the agent opens the outbound connection, so no inbound port is needed. Terraform removes the default allow-all egress, so egress is declared explicitly. Separate rule resources can be changed one by one without recreating the group.
- **Trade-off:** stricter than allow-all egress, but a new service on another port needs a new rule.

## 17. No NACLs, WAF or Network Firewall
- **Decision:** the security group is the only network filtering layer.
- **Why:** the node has no inbound traffic, so extra layers would cost more than the whole lab and add little protection.
- **Trade-off:** in production I would add egress filtering by domain and Kubernetes NetworkPolicies.

## 18. Apply from a saved plan
- **Decision:** applies run as `terraform plan -out=tfplan` followed by `terraform apply tfplan`; plan files are never committed.
- **Why:** what gets applied is exactly what was reviewed, and Terraform refuses a stale plan if the state changed in between. CI will use the same flow in stage 3.
- **Trade-off:** one extra step compared with a plain `apply`.
