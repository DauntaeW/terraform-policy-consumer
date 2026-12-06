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
  approved_cmk_arn = "arn:aws:kms:us-east-1:111122223333:key/11111111-1111-1111-1111-111111111111"

  standard_tags = {
    Environment = "dev"
    Owner       = "platform"
    Project     = "cloud-platform"
  }

  sensitive_tags = merge(local.standard_tags, {
    DataClassification = "Sensitive"
  })
}

# ------------------------------------------------------------
# NETWORK: restricted ingress
# ------------------------------------------------------------

resource "aws_security_group" "consumer" {
  name        = "consumer-security-group"
  description = "Compliant consumer security group"
  vpc_id      = "vpc-0123456789abcdef0"

  ingress {
    description = "Restricted SSH"
    protocol    = "tcp"
    from_port   = 22
    to_port     = 22
    cidr_blocks = ["203.0.113.10/32"]
  }

  ingress {
    description = "Restricted RDP"
    protocol    = "tcp"
    from_port   = 3389
    to_port     = 3389
    cidr_blocks = ["203.0.113.10/32"]
  }

  ingress {
    description = "Restricted PostgreSQL"
    protocol    = "tcp"
    from_port   = 5432
    to_port     = 5432
    cidr_blocks = ["203.0.113.10/32"]
  }

  ingress {
    description = "Restricted MySQL"
    protocol    = "tcp"
    from_port   = 3306
    to_port     = 3306
    cidr_blocks = ["203.0.113.10/32"]
  }

  ingress {
    description = "Restricted SQL Server"
    protocol    = "tcp"
    from_port   = 1433
    to_port     = 1433
    cidr_blocks = ["203.0.113.10/32"]
  }

  tags = merge(local.standard_tags, {
    Name = "consumer-security-group"
  })
}

# ------------------------------------------------------------
# ENCRYPTION: EBS
# ------------------------------------------------------------

resource "aws_ebs_volume" "consumer" {
  availability_zone = "us-east-1a"
  size              = 8
  encrypted         = true
  kms_key_id        = local.approved_cmk_arn

  tags = merge(local.sensitive_tags, {
    Name = "consumer-data-volume"
  })
}

# ------------------------------------------------------------
# ENCRYPTION: EC2 root and attached EBS devices
# ------------------------------------------------------------

resource "aws_instance" "consumer" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"

  root_block_device {
    encrypted  = true
    kms_key_id = local.approved_cmk_arn
  }

  ebs_block_device {
    device_name = "/dev/sdf"
    volume_size = 8
    encrypted   = true
    kms_key_id  = local.approved_cmk_arn
  }

  volume_tags = local.sensitive_tags

  tags = merge(local.standard_tags, {
    Name = "consumer-application-instance"
  })
}

# ------------------------------------------------------------
# ENCRYPTION: Launch Template EBS mapping
# ------------------------------------------------------------

resource "aws_launch_template" "consumer" {
  name_prefix   = "consumer-application-"
  image_id      = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"

  block_device_mappings {
    device_name = "/dev/sdf"

    ebs {
      encrypted  = "true"
      kms_key_id = local.approved_cmk_arn
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags          = local.sensitive_tags
  }

  tags = local.standard_tags
}

# ------------------------------------------------------------
# ENCRYPTION: S3, including public-access protections
# ------------------------------------------------------------

resource "aws_s3_bucket" "consumer" {
  bucket = "consumer-policy-compliant-data-bucket"
  tags   = local.sensitive_tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = local.approved_cmk_arn
    }
  }
}

resource "aws_s3_bucket_acl" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket
  acl    = "private"
}

resource "aws_s3_bucket_public_access_block" "consumer" {
  bucket = aws_s3_bucket.consumer.bucket

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# ------------------------------------------------------------
# ENCRYPTION: RDS DB instance
# ------------------------------------------------------------

resource "aws_db_instance" "consumer" {
  identifier        = "consumer-postgres-db"
  engine            = "postgres"
  instance_class    = "db.t3.micro"
  storage_encrypted = true
  kms_key_id        = local.approved_cmk_arn

  tags = local.sensitive_tags
}

# ------------------------------------------------------------
# ENCRYPTION: RDS cluster
# ------------------------------------------------------------

resource "aws_rds_cluster" "consumer" {
  cluster_identifier = "consumer-postgres-cluster"
  engine             = "aurora-postgresql"
  storage_encrypted  = true
  kms_key_id         = local.approved_cmk_arn

  tags = local.sensitive_tags
}