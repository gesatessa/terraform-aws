# ==============================================
# outputs.tf
# ==============================================

output "region" {
  value = var.region
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "kubectl_next_steps" {
  description = "Commands to configure kubectl and verify Cluster Autoscaler"
  value       = <<EOT
==============================
🚀 Next Steps
==============================

1️⃣ Configure kubectl to access the EKS cluster:
aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}

2️⃣ Verify Cluster Autoscaler is deployed and running:
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-cluster-autoscaler

3️⃣ Verify AWS Load Balancer Controller is running:
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
==============================

EOT
}
