#!/usr/bin/env bash
# Menu des hôtes SSH créés par init_ssh_key : ↑/↓ (ou k/j) pour choisir, Entrée pour se connecter, q/Échap pour quitter.
# Usage : ./sshctx.sh                   (VM du groupe par défaut : « defaut », ou celui défini par -d)
#         ./sshctx.sh <groupe>          (VM du groupe, VMn_GROUP=<groupe> dans le .env d'init_ssh_key)
#         ./sshctx.sh -d <groupe>       (définit le groupe par défaut)
#         ./sshctx.sh -g                (choix du groupe dans un menu, groupe par défaut en vert, puis de la VM)
#         ./sshctx.sh -rg               (tous les groupes et leurs VM, sans menu)
#         ./sshctx.sh [groupe] --list   (liste des hôtes du groupe, sans menu)
#         ./sshctx.sh -h, --help        (cette aide)
set -euo pipefail

# Aide = commentaire d'en-tête du script
usage() { sed -n '2,/^set -euo/{/^# *==*$/d;s/^# \{0,1\}//p}' "$0"; }

CTX=""; MODE=menu
while [[ $# -gt 0 ]]; do
  case "$1" in
    --list) MODE=list ;;
    -g) MODE=groups ;;
    -rg) MODE=tree ;;
    -d) [[ $# -ge 2 && "$2" != -* ]] || { echo "Erreur : -d attend un groupe (sshctx -d <groupe>)" >&2; exit 1; }
        MODE=setdefault; CTX="${2,,}"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Erreur : argument invalide $1 (voir -h)" >&2; exit 1 ;;
    *) CTX="${1,,}" ;;  # groupes en minuscules, comme init_ssh_key
  esac
  shift
done
[[ -z "$CTX" || "$CTX" =~ ^[a-z0-9_-]+$ ]] || { echo "Erreur : groupe invalide $CTX" >&2; exit 1; }
DIR="${SSHCTX_DIR:-${HOME%/}/.ssh/auth_vm/config}"
DIR="${DIR%/}"
# Groupe par défaut gardé hors de config/, qui est régénéré par init_ssh_key/run.sh
DEFAULT_FILE="${DIR%/*}/sshctx_defaut"
DEFAULT_GROUP=defaut
if [[ -s "$DEFAULT_FILE" ]]; then DEFAULT_GROUP="$(<"$DEFAULT_FILE")"; fi
[[ -n "$CTX" ]] || CTX="$DEFAULT_GROUP"
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then G=$'\e[32m' B=$'\e[1m' D=$'\e[2m' N=$'\e[0m'; else G="" B="" D="" N=""; fi

# Premier alias de chaque « Host x y » (les suivants désignent la même VM), sans les motifs (*, ?)
hosts_of() { awk 'tolower($1)=="host" { for (i = 2; i <= NF; i++) if ($i !~ /[*?]/) { print $i; break } }' "$1"; }

GROUPS_LIST=()
for f in "$DIR"/*; do [[ -f "$f" ]] && GROUPS_LIST+=("${f##*/}"); done
if [[ $MODE == groups || $MODE == tree ]] && [[ ${#GROUPS_LIST[@]} -eq 0 ]]; then
  echo "Erreur : aucun groupe dans $DIR (lancer init_ssh_key/run.sh)" >&2; exit 1
fi

if [[ $MODE == setdefault ]]; then
  [[ -f "$DIR/$CTX" ]] || { echo "Erreur : groupe ${CTX} absent ; groupes : ${GROUPS_LIST[*]:-aucun}" >&2; exit 1; }
  echo "$CTX" > "$DEFAULT_FILE"
  echo "Groupe par défaut : ${G}${CTX}${N}"; exit 0
fi

if [[ $MODE == tree ]]; then
  for g in "${GROUPS_LIST[@]}"; do
    mapfile -t H < <(hosts_of "$DIR/$g")
    if [[ $g == "$DEFAULT_GROUP" ]]; then c="$G"; else c=""; fi
    echo "${B}${c}${g}${N} ${D}(${#H[@]})${N}"
    for i in "${!H[@]}"; do
      if [[ $i -eq $(( ${#H[@]} - 1 )) ]]; then echo "  └─ ${H[$i]}"; else echo "  ├─ ${H[$i]}"; fi
    done
  done
  exit 0
fi

# Menu fléché : titre $1, choix $2…, plus « Quitter ». Index choisi dans CHOICE ; code 1 si on quitte.
# Le choix égal à $GREEN est affiché en vert.
GREEN=""
draw() {
  local i c
  for i in "${!items[@]}"; do
    if [[ -n "$GREEN" && "${items[$i]}" == "$GREEN" ]]; then c="$G"; else c=""; fi
    if [[ $i -eq $sel ]]; then printf '\e[7m%s > %s \e[0m\e[K\n' "$c" "${items[$i]}"; else printf '   %s%s%s\e[K\n' "$c" "${items[$i]}" "$N"; fi
  done
}
choose() {
  local items=("${@:2}" "Quitter") sel=0 key rest
  echo "$1 (↑/↓, Entrée, q pour quitter) :"
  draw
  while true; do
    IFS= read -rsn1 key
    if [[ "$key" == $'\e' ]]; then
      IFS= read -rsn2 -t 0.1 rest || rest=""
      case "$rest" in '[A') key=up ;; '[B') key=down ;; '') key=q ;; *) continue ;; esac
    fi
    case "$key" in
      up|k)   sel=$(( (sel - 1 + ${#items[@]}) % ${#items[@]} )) ;;
      down|j) sel=$(( (sel + 1) % ${#items[@]} )) ;;
      q)      return 1 ;;
      "")     break ;;  # Entrée
      *)      continue ;;
    esac
    printf '\e[%dA' "${#items[@]}"; draw
  done
  [[ $sel -lt $(( ${#items[@]} - 1 )) ]] || return 1
  CHOICE=$sel
}

if [[ $MODE != list ]]; then tput civis; trap 'tput cnorm' EXIT; fi

if [[ $MODE == groups ]]; then
  GREEN="$DEFAULT_GROUP"
  choose "Groupe SSH" "${GROUPS_LIST[@]}" || exit 0
  CTX="${GROUPS_LIST[$CHOICE]}"; MODE=menu; GREEN=""; echo
fi

CONFIG="$DIR/$CTX"
[[ -f "$CONFIG" ]] || { echo "Erreur : groupe ${CTX} absent ($CONFIG) ; groupes : ${GROUPS_LIST[*]:-aucun}" >&2; exit 1; }
mapfile -t HOSTS < <(hosts_of "$CONFIG")
[[ ${#HOSTS[@]} -gt 0 ]] || { echo "Erreur : aucun Host dans $CONFIG" >&2; exit 1; }

if [[ $MODE == list ]]; then printf '%s\n' "${HOSTS[@]}"; exit 0; fi

choose "Connexion SSH ${CTX}" "${HOSTS[@]}" || exit 0
tput cnorm
exec ssh "${HOSTS[$CHOICE]}"
