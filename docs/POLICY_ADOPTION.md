# Policy Adoption Guide

## 1. Purpose

This guide describes how a Terraform consumer integrates the Policy-as-Code Engine and evaluates infrastructure plans against its AWS security and governance policies.

The consumer repository does not own or modify the engine's Rego policies. It consumes a reviewed engine revision as an external dependency.

Engine repository:

https://github.com/DauntaeW/policy-as-code-engine

Current engine release:

`v1.1.0`

Current pinned engine commit:

`81d2a5abe9e3af4f25d887fb10d7dc9edf598992`

The v1.1.0 release introduces AWS-ENC-005, an EFS encryption-at-rest enforcement policy.

## 2. Adoption model

The recommended adoption sequence is:

1. Identify the required policy-engine release.
2. Resolve the release to its immutable Git commit SHA.
3. Pin the consumer workflow to that SHA.
4. Check out the engine during CI.
5. Generate Terraform plan JSON.
6. Evaluate the plan against the required policy categories.
7. Fail validation when unexpected findings or evaluation exceptions occur.
8. Review policy-engine upgrades before changing the pinned revision.
9. Validate enforcement changes against representative Terraform plans.
10. Verify remediation and regression behavior after an upgrade.

The consumer should not depend on a mutable branch such as `main` for policy enforcement.

## 3. Pinning the engine dependency

The consumer workflow uses a separate checkout step:

```yaml
- name: Checkout released policy engine
  uses: actions/checkout@v7
  with:
    repository: DauntaeW/policy-as-code-engine
    ref: 81d2a5abe9e3af4f25d887fb10d7dc9edf598992
    path: policy-engine
    persist-credentials: false
```

The `ref` value is the immutable commit SHA associated with the reviewed engine release.

This ensures that a change to the engine's default branch does not silently change the policies enforced by the consumer.

The consumer workflow should retain the full commit SHA rather than replacing it with a branch name.

### 3.1 Version baseline

The controlled policy-evolution validation uses two immutable engine revisions:

| Release | Commit SHA | Purpose |
|---|---|---|
| v1.0.0 | `8e97111ab974f36b0c4d28e179104f64c8a7a770` | Original policy baseline |
| v1.1.0 | `81d2a5abe9e3af4f25d887fb10d7dc9edf598992` | Upgraded engine containing AWS-ENC-005 |

The v1.0.0 checkout is used for comparative validation. The current consumer dependency remains pinned to v1.1.0.

## 4. Terraform plan generation

The consumer must evaluate a Terraform plan rather than relying only on static inspection of `.tf` files.

The workflow performs initialization and validation for each fixture:

```bash
terraform -chdir="${DIR}" init \
  -backend=false \
  -input=false

terraform -chdir="${DIR}" validate -no-color
```

It then generates a plan and converts it to JSON:

```bash
terraform -chdir="${DIR}" plan \
  -refresh=false \
  -input=false \
  -no-color \
  -out=tfplan

terraform -chdir="${DIR}" show -json tfplan \
  > "${DIR}/tfplan.json"
```

The JSON representation provides the structured Terraform plan input consumed by Conftest.

The `-refresh=false` option avoids querying live infrastructure during this validation exercise. It is appropriate for these isolated fixtures, but consumers evaluating existing infrastructure must consider whether omitting refresh is appropriate for their own validation model.

## 5. Evaluating policy categories

The engine organizes policies into three directories:

```text
policy-engine/
└── policies/
    ├── network/
    ├── encryption/
    └── governance/
```

Each category is evaluated independently.

Example:

```bash
conftest test examples/compliant/tfplan.json \
  --policy policy-engine/policies/network \
  --output json
```

Encryption evaluation also requires the engine's approved KMS key data:

```bash
conftest test examples/compliant/tfplan.json \
  --policy policy-engine/policies/encryption \
  --data policy-engine/policies/encryption/data \
  --output json
```

Governance evaluation:

```bash
conftest test examples/compliant/tfplan.json \
  --policy policy-engine/policies/governance \
  --output json
```

The `--data` argument is important. It makes the engine's approved KMS key data available to the encryption policies. Omitting it can result in incorrect or incomplete policy evaluation.

## 6. Consumer validation requirements

A consumer integration should validate both positive and negative policy behavior.

### 6.1 Compliant configuration

A compliant plan must satisfy all policies.

The expected result is:

- Network: zero findings.
- Encryption: zero findings.
- Governance: zero findings.
- Evaluation exceptions: zero.

### 6.2 Noncompliant configuration

A deliberately noncompliant plan must trigger the expected policy denials.

The baseline integration verifies these 12 policy IDs:

| Category | Expected policy IDs |
|---|---|
| Network | `AWS-NET-001`, `AWS-NET-002`, `AWS-NET-003`, `AWS-NET-004` |
| Encryption | `AWS-ENC-001`, `AWS-ENC-002`, `AWS-ENC-003`, `AWS-ENC-004` |
| Governance | `AWS-GOV-001`, `AWS-GOV-002`, `AWS-GOV-003`, `AWS-GOV-004` |

AWS-ENC-005 is validated separately through the controlled policy-evolution fixture.

The workflow checks the policy ID in each Conftest failure's metadata. A nonzero Conftest exit code alone is insufficient: the expected policy IDs must also be present.

Evaluation exceptions are treated as failures, not as successful policy denials.

## 7. Controlled policy evolution

A policy-engine upgrade can introduce new enforcement behavior even when the consumer's Terraform configuration remains unchanged.

The consumer repository demonstrates this through `examples/policy-evolution/main.tf`.

The fixture contains an Amazon EFS file system configured with:

```hcl
resource "aws_efs_file_system" "policy_evolution" {
  creation_token = "policy-evolution-efs"
  encrypted      = false
}
```

The workflow generates one Terraform plan and evaluates that same plan against both engine revisions.

### 7.1 Baseline evaluation

Engine v1.0.0 does not contain AWS-ENC-005.

Expected behavior:

- Network: zero findings.
- Encryption: zero findings.
- Governance: zero findings.
- Evaluation exceptions: zero.

### 7.2 Upgraded evaluation

Engine v1.1.0 contains AWS-ENC-005.

Expected behavior for the same plan:

- Network: zero findings.
- Encryption: exactly one AWS-ENC-005 finding.
- Governance: zero findings.
- Evaluation exceptions: zero.

This verifies that the newly introduced policy changes enforcement behavior without producing unrelated findings.

### 7.3 Remediation evaluation

After confirming the policy behavior, the EFS fixture is remediated:

```hcl
encrypted = true
```

The workflow generates a new plan and evaluates it against both engine revisions.

Expected behavior:

| Engine revision | Network | Encryption | Governance | Exceptions |
|---|---:|---:|---:|---:|
| v1.0.0 | 0 | 0 | 0 | 0 |
| v1.1.0 | 0 | 0 | 0 | 0 |

This verifies that the remediation satisfies the new enforcement requirement while preserving compatibility with the earlier engine baseline.

The controlled evolution test is a validation mechanism, not a recommendation to keep production consumers pinned to multiple engine versions.

## 8. Upgrading the policy engine

Policy-engine upgrades should be deliberate and reviewed.

Recommended upgrade procedure:

1. Review the engine release notes and policy changes.
2. Identify the target release commit SHA.
3. Review policy contract and compatibility changes.
4. Identify new, modified, or removed policy behavior.
5. Update the pinned SHA in the consumer workflow.
6. Run the complete consumer CI workflow.
7. Confirm the compliant fixture still passes.
8. Confirm the noncompliant fixture still triggers all expected policy IDs.
9. Evaluate representative plans against the previous and upgraded engine revisions when policy behavior changes.
10. Remediate any newly detected violations.
11. Re-run policy evaluation against the upgraded engine.
12. Merge the dependency update only after the validation results are understood.

A policy-engine upgrade can change enforcement behavior even when the consumer's Terraform configuration has not changed. Treat policy upgrades as security-relevant dependency changes.

## 9. Adding a new consumer

A new consumer repository should:

- Keep its Terraform configurations separate from the engine repository.
- Pin the engine to a reviewed immutable commit SHA.
- Use the Terraform plan JSON as policy input.
- Load required policy data, including the encryption KMS allowlist.
- Test both compliant and noncompliant configurations.
- Verify expected policy IDs, not just command exit codes.
- Validate policy changes against representative Terraform plans.
- Avoid applying infrastructure as part of policy-validation CI.
- Protect generated plans and JSON output from accidental disclosure.
- Document the engine revision and toolchain used for validation.

## 10. Scope and limitations

This integration demonstrates plan-time policy enforcement for the engine's current 13 AWS policies.

It does not demonstrate:

- Runtime AWS configuration monitoring.
- Enforcement against an already deployed AWS environment.
- Terraform apply-time controls.
- A production deployment approval process.
- Automated policy-engine version upgrades.

Those capabilities require additional integrations and operational controls beyond this consumer validation pipeline.

## 11. Authoritative references

- [Policy-as-Code Engine](https://github.com/DauntaeW/policy-as-code-engine)
- [Policy Engine v1.1.0 Release](https://github.com/DauntaeW/policy-as-code-engine/releases/tag/v1.1.0)
- [Consumer CI Workflow](../.github/workflows/policy-consumer-ci.yml)
- [Compliant Terraform Fixture](../examples/compliant/main.tf)
- [Noncompliant Terraform Fixture](../examples/noncompliant/main.tf)
- [Policy Evolution Terraform Fixture](../examples/policy-evolution/main.tf)
- [Consumer Validation Evidence](VALIDATION_EVIDENCE.md)