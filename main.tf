terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-north-1"
}

# -------------------------
# Default VPC and Subnets
# -------------------------

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

# -------------------------
# Ubuntu 24.04 AMI
# -------------------------

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# -------------------------
# Security Group
# -------------------------

resource "aws_security_group" "portfolio_sg" {
  name        = "portfolio-web-sg"
  description = "Allow portfolio website traffic"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Portfolio website"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "Portfolio-Web-SG"
  }
}

# -------------------------
# S3 Bucket
# -------------------------

resource "aws_s3_bucket" "portfolio" {
  bucket_prefix = "portfolio-terraform-web-"
  force_destroy = true

  tags = {
    Name    = "Portfolio-Website-Files"
    Project = "Terraform-Portfolio-Deployment"
  }
}

resource "aws_s3_bucket_public_access_block" "portfolio" {
  bucket = aws_s3_bucket.portfolio.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# -------------------------
# Upload Website Files to S3
# -------------------------

locals {
  project_files = merge(
    {
      "Dockerfile"         = "${path.module}/Dockerfile"
      "docker-compose.yml" = "${path.module}/docker-compose.yml"
    },
    {
      for f in fileset("${path.module}/site", "**") :
      "site/${f}" => "${path.module}/site/${f}"
    }
  )
}

resource "aws_s3_object" "portfolio_files" {
  for_each = local.project_files

  bucket = aws_s3_bucket.portfolio.id
  key    = each.key
  source = each.value
  etag   = filemd5(each.value)
}

# -------------------------
# IAM Role for EC2
# -------------------------

resource "aws_iam_role" "portfolio_role" {
  name_prefix = "portfolio-ec2-role-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "ec2.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "s3_access" {
  name = "Portfolio-S3-Read"

  role = aws_iam_role.portfolio_role.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "s3:ListBucket"
        ]

        Resource = aws_s3_bucket.portfolio.arn
      },
      {
        Effect = "Allow"

        Action = [
          "s3:GetObject"
        ]

        Resource = "${aws_s3_bucket.portfolio.arn}/*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "portfolio_profile" {
  name_prefix = "portfolio-instance-profile-"
  role        = aws_iam_role.portfolio_role.name
}

# -------------------------
# EC2 Instance
# -------------------------

resource "aws_instance" "portfolio" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.portfolio_sg.id]
  associate_public_ip_address = true

  iam_instance_profile = aws_iam_instance_profile.portfolio_profile.name

  user_data = <<-EOF
              #!/bin/bash
              set -eux

              apt-get update

              apt-get install -y docker.io docker-compose-v2 curl unzip

              systemctl enable --now docker

              curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
                -o "/tmp/awscliv2.zip"

              unzip -q /tmp/awscliv2.zip -d /tmp

              /tmp/aws/install

              mkdir -p /opt/portfolio

              aws s3 sync s3://${aws_s3_bucket.portfolio.id} /opt/portfolio \
                --region eu-north-1

              cd /opt/portfolio

              docker compose up -d --build
              EOF

  user_data_replace_on_change = true

  depends_on = [
    aws_s3_object.portfolio_files,
    aws_iam_role_policy.s3_access
  ]

  tags = {
    Name    = "My-Portfolio-Server"
    Project = "Terraform-Portfolio-Deployment"
  }
}

# -------------------------
# Outputs
# -------------------------

output "public_ip" {
  value = aws_instance.portfolio.public_ip
}

output "website_url" {
  value = "http://${aws_instance.portfolio.public_ip}:8080"
}

output "s3_bucket_name" {
  value = aws_s3_bucket.portfolio.id
}