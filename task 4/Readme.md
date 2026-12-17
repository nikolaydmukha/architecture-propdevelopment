| Роль  | Права роли | Группы пользователей |
| --- | --- | --- |
| cluster-observer | Просмотр ресурсов кластера: Pods, Services, ConfigMaps, Events, Namespaces, Nodes, Deployments, ReplicaSets и StatefulSets. Только get, list, watch. Без изменения ресурсов и просмотра Secrets | Разработчики, тестировщики, техническая поддержка, аналитики |
| namespace-operator | В назначенных namespaces: просмотр Pods, Events и логов; создание, изменение и удаление Services, ConfigMaps, PersistentVolumeClaims, Deployments, ReplicaSets, StatefulSets, Jobs и Ingress. Без прямого доступа к Secrets и управления RBAC | DevOps-инженеры, инженеры сопровождения, ответственные за эксплуатацию бизнес-сервисов |
| cluster-security-admin | Полный доступ к Secrets и ServiceAccounts, Roles, RoleBindings, ClusterRoles и ClusterRoleBindings. Администрирование политик доступа | Специалист по информационной безопасности |
| cluster-operator | Управление Namespaces, Nodes, PersistentVolumes и StorageClasses. Только необходимые операции для сопровождения кластерной инфраструктуры. Без доступа к Secrets и управления RBAC | Системные администраторы/лиды DevOps и специалисты платформенной инфраструктуры |

Пояснения:
- cluster-observer предоставляет только возможность просмотра ресурсов кластера. Изменять ресурсы и просматривать 
Secrets эта роль не позволяет.
- namespace-operator позволяет управлять приложениями только в назначенных namespaces. Роль не предоставляет прямых
разрешений на чтение Secrets или изменение RBAC.
- cluster-security-admin предназначена для единственного специалиста по информационной безопасности, поскольку включает 
доступ к секретам и управление полномочиями других пользователей.
- cluster-operator предназначена для системных администраторов и специалистов платформенной инфраструктуры. Эти 
сотрудники отвечают за эксплуатацию Kubernetes и его базовых компонентов, поэтому им необходимы полномочия на
управление выбранными кластерными ресурсами. Доступ к Secrets и RBAC им не предоставляется.

### Обоснование распределения привилегированных полномочий

По условию в компании работает один специалист по информационной безопасности. Он отвечает за контроль соблюдения 
требований безопасности, проверку настроек RBAC, управление политиками доступа и анализ событий безопасности. 
Поэтому роль `cluster-security-admin`, предоставляющая доступ к Secrets и управление RBAC, назначается только этому 
специалисту.

Функции системных администраторов связаны с эксплуатацией серверной и кластерной инфраструктуры: управлением узлами k8s, 
пространствами имён, хранилищами и настройками других компонентов. Для выполнения этих задач используется роль 
`cluster-operator`.

Функции платформенной команды выполняют лиды DevOps-инженеры и специалисты, сопровождающие k8s. Они отвечают за
работоспособность платформы и её инфраструктурных компонентов. Им необходимы полномочия на управление выбранными 
кластерными ресурсами, но не требуется полный доступ к Secrets и настройкам RBAC.

DevOps-инженеры, отвечающие непосредственно за развёртывание и сопровождение бизнес-приложений, используют 
`namespace-operator`. Их полномочия ограничены тремя рабочими namespaces: `tenant-core`, `smart-home` и `integrations`.

Таким образом:
- специалист по ИБ контролирует безопасность и распределение полномочий, 
- системные администраторы и платформенные инженеры обеспечивают работу инфраструктуры, 
- DevOps-инженеры сопровождают приложения. 

Это позволяет разделить обязанности и не предоставлять всем техническим специалистам избыточные административные права.

### Защита Secrets от косвенного доступа

В Kubernetes отсутствие у пользователя прямого разрешения `get` на ресурс Secrets не гарантирует полной изоляции 
секретных данных.

Например, пользователь с правами на изменение Deployment может изменить конфигурацию Pod и добавить ссылку на 
существующий Secret через `volumes`, `env` или `envFrom`. После запуска контейнера приложение потенциально сможет 
получить содержимое этого секрета. Таким образом, DevOps-инженер может получить косвенный доступ к данным, не обращаясь 
к Secrets напрямую.

Для предотвращения такого сценария необходимо использовать дополнительные механизмы разграничения доступа:

1. **Admission-контроль рабочих нагрузок.** Настроить Validating Admission Policy, чтобы проверять создаваемые и 
изменяемые Pod и контроллеры. Политика должна запрещать DevOps-инженерам подключать произвольные Secrets через 
volumes, env и envFrom.
2. **Ограничение ServiceAccount.** Разрешать рабочим нагрузкам использовать только заранее утверждённые ServiceAccount. 
Запретить самостоятельное назначение привилегированных ServiceAccount и использование чужих токенов.
3. **Разделение управления секретами.** Создание, изменение и предоставление Secrets должны выполняться отдельной 
доверенной ролью. DevOps-инженеры не должны иметь возможности изменять сами Secrets или обходить установленные правила 
их использования.
4. **Контроль конфигураций приложений.** Проверять образы контейнеров, настройки Pod, использование привилегированного 
режима и подключение хранилищ. Не разрешать развёртывание произвольных конфигураций, нарушающих требования безопасности.

RBAC ограничивает прямые действия пользователя с Secrets, а admission-политики дополнительно контролируют возможность 
получить секретные данные через изменение рабочих нагрузок.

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

Проверим, что DevOps может просматривать события
```shell
kubectl auth can-i get events --as=system:serviceaccount:demo:devops -n tenant-core
```
![rework_1.png](rework_1.png)

Проверим, что DevOps может создавать Jobs
```shell
kubectl auth can-i create jobs --as=system:serviceaccount:demo:devops -n tenant-core
```
![rework_2.png](rework_2.png)

Проверим, что DevOps может создавать Ingress
```shell
kubectl auth can-i create ingresses.networking.k8s.io --as=system:serviceaccount:demo:devops -n tenant-core
```
![rework_3.png](rework_3.png)

Проверим, что DevOps не может напрямую читать Secrets
```shell
kubectl auth can-i get secrets --as=system:serviceaccount:demo:devops -n tenant-core
```
![rework_4.png](rework_4.png)

Проверим, что DevOps не может управлять приложениями в namespace security
```shell
kubectl auth can-i create deployments --as=system:serviceaccount:demo:devops -n security
```
![rework_5.png](rework_5.png)

Реализованы четыре уровня доступа:

- Разработчики могут просматривать ресурсы кластера
- DevOps-инженеры могут управлять приложениями в назначенных namespaces
- Администраторы безопасности имеют привилегированный доступ, включая просмотр Secrets
- Администраторы инфраструктуры могут управлять выбранными ресурсами кластера