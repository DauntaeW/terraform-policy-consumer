# Consumer Validation Evidence

## 1. Purpose

This document records the validation strategy and successful CI evidence for the Terraform Policy Consumer integration.

The objective is to demonstrate that the consumer can:

- Generate Terraform plans independently of live AWS infrastructure.
- Evaluate plans using the separately maintained Policy-as-Code Engine.
- Accept compliant configurations.
- Detect deliberately introduced security and governance violations.
- Verify that every expected policy ID is evaluated successfully.

## 2. Validation environment

The consumer workflow runs on GitHub Actions using `ubuntu-24.04`.

| Component | Version or configuration |
|---|---|
| Runner | `ubuntu-24.04` |
| Terraform | `1.15.8` |
| AWS provider | `6.73.0` |
| Conftest | `0.71.1` |
| Policy engine | Commit `8e97111ab974f36b0c4d28e179104f64c8a7a770` |
| AWS region | `us-east-1` |
| AWS credentials | Placeholder test credentials |

The workflow verifies the downloaded Conftest archive against its published checksum before installation.

The AWS provider is configured with placeholder credentials and metadata access disabled. No real AWS credentials are required for this validation.

## 3. Validation pipeline

The GitHub Actions workflow performs the following checks:

| Stage | Validation |
|---|---|
| Source checkout | Checks out consumer repository |
| Engine checkout | Retrieves the engine at its pinned commit SHA |
| Tool installation | Installs Terraform and Conftest |
| Tool verification | Prints installed tool versions |
| Formatting | Runs `terraform fmt -check -recursive examples` |
| Initialization | Initializes both Terraform fixtures |
| Configuration validation | Runs `terraform validate` |
| Plan generation | Generates a plan for each fixture |
| Plan serialization | Converts each plan to JSON |
| Compliant evaluation | Requires zero findings and zero exceptions |
| Noncompliant evaluation | Requires all 12 expected policy IDs |
| Final summary | Reports the engine commit and validation outcomes |

No Terraform apply operation is performed.

## 4. Test fixtures

### 4.1 Compliant fixture

Location:

`examples/compliant/main.tf`

The compliant fixture represents Terraform resources configured to satisfy the engine's current network, encryption, and governance requirements.

Its coverage includes:

- Restricted SSH, RDP, and database ingress.
- Encrypted EBS resources.
- Encrypted S3 storage.
- S3 public-access protections.
- Encrypted RDS resources.
- Approved customer-managed KMS keys for sensitive resources.
- Required governance tags and compliant naming.

Expected outcome:

| Policy category | Expected findings | Expected exceptions |
|---|---:|---:|
| Network | 0 | 0 |
| Encryption | 0 | 0 |
| Governance | 0 | 0 |

### 4.2 Noncompliant fixture

Location:

`examples/noncompliant/main.tf`

The noncompliant fixture deliberately introduces policy violations.

Its coverage includes:

- Public SSH, RDP, and database ingress.
- Public S3 ACL and bucket-policy exposure.
- Disabled S3 public-access protections.
- Unencrypted EBS and RDS resources.
- Missing S3 server-side encryption.
- Unapproved KMS keys for sensitive resources.
- Missing, empty, or invalid governance tags.
- Invalid resource naming and environment values.

Expected outcome:

Every policy ID must produce at least one finding.

| Policy category | Expected policy IDs |
|---|---|
| Network | `AWS-NET-001` – `AWS-NET-004` |
| Encryption | `AWS-ENC-001` – `AWS-ENC-004` |
| Governance | `AWS-GOV-001` – `AWS-GOV-004` |

The workflow also requires zero policy-evaluation exceptions.

## 5. Verified CI execution

<badge color="success">Passed</badge>

**Reference execution:** Consumer CI Run #5

- Repository: `DauntaeW/terraform-policy-consumer`
- Consumer commit: `ed5d9037cdc3fdda906de9bd99461e3234f99916`
- Workflow run ID: `47699369625`
- Job ID: `146239649269`
- Engine commit: `8e97111ab974f36b0c4d28e179104f64c8a7a770`
- Result: `success`

[View GitHub Actions Run #5](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47699369625)

### 5.1 Compliant fixture results

The CI logs confirmed:

| Category | Findings | Exceptions | Result |
|---|---:|---:|---|
| Network | 0 | 0 | Pass |
| Encryption | 0 | 0 | Pass |
| Governance | 0 | 0 | Pass |

The compliant configuration passed all three policy categories.

### 5.2 Noncompliant fixture results

The CI logs confirmed the following policy findings:

| Policy ID | Findings |
|---|---:|
| AWS-NET-001 | 2 |
| AWS-NET-002 | 2 |
| AWS-NET-003 | 3 |
| AWS-NET-004 | 3 |
| AWS-ENC-001 | 4 |
| AWS-ENC-002 | 1 |
| AWS-ENC-003 | 2 |
| AWS-ENC-004 | 5 |
| AWS-GOV-001 | 7 |
| AWS-GOV-002 | 4 |
| AWS-GOV-003 | 7 |
| AWS-GOV-004 | 7 |

All 12 expected policy IDs produced findings.

No policy-evaluation exceptions were reported.

### 5.3 Workflow result

The reference execution successfully completed:

- Consumer repository checkout.
- Pinned policy-engine checkout.
- Terraform and Conftest installation.
- Tool-version verification.
- Terraform formatting validation.
- Terraform plan generation for both fixtures.
- Compliant policy evaluation.
- Noncompliant policy-denial verification.
- Consumer integration summary.

The final workflow summary reported:

```text
Consumer policy integration validation passed.
Engine commit: 8e97111ab974f36b0c4d28e179104f64c8a7a770
Compliant fixture: zero findings.
Noncompliant fixture: all 12 policy IDs denied.
```

## 6. Evidence interpretation

The successful execution demonstrates both sides of the policy-enforcement contract.

**Positive validation:** A compliant Terraform plan passes all policy categories without findings or evaluation exceptions.

**Negative validation:** A noncompliant Terraform plan produces findings for every expected policy ID. The workflow verifies those IDs individually instead of treating any nonzero Conftest exit code as sufficient evidence.

This distinction is important. A policy engine that only demonstrates successful evaluation of compliant input has not yet demonstrated that it can reliably detect violations.

## 7. Evidence handling

Terraform plan files and their JSON representations are generated within the GitHub Actions runner.

They are excluded from version control through `.gitignore` and are not uploaded as workflow artifacts.

The retained evidence for the reference execution consists of the GitHub Actions workflow result and job logs.

Because Terraform plan JSON can contain sensitive values, future evidence-retention changes should include an explicit review of redaction, access controls, and artifact retention.

## 8. Current limitations

The validation demonstrates plan-time policy enforcement against Terraform-generated plans. It does not establish that resources have been deployed or that an existing AWS account is compliant.

The current repository also does not commit Terraform provider lockfiles. The fixtures constrain the AWS provider to `6.73.0`, but provider checksum locking is not yet enforced through committed `.terraform.lock.hcl` files.

These limitations should remain explicit when presenting the project as portfolio evidence.

## 9. Validation conclusion

The consumer integration has demonstrated:

1. Independent policy-engine consumption across separate repositories.
2. Immutable policy-engine version pinning.
3. Terraform plan generation without infrastructure deployment.
4. Successful compliant-plan evaluation across all 12 policies.
5. Detection of all 12 expected policy violations in the noncompliant fixture.
6. Automated verification of policy IDs and evaluation exceptions in CI.

This establishes a working end-to-end consumer integration for the Policy-as-Code Engine v1.0.0 baseline.
