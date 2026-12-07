# Terraform Policy Consumer

A reference implementation demonstrating how an independent Terraform repository consumes and enforces security and governance policies from a centrally maintained AWS Policy-as-Code Engine.

The integration uses Terraform plan JSON, Open Policy Agent (OPA) policies through Conftest, and GitHub Actions to validate infrastructure configurations before deployment.

**No live AWS infrastructure is provisioned.**

## Project Overview

This repository demonstrates a decoupled policy-consumption model:

- Terraform configurations are maintained independently from the policy engine.
- The policy engine is consumed at a pinned, immutable Git commit.
- Terraform plans are generated and converted to JSON in CI.
- Conftest evaluates plans against the engine's Rego policies.
- Both compliant and deliberately noncompliant configurations are tested.
- CI verifies expected policy findings rather than relying solely on command exit codes.

**Policy engine:** [DauntaeW/policy-as-code-engine](https://github.com/DauntaeW/policy-as-code-engine)

**Consumed release:** [`v1.1.0`](https://github.com/DauntaeW/policy-as-code-engine/releases/tag/v1.1.0)

**Pinned engine commit:**

`81d2a5abe9e3af4f25d887fb10d7dc9edf598992`

## Architecture

The consumer and policy engine are maintained as separate repositories.

```text
Terraform Consumer Repository
          |
          v
    GitHub Actions
          |
          +---- Checkout Policy Engine
          |     (Pinned Commit SHA)
          |
          +---- Terraform Init / Validate
          |
          +---- Generate Terraform Plans
          |
          +---- Convert Plans to JSON
          |
          +---- Conftest Policy Evaluation
          |       |
          |       +---- Network
          |       +---- Encryption
          |       +---- Governance
          |
          +---- Verify Expected Outcomes
                  |
                  +---- Compliant: Pass
                  |
                  +---- Noncompliant: Denied
```

The engine's Rego policies are not copied into this repository. GitHub Actions checks out the engine into the workflow workspace and evaluates the consumer's Terraform plans against that revision.

## Policy Coverage

The consumed v1.1.0 engine contains 13 policies across three categories. The existing baseline fixtures currently assert findings for 12 policy IDs. AWS-ENC-005 is introduced into the consumer's controlled policy-evolution test in Phase 4.

| Category | Policy IDs | Enforcement Focus |
|---|---|---|
| Network | `AWS-NET-001` – `AWS-NET-004` | SSH, RDP, database ingress, and public S3 exposure |
| Encryption | `AWS-ENC-001` – `AWS-ENC-004` | EBS, S3, RDS, and approved customer-managed KMS keys |
| Governance | `AWS-GOV-001` – `AWS-GOV-004` | Required tags, naming conventions, environment values, and non-empty tag values |

The policy engine remains the authoritative source for policy definitions and enforcement contracts.

## Test Fixtures

Two independent Terraform configurations demonstrate positive and negative policy enforcement.

| Fixture | Purpose | Expected Result |
|---|---|---|
| `examples/compliant/` | Models AWS resources configured to satisfy all policies | Zero findings and zero evaluation exceptions |
| `examples/noncompliant/` | Deliberately introduces security and governance violations | All 12 expected policy IDs produce findings |

The noncompliant fixture verifies that the integration can detect policy violations across every category.

## CI Validation

Workflow:

`.github/workflows/policy-consumer-ci.yml`

The workflow executes on pushes and pull requests targeting `main`, with manual execution also supported through `workflow_dispatch`.

Validation includes:

1. Consumer and pinned policy-engine checkout.
2. Terraform and Conftest installation.
3. Conftest archive checksum verification.
4. Terraform formatting validation.
5. Terraform initialization and configuration validation.
6. Terraform plan generation for both fixtures.
7. Plan JSON generation.
8. Compliant policy evaluation.
9. Noncompliant policy-denial verification.
10. Verification of expected policy IDs and evaluation exceptions.

### Toolchain

| Component | Version |
|---|---|
| GitHub Actions Runner | `ubuntu-24.04` |
| Terraform | `1.15.8` |
| AWS Provider | `6.73.0` |
| Conftest | `0.71.1` |
| Policy Engine | `v1.1.0` pinned by commit SHA |

### Verified CI Evidence

<badge color="success">Passing</badge>

The consumer integration has successfully completed its CI validation.

- Compliant fixture: zero findings across all three policy categories.
- Noncompliant fixture: all 12 expected policy IDs detected.
- Policy-evaluation exceptions: zero.
- Infrastructure deployment: none.

[View latest successful CI run](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47705428743)

Detailed results are documented in [VALIDATION_EVIDENCE.md](docs/VALIDATION_EVIDENCE.md).

## Repository Structure

```text
terraform-policy-consumer/
│
├── .github/
│   └── workflows/
│       └── policy-consumer-ci.yml
│
├── docs/
│   ├── ARCHITECTURE.md
│   ├── POLICY_ADOPTION.md
│   └── VALIDATION_EVIDENCE.md
│
├── examples/
│   ├── compliant/
│   │   └── main.tf
│   │
│   └── noncompliant/
│       └── main.tf
│
├── .gitignore
└── README.md
```

## Documentation

| Document | Description |
|---|---|
| [Architecture](docs/ARCHITECTURE.md) | Repository boundaries, integration design, CI execution, and security considerations |
| [Policy Adoption](docs/POLICY_ADOPTION.md) | Engine pinning, policy evaluation, consumer integration, and upgrade procedures |
| [Validation Evidence](docs/VALIDATION_EVIDENCE.md) | Test fixtures, CI results, policy findings, and validation limitations |

## Security and Scope

This project demonstrates plan-time policy enforcement. It is not an infrastructure deployment pipeline.

- No `terraform apply` operation is executed.
- No live AWS resources are provisioned.
- Placeholder AWS credentials are used for provider initialization and plan generation.
- GitHub Actions uses read-only repository permissions.
- The policy engine is checked out using an immutable commit SHA.
- Generated Terraform plans and JSON files are not committed or uploaded as workflow artifacts.

**Known limitation:** The Terraform fixtures constrain the AWS provider to `6.73.0`, but committed `.terraform.lock.hcl` files have not yet been added. Provider checksum locking is a future dependency-management improvement.

## Engineering Outcomes

This project demonstrates practical implementation of:

- Centralized policy distribution across independent repositories.
- Immutable Git dependency pinning.
- Terraform plan-based security validation.
- OPA and Conftest policy enforcement.
- Positive and negative integration testing.
- Automated verification of expected policy outcomes.
- CI security boundaries and sensitive plan-data handling.
- Controlled policy-engine adoption and upgrade practices.

The objective is to demonstrate how infrastructure policy enforcement can be integrated into an independent Terraform consumer without duplicating or tightly coupling policy implementation to infrastructure code.
