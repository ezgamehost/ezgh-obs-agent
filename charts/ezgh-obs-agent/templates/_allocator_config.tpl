{{- define "agent.allocatorConfig" -}}
# Credentials never leave the pod: no Service and no listener on the pod IP.
listen_addr: "127.0.0.1:8080"
allow_insecure_auth_secrets: true
collector_namespace: {{ .Release.Namespace | quote }}
collector_selector:
  matchLabels:
    {{- include "agent.clusterStateSelectorLabels" . | nindent 4 }}
allocation_strategy: consistent-hashing
filter_strategy: relabel-config
prometheus_cr:
  enabled: true
  scrape_interval: {{ .Values.prometheus.collectionInterval | quote }}
  # Monitor resources must not read the Collector's ingest key or service-account token.
  deny_fs_access_through_sms: true
  {{- if .Values.prometheus.secretNamespaces }}
  secret_namespaces: {{ .Values.prometheus.secretNamespaces | toJson }}
  {{- else }}
  secret_namespaces: [""]
  {{- end }}
  {{- range $key, $value := dict "service_monitor" .Values.prometheus.serviceMonitorSelector "pod_monitor" .Values.prometheus.podMonitorSelector "probe" .Values.prometheus.probeSelector "scrape_config" .Values.prometheus.scrapeConfigSelector }}
  {{ $key }}_selector: {{ $value | toJson }}
  {{ $key }}_namespace_selector: {{ $.Values.prometheus.namespaceSelector | toJson }}
  {{- end }}
{{- end -}}
