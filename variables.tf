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
  default = ["t3.micro", "t3.small", "t3.medium"] # ✅ multiple types
}

variable "ami_type" {
  type    = string
  default = "AL2023_x86_64_STANDARD"
  # "AL2_x86_64" Amazon Linux 2 is being phased out
}
