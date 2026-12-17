# aws-devops-lab

A small, complete DevOps project on AWS: Terraform, k3s on EC2 Spot, GitHub Actions (OIDC), ArgoCD, SOPS, Prometheus/Grafana/Loki.

## Prerequisites

- Terraform >= 1.10
- AWS CLI v2 and an AWS account (the project runs on the Free plan)
- pre-commit and gitleaks
- Region: `us-east-2` (see [decisions](docs/decisions.md))

## Getting started

```bash
# Download repo
git clone https://github.com/DePhobos/aws-devops-lab.git
cd aws-devops-lab

# Enable local checks (gitleaks, terraform fmt, basic hygiene)
pre-commit install
pre-commit run --all-files

# Configure AWS credentials (keys stay in ~/.aws, never in the repo)
aws configure --profile aws-devops-lab
aws sts get-caller-identity --profile aws-devops-lab

# Use this profile for the Terraform commands below
export AWS_PROFILE=aws-devops-lab
```

## Project structure

```text
bootstrap/   # state bucket: created once, never destroyed
infra/       # lab infrastructure: can be destroyed and recreated
docs/        # decisions and, later, architecture and results
```

The two Terraform projects are separate on purpose: the state bucket must outlive the lab (see [decisions](docs/decisions.md)).

## Terraform state backend (bootstrap)

Terraform state is stored remotely in S3 with native locking (no DynamoDB). The bucket is created once by the configuration in `bootstrap/`.

### First-time setup (from scratch)

The bucket does not exist yet, so the first run uses local state.

1. In `bootstrap/versions.tf`, temporarily comment out the `backend "s3"` block.
2. If the bucket name is taken, change `state_bucket_name` in `bootstrap/variables.tf` and the `bucket` value in the backend block (bucket names are global).
3. Create the bucket:
   ```bash
   cd bootstrap
   terraform init
   terraform apply
   ```
4. Uncomment the `backend "s3"` block and move the local state into the bucket:
   ```bash
   terraform init -migrate-state
   terraform plan                  # expected: No changes
   ```
5. Remove the leftover local files: `rm -f terraform.tfstate terraform.tfstate.backup`.

### Already set up

Run `terraform init` in `bootstrap/` to connect to the existing bucket.

The bucket has `prevent_destroy = true`, so `terraform destroy` does not delete it. To remove it for good, empty it (including old versions) and delete it manually.

## Network (infra)

The lab infrastructure lives in `infra/` with its own state (`infra/terraform.tfstate` in the same bucket). It currently creates a VPC, two public subnets, an Internet Gateway, a route table and a security group with no inbound rules. All of these are free.

```bash
cd infra
terraform init
terraform plan -out=tfplan
terraform apply tfplan          # expected: 10 resources added
```

Applies run from a saved plan, so exactly the reviewed changes are applied. Plan files are never committed.

### Teardown

```bash
cd infra
terraform destroy
```

This removes the lab resources. The state bucket in `bootstrap/` stays.

## Cost

The state backend costs a few cents per month (one small file in S3). The network resources in `infra/` (VPC, subnets, Internet Gateway, route table, security group) are free. Paid resources start with the compute stage (EC2 Spot, public IPv4, EBS volume); a full cost estimate will be added then. Run `terraform destroy` in `infra/` when the lab is not needed.

## Contributing workflow

- `main` is protected: changes go through pull requests with green CI.
- Commits and PR titles follow [Conventional Commits](https://www.conventionalcommits.org/).
- Never commit secrets, keys or Terraform state.

## Documentation

- [Decisions](docs/decisions.md): key choices with reasons and trade-offs

## License

MIT, see [LICENSE](LICENSE).
