module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  enable_irsa = true # Needed for Cluster Autoscaler IRSA

  create_cloudwatch_log_group    = true
  cluster_endpoint_public_access = true

  # ❌ Don't rely on legacy aws-auth bootstrap
  # ✅ We grant admin access explicitly using aws_eks_access_policy_association
  enable_cluster_creator_admin_permissions = false

  cluster_addons = {
    coredns    = { most_recent = true }
    kube-proxy = { most_recent = true }
    vpc-cni    = { most_recent = true }
  }

  eks_managed_node_groups = {
    default = {
      ami_type       = var.ami_type
      instance_types = var.instance_types
      capacity_type  = "ON_DEMAND"
      min_size       = 1
      max_size       = 4
      desired_size   = 2

      labels = { role = "general" }

      tags = merge(var.tags, {
        # 🔑 Cluster Autoscaler discovery tags
        "k8s.io/cluster-autoscaler/enabled"             = "true"
        "k8s.io/cluster-autoscaler/${var.cluster_name}" = "owned"
      })
      disk_size = 20
    }
  }

  tags = var.tags
}
