# Consumer Architecture

## 1. Purpose

This repository demonstrates how an independent Terraform consumer can integrate and enforce policies from the [Policy-as-Code Engine](https://github.com/DauntaeW/policy-as-code-engine).

The consumer repository owns its Terraform configurations and CI workflow. The policy engine remains a separately maintained dependency. Policy source files are not copied into this repository.

The integration validates Terraform plans before infrastructure deployment. It does not provision AWS resources.

## 2. Repository boundaries

| Component | Responsibility |
|---|---|
| `terraform-policy-consumer` | Owns Terraform fixtures, CI orchestration, and consumer documentation |
| `policy-as-code-engine` | Owns Rego policies, policy metadata, policy data, and policy-engine tests |
| GitHub Actions | Checks out both repositories, generates Terraform plans, and evaluates policy results |
| Terraform | Validates configurations and produces machine-readable execution plans |
| Conftest | Evaluates Terraform plan JSON against the engine's Rego policies |
| jq | Parses Conftest JSON output and verifies expected policy outcomes |

The engine is checked out into the workflow workspace at `policy-engine/`. It is not a Git submodule and is not vendored into the consumer repository.

## 3. Integration architecture

```text
terraform-policy-consumer
│
├── examples/
│   ├── compliant/
│   │   └── main.tf
│   └── noncompliant/
│       └── main.tf
│
└── .github/workflows/
    └── policy-consumer-ci.yml
             │
             ▼
      GitHub Actions Runner
             │
             ├── Checkout consumer repository
             │
             ├── Checkout policy engine
             │   └── Immutable commit SHA
             │
             ├── Terraform format / init / validate
             │
             ├── Generate Terraform plans
             │
             ├── Convert plans to JSON
             │
             ├── Conftest policy evaluation
             │   ├── Network policies
             │   ├── Encryption policies
             │   └── Governance policies
             │
             └── Verify expected outcomes
                 ├── Compliant: zero findings
                 └── Noncompliant: all 12 policy IDs detected
```

## 4. Policy-engine dependency

The workflow checks out the engine using this immutable commit:

`81d2a5abe9e3af4f25d887fb10d7dc9edf598992`

The checkout is performed using `actions/checkout` with the engine repository and commit SHA explicitly specified.

This approach provides:

- Separation between policy authorship and policy consumption.
- A reproducible engine source revision.
- Controlled policy-engine upgrades.
- No need to copy or independently maintain Rego files in consumer repositories.

The encryption policy category also consumes the engine's approved KMS key data:

`policy-engine/policies/encryption/data`

The workflow explicitly supplies this directory to Conftest using `--data`.

## 5. Policy coverage

The v1.1.0 engine contains 13 policies across three categories. The existing baseline fixtures explicitly assert findings for 12 policy IDs. AWS-ENC-005 receives dedicated integration coverage through the controlled policy-evolution test.

| Category | Policy IDs | Coverage |
|---|---|---|
| Network | `AWS-NET-001` – `AWS-NET-004` | Unrestricted SSH, RDP, database ingress, and public S3 exposure |
| Encryption | `AWS-ENC-001` – `AWS-ENC-005` | EBS, S3, RDS encryption, approved customer-managed KMS keys, and EFS |
| Governance | `AWS-GOV-001` – `AWS-GOV-004` | Required tags, naming conventions, allowed environments, and non-empty tag values |

The engine repository remains the authoritative source for policy definitions and detailed policy contracts.

## 6. CI execution model

The workflow runs on `ubuntu-24.04` and performs these operations:

1. Checks out the consumer repository.
2. Checks out the policy engine at its pinned commit.
3. Installs Terraform `1.15.8`.
4. Installs Conftest `0.71.1` after verifying the downloaded archive checksum.
5. Checks Terraform formatting.
6. Initializes and validates each fixture.
7. Generates Terraform plans without refreshing remote infrastructure.
8. Converts each plan to JSON.
9. Evaluates network, encryption, and governance policies.
10. Verifies the expected compliant and noncompliant outcomes.

The AWS provider is constrained to version `6.73.0` in both fixtures.

The workflow uses placeholder AWS credentials and disables metadata access. These settings support provider initialization and plan generation without requiring real AWS credentials.

## 7. Security boundaries

This repository is a policy-validation demonstration, not an infrastructure deployment pipeline.

- No `terraform apply` operation is executed.
- No live AWS resources are provisioned.
- No production AWS credentials are required.
- The workflow requests only GitHub `contents: read` permission.
- The engine checkout uses `persist-credentials: false`.
- Terraform state, plan files, and generated plan JSON are excluded from Git through `.gitignore`.
- Generated plan JSON is consumed by the workflow and is not uploaded as a workflow artifact.

Terraform plan files and plan JSON can contain sensitive values. They should not be committed or published as CI artifacts without an explicit data-handling review.

## 8. Current dependency-management limitation

Both Terraform fixtures specify the AWS provider version as `6.73.0`. However, the current repository does not contain committed `.terraform.lock.hcl` files.

The exact provider version constraint limits version selection, but it does not provide the same committed checksum record and initialization controls as a lockfile.

A future hardening step is to generate and commit a lockfile for each independently initialized fixture, then use Terraform's read-only lockfile mode in CI.

## 9. Design outcome

The architecture demonstrates a separated policy distribution model:

- Policy logic is maintained centrally.
- Consumers reference a reviewed engine revision.
- Terraform plans are evaluated before deployment.
- Both passing and failing policy outcomes are tested.
- Policy-engine upgrades can be reviewed independently of consumer infrastructure changes.
