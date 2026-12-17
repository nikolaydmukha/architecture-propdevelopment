
#!/bin/bash
set -e

echo "Создание namespace demo..."
kubectl create namespace demo --dry-run=client -o yaml | kubectl apply -f -

echo "Создание пользователей..."

for user in developer devops security-admin infra-admin; do
  kubectl create serviceaccount "$user" \
    -n demo \
    --dry-run=client -o yaml | kubectl apply -f -
done

echo "Пользователи созданы:"
kubectl get serviceaccounts -n demo
