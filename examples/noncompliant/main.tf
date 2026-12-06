terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.73.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "testing"
  secret_key                  = "testing"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

locals {
  unapproved_cmk_arn = "arn:aws:kms:us-east-1:111122223333:key/33333333-3333-3333-3333-333333333333"

  noncompliant_tags = {
    Environment = "production"
    Owner       = ""
    # Project intentionally omitted.
  }

  sensitive_tags = merge(local.noncompliant_tags, {
    DataClassification = "Sensitive"
  })
}

# ------------------------------------------------------------
# NETWORK + GOVERNANCE: public ingress and invalid naming
# ------------------------------------------------------------

resource "aws_security_group" "consumer" {
  name        = "Policy_Consumer_SG"
  description = "Intentionally noncompliant consumer security group"
  vpc_id      = "vpc-0123456789abcdef0"

  ingress {
    description      = "Public SSH"
    protocol         = "tcp"
    from_port        = 22
    to_port          = 22
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  ingress {
    description      = "Public RDP"
    protocol         = "tcp"
    from_port        = 3389
    to_port          = 3389
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  ingress {
    description      = "Public PostgreSQL"
    protocol         = "tcp"
    from_port        = 5432
    to_port          = 5432
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  ingress {
    description      = "Public MySQL"
    protocol         = "tcp"
    from_port        = 3306
    to_port          = 3306
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  ingress {
    description      = "Public SQL Server"
    protocol         = "tcp"
    from_port        = 1433
    to_port          = 1433
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = merge(local.noncompliant_tags, {
    Name = "Policy_Consumer_SG"
  })
}

# ------------------------------------------------------------
# ENCRYPTION + GOVERNANCE: EBS
# ------------------------------------------------------------

resource "aws_ebs_volume" "consumer" {
  availability_zone = "us-east-1a"
  size              = 8
  encrypted         = false
  kms_key_id        = local.unapproved_cmk_arn

  tags = merge(local.sensitive_tags, {
    Name = "Consumer_Data_Volume"
  })
}

# ------------------------------------------------------------
# ENCRYPTION + GOVERNANCE: EC2
# ------------------------------------------------------------

resource "aws_instance" "consumer" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"

  root_block_device {
    encrypted  = false
    kms_key_id = local.unapproved_cmk_arn
  }

  ebs_block_device {
    device_name = "/dev/sdf"
    volume_size = 8
    encrypted   = false
    kms_key_id  = local.unapproved_cmk_arn
  }

  volume_tags = local.sensitive_tags

  tags = merge(local.noncompliant_tags, {
    Name = "Consumer_Application_Instance"
  })
}

# ------------------------------------------------------------
# ENCRYPTION + GOVERNANCE: Launch Template
# ------------------------------------------------------------

resource "aws_launch_template" "consumer" {
  name_prefix   = "Consumer_Application_"
  image_id      = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"

  block_device_mappings {
    device_name = "/dev/sdf"

    ebs {
      encrypted  = "false"
      kms_key_id = local.unapproved_cmk_arn
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags          = local.sensitive_tags
  }

  tags = local.noncompliant_tags
}

# ------------------------------------------------------------
# NETWORK + ENCRYPTION + GOVERNANCE: S3
# ------------------------------------------------------------

resource "aws_s3_bucket" "consumer" {
  bucket = "consumer-policy-noncompliant-data-bucket"
  tags   = local.sensitive_tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = local.unapproved_cmk_arn
    }
  }
}

resource "aws_s3_bucket_acl" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket
  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.consumer.arn}/*"
      }
    ]
  })
}

resource "aws_s3_bucket_public_access_block" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket

  block_public_acls       = false
  ignore_public_acls      = false
  block_public_policy     = false
  restrict_public_buckets = false
}

# A second bucket deliberately has no SSE configuration.
# Its tags and name are compliant to isolate the ENC-002 finding.

resource "aws_s3_bucket" "unencrypted" {
  bucket = "consumer-policy-missing-sse-bucket"

  tags = {
    Environment = "dev"
    Owner       = "platform"
    Project     = "cloud-platform"
  }
}

# ------------------------------------------------------------
# ENCRYPTION + GOVERNANCE: RDS DB instance
# ------------------------------------------------------------

resource "aws_db_instance" "consumer" {
  identifier        = "consumer-postgres-db"
  engine            = "postgres"
  instance_class    = "db.t3.micro"
  storage_encrypted = false
  kms_key_id        = local.unapproved_cmk_arn

  tags = local.sensitive_tags
}

# ------------------------------------------------------------
# ENCRYPTION + GOVERNANCE: RDS cluster
# ------------------------------------------------------------

resource "aws_rds_cluster" "consumer" {
  cluster_identifier = "consumer-postgres-cluster"
  engine             = "aurora-postgresql"
  storage_encrypted  = false
  kms_key_id         = local.unapproved_cmk_arn

  tags = local.sensitive_tags
}