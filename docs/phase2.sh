#!/bin/bash
# Phase 2: fault tolerance (7), updates (8), Helm (9). Run from the repo root on the cluster node.
cd "$(dirname "$0")/.."
. docs/run.sh
NS=u3dk7x
FE=http://127.0.0.1:31417

# ---------------------------------------------------------------- 7.1 Python backend recovery
F=04-fault-tolerance.txt; : > docs/outputs/$F
run $F "kubectl get pods -n $NS -l app=python-backend -o wide"
P=$(kubectl get pods -n $NS -l app=python-backend -o jsonpath='{.items[0].metadata.name}')
run $F "kubectl delete pod $P -n $NS --wait=false"
run $F "kubectl get pods -n $NS -l app=python-backend"
for i in 1 2 3 4 5 6; do curl -s -o /dev/null -w "%{http_code} " $FE/api/info; sleep 1; done | sed 's/^/during recovery, frontend -> \/api\/info: /' | tee -a docs/outputs/$F; echo | tee -a docs/outputs/$F
run $F "kubectl -n $NS wait --for=condition=Ready pod -l app=python-backend --timeout=90s"
run $F "kubectl get pods -n $NS -l app=python-backend -o wide"
run $F "kubectl get rs -n $NS -l app=python-backend"
run $F "kubectl get hpa python-hpa -n $NS"
run $F "for i in \$(seq 1 6); do curl -s $FE/api/info; echo; done"
run $F "kubectl get events -n $NS --field-selector involvedObject.kind=ReplicaSet --sort-by=.lastTimestamp | tail -4"

# ---------------------------------------------------------------- 7.2 Nginx frontend recovery
run $F "kubectl get pods -n $NS -l app=nginx-frontend -o wide"
P=$(kubectl get pods -n $NS -l app=nginx-frontend -o jsonpath='{.items[0].metadata.name}')
run $F "kubectl delete pod $P -n $NS --wait=false"
run $F "curl -s -m 3 -o /dev/null -w '%{http_code}\n' $FE/ || echo 'frontend not reachable (expected for a few seconds: single replica)'"
run $F "kubectl -n $NS rollout status deploy/nginx-frontend --timeout=90s"
run $F "kubectl get pods -n $NS -l app=nginx-frontend -o wide"
run $F "curl -s $FE/ | grep -E '<title>|<h1>'; curl -s $FE/api/message; echo"

# ---------------------------------------------------------------- 8.1 Nginx HTML update via ConfigMap
F=05-updates.txt; : > docs/outputs/$F
run $F "curl -s $FE/ | grep 'page version'"
sed -i 's/page version 1/page version 2 – updated through the ConfigMap/' nginx/index.html
run $F "kubectl create configmap nginx-config -n $NS --from-file=nginx.conf=nginx/nginx.conf --from-file=index.html=nginx/index.html --dry-run=client -o yaml | tee k8s/nginx-configmap.yaml | kubectl apply -f -"
run $F "kubectl -n $NS rollout restart deployment/nginx-frontend && kubectl -n $NS rollout status deployment/nginx-frontend --timeout=90s"
run $F "curl -s $FE/ | grep 'page version'"

# ---------------------------------------------------------------- 8.2 Python image 1.0 -> 2.0 (rolling update)
run $F "curl -s $FE/api/message; echo; curl -s $FE/api/info; echo"
sed -i 's/^MESSAGE = "Hello from Python!"/MESSAGE = "Hello from Python v2 – rolling update!"/; s/^VERSION = "1.0"/VERSION = "2.0"/' python-app/app.py
run $F "grep -nE '^(VERSION|MESSAGE) =' python-app/app.py"
run $F "cd python-app && docker build -q -t python-homework:2.0 . && cd .. && docker save python-homework:2.0 | k3s ctr images import - >/dev/null && k3s crictl images | grep python-homework"
( for i in $(seq 1 40); do curl -s -m 2 $FE/api/message || echo "ERROR"; echo; sleep 0.5; done ) > /tmp/during-rollout.txt &
run $F "kubectl -n $NS set image deployment/python-backend python-backend=python-homework:2.0 && kubectl -n $NS rollout status deployment/python-backend --timeout=180s"
wait
run $F "echo 'answers of /api/message during the rollout (every 0.5 s):'; sort /tmp/during-rollout.txt | uniq -c"
run $F "kubectl -n $NS rollout history deployment/python-backend"
run $F "kubectl -n $NS get rs -l app=python-backend -o wide"
run $F "kubectl -n $NS describe deployment python-backend | grep -E 'Image:|StrategyType|RollingUpdateStrategy'"
run $F "kubectl -n $NS get events --sort-by=.lastTimestamp | grep -E 'Scaled (up|down) replica set python-backend' | tail -8"
run $F "curl -s $FE/api/message; echo; curl -s $FE/api/info; echo"
