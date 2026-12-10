# NOVO: consulta as zonas disponíveis (data source, a AWS é a dona delas)
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" { # AJUSTADO: espaço entre "aws_vpc" e "main"
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { # NOVO
    Name = "pipeline-zero-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { # NOVO
    Name = "pipeline-zero-igw"
  }
}

resource "aws_subnet" "main" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0] # NOVO
  map_public_ip_on_launch = true

  tags = { # NOVO
    Name = "pipeline-zero-public-a"
  }
}

resource "aws_subnet" "secondary" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1] # NOVO
  map_public_ip_on_launch = true

  tags = { # NOVO
    Name = "pipeline-zero-public-b"
  }
}

resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { # NOVO
    Name = "pipeline-zero-public-rt"
  }
}

# NOVO: ligam cada subnet à tabela de rotas (sem isso elas não são públicas)
resource "aws_route_table_association" "main" {
  subnet_id      = aws_subnet.main.id
  route_table_id = aws_route_table.main.id
}

resource "aws_route_table_association" "secondary" {
  subnet_id      = aws_subnet.secondary.id
  route_table_id = aws_route_table.main.id
}