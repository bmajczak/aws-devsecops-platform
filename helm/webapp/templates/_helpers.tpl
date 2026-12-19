{{- define "webapp.imageAndDatabase" -}}
image: {{ printf "%s:%s" .Values.image.repository (required "Set image.tag to a published build number" .Values.image.tag) | quote }}
env:
  - name: ConnectionStrings__DefaultConnection
    valueFrom:
      secretKeyRef:
        name: db-secret
        key: connectionString
{{- end -}}
