output "sns_topic_arn" {
  description = "ARN del tópico SNS de alertas FinOps"
  value       = aws_sns_topic.finops_alerts.arn
}

output "lambda_function_name" {
  description = "Nombre de la función Lambda del escáner FinOps"
  value       = aws_lambda_function.scanner.function_name
}

output "eventbridge_rule_arn" {
  description = "ARN de la regla diaria de EventBridge"
  value       = aws_cloudwatch_event_rule.daily_scan.arn
}