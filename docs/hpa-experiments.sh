#!/bin/bash
# HPA / load experiments: low -> (A: 2 replicas) -> medium -> high (B: scale up, max 5) -> low (C: back to 2)
cd /root/kubernetes-homework
NS=u3dk7x
OUT=docs/outputs/03-hpa-experiments.txt
STAGE=docs/outputs/.stage
: > $OUT
log() { echo "$@" | tee -a $OUT; }
snap() {   # one timeline sample
  log "--- $(date +%T)  [$1]"
  kubectl get hpa python-hpa -n $NS --no-headers 2>&1 | tee -a $OUT
  kubectl top pods -n $NS --no-headers 2>&1 | sort | tee -a $OUT
}
setload() {  # name interval duration concurrency
  echo "$1" > $STAGE
  log ""; log "===== $(date +%T) load profile: $1  (REQUEST_INTERVAL=$2 COMPUTE_DURATION=$3 CONCURRENT_REQUESTS=$4)"
  log "\$ kubectl -n $NS patch configmap load-generator-config --type merge -p '{\"data\":{\"REQUEST_INTERVAL\":\"$2\",\"COMPUTE_DURATION\":\"$3\",\"CONCURRENT_REQUESTS\":\"$4\"}}'"
  kubectl -n $NS patch configmap load-generator-config --type merge \
    -p "{\"data\":{\"REQUEST_INTERVAL\":\"$2\",\"COMPUTE_DURATION\":\"$3\",\"CONCURRENT_REQUESTS\":\"$4\"}}" 2>&1 | tee -a $OUT
  log "\$ kubectl -n $NS rollout restart deployment/python-load-generator"
  kubectl -n $NS rollout restart deployment/python-load-generator 2>&1 | tee -a $OUT
  kubectl -n $NS rollout status deployment/python-load-generator --timeout=120s >/dev/null 2>&1
  sleep 5
  log "\$ kubectl -n $NS logs deploy/python-load-generator --tail=4"
  kubectl -n $NS logs deploy/python-load-generator --tail=4 2>&1 | tee -a $OUT
}
until_replicas() {  # wait (max $2 s) until HPA current replicas == $1, sampling every 15 s
  local want=$1 max=$2 t=0
  while [ $t -lt $max ]; do
    snap "$(cat $STAGE)"
    [ "$(kubectl get hpa python-hpa -n $NS -o jsonpath='{.status.currentReplicas}')" = "$want" ] && return 0
    sleep 15; t=$((t+15))
  done
}
sample_for() { local t=0; while [ $t -lt $1 ]; do snap "$(cat $STAGE)"; sleep 15; t=$((t+15)); done; }

setload "LOW"    10 1  1;  until_replicas 2 480; sample_for 60
log ""; log "### Experiment A – minimum replica count under low load"
kubectl get hpa python-hpa -n $NS 2>&1 | tee -a $OUT; kubectl get deploy python-backend -n $NS 2>&1 | tee -a $OUT
setload "MEDIUM"  2 3  2;  sample_for 150
setload "HIGH"    1 10 10; sample_for 300
log ""; log "### Experiment B – scaled up (never above maxReplicas=5)"
kubectl describe hpa python-hpa -n $NS 2>&1 | tee -a $OUT
kubectl top nodes 2>&1 | tee -a $OUT
setload "LOW"    10 1  1;  until_replicas 2 600; sample_for 30
log ""; log "### Experiment C – back to minimum"
kubectl describe hpa python-hpa -n $NS 2>&1 | tee -a $OUT
kubectl get pods -n $NS -o wide 2>&1 | tee -a $OUT
echo DONE > $STAGE
