# init_ssh_key : connexion SSH par clé à une liste de VM

`run.sh` lit la liste des VM dans `.env`. Pour chaque VM, il :

1. crée une clé SSH ed25519 dédiée ;
2. dépose la clé publique sur la VM avec le mot de passe (une seule fois) ;
3. vérifie que la connexion par clé fonctionne ;
4. écrit un alias SSH, pour se connecter ensuite avec `ssh <nom>` sans mot de passe.

Les alias sont ensuite proposés par [`sshctx`](../sshctx/README.md).

## Installation

Prérequis : Git Bash (Windows) ou un shell Linux, avec `bash` et `ssh`. `sshpass` n'est pas nécessaire.

```sh
cd outils_terminal_linux/init_ssh_key
cp .env.example .env      # puis remplir .env (jamais versionné)
chmod +x run.sh
```

## Le fichier `.env`

Une VM par numéro, sans trou dans la numérotation (`VM1_`, `VM2_`, `VM3_`…) :

```sh
VM1_NAME=gitlab           # nom de l'alias : ssh gitlab
VM1_IP=192.168.1.10
VM1_USER=admin
VM1_PASSWORD=changeme     # sert seulement au premier dépôt de la clé
VM1_PORT=22               # facultatif, 22 par défaut
VM1_GROUP=COQUELLE        # facultatif : groupe de la VM, proposée par « sshctx coquelle »
```

- Le groupe est mis en minuscules (`PROD` = `prod`) : lettres, chiffres, `_` et `-`, sauf `config`. Sans `VMn_GROUP`, la VM va dans `defaut`, ou dans `prod` si `VMn_PROD=1` (ancienne forme).
- Les valeurs sont lues telles quelles. Les guillemets sont facultatifs, et `*`, `#`, `$` et les espaces sont acceptés dans le mot de passe.
- Pas de commentaire en fin de ligne : il ferait partie de la valeur. Dans l'exemple ci-dessus, ils sont là seulement pour l'explication. Mettez vos commentaires sur une ligne à part.

## Utilisation

```sh
./run.sh                  # toutes les VM ; celles déjà configurées sont passées
./run.sh gitlab runner    # seulement les VM nommées
./run.sh --force gitlab   # nouvelle clé même si la VM est déjà configurée
./run.sh -h               # aide
```

La sortie affiche un bloc par VM :
- `OK` en vert : la clé est déposée et la connexion par clé fonctionne ;
- `KO` en rouge : la VM est en échec, et le script finit avec le code de sortie 1 ;
- `--` en jaune : la VM est déjà configurée et a été passée.

`NO_COLOR=1 ./run.sh` désactive les couleurs.

Ensuite :

```sh
ssh gitlab                # ou le menu : sshctx / sshctx <groupe> / sshctx -g
```

## Ce que le script crée

```
~/.ssh/config                  <- « Include ~/.ssh/auth_vm/config/* » ajouté en tête
~/.ssh/auth_vm/
├── <groupe>/
│   └── <nom>_ed25519(.pub)    <- une clé par VM (anciennes clés en .old après --force)
└── config/
    └── <groupe>               <- alias des VM du groupe (defaut, prod, coquelle…)
```

- **Une VM est considérée comme configurée** quand sa clé `~/.ssh/auth_vm/<groupe>/<nom>_ed25519` existe. Si la clé est rangée dans un autre groupe (VM changée de groupe) ou à la racine de `auth_vm/` (ancienne version), elle est déplacée dans le bon groupe à chaque lancement, même pour les VM non nommées en argument. Si le dépôt échoue, la nouvelle clé est retirée. Avec `--force`, l'ancienne clé est remise en place.
- **Le dossier `config/` est régénéré à chaque lancement** (un groupe sans VM disparaît), donc il ne faut pas le modifier à la main. Pour placer les clés ailleurs, utilisez la variable `KEY_DIR=...`.
- **Après un `--force` réussi**, l'ancienne clé publique reste dans `~/.ssh/authorized_keys` sur la VM, et l'ancienne clé y donne donc toujours accès. Pour la révoquer, retirez sa ligne à la main.
- **Toutes les VM sont incluses dans `~/.ssh/config`**, quel que soit leur groupe : `ssh <nom>` fonctionne donc aussi directement. Les groupes ne concernent que le menu de `sshctx`.
