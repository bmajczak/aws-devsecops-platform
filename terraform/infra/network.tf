resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = {
    Name = "main"
  }
}

resource "aws_subnet" "main" {
  vpc_id = aws_vpc.main.id

  for_each          = var.subnets
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags = {
    Name                                                                                                      = each.key
    (contains(local.public_subnets, each.key) ? "kubernetes.io/role/elb" : "kubernetes.io/role/internal-elb") = "1"
  }
}

resource "aws_internet_gateway" "main-igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "main-table" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main-igw.id
  }

  tags = {
    Name = "main-table"
  }
}

locals {
  public_subnets = ["subnet1", "subnet2"]
}

resource "aws_route_table_association" "table-association" {
  for_each = {
    for name, subnet in aws_subnet.main :
    name => subnet
    if contains(local.public_subnets, name)
  }
  subnet_id      = each.value.id
  route_table_id = aws_route_table.main-table.id
}

resource "aws_eip" "nat_eip" {

}

resource "aws_nat_gateway" "nat" {
  subnet_id     = aws_subnet.main["subnet1"].id
  allocation_id = aws_eip.nat_eip.id

  depends_on = [aws_internet_gateway.main-igw]

  tags = {
    Name = "public-nat"
  }
}

resource "aws_route_table" "priv-table" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "priv-table"
  }
}

resource "aws_route_table_association" "priv_association1" {
  subnet_id      = aws_subnet.main["subnet3"].id
  route_table_id = aws_route_table.priv-table.id
}

resource "aws_route_table_association" "priv_association2" {
  subnet_id      = aws_subnet.main["subnet4"].id
  route_table_id = aws_route_table.priv-table.id
}
