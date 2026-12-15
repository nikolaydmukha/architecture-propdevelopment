
#!/bin/bash
set -e

echo "Привязка разработчика к роли просмотра..."

kubectl create clusterrolebinding developer-binding \
  --clusterrole=cluster-observer \
  --serviceaccount=demo:developer \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Привязка DevOps к роли управления приложениями..."

for namespace in tenant-core smart-home integrations; do
  kubectl create rolebinding devops-binding \
    --role=namespace-operator \
    --serviceaccount=demo:devops \
    -n "$namespace" \
    --dry-run=client -o yaml | kubectl apply -f -
done

echo "Привязка администратора безопасности..."

kubectl create clusterrolebinding security-admin-binding \
  --clusterrole=cluster-security-admin \
  --serviceaccount=demo:security-admin \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Привязка администратора инфраструктуры..."

kubectl create clusterrolebinding infra-admin-binding \
  --clusterrole=cluster-operator \
  --serviceaccount=demo:infra-admin \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Все привязки созданы."
