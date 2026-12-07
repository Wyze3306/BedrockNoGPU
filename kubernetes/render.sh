#!/usr/bin/env bash
set -euo pipefail

directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd -- "$directory/.."

cat <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: bedrock-no-gpu
  labels:
    app.kubernetes.io/name: bedrock-no-gpu
data:
YAML

for script in install.sh bedrock bedrock-gdk bedrock-session extract-education.py kubernetes/start; do
    printf '  %s: |\n' "${script##*/}"
    sed 's/^/    /' "$script"
done

printf '%s\n' '---'
cat "$directory/workload.yaml"
