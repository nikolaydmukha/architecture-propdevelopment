
#!/bin/bash
set -e

echo "Создание рабочих namespaces..."

for namespace in tenant-core smart-home integrations security; do
  kubectl create namespace "$namespace" \
    --dry-run=client -o yaml | kubectl apply -f -
done

echo "Создание ClusterRole для просмотра ресурсов..."

kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cluster-observer
rules:
- apiGroups: [""]
  resources:
    - pods
    - services
    - configmaps
    - events
    - namespaces
    - nodes
  verbs: ["get", "list", "watch"]
- apiGroups: ["apps"]
  resources:
    - deployments
    - replicasets
    - statefulsets
  verbs: ["get", "list", "watch"]
EOF

echo "Создание Role для управления приложениями..."

for namespace in tenant-core smart-home integrations; do
  kubectl apply -n "$namespace" -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: namespace-operator
rules:
- apiGroups: [""]
  resources:
    - pods
    - services
    - configmaps
    - persistentvolumeclaims
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: [""]
  resources:
    - pods/log
  verbs: ["get"]
- apiGroups: ["apps"]
  resources:
    - deployments
    - replicasets
    - statefulsets
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
EOF
done

echo "Создание ClusterRole администратора безопасности..."

kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cluster-security-admin
rules:
- apiGroups: [""]
  resources:
    - secrets
    - serviceaccounts
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["rbac.authorization.k8s.io"]
  resources:
    - roles
    - rolebindings
    - clusterroles
    - clusterrolebindings
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
EOF

echo "Создание ClusterRole администратора инфраструктуры..."

kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cluster-operator
rules:
- apiGroups: [""]
  resources:
    - namespaces
    - nodes
    - persistentvolumes
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["storage.k8s.io"]
  resources:
    - storageclasses
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
EOF

echo "Все роли созданы."
