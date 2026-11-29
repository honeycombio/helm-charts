{{/*
Expand the name of the chart.
*/}}
{{- define "refinery.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "refinery.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "refinery.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Refinery image
*/}}
{{- define "refinery.image" -}}
{{- $tag := .Values.image.tag | default .Chart.AppVersion }}
{{- $digest := "" }}
{{- if .Values.image.digest }}
{{- $digest = printf "@%s" .Values.image.digest }}
{{- end }}
{{- printf "%s:%v%s" .Values.image.repository $tag $digest }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "refinery.labels" -}}
helm.sh/chart: {{ include "refinery.chart" . }}
{{ include "refinery.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.commonLabels}}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "refinery.selectorLabels" -}}
app.kubernetes.io/name: {{ include "refinery.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create a default fully qualified app name for the redis component.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "refinery.redis.fullname" -}}
{{ include "refinery.fullname" . }}-redis
{{- end }}

{{/*
Redis image
*/}}
{{- define "refinery.redis.image" -}}
{{- $digest := "" }}
{{- if .Values.redis.image.digest }}
{{- $digest = printf "@%s" .Values.redis.image.digest }}
{{- end }}
{{- printf "%s:%v%s" .Values.redis.image.repository .Values.redis.image.tag $digest }}
{{- end }}

{{/*
Common labels for redis
*/}}
{{- define "refinery.redis.labels" -}}
helm.sh/chart: {{ include "refinery.chart" . }}
{{ include "refinery.redis.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.redis.commonLabels}}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Selector labels for redis
*/}}
{{- define "refinery.redis.selectorLabels" -}}
app.kubernetes.io/name: {{ include "refinery.name" . }}-redis
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Deploy marker image
*/}}
{{- define "refinery.deploy-marker.image" -}}
{{- $digest := "" }}
{{- if .Values.deployMarker.image.digest }}
{{- $digest = printf "@%s" .Values.deployMarker.image.digest }}
{{- end }}
{{- printf "%s:%v%s" .Values.deployMarker.image.repository .Values.deployMarker.image.tag $digest }}
{{- end }}

{{/*
Pod security context for the Redis deployment. Uses redis.podSecurityContext
when it is set, including an explicit empty map, and falls back to the
top-level podSecurityContext otherwise so existing installs render unchanged.
*/}}
{{- define "refinery.redis.podSecurityContext" -}}
{{- if kindIs "invalid" .Values.redis.podSecurityContext -}}
{{- toYaml .Values.podSecurityContext -}}
{{- else -}}
{{- toYaml .Values.redis.podSecurityContext -}}
{{- end -}}
{{- end }}

{{/*
Image pull secrets for the Redis deployment. Uses redis.imagePullSecrets when
it is set, including an explicit empty list, and falls back to the top-level
imagePullSecrets otherwise.
*/}}
{{- define "refinery.redis.imagePullSecrets" -}}
{{- if kindIs "invalid" .Values.redis.imagePullSecrets -}}
{{- toYaml .Values.imagePullSecrets -}}
{{- else -}}
{{- toYaml .Values.redis.imagePullSecrets -}}
{{- end -}}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "refinery.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "refinery.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Build config file for Refinery
*/}}
{{- define "refinery.config" -}}
{{- $config := deepCopy .Values.config }}
{{- if .Values.debug.enabled }}
{{-   $debugging := get $config "Debugging" }}
{{-   if not $debugging }}
{{-     $_ := set $config "Debugging" (dict "DebugServiceAddr" (include "refinery.DebugServiceAddr" .)) }}
{{-   else }}
{{-     $debugServiceAddr := get $debugging "DebugServiceAddr" }}
{{-     if not $debugServiceAddr }}
{{-       $_ := set $debugging "DebugServiceAddr" (include "refinery.DebugServiceAddr" .) }}
{{-     end }}
{{-   end }}
{{- end }}
{{- if or (eq (include "refinery.region" .) "production-eu") (eq (include "refinery.region" .) "eu1") }}
{{- $config = mustMergeOverwrite (include "refinery.productionEUConfig" .Values | fromYaml) $config }}
{{- end }}
{{- if eq (include "refinery.region" .) "custom" }}
{{- $customEndpoint := (default .Values.customEndpoint (.Values.global).customEndpoint) | trimSuffix "/" }}
{{- $config = mustMergeOverwrite (include "refinery.customConfig" $customEndpoint | fromYaml) $config }}
{{- end }}
{{- tpl (toYaml $config) . }}
{{- end }}

{{- define "refinery.DebugServiceAddr" -}}
{{- printf "localhost:%v" .Values.debug.port }}
{{- end}}

{{- define "refinery.region" -}}
{{- default "us1" (default (.Values.global).region .Values.region) }}
{{- end }}

{{- define "refinery.productionEUConfig" -}}
Network:
  HoneycombAPI: https://api.eu1.honeycomb.io
HoneycombLogger:
  APIHost: https://api.eu1.honeycomb.io
OTelMetrics:
  APIHost: https://api.eu1.honeycomb.io
OTelTracing:
  APIHost: https://api.eu1.honeycomb.io
{{- end }}

{{- define "refinery.customConfig" -}}
Network:
  HoneycombAPI: {{ . }}
HoneycombLogger:
  APIHost: {{ . }}
OTelMetrics:
  APIHost: {{ . }}
OTelTracing:
  APIHost: {{ . }}
{{- end }}

{{/*
Build rules file for Refinery
*/}}
{{- define "refinery.rules" -}}
{{- $rules := deepCopy .Values.rules }}
{{- $default := get $rules.Samplers "__default__" }}
{{- if not $default }}
{{-   $_ := set $rules.Samplers "__default__" (include "refinery.defaultRules" . | fromYaml) }}
{{- end }} 
{{- tpl (toYaml $rules) . }}
{{- end }}

{{- define "refinery.defaultRules" -}}
DeterministicSampler:
  SampleRate: 1
{{- end}}
