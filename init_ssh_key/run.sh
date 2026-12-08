#!/usr/bin/env bash
# =============================================================================
# Pour chaque VM du .env : crée une clé SSH ed25519 dédiée, dépose la clé publique sur la VM avec le
# mot de passe (une seule fois), vérifie la connexion par clé, puis écrit un alias dans la config SSH.
# Ensuite : « ssh <VMn_NAME> », sans mot de passe.
#
# Groupe de la VM : VMn_GROUP (en minuscules), sinon « prod » si VMn_PROD=1, sinon « defaut ».
# Clés dans ~/.ssh/auth_vm/<groupe>/ (KEY_DIR pour changer), alias dans ~/.ssh/auth_vm/config/<groupe>
# (proposés par « sshctx <groupe> »), tous inclus par ~/.ssh/config. Une clé rangée ailleurs est déplacée.
# Relançable : une VM dont la clé existe déjà est passée ; --force la refait (ancienne clé gardée en .old).
# SUDO_PHRASE (.env) : phrase de passe des clés, ajoutée aussi aux clés existantes qui n'en ont pas.
# VMn_DNS (.env) : second nom de l'alias (« ssh <dns> »), la connexion se fait toujours sur VMn_IP.
# Agent Git Bash (phrase tapée une fois par démarrage) : cat install/bashrc >> ~/.bashrc. Détails : README.md
#
# Usage : ./run.sh                (toutes les VM)
#         ./run.sh gitlab         (seulement celles nommées)
#         ./run.sh --force gitlab (nouvelle clé même si elle existe)
#         ./run.sh --sudo gitlab  (en plus : sudo sans mot de passe, via /etc/sudoers.d/auth_vm-<user>)
#         ./run.sh -h             (cette aide)
# =============================================================================
set -euo pipefail

# Aide = commentaire d'en-tête du script
usage() { sed -n '2,/^set -euo/{/^# *==*$/d;s/^# \{0,1\}//p}' "$0"; }

# Couleurs seulement dans un terminal (pas dans un fichier ou un pipe), désactivables par NO_COLOR=1
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then G=$'\e[32m' R=$'\e[31m' Y=$'\e[33m' B=$'\e[1m' N=$'\e[0m'; else G="" R="" Y="" B="" N=""; fi

FORCE=0; SUDO=0; NAMES=()
for a in "$@"; do
  case "$a" in
    --force) FORCE=1 ;;
    --sudo) SUDO=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "${R}Erreur : option inconnue $a (--force, --sudo, -h)${N}" >&2; exit 1 ;;
    *) NAMES+=("$a") ;;
  esac
done

HERE="$(cd "$(dirname "$0")" && pwd)"
[[ -f "${HERE}/.env" ]] || { echo "${R}Erreur : ${HERE}/.env absent (copier .env.example)${N}" >&2; exit 1; }
# Lecture littérale CLE=valeur (pas de source) : *, #, $, espaces et guillemets du mot de passe gardés tels quels
while IFS= read -r line || [[ -n "$line" ]]; do
  line="${line%$'\r'}"
  [[ "$line" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] || continue
  k="${BASH_REMATCH[1]}"; v="${BASH_REMATCH[2]}"
  # Une paire de guillemets englobante est retirée (VM1_PASSWORD="a b" ou 'a b')
  if [[ "$v" =~ ^\"(.*)\"$ || "$v" =~ ^\'(.*)\'$ ]]; then v="${BASH_REMATCH[1]}"; fi
  printf -v "$k" '%s' "$v"
done < "${HERE}/.env"

KEY_DIR="${KEY_DIR:-${HOME%/}/.ssh/auth_vm}"
SSH_CONFIG="${HOME%/}/.ssh/config"
mkdir -p "$KEY_DIR"
chmod 700 "${HOME%/}/.ssh" "$KEY_DIR"

# Mot de passe fourni à ssh par SSH_ASKPASS (variable d'environnement) : ni sshpass, ni fichier, ni saisie
ASKPASS="$(mktemp)"
trap 'rm -f "$ASKPASS"' EXIT
# $AUTH_VM_PASSWORD est lu par le script askpass, pas ici
# shellcheck disable=SC2016
printf '#!/bin/sh\nprintf "%%s\\n" "$AUTH_VM_PASSWORD"\n' > "$ASKPASS"
chmod 700 "$ASKPASS"

# --sudo : script lancé sur la VM, mot de passe sur l'entrée standard (lu par sudo -S).
# Fichier vérifié par visudo avant d'être posé (un sudoers invalide bloquerait sudo) ; pas de « . » dans le nom (ignoré par sudo).
IFS= read -r -d '' SUDO_REMOTE <<'EOF' || true
u=$(id -un); t=$(mktemp)
printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$u" > "$t"
sudo -S -p '' sh -c 'visudo -cqf "$1" >/dev/null && install -m 440 -o root -g root "$1" "/etc/sudoers.d/auth_vm-$2"' sh "$t" "$(printf %s "$u" | tr . _)"
r=$?; rm -f "$t"; exit $r
EOF

CONFIG_DIR="${KEY_DIR}/config"
# Config régénérée dans un dossier temporaire, puis mise à la place de config/ à la fin
NEW_CONFIG="$(mktemp -d "${KEY_DIR}/.config.XXXXXX")"
trap 'rm -f "$ASKPASS"; rm -rf "$NEW_CONFIG"' EXIT

# Échec du dépôt : clé neuve retirée et ancienne remise (avec --force), « clé présente » = VM configurée
drop_new_key() {
  rm -f "$1" "$1.pub"
  if [[ -f "$1.old" ]]; then mv -f "$1.old" "$1"; mv -f "$1.pub.old" "$1.pub" 2>/dev/null || true; fi
}

# Clé absente de son groupe mais présente ailleurs (autre groupe, ou racine de KEY_DIR) : déplacée avec ses .pub/.old
place_key() {
  local key="$1" name="$2" old f
  [[ -f "$key" ]] && return 0
  for old in "${KEY_DIR}/${name}_ed25519" "${KEY_DIR}"/*/"${name}_ed25519"; do
    [[ -f "$old" && "$old" != "$key" ]] || continue
    for f in "" .pub .old .pub.old; do if [[ -e "${old}${f}" ]]; then mv -f "${old}${f}" "${key}${f}"; fi; done
    echo "${Y}-- ${name} : clé déplacée de ${old} vers ${key}${N}"
    return 0
  done
}

# SUDO_PHRASE : phrase de passe ajoutée aux clés qui n'en ont pas, .old compris (encore acceptée par la VM)
protect_key() {
  local f
  [[ -n "${SUDO_PHRASE:-}" ]] || return 0
  for f in "$1" "$1.old"; do
    # -y -P "" ne réussit que sur une clé sans phrase de passe
    if [[ -f "$f" ]] && ssh-keygen -y -P "" -f "$f" >/dev/null 2>&1; then
      ssh-keygen -q -p -P "" -N "$SUDO_PHRASE" -f "$f" >/dev/null
      echo "${Y}-- ${f##*/} : phrase de passe ajoutée${N}"
    fi
  done
}

FAILED=()
i=1
while name_var="VM${i}_NAME"; [[ -n "${!name_var:-}" ]]; do
  name="${!name_var}"
  ip_var="VM${i}_IP"; user_var="VM${i}_USER"; pass_var="VM${i}_PASSWORD"; port_var="VM${i}_PORT"
  ip="${!ip_var:?VM${i}_IP manquant}"; user="${!user_var:?VM${i}_USER manquant}"
  port="${!port_var:-22}"; password="${!pass_var:-}"
  dns_var="VM${i}_DNS"; dns="${!dns_var:-}"
  group_var="VM${i}_GROUP"; prod_var="VM${i}_PROD"; prod_lc="VM${i}_prod"
  group="${!group_var:-}"
  if [[ -z "$group" ]]; then if [[ "${!prod_var:-${!prod_lc:-0}}" == 1 ]]; then group=prod; else group=defaut; fi; fi
  group="${group,,}"
  # Le groupe devient un nom de dossier et de fichier ; « config » est pris par le dossier des alias
  if [[ ! "$group" =~ ^[a-z0-9_-]+$ || "$group" == config ]]; then
    echo "${R}Erreur : VM${i}_GROUP=${group} invalide (lettres, chiffres, _ et -, pas « config »)${N}" >&2; exit 1
  fi
  mkdir -p "${KEY_DIR}/${group}"; chmod 700 "${KEY_DIR}/${group}"
  key="${KEY_DIR}/${group}/${name}_ed25519"
  place_key "$key" "$name"
  protect_key "$key"
  target="${NEW_CONFIG}/${group}"
  [[ -f "$target" ]] || echo "# Généré par init_ssh_key/run.sh (${HERE}) : ne pas modifier à la main" > "$target"
  n=$i; i=$((i + 1))

  # Alias écrit pour toutes les VM du .env, même celles non traitées cette fois.
  # VMn_DNS = second alias : « ssh <dns> » prend la même clé, et HostName reste l'IP (connue de known_hosts)
  cat >> "$target" <<EOF

Host ${name}${dns:+ ${dns}}
  HostName ${ip}
  Port ${port}
  User ${user}
  IdentityFile ${key}
  IdentitiesOnly yes
EOF

  if [[ ${#NAMES[@]} -gt 0 ]] && [[ " ${NAMES[*]} " != *" ${name} "* ]]; then continue; fi
  echo; echo "${B}==> ${name}${N} (${user}@${ip}:${port}, groupe ${group})"

  common=(-p "$port" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10)
  # Connexion par clé seule ; phrase de passe éventuelle fournie par askpass (BatchMode l'interdirait)
  ssh_key=(env AUTH_VM_PASSWORD="${SUDO_PHRASE:-}" SSH_ASKPASS="$ASKPASS" SSH_ASKPASS_REQUIRE=force
    ssh "${common[@]}" -i "$key" -o IdentitiesOnly=yes -o PreferredAuthentications=publickey "${user}@${ip}")

  if [[ -f "$key" && $FORCE -eq 0 ]]; then
    echo " ${Y}-- clé déjà en place, passée (--force pour refaire)${N}"
  else
    if [[ -z "$password" ]]; then
      echo " ${R}KO VM${n}_PASSWORD vide : impossible de déposer la clé${N}" >&2; FAILED+=("$name"); continue
    fi
    if [[ -f "$key" ]]; then mv -f "$key" "${key}.old"; mv -f "${key}.pub" "${key}.pub.old" 2>/dev/null || true; fi
    ssh-keygen -q -t ed25519 -N "${SUDO_PHRASE:-}" -C "auth_vm:${name}" -f "$key"

    # Dépôt idempotent de la clé publique (lue sur l'entrée standard)
    if ! AUTH_VM_PASSWORD="$password" SSH_ASKPASS="$ASKPASS" SSH_ASKPASS_REQUIRE=force \
        ssh "${common[@]}" -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive \
        "${user}@${ip}" \
        'umask 077; mkdir -p ~/.ssh; read -r k; grep -qxF "$k" ~/.ssh/authorized_keys 2>/dev/null || echo "$k" >> ~/.ssh/authorized_keys' \
        < "${key}.pub"; then
      echo " ${R}KO dépôt de la clé refusé (mot de passe, IP, ou SSH par mot de passe désactivé)${N}" >&2
      drop_new_key "$key"; FAILED+=("$name"); continue
    fi

    if "${ssh_key[@]}" true; then
      echo " ${G}OK connexion par clé${N}"
    else
      echo " ${R}KO clé déposée mais connexion par clé refusée (droits de ~/.ssh sur la VM ?)${N}" >&2
      drop_new_key "$key"; FAILED+=("$name"); continue
    fi
  fi

  [[ $SUDO -eq 1 ]] || continue
  if "${ssh_key[@]}" 'sudo -n true' 2>/dev/null; then
    echo " ${Y}-- sudo sans mot de passe déjà actif${N}"
  elif [[ -z "$password" ]]; then
    echo " ${R}KO VM${n}_PASSWORD vide : impossible d'activer sudo${N}" >&2; FAILED+=("$name")
  elif printf '%s\n' "$password" | "${ssh_key[@]}" "$SUDO_REMOTE"; then
    echo " ${G}OK sudo sans mot de passe${N}"
  else
    echo " ${R}KO sudo refusé (mot de passe, ou ${user} absent des sudoers de la VM)${N}" >&2; FAILED+=("$name")
  fi
done
[[ $i -gt 1 ]] || { echo "${R}Erreur : aucune VM dans .env (VM1_NAME…)${N}" >&2; exit 1; }

# config/ est entièrement généré (y compris l'ancien fichier unique « config ») : remplacé, groupes disparus retirés
rm -rf "$CONFIG_DIR"
mv "$NEW_CONFIG" "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"; chmod 600 "$CONFIG_DIR"/*
# Include en tête de ~/.ssh/config (ignoré par ssh s'il est placé après un bloc Host), ancien Include retiré
touch "$SSH_CONFIG"
if ! grep -qxF "Include ${CONFIG_DIR}/*" "$SSH_CONFIG"; then
  { echo "Include ${CONFIG_DIR}/*"; echo; grep -vxF "Include ${KEY_DIR}/config" "$SSH_CONFIG" || true; } > "${SSH_CONFIG}.new"
  mv "${SSH_CONFIG}.new" "$SSH_CONFIG"
  chmod 600 "$SSH_CONFIG"
fi

[[ ${#FAILED[@]} -eq 0 ]] || { echo; echo "${R}${B}Échec : ${FAILED[*]}${N}" >&2; exit 1; }
echo; echo "${G}${B}Terminé${N} : ssh <nom> (alias dans ${CONFIG_DIR}/), ou sshctx [groupe]"
