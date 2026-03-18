variable "region" {
  type = string

}

variable "nombre" {
  type = string
}

variable "ambiente" {

  type = string

}

variable "vpc_cidr" {
  type = string

  validation {
    condition     = can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}/(1[6-9]|2[0-8])$", var.vpc_cidr))
    error_message = "El CIDR debe estar entre /16 y /28. Ej: 10.0.0.0/16"
  }
}

variable "public_subnets" {
  type = list(object({
    cidr = string
    az   = string
  }))
}

variable "private_subnets" {
  type = list(object({
    cidr = string
    az   = string
  }))

}

variable "admin_ip" {
  description = "Tu IP publica para acceso SSH al bastion. Formato: x.x.x.x/32"
  type        = string
}

variable "public_key" {
  description = "Llave SSH publica para acceder a las instancias"
  type        = string
}