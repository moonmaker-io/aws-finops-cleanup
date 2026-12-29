locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

# 1. Tópico SNS para enviar el reporte FinOps diario
resource "aws_sns_topic" "finops_alerts" {
  name = "${local.name_prefix}-alerts"
}

# 2. Empaquetado automático del código Python
data "archive_file" "scanner_zip" {
  type        = "zip"
  source_file = "${path.module}/../src/scanner/handler.py"
  output_path = "${path.module}/scanner.zip"
}

# 3. Rol IAM con mínimo privilegio (solo lectura EC2 + publicación SNS + logs)
resource "aws_iam_role" "lambda_exec" {
  name = "${local.name_prefix}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "finops_permissions" {
  name = "${local.name_prefix}-policy"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeVolumes",
          "ec2:DescribeAddresses",
          "ec2:DescribeInstances"
        ]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["sns:Publish"]
        Resource = aws_sns_topic.finops_alerts.arn
      }
    ]
  })
}

# 4. Función AWS Lambda del escáner FinOps
resource "aws_lambda_function" "scanner" {
  function_name    = "${local.name_prefix}-scanner"
  role             = aws_iam_role.lambda_exec.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  timeout          = 30
  filename         = data.archive_file.scanner_zip.output_path
  source_code_hash = data.archive_file.scanner_zip.output_base64sha256

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.finops_alerts.arn
      DRY_RUN       = tostring(var.dry_run)
    }
  }
}

# 5. Regla programada en Amazon EventBridge
resource "aws_cloudwatch_event_rule" "daily_scan" {
  name                = "${local.name_prefix}-daily-scan"
  description         = "Dispara diariamente el escáner FinOps de recursos AWS"
  schedule_expression = var.schedule_expression
}

resource "aws_cloudwatch_event_target" "lambda_target" {
  rule      = aws_cloudwatch_event_rule.daily_scan.name
  target_id = "FinOpsScannerLambda"
  arn       = aws_lambda_function.scanner.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.scanner.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.daily_scan.arn
}