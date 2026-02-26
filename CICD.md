# CI/CD Guide

This document explains the GitHub Actions CI/CD flow and required GitHub configuration for this repository.

## Workflow File

- `.github/workflows/deploy.yml`

## Pipeline Flow

### 1) Pull Request Validation (`pull_request` to `main` or `develop`)
Runs `terraform-checks` job:
- `terraform fmt -check -recursive`
- `terraform init -input=false`
- `terraform validate`
- `terraform plan -var="image_tag=${GITHUB_SHA}"`

Purpose:
- Prevent unformatted/invalid Terraform from merging
- Preview infra changes before deployment

### 2) Push Plan (`push` to `main` or `develop`)
Runs `terraform-plan` job:
- Terraform init
- Terraform plan saved to `tfplan`
- Uploads `tfplan` as a short-lived artifact
- Maps branch -> deploy environment:
  - `main` -> `production`
  - `develop` -> `develop`

### 3) Deploy (`push` to `main` or `develop`)
Runs `deploy` job:
- Uses environment protection gate (`production` or `develop`)
- Downloads reviewed plan artifact
- Builds/pushes Docker image tagged with commit SHA
- Applies Terraform from the saved plan (`terraform apply tfplan`)

## Security Controls Implemented

- OIDC federation to AWS (no long-lived AWS keys in GitHub Secrets)
- Commit SHA image tags instead of `latest`
- Environment-based deployment approval gates
- Workflow concurrency control to prevent overlapping deploys on the same ref
- Upgraded GitHub Actions and Terraform setup actions

## Required GitHub Configuration

## 1) Repository Secret
Create this repository secret:
- `AWS_ROLE_TO_ASSUME` = IAM role ARN used by GitHub Actions

Example:
- `arn:aws:iam::123456789012:role/github-actions-terraform-deploy`

## 2) GitHub Environments
Create environments in repository settings:
- `production`
- `develop`

Recommended protection rules:
- `production`: required reviewers enabled
- Optional wait timer for production
- Restrict deployment branches (`main` only for production)

## 3) Branch Protections
Recommended:
- Require pull request before merge to `main`
- Require status checks to pass (at minimum `Terraform Checks (PR)`)
- Dismiss stale approvals on new commits

## AWS OIDC Setup (One-Time)

## 1) Create IAM OIDC Provider
Provider URL:
- `https://token.actions.githubusercontent.com`

Audience:
- `sts.amazonaws.com`

## 2) Create/Update IAM Role Trusted by GitHub
Trust policy should restrict repo and branch refs.

Example trust policy (adjust owner/repo/branches):

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": [
            "repo:PatrickCoakley23/devops-takehome:ref:refs/heads/main",
            "repo:PatrickCoakley23/devops-takehome:ref:refs/heads/develop",
            "repo:PatrickCoakley23/devops-takehome:pull_request"
          ]
        }
      }
    }
  ]
}
```

## 3) Attach Least-Privilege IAM Permissions
Minimum capabilities needed:
- ECR login/push
- ECS update/deploy actions (if used)
- Terraform-managed AWS resources used by this stack
- S3/DynamoDB only if/when remote backend is introduced

> Keep permissions scoped to this project’s resources where possible.

## Operational Notes

- Current scope intentionally excludes Terraform backend migration.
- Image tag is always commit SHA (`${GITHUB_SHA}`), improving traceability and rollback.
- If you re-run a workflow for the same commit, it reuses the same tag.

## Troubleshooting

- **OIDC assume-role fails**: verify `AWS_ROLE_TO_ASSUME`, trust policy `sub`, and branch ref.
- **Environment gate blocks deploy**: check required reviewers and branch restrictions.
- **Terraform plan fails in PR**: ensure required variables are present in `terraform/terraform.tfvars` defaults or in CI vars/secrets.
- **ECR push fails**: verify ECR repository exists and IAM role includes push permissions.
