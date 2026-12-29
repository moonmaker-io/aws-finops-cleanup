variable "aws_region" {
  description = "Región de AWS donde se desplegará el monitor FinOps"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Nombre base del proyecto para nombrar recursos"
  type        = string
  default     = "aws-finops-cleanup"
}

variable "environment" {
  description = "Entorno de despliegue (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "schedule_expression" {
  description = "Expresión cron/rate de EventBridge para ejecutar el escaneo diario"
  type        = string
  default     = "cron(0 2 * * ? *)" # Todos los días a las 02:00 UTC
}

variable "dry_run" {
  description = "Modo solo lectura (true para reportar sin eliminar recursos)"
  type        = bool
  default     = true
}