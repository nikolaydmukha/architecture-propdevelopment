| Роль  | Права роли | Группы пользователей |
| --- | --- | --- |
| cluster-observer | Просмотр ресурсов кластера: Pods, Deployments, Services, ConfigMaps, Events, Nodes, Namespaces. Без просмотра Secrets и изменения ресурсов | Разработчики, тестировщики, техническая поддержка, аналитики |
| namespace-operator | Создание, изменение и удаление приложений, Pods, Deployments, Services, ConfigMaps, Jobs и Ingress в разрешённых namespaces. Просмотр логов и событий. Без управления RBAC и просмотра Secrets | DevOps-инженеры, инженеры сопровождения, ответственные за эксплуатацию бизнес-сервисов |
| cluster-security-admin | Полный доступ к Secrets, управление ServiceAccounts, Roles, RoleBindings, ClusterRoles и ClusterRoleBindings. Администрирование политик доступа | Системные администраторы, специалисты информационной безопасности |
| cluster-operator | Управление выбранными кластерными ресурсами: Namespaces, Nodes, PersistentVolumes и StorageClasses. Просмотр состояния кластера. Не имеет полного доступа к Secrets и RBAC | Старшие DevOps-инженеры, команда платформенной инфраструктуры |

Пояснения:
- cluster-observer не может изменять ресурсы и просматривать секреты.
- namespace-operator управляет приложениями только в назначенных namespaces.
- cluster-security-admin получает привилегированные права, включая доступ к Secrets.
- cluster-operator управляет инфраструктурными ресурсами, но не получает автоматически полный административный доступ 
ко всему кластеру.

### Демо:
## 3. Создание пользователей
Создадим четырёх пользователей:

- `developer` — разработчик, может только просматривать ресурсы
- `devops` — DevOps, может управлять приложениями
- `security-admin` — администратор безопасности, имеет привилегированный доступ, в том числе к Secrets
- `infra-admin` — администратор инфраструктуры, может управлять кластерными ресурсами

Создадим пустой кластер:
```shell
minikube start --driver=docker
```

Все учётные записи создадим в отдельном namespace `demo`.

**Скрипт 1. `create-users.sh`**
[create-users.sh](create-users.sh)

Запуск:
```bash
chmod +x create-users.sh
./create-users.sh
```

## 4. Создание ролей
Создадим четыре роли с разными полномочиями.

Используем:
- `ClusterRole` применяется на уровне всего кластера.
- `Role` применяется только внутри конкретного namespace.

**Скрипт 2. `create-roles.sh`**
[create-roles.sh](create-roles.sh)
Запуск:
```bash
chmod +x create-roles.sh
./create-roles.sh
```

Проверка:
```bash
kubectl get clusterroles
```
![roles.png](roles.png)
![roles_2.png](roles_2.png)

## 5. Связывание пользователей с ролями
Назначим созданным пользователям соответствующие роли.

Для этого будем использовать:

- `ClusterRoleBinding` назначает права на весь кластер.
- `RoleBinding` назначает права только в определённом namespace.

**Скрипт 3. `bind-users.sh`**
[bind-users.sh](bind-users.sh)
Запуск:
```bash
chmod +x bind-users.sh
./bind-users.sh
```

Проверка привязок:
```bash
kubectl get clusterrolebindings
kubectl get rolebindings -A
```

## 6. Проверка разграничения доступа
Проверим, что роли действительно ограничивают действия пользователей.

**Разработчик:**
```bash
kubectl auth can-i get pods --as=system:serviceaccount:demo:developer -n tenant-core
```

Ожидаемый результат:
```text
yes
```
![1.png](1.png)

Проверим, что разработчик не может просматривать Secrets:
```bash
kubectl auth can-i get secrets --as=system:serviceaccount:demo:developer -n tenant-core
```

Ожидаемый результат:
```text
no
```
![2.png](2.png)

**DevOps-инженер:**
```bash
kubectl auth can-i create deployments --as=system:serviceaccount:demo:devops -n tenant-core
```

Ожидаемый результат:
```text
yes
```
![3.png](3.png)

Проверим, что DevOps-инженер не может управлять приложениями в namespace `security`:
```bash
kubectl auth can-i create deployments --as=system:serviceaccount:demo:devops -n security
```

Ожидаемый результат:
```text
no
```
![4.png](4.png)

**Администратор безопасности:**
```bash
kubectl auth can-i get secrets --as=system:serviceaccount:demo:security-admin  -n tenant-core
```

Ожидаемый результат:
```text
yes
```
![5.png](5.png)

**Администратор инфраструктуры:**
```bash
kubectl auth can-i create namespaces --as=system:serviceaccount:demo:infra-admin
```

Ожидаемый результат:
```text
yes
```

Проверим, что администратор инфраструктуры не имеет доступа к Secrets:
```bash
kubectl auth can-i get secrets --as=system:serviceaccount:demo:infra-admin -n tenant-core
```

Ожидаемый результат:
```text
no
```
![6.png](6.png)

Реализованы четыре уровня доступа:

- Разработчики могут просматривать ресурсы кластера
- DevOps-инженеры могут управлять приложениями в назначенных namespaces
- Администраторы безопасности имеют привилегированный доступ, включая просмотр Secrets
- Администраторы инфраструктуры могут управлять выбранными ресурсами кластера