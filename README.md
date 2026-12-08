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
- Compliant and deliberately noncompliant configurations are tested.
- CI verifies expected policy findings rather than relying solely on command exit codes.
- Policy-engine upgrades are validated against a controlled Terraform fixture before and after remediation.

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
          +---- Checkout v1.0.0 Baseline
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
                  |
                  +---- Policy Evolution:
                         v1.0.0 vs v1.1.0
                  |
                  +---- Remediation:
                         Both Versions Pass
```

The engine's Rego policies are not copied into this repository. GitHub Actions checks out the engine into the workflow workspace and evaluates the consumer's Terraform plans against that revision.

The v1.0.0 checkout is retained as a historical baseline for the controlled policy-evolution validation. The consumer's current policy-engine dependency remains pinned to v1.1.0.

## Policy Coverage

The consumed v1.1.0 engine contains 13 policies across three categories.

| Category | Policy IDs | Enforcement Focus |
|---|---|---|
| Network | `AWS-NET-001` – `AWS-NET-004` | SSH, RDP, database ingress, and public S3 exposure |
| Encryption | `AWS-ENC-001` – `AWS-ENC-005` | EBS, S3, RDS, approved customer-managed KMS keys, and EFS encryption at rest |
| Governance | `AWS-GOV-001` – `AWS-GOV-004` | Required tags, naming conventions, environment values, and non-empty tag values |

The policy engine remains the authoritative source for policy definitions and enforcement contracts.

The original compliant and noncompliant fixtures cover the 12 baseline policy IDs. AWS-ENC-005 is independently validated through the controlled policy-evolution fixture.

## Test Fixtures

Three Terraform configurations demonstrate positive, negative, and version-transition behavior.

| Fixture | Purpose | Expected Result |
|---|---|---|
| `examples/compliant/` | Models AWS resources configured to satisfy the baseline policies | Zero findings and zero evaluation exceptions |
| `examples/noncompliant/` | Deliberately introduces security and governance violations | All 12 baseline policy IDs produce findings |
| `examples/policy-evolution/` | Isolates EFS encryption enforcement across engine versions | v1.0.0 does not detect the violation; v1.1.0 detects AWS-ENC-005 |

The policy-evolution fixture initially defines an EFS file system with `encrypted = false`. The same generated Terraform plan is evaluated against both engine revisions.

After confirming the new policy's enforcement behavior, the fixture is remediated to `encrypted = true` and evaluated against both versions again.

## CI Validation

Workflow:

`.github/workflows/policy-consumer-ci.yml`

The workflow executes on pushes and pull requests targeting `main`, with manual execution also supported through `workflow_dispatch`.

Validation includes:

1. Consumer and pinned policy-engine checkout.
2. v1.0.0 baseline engine checkout.
3. Verification of both immutable engine revisions.
4. Terraform and Conftest installation.
5. Conftest archive checksum verification.
6. Terraform formatting validation.
7. Terraform initialization and configuration validation.
8. Terraform plan generation for all three fixtures.
9. Plan JSON generation.
10. Compliant policy evaluation.
11. Noncompliant policy-denial verification.
12. Controlled policy-evolution validation.
13. Verification of expected policy findings and evaluation exceptions.

### Toolchain

| Component | Version |
|---|---|
| GitHub Actions Runner | `ubuntu-24.04` |
| Terraform | `1.15.8` |
| AWS Provider | `6.73.0` |
| Conftest | `0.71.1` |
| Current Policy Engine | `v1.1.0` |
| Baseline Policy Engine | `v1.0.0` |

### Verified CI Evidence

**Original consumer integration — Run #5**

[View original successful CI run](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47699369625)

- Compliant fixture: zero findings.
- Noncompliant fixture: all 12 expected policy IDs detected.
- Policy-evaluation exceptions: zero.

**Controlled policy evolution — Run #10**

[View policy-evolution CI run](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47941704485)

- v1.0.0: zero findings across all three categories.
- v1.1.0: exactly one AWS-ENC-005 finding.
- No unrelated findings or evaluation exceptions.

**Post-remediation validation — Run #11**

<badge color="success">Passed</badge>

[View remediation CI run](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47960647722)

- v1.0.0: zero findings across all three categories.
- v1.1.0: zero findings across all three categories.
- AWS-ENC-005 remediation verified.
- Policy-evaluation exceptions: zero.
- Infrastructure deployment: none.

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
│   ├── noncompliant/
│   │   └── main.tf
│   │
│   └── policy-evolution/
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
| [Validation Evidence](docs/VALIDATION_EVIDENCE.md) | Test fixtures, CI results, policy findings, and policy-evolution evidence |

## Security and Scope

This project demonstrates plan-time policy enforcement. It is not an infrastructure deployment pipeline.

- No `terraform apply` operation is executed.
- No live AWS resources are provisioned.
- Placeholder AWS credentials are used for provider initialization and plan generation.
- GitHub Actions uses read-only repository permissions.
- The current policy engine is checked out using an immutable commit SHA.
- Generated Terraform plans and JSON files are not committed or uploaded as workflow artifacts.
- Evaluation exceptions are treated as validation failures.

**Known limitation:** The Terraform fixtures constrain the AWS provider to `6.73.0`, but committed `.terraform.lock.hcl` files have not yet been added. Provider checksum locking is a future dependency-management improvement.

## Engineering Outcomes

This project demonstrates practical implementation of:

- Centralized policy distribution across independent repositories.
- Immutable Git dependency pinning.
- Terraform plan-based security validation.
- OPA and Conftest policy enforcement.
- Positive and negative integration testing.
- Automated verification of expected policy outcomes.
- Controlled policy-engine version upgrades.
- Policy regression testing across immutable engine revisions.
- Remediation validation against both old and new policy versions.
- CI security boundaries and sensitive plan-data handling.

The objective is to demonstrate how infrastructure policy enforcement can be integrated into an independent Terraform consumer without duplicating or tightly coupling policy implementation to infrastructure code.