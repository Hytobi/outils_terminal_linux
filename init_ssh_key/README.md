# init_ssh_key : connexion SSH par clé à une liste de VM

`run.sh` lit la liste des VM dans `.env`. Pour chaque VM, il :

1. crée une clé SSH ed25519 dédiée, protégée par la phrase de passe `SUDO_PHRASE` si elle est définie ;
2. dépose la clé publique sur la VM avec le mot de passe (une seule fois) ;
3. vérifie que la connexion par clé fonctionne ;
4. écrit un alias SSH, pour se connecter ensuite avec `ssh <nom>` (ou `ssh <dns>`) sans mot de passe ;
5. avec `--sudo`, rend `sudo` utilisable sans mot de passe sur la VM.

Les alias sont ensuite proposés par [`sshctx`](../sshctx/README.md). Avec l'agent SSH de `install/bashrc`, la phrase de passe n'est tapée qu'une fois par démarrage du PC.

## Installation

Prérequis : Git Bash (Windows) ou un shell Linux, avec `bash` et `ssh`. `sshpass` n'est pas nécessaire.

```sh
cd outils_terminal_linux/init_ssh_key
cp .env.example .env               # puis remplir .env (jamais versionné)
chmod +x run.sh
cat install/bashrc >> ~/.bashrc    # agent SSH, voir « Agent SSH » (une seule fois)
```

## Le fichier `.env`

Une VM par numéro, sans trou dans la numérotation (`VM1_`, `VM2_`, `VM3_`…) :

```sh
SUDO_PHRASE=ma phrase de passe    # facultatif, une seule fois pour toutes les clés

VM1_NAME=gitlab                   # nom de l'alias : ssh gitlab
VM1_IP=192.168.1.10
VM1_USER=admin
VM1_PASSWORD=changeme             # dépôt de la clé, et activation de sudo avec --sudo
VM1_PORT=22                       # facultatif, 22 par défaut
VM1_DNS=gitlab.exemple.local      # facultatif : ssh gitlab.exemple.local marche aussi
VM1_GROUP=COQUELLE                # facultatif : groupe de la VM, proposée par « sshctx coquelle »
```

- **`SUDO_PHRASE`** : phrase de passe des clés. Les nouvelles clés sont créées avec. Les clés existantes qui n'en ont pas la reçoivent au prochain lancement, pour toutes les VM du `.env` (même non nommées en argument), `.old` compris. Changer `SUDO_PHRASE` ne modifie pas les clés qui ont déjà une phrase : utilisez `ssh-keygen -p -f <clé>`.
- **`VMn_DNS`** : second nom de l'alias (`Host <nom> <dns>`). La connexion se fait toujours sur `VMn_IP` : elle marche même si le DNS ne répond pas, sans nouvelle question sur l'empreinte du serveur. Si le DNS pointe vers une autre IP que `VMn_IP`, c'est l'IP qui l'emporte, sans avertissement.
- **`VMn_GROUP`** : mis en minuscules (`PROD` = `prod`) ; lettres, chiffres, `_` et `-`, sauf `config`. Sans `VMn_GROUP`, la VM va dans `defaut`, ou dans `prod` si `VMn_PROD=1` (ancienne forme).
- **`VMn_PASSWORD`** : doit aussi être le mot de passe `sudo` de l'utilisateur pour `--sudo`.
- Les valeurs sont lues telles quelles. Les guillemets sont facultatifs, et `*`, `#`, `$` et les espaces sont acceptés dans les mots de passe et la phrase.
- Pas de commentaire en fin de ligne : il ferait partie de la valeur. Dans l'exemple ci-dessus, ils sont là seulement pour l'explication. Mettez vos commentaires sur une ligne à part.
- Une VM retirée du `.env` perd son alias au lancement suivant (voir [Ce que le script crée](#ce-que-le-script-crée)). Pour tester sur une seule VM, nommez-la en argument plutôt que de vider le `.env`.

## Utilisation

```sh
./run.sh                  # toutes les VM ; celles déjà configurées sont passées
./run.sh gitlab runner    # seulement les VM nommées
./run.sh --force gitlab   # nouvelle clé même si la VM est déjà configurée
./run.sh --sudo           # en plus : sudo sans mot de passe (toutes les VM, ou celles nommées)
./run.sh -h               # aide
```

La sortie affiche un bloc par VM :
- `OK` en vert : étape réussie (clé déposée et connexion par clé, ou sudo sans mot de passe activé) ;
- `KO` en rouge : la VM est en échec, et le script finit avec le code de sortie 1 ;
- `--` en jaune : rien à faire (clé déjà en place, sudo déjà actif), ou action d'entretien (phrase de passe ajoutée à une clé, clé déplacée de groupe).

`NO_COLOR=1 ./run.sh` désactive les couleurs. Le script est relançable autant de fois que voulu : il ne refait que ce qui manque.

Ensuite :

```sh
ssh gitlab                # ou ssh gitlab.exemple.local, ou le menu : sshctx / sshctx <groupe> / sshctx -g
ssh gitlab sudo -n true   # sudo sans mot de passe (après --sudo)
```

### Mise en place complète (ordre conseillé)

1. Remplir `.env`, avec `SUDO_PHRASE`.
2. `./run.sh --sudo` : clés créées ou protégées par la phrase, alias écrits, sudo activé.
3. `cat install/bashrc >> ~/.bashrc` (une seule fois), puis ouvrir un nouveau terminal Git Bash : la phrase est demandée une fois.
4. Vérifier : `ssh-add -l` liste les clés `auth_vm:<nom>`, et `ssh <nom> sudo -n true` ne demande rien.

Ajout d'une VM plus tard : l'ajouter au `.env`, puis `./run.sh --sudo <nom>`. Ouvrir ensuite un nouveau terminal, ou lancer `ssh-add ~/.ssh/auth_vm/<groupe>/<nom>_ed25519`, pour charger sa clé dans l'agent.

## Agent SSH (Git Bash)

Une clé protégée par une phrase de passe la demande à chaque connexion. `install/bashrc`, ajouté à `~/.bashrc`, l'évite :

- un seul agent pour tous les terminaux Git Bash, joignable par `~/.ssh/agent.sock` ;
- à l'ouverture du premier terminal, il démarre l'agent et charge toutes les clés `~/.ssh/auth_vm/*/*_ed25519` : la phrase est demandée **une seule fois** (même phrase pour toutes les clés) ;
- les terminaux suivants réutilisent l'agent sans rien demander ;
- après un redémarrage du PC, la phrase est redemandée une fois.

`run.sh`, `ssh` et `sshctx` utilisent l'agent automatiquement. Commandes utiles :

```sh
ssh-add -l        # clés chargées
ssh-add -D        # retirer toutes les clés de l'agent (la phrase sera redemandée)
```

Sans agent, `run.sh` fonctionne quand même : il lit `SUDO_PHRASE` dans `.env` pour ses propres connexions.

## sudo sans mot de passe (`--sudo`)

Sur chaque VM traitée, `--sudo` :

1. teste `sudo -n true` par la clé : si sudo marche déjà sans mot de passe, la VM est passée (`-- sudo sans mot de passe déjà actif`) ;
2. sinon, écrit `<user> ALL=(ALL) NOPASSWD: ALL` dans un fichier temporaire, le fait vérifier par `visudo` (un sudoers invalide bloquerait `sudo` sur la VM), puis l'installe en `/etc/sudoers.d/auth_vm-<user>` (`root:root`, droits `440`). Les `.` du nom d'utilisateur sont remplacés par `_` dans le nom du fichier, car sudo ignore les fichiers qui en contiennent.

Le mot de passe `sudo` est `VMn_PASSWORD`, envoyé par l'entrée standard de `sudo -S` : il n'apparaît ni dans la ligne de commande ni dans un fichier.

Prérequis sur la VM :
- l'utilisateur doit déjà pouvoir faire `sudo` avec son mot de passe (groupe `sudo` ou `wheel`). Le script ne peut pas ajouter quelqu'un aux sudoers sans être déjà sudoer ;
- `/etc/sudoers` doit inclure `/etc/sudoers.d` (`@includedir /etc/sudoers.d`, par défaut sur Debian et Ubuntu) ;
- sudo ne doit pas exiger de vrai terminal (`Defaults requiretty`, rare).

Pour revenir en arrière sur une VM :

```sh
ssh <nom> sudo rm /etc/sudoers.d/auth_vm-<user>
```

## Ce que le script crée

Sur le poste :

```
~/.bashrc                      <- bloc de install/bashrc (ajouté à la main)
~/.ssh/config                  <- « Include ~/.ssh/auth_vm/config/* » ajouté en tête
~/.ssh/agent.sock              <- socket de l'agent partagé (créée par install/bashrc)
~/.ssh/auth_vm/
├── <groupe>/
│   └── <nom>_ed25519(.pub)    <- une clé par VM, protégée par SUDO_PHRASE (anciennes clés en .old après --force)
└── config/
    └── <groupe>               <- alias des VM du groupe (defaut, prod, coquelle…)
```

Sur chaque VM :

```
~/.ssh/authorized_keys         <- clé publique ajoutée (une fois, sans doublon)
/etc/sudoers.d/auth_vm-<user>  <- avec --sudo seulement
```

- **Une VM est considérée comme configurée** quand sa clé `~/.ssh/auth_vm/<groupe>/<nom>_ed25519` existe. Si la clé est rangée dans un autre groupe (VM changée de groupe) ou à la racine de `auth_vm/` (ancienne version), elle est déplacée dans le bon groupe à chaque lancement, même pour les VM non nommées en argument. Si le dépôt échoue, la nouvelle clé est retirée. Avec `--force`, l'ancienne clé est remise en place.
- **Le dossier `config/` est régénéré à chaque lancement** à partir du `.env` (un groupe sans VM disparaît, une VM retirée du `.env` perd son alias), donc il ne faut pas le modifier à la main. Les clés, elles, ne sont jamais supprimées. Pour placer les clés ailleurs, utilisez la variable `KEY_DIR=...`.
- **Après un `--force` réussi**, l'ancienne clé publique reste dans `~/.ssh/authorized_keys` sur la VM, et l'ancienne clé y donne donc toujours accès. Pour la révoquer, retirez sa ligne à la main.
- **Toutes les VM sont incluses dans `~/.ssh/config`**, quel que soit leur groupe : `ssh <nom>` fonctionne donc aussi directement. Les groupes ne concernent que le menu de `sshctx`.

## Sécurité

- Après `--sudo`, **une clé SSH donne un accès root** à sa VM. La phrase de passe `SUDO_PHRASE` protège les copies des fichiers de clés (sauvegarde, disque volé, fuite) : sans elle, la clé ne s'ouvre pas.
- **Tant que l'agent est chargé**, la phrase n'est plus demandée : toute personne qui utilise la session Windows ouverte a accès en root aux VM. Verrouillez le poste en partant (Win+L). `ssh-add -D` vide l'agent.
- `SUDO_PHRASE` et les mots de passe sont en clair dans `.env` : ce fichier ne doit jamais être versionné ni partagé (il est dans `.gitignore`).

## Dépannage

| Symptôme | Cause probable | Solution |
|----------|----------------|----------|
| La phrase est demandée à chaque `ssh` | Agent absent ou vide | Nouveau terminal ; vérifier que `~/.bashrc` contient le bloc de `install/bashrc` ; `ssh-add -l` |
| `Permission denied (publickey…)` alors que la clé existe | Clé protégée, agent vide, et phrase non fournie | Ouvrir un nouveau terminal (charge l'agent) ou `ssh-add <clé>` |
| `ssh <nom>` : `Could not resolve hostname` | VM absente du `.env` au dernier lancement : alias retiré | Remettre la VM dans `.env` et relancer `./run.sh` |
| `KO sudo refusé` | `VMn_PASSWORD` différent du mot de passe sudo, ou utilisateur non sudoer | Corriger le mot de passe, ou faire ajouter l'utilisateur au groupe `sudo` par un administrateur |
| `KO dépôt de la clé refusé` | Mot de passe, IP, ou SSH par mot de passe désactivé sur la VM | Vérifier `.env` et `PasswordAuthentication` sur la VM |
