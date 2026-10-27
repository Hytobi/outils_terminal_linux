#!/usr/bin/env bash
# Menu des hôtes SSH créés par init_ssh_key : ↑/↓ (ou k/j) pour choisir, Entrée pour se connecter, q/Échap pour quitter.
# Usage : ./sshctx.sh                (VM de auth_vm/config/default)
#         ./sshctx.sh prod           (VM de auth_vm/config/prod, celles avec VMn_PROD=1)
#         ./sshctx.sh [prod] --list  (liste des hôtes, sans menu)
#         ./sshctx.sh -h             (cette aide)
set -euo pipefail

# Aide = commentaire d'en-tête du script
usage() { sed -n '2,/^set -euo/{/^# *==*$/d;s/^# \{0,1\}//p}' "$0"; }

CTX=default; LIST=0
for a in "$@"; do
  case "$a" in
    --list) LIST=1 ;;
    -h|--help) usage; exit 0 ;;
    -*|*/*) echo "Erreur : argument invalide $a" >&2; exit 1 ;;
    *) CTX="$a" ;;
  esac
done
CONFIG="${SSHCTX_DIR:-${HOME%/}/.ssh/auth_vm/config}/${CTX}"
[[ -f "$CONFIG" ]] || { echo "Erreur : $CONFIG absent (lancer init_ssh_key/run.sh)" >&2; exit 1; }

# Alias « Host x y » de la config, sans les motifs (*, ?)
mapfile -t HOSTS < <(awk 'tolower($1)=="host" { for (i = 2; i <= NF; i++) if ($i !~ /[*?]/) print $i }' "$CONFIG")
[[ ${#HOSTS[@]} -gt 0 ]] || { echo "Erreur : aucun Host dans $CONFIG" >&2; exit 1; }

if [[ $LIST -eq 1 ]]; then printf '%s\n' "${HOSTS[@]}"; exit 0; fi

ITEMS=("${HOSTS[@]}" "Quitter")
sel=0
tput civis; trap 'tput cnorm' EXIT

draw() {
  local i
  for i in "${!ITEMS[@]}"; do
    if [[ $i -eq $sel ]]; then printf '\e[7m > %s \e[0m\e[K\n' "${ITEMS[$i]}"; else printf '   %s\e[K\n' "${ITEMS[$i]}"; fi
  done
}

echo "Connexion SSH ${CTX} (↑/↓, Entrée, q pour quitter) :"
draw
while true; do
  IFS= read -rsn1 key
  if [[ "$key" == $'\e' ]]; then
    IFS= read -rsn2 -t 0.1 rest || rest=""
    case "$rest" in '[A') key=up ;; '[B') key=down ;; '') key=q ;; *) continue ;; esac
  fi
  case "$key" in
    up|k)   sel=$(( (sel - 1 + ${#ITEMS[@]}) % ${#ITEMS[@]} )) ;;
    down|j) sel=$(( (sel + 1) % ${#ITEMS[@]} )) ;;
    q)      exit 0 ;;
    "")     break ;;  # Entrée
    *)      continue ;;
  esac
  printf '\e[%dA' "${#ITEMS[@]}"; draw
done

[[ $sel -eq $(( ${#ITEMS[@]} - 1 )) ]] && exit 0
tput cnorm
exec ssh "${ITEMS[$sel]}"
