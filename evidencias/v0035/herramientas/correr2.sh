# Uso: bash correr2.sh <worktree> <salida>
WT=$1; SALIDA=$2; S=/tmp/claude-1000/s/656369131107/scratchpad/auditoria
source /home/abejandro/Documents/1/wt/.medicion/comun.sh
cd "$WT/Backend/narinocultura_backend" && "$VENV/bin/python" manage.py shell < $S/am_demo.py
node $S/web_roles.cjs "$SALIDA/rutas" && node $S/web_funcional.cjs "$SALIDA/funcional"
