# aws-devops-lab
AWS DevOps portfolio

A small, complete DevOps project on AWS: Terraform, k3s on EC2 Spot, GitHub Actions (OIDC), ArgoCD, SOPS, Prometheus/Grafana/Loki.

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
```

## Contributing workflow

- `main` is protected: changes go through pull requests with green CI.
- Commits and PR titles follow [Conventional Commits](https://www.conventionalcommits.org/).
- Never commit secrets, keys or Terraform state.

## License

MIT, see [LICENSE](LICENSE).# aws-devops-lab
