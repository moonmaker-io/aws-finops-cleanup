# Monitor FinOps y Limpieza Automatizada en AWS con Terraform

![Terraform CI](https://github.com/moonmaker-io/aws-finops-cleanup/actions/workflows/terraform-ci.yml/badge.svg)

Herramienta modular de **Infraestructura como Código (IaC)** y automatización operativa (**FinOps**) en AWS usando **Python (`boto3`)**, **Amazon EventBridge**, **AWS Lambda** y **Amazon SNS**. Está diseñada bajo los principios del *AWS Well-Architected Framework* (pilar de Optimización de Costos) para detectar recursos ociosos y generar reportes diarios sin intervención manual.

## Descripción General de la Arquitectura

El flujo se ejecuta de forma programada todos los días, audita recursos que generan costos innecesarios y notifica el hallazgo por correo o alerta:

```text
Amazon EventBridge (Regla programada: Cron diario 02:00 UTC)
      |
      v
AWS Lambda (Python 3.11 + boto3 | DRY_RUN=true)
      |-- ec2:DescribeVolumes   (Volúmenes EBS en estado: available)
      |-- ec2:DescribeAddresses (Elastic IPs sin AssociationId)
      |-- ec2:DescribeInstances (Instancias EC2 en estado: running)
      |
      v
Amazon SNS (Reporte JSON diario de recursos detectados)
```
## Decisiones Clave de Diseño

Seguridad y Mínimo Privilegio: El rol IAM de la función Lambda únicamente cuenta con permisos de solo lectura sobre EC2 (ec2:DescribeVolumes, ec2:DescribeAddresses, ec2:DescribeInstances), publicación en su tópico SNS y escritura de logs básicos en CloudWatch.

FinOps / Modo Seguro por Defecto (DRY_RUN=true): El escáner audita y reporta recursos sin detener ni eliminar nada accidentalmente durante pruebas o en cuentas productivas.

Automatización Sin Servidores (Pay-per-Use): Utiliza AWS Lambda y EventBridge, evitando costos fijos de instancias dedicadas y manteniéndose dentro del nivel gratuito de AWS.

Integración Continua (CI) Automatizada: GitHub Actions ejecuta terraform fmt -check, terraform init -backend=false y terraform validate en cada push y pull request hacia main.

## Estructura del Proyecto 
```
aws-finops-cleanup/
├── .github/workflows/terraform-ci.yml
├── docs/
├── src/
│   └── scanner/
│       └── handler.py
└── terraform/
    ├── main.tf
    ├── outputs.tf
    ├── providers.tf
    └── variables.tf
```    
## Variables Configurables (terraform/variables.tf)

| Variable | Descripción | Valor por defecto |
| :--- | :--- | :--- |
| `aws_region` | Región de AWS para el despliegue | `us-east-1` |
| `project_name` | Prefijo para nombrar los recursos | `aws-finops-cleanup` |
| `environment` | Entorno (`dev`, `staging`, `prod`) | `dev` |
| `schedule_expression` | Expresión cron/rate de EventBridge | `cron(0 2 * * ? *)` |
| `dry_run` | Modo solo lectura (`true` reporta sin borrar) | `true` |

## Uso

Inicializa y valida la configuración de Terraform (sin credenciales de AWS ni costos):
```
cd terraform
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
```
Despliega la infraestructura (requiere credenciales de AWS configuradas):
```
terraform init
terraform plan
terraform apply
```
Limpia los recursos al terminar para evitar cargos continuos:
```
terraform destroy
```
Autor Desarrollado por Gabriel Isaías (moonmaker-io) — AWS Certified Solutions Architect – Associate.
