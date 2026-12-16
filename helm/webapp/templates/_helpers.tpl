{{- define "webapp.labels" -}}
app.kubernetes.io/part-of: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end -}}

{{- define "webapp.backendUrl" -}}
{{- default (printf "http://%s:%v" .Values.python.service.name .Values.python.service.port) .Values.loadGenerator.config.backendUrl -}}
{{- end -}}

{{- define "webapp.pythonImage" -}}
{{ .Values.python.image.repository }}:{{ .Values.python.image.tag }}
{{- end -}}
