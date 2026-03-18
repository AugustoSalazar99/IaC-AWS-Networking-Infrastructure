terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}


provider "aws" {
  region = var.region

}

#=============================================================
#recursos de red

resource "aws_vpc" "techcorp" {
 
    cidr_block = var.vpc_cidr
    enable_dns_hostnames = true
    enable_dns_support = true
  tags = {
    Name = "${var.nombre}-vpc"
    Ambiente= var.ambiente
    Proyecto="TechCorp"
  }
}
#gatway de internet necesita id de vpc
resource "aws_internet_gateway" "igw" {
    vpc_id = aws_vpc.techcorp.id
    tags = {
        Name = "${var.nombre}-igw"
        Ambiente= var.ambiente
        Proyecto="TechCorp"
      }
  
}
#=============================================================
#subredes

resource "aws_subnet" "public" {
    count = length(var.public_subnets)
    vpc_id = aws_vpc.techcorp.id

    cidr_block = var.public_subnets[count.index].cidr
    availability_zone = var.public_subnets[count.index].az
    map_public_ip_on_launch = true
    tags = {
        Name = "${var.nombre}-public-${count.index + 1}"
        Tipo="Publica"
        Ambiente= var.ambiente
        Proyecto="TechCorp"
      }
}
resource "aws_subnet" "private" {
    count = length(var.private_subnets)
    vpc_id = aws_vpc.techcorp.id

    cidr_block = var.private_subnets[count.index].cidr
    availability_zone = var.private_subnets[count.index].az
   
    tags = {
        Name = "${var.nombre}-private-${count.index + 1}"
        Tipo="Privada"
        Ambiente= var.ambiente
        Proyecto="TechCorp"
      }
}
#=============================================================
#Route table para subredes privadas
resource "aws_route_table" "public" {
    vpc_id = aws_vpc.techcorp.id
    route {
        cidr_block = "0.0.0.0/0"
        gateway_id = aws_internet_gateway.igw.id
    }

    tags = {
        Name = "${var.nombre}-rt-public"
        Ambiente= var.ambiente
        Proyecto="TechCorp"
      }
    
  
}


resource "aws_route_table_association" "public" {
    count = length(var.public_subnets)
    subnet_id = aws_subnet.public[count.index].id
    route_table_id = aws_route_table.public.id
  
}
#=============================================================
resource "aws_route_table" "privada" {
    vpc_id = aws_vpc.techcorp.id
    
    tags = {
        Name = "${var.nombre}-rt-privada"
        Ambiente= var.ambiente
        Proyecto="TechCorp"
      }
    
  
}


resource "aws_route_table_association" "privada" {
    count = length(var.private_subnets)
    subnet_id = aws_subnet.private[count.index].id
    route_table_id = aws_route_table.privada.id
  
}
#=============================================================
#elastic ip para nat gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.nombre}-eip-nat"
    Ambiente= var.ambiente
    Proyecto="TechCorp"
  } 
  
}
#=============================================================
#subred publica para nat 

resource "aws_nat_gateway" "nat" {
    allocation_id = aws_eip.nat.id
    subnet_id = aws_subnet.public[0].id

    tags = {
        Name = "${var.nombre}-nat"
        Ambiente= var.ambiente
        Proyecto="TechCorp"
      }
    #IGW debe existir antes que nat gateway
    depends_on = [aws_internet_gateway.igw]
  
}
#=============================================================
#ruta en route table privada para nat gateway
#cobro nat gateway por hora y por GB transferido
#se recomienda usarlo solo en subredes privadas

resource "aws_route" "privad_nat" {
    route_table_id = aws_route_table.privada.id
    destination_cidr_block = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
}

#=============================================================

# SECURITY GROUPS

# SG WEB — servidores públicos 
resource "aws_security_group" "web" {
  name        = "${var.nombre}-sg-web"
  description = "Servidores web publicos HTTP/HTTPS"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    description = "HTTP desde internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS desde internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Todo el trafico de salida permitido"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name     = "${var.nombre}-sg-web"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

#SG APP — servidores privados
resource "aws_security_group" "app" {
  name        = "${var.nombre}-sg-app"
  description = "Servidores de aplicacion privados"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    description     = "App desde capa web unicamente"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  egress {
    description = "Todo el trafico de salida permitido"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name     = "${var.nombre}-sg-app"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

# SG DB — base de datos 
resource "aws_security_group" "db" {
  name        = "${var.nombre}-sg-db"
  description = "Base de datos solo accesible desde app"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    description     = "PostgreSQL desde capa app unicamente"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    description = "Todo el trafico de salida permitido"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name     = "${var.nombre}-sg-db"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

#  acceso SSH admin al bastion host
resource "aws_security_group" "bastion" {
  name        = "${var.nombre}-sg-bastion"
  description = "Acceso SSH solo desde IP del administrador"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    description = "SSH desde IP del admin"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_ip]
  }

  egress {
    description = "Todo el trafico de salida permitido"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name     = "${var.nombre}-sg-bastion"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

#=============================================================
# NACL 


#NACL PÚBLICA
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.techcorp.id
  subnet_ids = aws_subnet.public[*].id

  # ENTRADA 
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }

  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }

  ingress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 22
    to_port    = 22
  }

  # Puertos efímeros — respuestas de salida regresan por aquí
  ingress {
    rule_no    = 130
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  #  SALIDA 
  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }

  egress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }

  egress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name     = "${var.nombre}-nacl-public"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

#NACL PRIVADA
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.techcorp.id
  subnet_ids = aws_subnet.private[*].id

  # ENTRADA 
  # Solo tráfico desde dentro de la VPC
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 0
    to_port    = 65535
  }

  # Puertos efímeros para respuestas del NAT Gateway
  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # SALIDA
  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 65535
  }

  tags = {
    Name     = "${var.nombre}-nacl-private"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}
#=============================================================
#=============================================================
#=============================================================

# KEY PAIR para SSH 
resource "aws_key_pair" "techcorp" {
  key_name   = "${var.nombre}-key"
  public_key = var.public_key

  tags = {
    Name     = "${var.nombre}-key"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

# EC2 PÚBLICA
resource "aws_instance" "web_test" {
  ami                    = "ami-0c02fb55956c7d316" 
  instance_type          = "t2.micro"             
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = aws_key_pair.techcorp.key_name

  tags = {
    Name     = "${var.nombre}-web-test"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}

# EC2 PRIVADA 
resource "aws_instance" "app_test" {
  ami                    = "ami-0c02fb55956c7d316"
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.private[0].id
  vpc_security_group_ids = [aws_security_group.app.id]
  key_name               = aws_key_pair.techcorp.key_name

  tags = {
    Name     = "${var.nombre}-app-test"
    Ambiente = var.ambiente
    Proyecto = "TechCorp"
  }
}