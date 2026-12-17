
### Демо:
Создадим пустой кластер и неймспейс:
```shell
minikube start --driver=docker
kubectl create namespace traffic-demo
```

Создадим четыре Nginx-приложения с необходимыми метками:
```shell
kubectl run front-end-app --image=nginx --labels="role=front-end" --expose --port=80 -n traffic-demo

kubectl run back-end-api-app --image=nginx --labels="role=back-end-api" --expose --port=80 -n traffic-demo

kubectl run admin-front-end-app --image=nginx --labels="role=admin-front-end" --expose --port=80 -n traffic-demo

kubectl run admin-back-end-api-app --image=nginx --labels="role=admin-back-end-api" --expose --port=80 -n traffic-demo
```

Создание сетевой политики
[non-admin-api-allow.yaml](non-admin-api-allow.yaml)
Политика будет работать следующим образом:
- Front-end сможет принимать и отправлять трафик только к back-end-api
- Back-end-api сможет принимать и отправлять трафик только от front-end
- Admin-front-end сможет принимать и отправлять трафик только к admin-back-end-api
- Admin-back-end-api сможет принимать и отправлять трафик только от admin-front-end
- Другие поды не смогут взаимодействовать с этими четырьмя приложениями

Применение политик
```shell
kubectl apply -f non-admin-api-allow.yaml
```
[non-admin-api-allow.yaml](non-admin-api-allow.yaml)

Создание тестовых подов:
```shell
kubectl run test-front --image=alpine --labels="role=front-end" -n traffic-demo --restart=Never --command -- sleep 3600

kubectl run test-admin-front --image=alpine --labels="role=admin-front-end" -n traffic-demo --restart=Never --command -- sleep 3600
```

Проверим, что Front-end может обращаться к Back-end API:
```shell
kubectl exec test-front -n traffic-demo -- wget -qO- --timeout=3 http://back-end-api-app
```
Ожидаемый результат: отобразится HTML-страница Nginx.
![nginx1.png](nginx1.png)

Проверим административную пару:
```shell
kubectl exec test-admin-front -n traffic-demo -- wget -qO- --timeout=3 http://admin-back-end-api-app
```
Также должна отобразиться HTML-страница Nginx
![nginx2.png](nginx2.png)

Проверим, что обычный Front-end не может обращаться к административному API:
```shell
kubectl exec test-front -n traffic-demo -- wget -qO- --timeout=3 http://admin-back-end-api-app
```

Ожидаемый результат: запрос завершится ошибкой или по таймауту.
![timeout1.png](timeout1.png)

Проверим обратное разделение: Admin Front-end не должен обращаться к обычному Back-end API.
```shell
kubectl exec test-admin-front -n traffic-demo -- wget -qO- --timeout=3 http://back-end-api-app
```
Запрос также должен завершиться ошибкой или по таймауту.
![timeout2.png](timeout2.png)

Создадим под без специальных меток:
```shell
kubectl run test-outsider --image=alpine -n traffic-demo --restart=Never --command -- sleep 3600
```

Проверим попытку обращения к Front-end:
```shell
kubectl exec test-outsider -n traffic-demo -- wget -qO- --timeout=3 http://front-end-app
```
Запрос должен завершиться ошибкой: посторонний под не входит в разрешённую пару.
![timeout3.png](timeout3.png)