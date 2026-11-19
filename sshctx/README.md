# sshctx : menu de connexion SSH

`sshctx` affiche la liste des VM configurées par [`init_ssh_key`](../init_ssh_key/README.md). Choisissez une VM avec les flèches et appuyez sur Entrée pour vous y connecter.

```
Connexion SSH defaut (↑/↓, Entrée, q pour quitter) :
 > gitlab
   runner
   Quitter
```

`sshctx -rg` :

```
defaut (2)
  ├─ gitlab
  └─ runner
prod (1)
  └─ db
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
sshctx                # VM du groupe par défaut (defaut, ou celui défini par -d)
sshctx coquelle       # VM du groupe coquelle (VMn_GROUP=COQUELLE dans le .env d'init_ssh_key)
sshctx -d prod        # prod devient le groupe par défaut
sshctx -g             # menu des groupes (groupe par défaut en vert), puis menu des VM du groupe choisi
sshctx -rg            # tous les groupes et leurs VM, sans menu (groupe par défaut en vert)
sshctx --list         # VM du groupe sans menu (sshctx prod --list)
sshctx -h, --help     # aide
```

Dans le menu :

| Touche            | Action                                   |
|-------------------|------------------------------------------|
| ↑ / ↓ (ou k / j)  | se déplacer                              |
| Entrée            | se connecter (`ssh <nom>`)               |
| Entrée sur « Quitter », `q` ou Échap | sortir sans se connecter |

## Configuration

- `sshctx <groupe>` lit le fichier `~/.ssh/auth_vm/config/<groupe>` (le groupe par défaut sans argument). Le nom est mis en minuscules : `sshctx PROD` = `sshctx prod`.
- Le groupe par défaut est enregistré par `sshctx -d` dans `~/.ssh/auth_vm/sshctx_defaut` (`defaut` si ce fichier n'existe pas).
- Si les alias sont dans un autre dossier, définissez `SSHCTX_DIR=/chemin/vers/config`, par exemple directement dans l'alias.
- Sous Windows, si `$HOME` dans Git Bash n'est pas `C:\Users\<vous>`, vérifiez le chemin avec `echo ~/.ssh/auth_vm`.
