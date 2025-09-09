# -----------------------------------------------------------
# Grant your IAM principal cluster-admin access (RBAC binding)
# -----------------------------------------------------------
resource "aws_eks_access_entry" "cluster_admin_user" {
  cluster_name  = module.eks.cluster_name
  principal_arn = var.eks_admin_principal_arn
  type          = "STANDARD" # "STANDARD" for IAM user/role
}

resource "aws_eks_access_policy_association" "cluster_admin" {
  cluster_name  = module.eks.cluster_name
  principal_arn = aws_eks_access_entry.cluster_admin_user.principal_arn

  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

# -----------------------------------------------------------
# Wait for RBAC propagation before creating Kubernetes objects
# -----------------------------------------------------------
resource "time_sleep" "wait_for_rbac" {
  depends_on = [aws_eks_access_policy_association.cluster_admin]

  create_duration = "15s" # tweak if you still see timing issues
}

# -----------------------------------------------------------
# IAM Role for Cluster Autoscaler (IRSA)
# -----------------------------------------------------------
resource "aws_iam_role" "cluster_autoscaler" {
  name = "${var.cluster_name}-cluster-autoscaler"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = module.eks.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${module.eks.oidc_provider}:sub" = "system:serviceaccount:kube-system:cluster-autoscaler"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "cluster_autoscaler" {
  name = "${var.cluster_name}-cluster-autoscaler-policy"
  role = aws_iam_role.cluster_autoscaler.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeTags",
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup",
          "ec2:DescribeLaunchTemplateVersions"
        ]
        Resource = "*"
      }
    ]
  })
}

# -----------------------------------------------------------
# Kubernetes Service Account for Cluster Autoscaler
# -----------------------------------------------------------
/*
╷
│ Error: serviceaccounts is forbidden: User "arn:aws:iam::183056140671:user/devninja" cannot create resource "serviceaccounts" in API group "" in the namespace "kube-system"
│ 
│   with kubernetes_service_account.cluster_autoscaler,
│   on cluster-autoscaler.tf line 55, in resource "kubernetes_service_account" "cluster_autoscaler":
│   55: resource "kubernetes_service_account" "cluster_autoscaler" {
│ 
╵

On the first run, Terraform is creating the EKS cluster (module.eks) and immediately tries to use the kubernetes provider to create the kubernetes_service_account for Cluster Autoscaler.

At that exact moment, your IAM user devninja is the one calling the Kubernetes API (via data.aws_eks_cluster_auth → token).
But the RBAC mapping (aws-auth ConfigMap) that grants cluster-admin permissions to the cluster creator hasn’t been fully applied yet.
So Kubernetes sees your IAM identity but doesn’t yet allow it to create resources in kube-system.

By the time you re-run terraform apply, the EKS module has finished applying RBAC, and now your IAM user is recognized as system:masters inside Kubernetes. The service account creation succeeds.
*/
resource "kubernetes_service_account" "cluster_autoscaler" {
  depends_on = [time_sleep.wait_for_rbac]

  metadata {
    name      = "cluster-autoscaler"
    namespace = "kube-system"
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.cluster_autoscaler.arn
    }
  }
}

# -----------------------------------------------------------
# Deploy Cluster Autoscaler with Helm
# -----------------------------------------------------------
/*
resource "local_file" "autoscaler_values" {
  filename = "${path.module}/cluster-autoscaler-values.yaml"
  content  = <<-EOT
    autoDiscovery:
      clusterName: ${var.cluster_name}
    awsRegion: ${var.region}
    rbac:
      serviceAccount:
        create: false
        name: cluster-autoscaler
    extraArgs:
      balance-similar-node-groups: "true"
      skip-nodes-with-system-pods: "false"
      scale-down-unneeded-time: "1m"       # default 10m
      scale-down-delay-after-add: "1m"     # default 10m
  EOT
}

resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  namespace  = "kube-system"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = "9.37.0"

  depends_on = [kubernetes_service_account.cluster_autoscaler]

  values = [
    #file("${path.module}/cluster-autoscaler-values.yaml")
    local_file.autoscaler_values.content
  ]

  wait    = true # wait for pods to be ready
  timeout = 600  # allow up to 10 minutes
}
*/

# we can simply skip writing the file
# & just use yamlencode({ … }) directly in the Helm release values
resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  namespace  = "kube-system"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = "9.37.0"

  depends_on = [kubernetes_service_account.cluster_autoscaler]

  values = [
    yamlencode({
      autoDiscovery = {
        clusterName = var.cluster_name
      }
      awsRegion = var.region
      rbac = {
        serviceAccount = {
          create = false
          name   = "cluster-autoscaler"
        }
      }
      extraArgs = {
        balance-similar-node-groups = "true"
        skip-nodes-with-system-pods = "false"
        # aggressive scale-down settings for fast testing.
        scale-down-unneeded-time   = "1m"
        scale-down-delay-after-add = "1m"
      }
    })
  ]
  #wait    = true
  timeout = 600
}
