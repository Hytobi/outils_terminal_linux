# sshctx : menu de connexion SSH

`sshctx` affiche la liste des VM configurées par [`init_ssh_key`](../init_ssh_key/README.md). Choisissez une VM avec les flèches et appuyez sur Entrée pour vous y connecter.

```
Connexion SSH default (↑/↓, Entrée, q pour quitter) :
 > gitlab
   runner
   Quitter
```

## Installation

Prérequis : avoir lancé `init_ssh_key/run.sh`, qui crée `~/.ssh/auth_vm/config/`.

Ajoutez un alias à `~/.bashrc`, en adaptant le chemin vers votre copie du dépôt :

```sh
echo "alias sshctx='$PWD/sshctx.sh'" >> ~/.bashrc   # à lancer depuis le dossier sshctx
chmod +x sshctx.sh
source ~/.bashrc
```

## Utilisation

```sh
sshctx                # VM de ~/.ssh/auth_vm/config/default
sshctx prod           # VM de prod (VMn_PROD=1 dans le .env d'init_ssh_key)
sshctx --list         # liste des VM sans menu (fonctionne aussi avec prod)
sshctx -h             # aide
```

Dans le menu :

| Touche            | Action                                   |
|-------------------|------------------------------------------|
| ↑ / ↓ (ou k / j)  | se déplacer                              |
| Entrée            | se connecter (`ssh <nom>`)               |
| Entrée sur « Quitter », `q` ou Échap | sortir sans se connecter |

## Configuration

- `sshctx <ctx>` lit le fichier `~/.ssh/auth_vm/config/<ctx>` : `default` sans argument, `prod` avec `prod`.
- Si les alias sont dans un autre dossier, définissez `SSHCTX_DIR=/chemin/vers/config`, par exemple directement dans l'alias.
- Sous Windows, si `$HOME` dans Git Bash n'est pas `C:\Users\<vous>`, vérifiez le chemin avec `echo ~/.ssh/auth_vm`.
