variable "app_enabled" {
  description = "Liga (true) ou desliga (false) os recursos que cobram: ALB e servico ECS"
  type        = bool
  default     = false
}

variable "image_tag" {
  description = "Tag da imagem no ECR"
  type        = string
  default     = "manual-1"
}