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
