#!/bin/bash
# Phase 3: Helm (9.5 A-F). The plain-manifest deployment is removed first, the chart then owns everything.
cd "$(dirname "$0")/.."
. docs/run.sh
NS=u3dk7x
F=06-helm.txt; : > docs/outputs/$F
run $F "kubectl delete -f k8s/ --ignore-not-found --wait=true"
run $F "helm lint ./helm/webapp"
helm template webapp ./helm/webapp --namespace $NS > docs/outputs/06-helm-template.yaml
run $F "helm template webapp ./helm/webapp --namespace $NS | grep -E '^(kind|  name):' | paste - - "
run $F "./deploy.sh"
run $F "helm list -n $NS"
run $F "helm status webapp -n $NS"
run $F "helm get values webapp -n $NS --all | sed -n '/loadGenerator/,/requestInterval/p'"
run $F "curl -s http://127.0.0.1:31417/api/message; echo"
# E. change a value and upgrade
run $F "kubectl -n $NS get configmap load-generator-config -o jsonpath='{.data.REQUEST_INTERVAL}'; echo"
sed -i -E 's/^(    requestInterval:) 1\b/\1 5/' helm/webapp/values.yaml
run $F "grep -n 'requestInterval' helm/webapp/values.yaml"
run $F "./deploy.sh"
run $F "helm history webapp -n $NS"
run $F "kubectl -n $NS get configmap load-generator-config -o jsonpath='{.data.REQUEST_INTERVAL}'; echo"
sleep 8
run $F "kubectl -n $NS logs deploy/python-load-generator | grep 'load-generator start'"
# F. uninstall
run $F "helm uninstall webapp -n $NS"
sleep 5
run $F "helm list -n $NS; kubectl get all,cm,hpa -n $NS"
run $F "kubectl get namespace $NS"
# deployable again with the same script
sed -i -E 's/^(    requestInterval:) 5\b/\1 1/' helm/webapp/values.yaml
run $F "./deploy.sh"
run $F "kubectl get all,hpa -n $NS"
