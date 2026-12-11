locals {
  cluster_name = coalesce(var.cluster_name, "${var.environment}-k8s")

  # Sem subnets privadas não há tráfego de saída para o NAT atender.
  nat_gateway_count = !var.enable_nat_gateway || length(var.private_subnets) == 0 ? 0 : (
    var.single_nat_gateway ? 1 : max(1, min(length(var.public_subnets), length(var.availability_zones)))
  )
}

resource "aws_vpc" "main" {
  cidr_block           = var.cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  lifecycle {
    precondition {
      condition = (
        !var.enable_nat_gateway || var.single_nat_gateway ||
        length(var.public_subnets) >= min(length(var.private_subnets), length(var.availability_zones))
      )
      error_message = "No modo NAT por AZ, forneça uma subnet pública em cada AZ ocupada por subnets privadas."
    }
  }

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-igw"
  }
}

resource "aws_subnet" "public" {
  count                   = length(var.public_subnets)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnets[count.index]
  availability_zone       = element(var.availability_zones, count.index)
  map_public_ip_on_launch = false

  tags = {
    Name                                          = "${var.environment}-public-${element(var.availability_zones, count.index)}"
    "kubernetes.io/role/elb"                      = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }
}

resource "aws_subnet" "private" {
  count             = length(var.private_subnets)
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnets[count.index]
  availability_zone = element(var.availability_zones, count.index)

  tags = {
    Name                                          = "${var.environment}-private-${element(var.availability_zones, count.index)}"
    "kubernetes.io/role/internal-elb"             = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "${var.environment}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  count          = length(var.public_subnets)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  count  = local.nat_gateway_count
  domain = "vpc"

  tags = {
    Name = "${var.environment}-nat-eip-${count.index}"
  }

  depends_on = [aws_internet_gateway.gw]
}

resource "aws_nat_gateway" "main" {
  count         = local.nat_gateway_count
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = {
    Name = "${var.environment}-nat-${count.index}"
  }

  depends_on = [aws_internet_gateway.gw, aws_route_table_association.public]

  lifecycle {
    precondition {
      condition     = length(var.public_subnets) > 0
      error_message = "O NAT Gateway exige ao menos uma subnet pública."
    }
  }
}

# Uma route table por NAT Gateway; sem NAT, uma única tabela sem rota de saída.
resource "aws_route_table" "private" {
  count  = max(1, local.nat_gateway_count)
  vpc_id = aws_vpc.main.id

  tags = {
    Name = count.index == 0 ? "${var.environment}-private-rt" : "${var.environment}-private-rt-${count.index}"
  }
}

moved {
  from = aws_route_table.private
  to   = aws_route_table.private[0]
}

resource "aws_route" "private_nat" {
  count                  = local.nat_gateway_count
  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main[count.index].id
}

resource "aws_route_table_association" "private" {
  count     = length(var.private_subnets)
  subnet_id = aws_subnet.private[count.index].id

  # Usa o NAT da mesma AZ quando houver um por AZ.
  route_table_id = element(aws_route_table.private[*].id, count.index % length(var.availability_zones))
}
