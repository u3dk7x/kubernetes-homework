# Kubernetes ajánlott

Bognár Csanád, u3dk7x

## 1. Az alkalmazás áttekintése

Két rétege van az alkalmazásnak:

- **nginx:** az alkalmazás frontendje, küldi a requestet a backend felé
- **python-backend:** az nginx API-kéréseire válaszol, prímszámokat keres

Ezek mellett fut a **load generator:** terhelést szimulál folyamatos kérésekkel a backend felé.

## 2. Architektúra

```mermaid
flowchart LR
  B[Böngésző] -->|NodePort 31417| NS[Service nginx-frontend]
  NS --> N[Nginx pod]
  N -->|/api, /health| PS[Service python-backend:8417]
  L[Load generator pod] -->|/api/compute| PS
  PS --> P[Python backend podok, 2-5 db]
  H[HPA python-hpa] -.->|replikaszám| P
```

## 3. Docker image készítése

```bash
docker build -t python-homework:1.0 python-app
docker save python-homework:1.0 | k3s ctr images import -
```

Az image mindkét módot tartalmazza, az `APP_MODE` környezeti változó választ közülük:

| `APP_MODE` | Mit indít |
|---|---|
| `server` | Flask HTTP szerver |
| `load-generator` | load generator |

## 4. Telepítés a manifestekből

```bash
kubectl create namespace u3dk7x
kubectl apply -f k8s/
kubectl get all -n u3dk7x
```

Az alkalmazás címe: `http://<NODE-IP>:31417`

Eltávolítás: `kubectl delete -f k8s/`. A Helm telepítés előtt ezt le kell futtatni.

## 5. Terhelésgenerálás

A load generator a `/api/compute` API végpontot hívja meg. Alapból egyszerre 3 kérést küld, megvárja a backend válaszait, majd szünet után újabb kört indít.

| Paraméter | Jelentés | Kezdőérték |
|---|---|---|
| `BACKEND_URL` | a backend Service címe | `http://python-backend:8417` |
| `REQUEST_INTERVAL` | szünet két kör között (s) | 1 |
| `COMPUTE_DURATION` | egy számolás hossza (s) | 5 |
| `CONCURRENT_REQUESTS` | párhuzamos kérések száma | 3 |

A ConfigMap módosítása után újra kell indítani, mert a környezeti változókat a konténer csak induláskor olvassa be:

```bash
kubectl edit configmap load-generator-config -n u3dk7x
kubectl rollout restart deployment/python-load-generator -n u3dk7x
```

## 6. Erőforrás-kezelés

| Komponens | CPU request | CPU limit | Memória request | Memória limit |
|---|---|---|---|---|
| Python backend | 100m | 500m | 128Mi | 256Mi |
| Nginx frontend | 50m | 250m | 64Mi | 128Mi |
| Load generator | 50m | 200m | 64Mi | 128Mi |

**Mi a különbség a CPU request és a CPU limit között?**
A request a podnak kért mennyiség, a limit a pod által maximum használható mennyiség.

**Mi történik, ha egy konténer több CPU-t akar használni, mint a limitje?**
A konténert lelassítjuk, de nem állítjuk meg.

**Mi történik, ha egy konténer túllépi a memórialimitet?**
A konténert leállítjuk és újra elindítjuk.

**Miért fontos a CPU request a HPA-nak?**
A HPA a requesthez képest számol százalékot, ez alapján dönti el, hány podot indítson.

**Melyik komponens fogyasztja a legtöbb CPU-t magas terhelésnél?**
A backend, mert az számolja a prímeket.

## 7. HPA

Alacsony terhelésnél a minimumként beállított 2 pod fut. Ha viszont a terhelés 50% fölé megy, akkor a HPA újabb podokat indít a terhelés csökkentése érdekében. Így skálázott 5 podra. Aztán a terhelés csökkenése után visszaskálázott 2-re.

A visszaskálázás várakozási ideje (`stabilizationWindowSeconds`) alapból 300 másodperc. Ez túl sok lett volna a teszthez, ezért lejjebb vettem 60-ra.

| Terhelés | Szünet | Számolás | Párhuzamos kérés | Legnagyobb mért CPU | Replikák |
|---|---|---|---|---|---|
| alacsony | 10 s | 1 s | 1 | 31% | 2 (a működési teszt után 5-ről állt vissza) |
| közepes | 5 s | 2 s | 2 | 113% | 2 → 5 |
| magas | 1 s | 10 s | 10 | 379% | 5 |
| újra alacsony | 10 s | 1 s | 1 | 44% | 5 → 2 |

```bash
kubectl get hpa -n u3dk7x
kubectl top pods -n u3dk7x
kubectl describe hpa python-hpa -n u3dk7x
```

## 8. Hibatűrés

A törölt podok helyett automatikusan indult új.

- **Backend:** nem volt veszteség, mert 2 pod futott, és a másik kiszolgálta a kéréseket.
- **nginx:** ebből csak 1 pod van, így ennek kiesése veszteséggel jár. Tehát az új pod elindulásáig (pár másodperc) nem volt nginx.

| Törölt pod | Kérések a törlés közben | Hibás |
|---|---|---|
| Python backend | 126 | 0 |
| Nginx frontend | 115 | 28 |

```bash
kubectl delete pod <POD-NÉV> -n u3dk7x
kubectl get pods -n u3dk7x -w
```

## 9. Helm

Telepítés és frissítés ugyanazzal a paranccsal:

```bash
./deploy.sh
```

Beállítás módosítása: a `helm/webapp/values.yaml` átírása után újra `./deploy.sh`.

A `./deploy.sh` a `values.yaml`-ban lévő 2 replikát állítja be, akkor is, ha a HPA éppen többet futtat. Ha a terhelés továbbra is nagy, akkor a HPA újra emeli a podok számát.

```bash
helm list -n u3dk7x
helm status webapp -n u3dk7x
helm get values webapp -n u3dk7x --all
helm uninstall webapp -n u3dk7x
```

A `helm uninstall` után minden törlésre kerül, amit a chart hozott létre (Deploymentek a podokkal, Service-ek, ConfigMapek, HPA). A namespace megmarad, mert az nem a chart része.

## 10. Teszteredmények

| Követelmény | Bizonyíték |
|---|---|
| Működő Nginx frontend, kommunikáció a backenddel, két különböző hostname | [01-telepites-es-mukodes.txt](docs/outputs/01-telepites-es-mukodes.txt) |
| CPU-fogyasztás, HPA skálázás fel 5-re és vissza 2-re | [02-terheles-es-hpa.txt](docs/outputs/02-terheles-es-hpa.txt) |
| Podok törlése és pótlása | [03-hibatures.txt](docs/outputs/03-hibatures.txt) |
| HTML oldal, Python image és ConfigMap frissítése | [04-frissitesek.txt](docs/outputs/04-frissitesek.txt) |
| Helm telepítés, frissítés, eltávolítás | [05-helm.txt](docs/outputs/05-helm.txt) |

![Frontend](docs/screenshots/frontend.png)
![/api/message](docs/screenshots/api-message.png)
![/api/info](docs/screenshots/api-info.png)
![/api/compute](docs/screenshots/api-compute.png)
