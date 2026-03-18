output "vpc_id" {
  value = aws_vpc.techcorp.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "private_route_table_id" {
  description = "Lo usamos en el modulo 2 NAT Gateway"
  value       = aws_route_table.privada.id
}

output "web_public_ip" {
  description = "IP publica del servidor web — para pruebas"
  value       = aws_instance.web_test.public_ip
}

output "app_private_ip" {
  description = "IP privada del servidor app — solo accesible desde VPC"
  value       = aws_instance.app_test.private_ip
}