variable "tags" {
  type = map(string)
  default = {
    Project     = "static-go-app"
    Environment = "dev"
    Owner       = "team-ninjas"
    CostCenter  = "1234"
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "cluster_name" {
  type    = string
  default = "static-go-app"
}

variable "cluster_version" {
  type = string
  # pick a supported version for your region
  default = "1.32"
}

variable "instance_types" {
  type    = list(string)
  default = ["t3.small", "t3.medium"] # ✅ multiple types
}

variable "ami_type" {
  type    = string
  default = "AL2023_x86_64_STANDARD"
  # "AL2_x86_64" Amazon Linux 2 is being phased out
}

/*
terraform apply \
  -var="eks_admin_principal_arn=arn:aws:iam::183056140671:user/devninja"

# or:
export TF_VAR_eks_admin_principal_arn="arn:aws:iam::183056140671:user/devninja"

N.B. source .env won't work!
*/
variable "eks_admin_principal_arn" {
  type        = string
  description = "IAM user or role ARN to be granted cluster admin via EKS Access Policy"
}

variable "argocd_chart_version" {
  description = "Version of the ArgoCD Helm chart"
  type        = string
  default     = "7.3.4" # pick a stable version
}
