# Decisions

Key decisions with reasons and trade-offs. Newest at the bottom.

## 1. Terraform as the IaC tool
- **Decision:** Terraform (not OpenTofu).
- **Why:** it is the most widely used IaC tool and has the largest ecosystem of modules and docs.
- **Trade-off:** BUSL license of Terraform vs. open-source OpenTofu; irrelevant for a personal lab.

## 2. Region us-east-2
- **Decision:** all resources live in us-east-2 (Ohio).
- **Why:** low prices and full coverage of the services used here.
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
- **Why:** an instance type can be out of capacity in one AZ, and a second subnet lets the node start in another. Subnets are free.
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

## 19. k3s on a single EC2 instance instead of EKS
- **Decision:** Kubernetes runs as single-node k3s on one EC2 instance.
- **Why:** EKS bills for the managed control plane (about $73 per month at $0.10 per hour) before any node is paid for. k3s is a lightweight, certified Kubernetes distribution; an idle node uses about 1 GB of memory.
- **Trade-off:** no high availability and no managed upgrades. Losing the node means rebuilding it from Terraform and Git.

## 20. Pinned k3s version
- **Decision:** the version is set in the `k3s_version` variable (taken from the `stable` channel) and passed to the installer.
- **Why:** "latest" would give a different cluster after every rebuild; a pinned version makes rebuilds reproducible.
- **Trade-off:** upgrades are manual: change the variable and the node is replaced.

## 21. On-demand instance instead of Spot
- **Decision:** the node runs on-demand. Spot stays available behind the `use_spot` variable (default `false`).
- **Why:** the AWS Free plan denies Spot through a service control policy. Checked with `aws ec2 run-instances --dry-run`: an on-demand `m7i-flex.large` request was allowed, the same request with Spot was denied. On-demand is paid from credits (about $0.10 per hour, a few dollars for the working sessions of this project) and needs no interruption handling.
- **Trade-off:** roughly twice the hourly price of Spot (observed Spot price $0.043 to $0.055 per hour). `use_spot = true` works on a Paid plan. This deviates from the original plan and is recorded on purpose.

## 22. Instance type m7i-flex.large on x86_64
- **Decision:** `m7i-flex.large` (2 vCPU, 8 GB), x86_64 rather than Graviton (ARM).
- **Why:** AWS documents that Free plan accounts can launch only free-plan-eligible instance types; the list comes from `aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true`. Of the eligible types with enough memory, this one leaves the most room: an idle k3s uses about 1 GB, and ArgoCD, Prometheus, Grafana and Loki are still to come. x86_64 avoids multi-arch image concerns.
- **Trade-off:** more expensive than smaller types. The type can be changed through `instance_type`.

## 23. Access through SSM Session Manager, no SSH
- **Decision:** port 22 stays closed; the instance role uses the AWS-managed `AmazonSSMManagedInstanceCore` policy.
- **Why:** the SSM agent opens the outbound connection, so no inbound port and no SSH keys are needed, and every session is tied to an IAM identity. The managed policy covers exactly what the agent needs and is maintained by AWS.
- **Trade-off:** needs the AWS CLI and the Session Manager plugin on the laptop. Other permissions (for example pulling from ECR) are added later as separate policies.

## 24. Kubernetes API through an SSM port-forward
- **Decision:** port 6443 is not exposed. `kubectl` connects through an SSM port-forward to `localhost:6443`. The kubeconfig is fetched with SSM `send-command` and stored in `~/.kube/`, never in the repository.
- **Why:** an exposed API is a common way to compromise a cluster; the tunnel keeps it closed. The kubeconfig contains a client certificate and key, which is full admin access. A new cluster generates new keys, so the file is fetched again after every rebuild. The k3s certificate is already valid for `127.0.0.1`.
- **Trade-off:** the tunnel must be opened before `kubectl` works, and these steps are documented in the README.

## 25. IMDSv2 only, hop limit 1
- **Decision:** `http_tokens = "required"` and `http_put_response_hop_limit = 1`.
- **Why:** the metadata service hands out temporary credentials of the node role. Version 2 requires a session token, which blocks simple SSRF attacks. With hop limit 1, packets from pods (one network hop further) cannot reach it, so a pod cannot borrow the node role.
- **Trade-off:** a pod that needs AWS access must get its own credentials; none is planned.

## 26. Traefik and ServiceLB disabled
- **Decision:** k3s is installed with `--disable traefik --disable servicelb`. The `local-path` storage class and metrics-server stay.
- **Why:** there is no domain and access is through port-forward, so the built-in ingress controller and load balancer would only use memory. `local-path` is needed for Prometheus and Loki volumes.
- **Trade-off:** an ingress controller has to be added if the lab ever gets a domain.

## 27. The instance is replaced when user-data changes
- **Decision:** `user_data_replace_on_change = true`.
- **Why:** user-data runs only on the first boot, so changing it on a running instance would do nothing. Replacing the node keeps the code and the running node in sync and makes a clean cluster one command: `terraform apply -replace=aws_instance.k3s`.
- **Trade-off:** data on the node disk (metrics, logs, local-path volumes) is lost on every replacement.

## 28. AMI resolved through a public SSM parameter
- **Decision:** the Amazon Linux 2023 image ID is read from `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64` instead of being hardcoded.
- **Why:** AMI IDs differ per region and go stale; AWS publishes the current one under a stable name. Amazon Linux 2023 has the SSM agent preinstalled.
- **Trade-off:** when AWS publishes a new image, the next plan wants to replace the node. If that gets in the way, `lifecycle { ignore_changes = [ami] }` pins the image.

## 29. GitHub Actions authenticates to AWS with OIDC
- **Decision:** workflows get short-lived credentials through GitHub's OIDC provider; no AWS keys are stored in GitHub. The trust conditions use the immutable subject format with owner and repository IDs.
- **Why:** there is no long-lived secret to leak or rotate, and only this repository can assume the roles.
- **Trade-off:** more setup than pasting a key into repository secrets.

## 30. Separate plan and apply roles
- **Decision:** the plan role is read-only (plus the state lock) and trusts pull requests and `main`. The apply role trusts only the `production` environment. It has `PowerUserAccess` and IAM rights limited to the node role and instance profile.
- **Why:** code in a pull request must not be able to change infrastructure, and the apply role must not be able to grant itself administrator access.
- **Trade-off:** `PowerUserAccess` is broader than strictly needed. New IAM resources require a change in `bootstrap/`, applied from a laptop.

## 31. Manual approval before apply
- **Decision:** the apply job runs in the `production` environment with a required reviewer and is limited to `main`.
- **Why:** the lab is destroyed between sessions, so a merge must not silently create paid resources again.
- **Trade-off:** one extra click for every apply.

## 32. The saved plan is passed between jobs as an encrypted artifact
- **Decision:** the plan job encrypts `tfplan` with a passphrase from repository secrets and uploads it with one day retention; the apply job decrypts and applies it. The readable plan is published with the account ID and IP addresses masked.
- **Why:** the apply must match the plan that was approved, and artifacts and logs of a public repository are visible to others.
- **Trade-off:** one more secret to manage (not a cloud credential). Masking covers known fields only, so secrets must never be put into Terraform values.

## 33. The ECR repository lives in `bootstrap/`
- **Decision:** the repository is managed by the long-lived `bootstrap/` project, with immutable tags and only the last 5 images kept.
- **Why:** `infra/` is destroyed between sessions, and images must survive that.
- **Trade-off:** changes are applied manually, and rollback is limited to the images still stored.

## 34. A separate role for pushing images
- **Decision:** image push uses its own OIDC role that only workflows on `main` can assume and that can write to one repository.
- **Why:** the build pipeline does not need Terraform permissions.
- **Trade-off:** one more IAM role to maintain.

## 35. The node pulls images with an AWS managed policy
- **Decision:** the node role gets `AmazonEC2ContainerRegistryPullOnly`, and the apply role may attach only this policy and the SSM one.
- **Why:** a narrower inline policy would require `iam:PutRolePolicy` in CI, which would let it grant the node any permission.
- **Trade-off:** the node can pull from every repository in the account.

## 36. podinfo is built from source
- **Decision:** a multi-stage Dockerfile builds podinfo from a pinned release commit.
- **Why:** it keeps control over the runtime image and allows patching dependencies.
- **Trade-off:** version updates are manual and the image differs slightly from the official one.

## 37. Trivy blocks on fixable HIGH and CRITICAL findings
- **Decision:** the scan fails on HIGH and CRITICAL vulnerabilities that have a fix.
- **Why:** unfixed findings cannot be acted on and would block every merge.
- **Trade-off:** unfixed and lower severity issues are not reported.

## 38. Pinned base images, upgraded packages
- **Decision:** base images are pinned by digest, Alpine packages are upgraded at build time, and `golang.org/x/net` is bumped to a fixed version.
- **Why:** the first scan found 14 HIGH vulnerabilities with available fixes.
- **Trade-off:** builds are not fully reproducible.

## 39. The image tag is updated through a pull request
- **Decision:** after a push to ECR the pipeline opens a pull request that changes only the tag in `deploy/podinfo/`.
- **Why:** ArgoCD reads Git, and `main` does not accept direct pushes.
- **Trade-off:** one extra merge for every new image, and checks on that pull request need manual approval.

## 40. The full registry address is stored in the manifest
- **Decision:** the manifest contains the ECR address including the AWS account ID.
- **Why:** no manual step is needed when the cluster is rebuilt.
- **Trade-off:** the account ID is public. It is not a credential, but it was masked in CI logs before.
