# Consumer Validation Evidence

## 1. Purpose

This document records the validation strategy and successful CI evidence for the Terraform Policy Consumer integration.

The objective is to demonstrate that the consumer can:

- Generate Terraform plans independently of live AWS infrastructure.
- Evaluate plans using the separately maintained Policy-as-Code Engine.
- Accept compliant configurations.
- Detect deliberately introduced security and governance violations.
- Verify that every expected policy ID is evaluated successfully.
- Detect policy behavior changes between immutable engine revisions.
- Validate remediation against both the previous and upgraded policy-engine versions.

## 2. Validation environment

The consumer workflow runs on GitHub Actions using `ubuntu-24.04`.

| Component | Version or configuration |
|---|---|
| Runner | `ubuntu-24.04` |
| Terraform | `1.15.8` |
| AWS provider | `6.73.0` |
| Conftest | `0.71.1` |
| Baseline policy engine | `v1.0.0` |
| Upgraded policy engine | `v1.1.0` |
| AWS region | `us-east-1` |
| AWS credentials | Placeholder test credentials |

### 2.1 Policy-engine revisions

| Release | Commit SHA | Purpose |
|---|---|---|
| v1.0.0 | `8e97111ab974f36b0c4d28e179104f64c8a7a770` | Original policy baseline |
| v1.1.0 | `81d2a5abe9e3af4f25d887fb10d7dc9edf598992` | Upgraded engine containing AWS-ENC-005 |

The workflow verifies both checked-out revisions against their expected immutable commit SHAs.

It also verifies that AWS-ENC-005 is absent from v1.0.0 and present in v1.1.0.

The workflow verifies the downloaded Conftest archive against its published checksum before installation.

The AWS provider is configured with placeholder credentials and metadata access disabled. No real AWS credentials are required for this validation.

## 3. Validation pipeline

The GitHub Actions workflow performs the following checks:

| Stage | Validation |
|---|---|
| Source checkout | Checks out consumer repository |
| Engine checkout | Retrieves v1.1.0 at its pinned commit SHA |
| Baseline checkout | Retrieves v1.0.0 at its immutable commit SHA |
| Revision verification | Confirms both revisions and AWS-ENC-005 availability |
| Tool installation | Installs Terraform and Conftest |
| Tool verification | Prints installed tool versions |
| Formatting | Runs `terraform fmt -check -recursive examples` |
| Initialization | Initializes all three Terraform fixtures |
| Configuration validation | Runs `terraform validate` |
| Plan generation | Generates a plan for each fixture |
| Plan serialization | Converts each plan to JSON |
| Compliant evaluation | Requires zero findings and zero exceptions |
| Noncompliant evaluation | Requires all 12 baseline policy IDs |
| Policy evolution | Compares v1.0.0 and v1.1.0 enforcement |
| Remediation validation | Requires both versions to pass after remediation |
| Final summary | Reports engine revisions and validation outcomes |

No Terraform apply operation is performed.

## 4. Test fixtures

### 4.1 Compliant fixture

Location:

`examples/compliant/main.tf`

The compliant fixture represents Terraform resources configured to satisfy the engine's network, encryption, and governance requirements.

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

Every baseline policy ID must produce at least one finding.

| Policy category | Expected policy IDs |
|---|---|
| Network | `AWS-NET-001` – `AWS-NET-004` |
| Encryption | `AWS-ENC-001` – `AWS-ENC-004` |
| Governance | `AWS-GOV-001` – `AWS-GOV-004` |

The workflow also requires zero policy-evaluation exceptions.

### 4.3 Policy-evolution fixture

Location:

`examples/policy-evolution/main.tf`

The policy-evolution fixture isolates the introduction of AWS-ENC-005.

It defines an Amazon EFS file system with encryption initially disabled:

```hcl
resource "aws_efs_file_system" "policy_evolution" {
  creation_token = "policy-evolution-efs"
  encrypted      = false
}
```

The fixture is deliberately isolated from the existing baseline resources so that the new EFS enforcement behavior can be attributed to AWS-ENC-005.

The workflow generates one Terraform plan and evaluates it against both engine revisions.

## 5. Original consumer integration evidence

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

### 5.3 Original workflow result

The reference execution successfully completed:

- Consumer repository checkout.
- Pinned policy-engine checkout.
- Terraform and Conftest installation.
- Tool-version verification.
- Terraform formatting validation.
- Terraform plan generation for both baseline fixtures.
- Compliant policy evaluation.
- Noncompliant policy-denial verification.
- Consumer integration summary.

This run preserves the original v1.0.0 consumer integration evidence.

## 6. Controlled policy evolution evidence

**Reference execution:** Consumer CI Run #10

- Repository: `DauntaeW/terraform-policy-consumer`
- Consumer commit: `705c79f86b7dd300fc71de09ec99cd3a5e8242b3`
- Workflow run ID: `47941704485`
- Engine baseline: v1.0.0
- Engine upgrade: v1.1.0
- Result: `success`

[View GitHub Actions Run #10](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47941704485)

### 6.1 Revision verification

The workflow verified:

- v1.0.0 resolved to `8e97111ab974f36b0c4d28e179104f64c8a7a770`.
- v1.1.0 resolved to `81d2a5abe9e3af4f25d887fb10d7dc9edf598992`.
- AWS-ENC-005 was absent from the v1.0.0 checkout.
- AWS-ENC-005 was present in the v1.1.0 checkout.

### 6.2 Baseline evaluation — v1.0.0

The same EFS Terraform plan was evaluated against v1.0.0.

| Category | Findings | Exceptions | Result |
|---|---:|---:|---|
| Network | 0 | 0 | Pass |
| Encryption | 0 | 0 | Pass |
| Governance | 0 | 0 | Pass |

The baseline engine did not contain AWS-ENC-005 and therefore did not detect the EFS encryption violation.

### 6.3 Upgraded evaluation — v1.1.0

The same Terraform plan was evaluated against v1.1.0.

| Category | Findings | Exceptions | Result |
|---|---:|---:|---|
| Network | 0 | 0 | Pass |
| Encryption | 1 | 0 | Expected denial |
| Governance | 0 | 0 | Pass |

The encryption evaluation produced exactly one finding:

`AWS-ENC-005`

No unrelated findings or policy-evaluation exceptions were reported.

### 6.4 Policy-evolution conclusion

The controlled comparison demonstrated that:

1. The original engine revision passed the EFS fixture.
2. The upgraded engine revision detected the unencrypted EFS resource.
3. The new finding was attributable to AWS-ENC-005.
4. The other policy categories produced no findings.
5. Both engine revisions were verified using immutable commit SHAs.

This establishes that the policy-engine upgrade changed enforcement behavior without requiring a change to the Terraform configuration being evaluated.

## 7. Remediation and regression evidence

**Reference execution:** Consumer CI Run #11

- Repository: `DauntaeW/terraform-policy-consumer`
- Consumer commit: `d8c5d92cbadc133c723b08ac11572240798eb05f`
- Workflow run ID: `47960647722`
- Job ID: `147121853687`
- Engine baseline: v1.0.0
- Engine upgrade: v1.1.0
- Result: `success`

[View GitHub Actions Run #11](https://github.com/DauntaeW/terraform-policy-consumer/actions/runs/47960647722)

### 7.1 Remediation change

The EFS fixture was remediated by changing:

```hcl
encrypted = false
```

to:

```hcl
encrypted = true
```

The workflow generated a new Terraform plan from the remediated configuration.

That same remediated plan was evaluated against both engine revisions.

### 7.2 Remediation results

The CI logs confirmed:

| Engine revision | Network findings | Encryption findings | Governance findings | Exceptions |
|---|---:|---:|---:|---:|
| v1.0.0 | 0 | 0 | 0 | 0 |
| v1.1.0 | 0 | 0 | 0 | 0 |

Both engine revisions passed all three policy categories.

The upgraded engine no longer reported AWS-ENC-005 after the EFS encryption configuration was corrected.

### 7.3 Remediation conclusion

The remediation execution demonstrated that:

1. The new policy detected the original EFS encryption violation.
2. The Terraform configuration was corrected.
3. The remediated plan passed the original engine baseline.
4. The remediated plan also passed the upgraded engine.
5. No unrelated findings or evaluation exceptions were introduced.

This provides evidence of both policy enforcement and successful remediation across engine versions.

## 8. Evidence interpretation

The three validation milestones demonstrate complementary aspects of the policy-enforcement lifecycle.

**Original integration:** The consumer successfully evaluates compliant and noncompliant Terraform plans against the original 12-policy baseline.

**Controlled policy evolution:** The upgraded engine introduces AWS-ENC-005 and detects an EFS encryption violation that the previous engine does not detect.

**Remediation:** The corrected EFS configuration passes both engine revisions without findings or evaluation exceptions.

Together, these results demonstrate more than a successful policy test. They show how a consumer can adopt a policy-engine upgrade, identify newly enforced requirements, remediate the affected configuration, and verify the result against both the previous and upgraded policy revisions.

## 9. Evidence handling

Terraform plan files and their JSON representations are generated within the GitHub Actions runner.

They are excluded from version control through `.gitignore` and are not uploaded as workflow artifacts.

The retained evidence consists of the GitHub Actions workflow results and job logs.

Because Terraform plan JSON can contain sensitive values, future evidence-retention changes should include an explicit review of redaction, access controls, and artifact retention.

## 10. Current limitations

The validation demonstrates plan-time policy enforcement against Terraform-generated plans. It does not establish that resources have been deployed or that an existing AWS account is compliant.

The current repository also does not commit Terraform provider lockfiles. The fixtures constrain the AWS provider to `6.73.0`, but provider checksum locking is not yet enforced through committed `.terraform.lock.hcl` files.

These limitations should remain explicit when presenting the project as portfolio evidence.

## 11. Validation conclusion

The consumer integration has demonstrated:

1. Independent policy-engine consumption across separate repositories.
2. Immutable Git dependency pinning.
3. Terraform plan generation without infrastructure deployment.
4. Successful compliant-plan evaluation across the original baseline policies.
5. Detection of all 12 expected baseline policy violations in the noncompliant fixture.
6. Controlled policy-engine upgrade validation across v1.0.0 and v1.1.0.
7. Detection of AWS-ENC-005 as the sole new finding during policy evolution.
8. Successful EFS encryption remediation.
9. Successful post-remediation validation against both engine revisions.
10. Automated verification of policy findings and evaluation exceptions in CI.

This establishes an end-to-end consumer integration demonstrating policy adoption, version-controlled enforcement changes, and remediation validation for the Policy-as-Code Engine v1.1.0.