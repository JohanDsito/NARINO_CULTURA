#!/usr/bin/env bash
# Uso: herramientas/fusionar_si_verde.sh <numero_pr> [ruta_del_repo]
# Espera a que terminen los checks del PR y lo fusiona (--merge) SOLO si todos pasaron. Lánzalo en segundo plano.
# Requiere gh con sesión iniciada. Solo para PR hacia develop; nunca para main.
set -u
PR="$1"
REPO_DIR="${2:-.}"
cd "$REPO_DIR" || exit 2
base=$(gh pr view "$PR" --json baseRefName --jq .baseRefName 2>/dev/null)
if [ "$base" != "develop" ]; then echo "RESULTADO: el PR $PR va a '$base', no a develop; no se fusiona"; exit 5; fi
sleep 30
for i in $(seq 1 90); do
  out=$(gh pr checks "$PR" --json name,bucket 2>/dev/null) || { sleep 20; continue; }
  total=$(echo "$out" | grep -o '"bucket"' | wc -l)
  pend=$(echo "$out" | grep -o '"bucket":"pending"' | wc -l)
  bad=$(echo "$out" | grep -oE '"bucket":"(fail|cancel)"' | wc -l)
  if [ "$total" -gt 0 ] && [ "$pend" -eq 0 ]; then
    echo "$out"
    if [ "$bad" -ne 0 ]; then echo "RESULTADO: CI FALLÓ en el PR $PR; no se fusiona"; exit 1; fi
    for j in 1 2 3 4; do   # la red a GitHub a veces corta el TLS: se reintenta
      gh pr merge "$PR" --merge && { git fetch -q origin; echo "RESULTADO: FUSIONADO $PR -> $(git log --oneline -1 origin/develop)"; exit 0; }
      sleep 15
    done
    echo "RESULTADO: CI verde pero no se pudo fusionar el PR $PR"; exit 3
  fi
  sleep 30
done
echo "RESULTADO: se agotó la espera del PR $PR"; exit 4
