# aws-devops-lab

A small but complete DevOps project on AWS. It builds a single-node Kubernetes (k3s) lab with Terraform and shows the pieces a DevOps engineer works with every day: infrastructure as code, CI/CD, GitOps, secrets, observability and cost control.

Everything runs on one EC2 instance in a public subnet. There is no SSH and no open inbound port: the node is reached only through AWS Systems Manager (SSM).

## Getting started

Install the tools:

- terraform
- awscli
- kubectl
- session-manager-plugin

Clone the repository and install the pre-commit hooks(gitleaks, terraform fmt, basic hygiene):

```bash
pre-commit install
```

## AWS configuration

Configure AWS credentials (keys stay in ~/.aws, never in the repo)
```bash
aws configure --profile aws-devops-lab
aws sts get-caller-identity --profile aws-devops-lab
export AWS_PROFILE=aws-devops-lab
```

The project runs on the AWS Free plan in `us-east-2` (see [decisions](docs/decisions.md)).

## Project structure

```text
bootstrap/   # state bucket: created once, never destroyed
infra/       # lab infrastructure: can be destroyed and recreated
docs/        # decisions and, later, architecture and results
app/         # contains a multi-stage Dockerfile that builds podinfo from source.
```

The two Terraform projects are separate on purpose: the state bucket must outlive the lab (see [decisions](docs/decisions.md)).

## Terraform state backend (bootstrap)

Terraform state is stored remotely in S3 with native locking (no DynamoDB). The bucket is created once by the configuration in `bootstrap/`. The bucket has `prevent_destroy = true`, so `terraform destroy` does not delete it.

The bucket does not exist yet on the first run, so it starts with local state:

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

`bootstrap/` also creates the GitHub OIDC provider, the IAM roles used by CI, and the ECR repository for application images (immutable tags, last 5 images kept). The image push role can be assumed only by workflows on `main`.

## Infrastructure (infra)

The lab lives in `infra/` with its own state (`infra/terraform.tfstate` in the same bucket). It creates:

- a VPC with two public subnets, an Internet Gateway and a route table
- a security group with no inbound rules and egress limited to ports 80 and 443
- an IAM role and instance profile that let the node register in SSM
- one EC2 instance (`m7i-flex.large`, Amazon Linux 2023) that installs a pinned k3s version through user-data

```bash
cd infra
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Applies run from a saved plan, so exactly the reviewed changes are applied. Plan files are never committed. The node needs two to three minutes after `apply` to finish installing k3s.

## Accessing the cluster

The Kubernetes API port (6443) is not exposed. `kubectl` reaches it through an SSM port-forward.

k3s writes the cluster's kubeconfig (the address and credentials that `kubectl` needs) to a file on the node. Read it through SSM and save it outside the repository. It already points to `https://127.0.0.1:6443`, the local end of the tunnel:

```bash
cd infra
ID=$(terraform output -raw k3s_instance_id)
CMD_ID=$(aws ssm send-command \
  --instance-ids "$ID" \
  --document-name AWS-RunShellScript \
  --parameters 'commands=["cat /etc/rancher/k3s/k3s.yaml"]' \
  --query Command.CommandId --output text)
aws ssm wait command-executed --command-id "$CMD_ID" --instance-id "$ID"
mkdir -p ~/.kube
aws ssm get-command-invocation \
  --command-id "$CMD_ID" --instance-id "$ID" \
  --query StandardOutputContent --output text > ~/.kube/aws-devops-lab.yaml
chmod 600 ~/.kube/aws-devops-lab.yaml
```

Open the tunnel in a second terminal (it stays in the foreground):

```bash
cd infra
export AWS_PROFILE=aws-devops-lab
aws ssm start-session \
  --target $(terraform output -raw k3s_instance_id) \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["6443"],"localPortNumber":["6443"]}'
```

Then use the cluster in the first terminal:

```bash
export KUBECONFIG=~/.kube/aws-devops-lab.yaml
kubectl get nodes
```

The kubeconfig changes with every node rebuild, so fetch it again after one.

## CI/CD for infrastructure

The `Terraform` workflow runs when `infra/` or the workflow itself changes:

- on a pull request it posts the plan as a comment;
- after merge it plans again and waits for approval in the `production` environment, then applies that saved plan.

AWS access uses OIDC, so no AWS keys are stored in GitHub. To set it up in a fork:

1. Apply `bootstrap/` (see above).
2. Add repository secrets `AWS_ACCOUNT_ID` and `PLAN_PASSPHRASE` (`openssl rand -hex 32`).
3. Create the `production` environment with a required reviewer, limited to the `main` branch.

## Contributing workflow

- `main` is protected: changes go through pull requests with green CI.
- Commits and PR titles follow [Conventional Commits](https://www.conventionalcommits.org/).
- Never commit secrets, keys, kubeconfig or Terraform state.

## Documentation

- [Decisions](docs/decisions.md): key choices with reasons and trade-offs

## License

MIT, see [LICENSE](LICENSE).
