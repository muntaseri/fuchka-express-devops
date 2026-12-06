provider "aws" {
  region = var.aws_region
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "eid_rush" {
  name        = "${var.name_prefix}-eid-rush"
  description = "Eid Rush lab instance; agent checks are outbound and SSH is opt-in."
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = var.admin_cidr == null ? [] : (trimspace(var.admin_cidr) == "" ? [] : [var.admin_cidr])
    content {
      description = "Optional SSH access from the operator's CIDR only."
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    description = "Package installation and Zabbix active checks."
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name  = "${var.name_prefix}-eid-rush"
    Owner = var.owner
  }
}

resource "aws_instance" "eid_rush" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.eid_rush.id]
  associate_public_ip_address = true
  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    zabbix_server = var.zabbix_server
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    encrypted             = true
    volume_size           = 8
    volume_type           = "gp3"
    delete_on_termination = true
  }

  tags = {
    Name  = "${var.name_prefix}-eid-rush"
    Owner = var.owner
  }
}
