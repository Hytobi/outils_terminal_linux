# gitctx : changer d'identité git façon `kubectx`

`gitctx` bascule l'identité git (nom, email, compte GitHub) entre plusieurs **contextes**, par exemple :

| Contexte       | Serveur              | Particularité                     |
|----------------|----------------------|-----------------------------------|
| `pro`          | GitLab de l'entreprise | email pro                       |
| `github_pro`   | `github.com`         | email pro + compte GitHub pro     |
| `github_perso` | `github.com`         | email perso + compte GitHub perso |

Il fonctionne dans **Git Bash** et dans **PowerShell**, avec un seul script commun.

## Utilisation

```sh
gitctx                  # liste les contextes, l'actif est marqué d'une *
gitctx github_perso     # active un contexte
gitctx -                # revient au contexte précédent
gitctx -c               # affiche le nom du contexte actif
gitctx -s               # affiche l'identité effective (user, email, compte github)
gitctx -e github_perso  # édite un contexte dans VS Code (rechargé s'il est actif)
gitctx -h               # aide
```

Le contexte est **global** (comme `kubectx`) : il vaut pour tous les terminaux et tous les dépôts
jusqu'au prochain changement. Pensez à `gitctx -s` avant de committer si vous avez un doute.

## Fonctionnement

```
~/.gitconfig                       <- config globale, se termine par [include] ~/.gitctx/current.gitconfig
~/.gitctx/
├── gitctx                         <- le script (bash)
├── contexts/<nom>.gitconfig       <- un fichier par contexte
├── current.gitconfig              <- copie du contexte actif (lue par git via l'include)
├── current                        <- nom du contexte actif
└── previous                       <- nom du contexte précédent (pour `gitctx -`)
```

- `gitctx <nom>` copie `contexts/<nom>.gitconfig` vers `current.gitconfig`. L'`[include]` est
  **à la fin** de `~/.gitconfig`, donc ses valeurs remplacent le `[user]` du début du fichier.
- **Deux comptes GitHub sur le même hôte** : les remotes sont en HTTPS et utilisent Git Credential
  Manager (GCM). Les contextes GitHub définissent `credential.https://github.com.username`, ce qui
  indique à GCM **quel compte enregistré** utiliser. GCM garde les jetons des deux comptes et le
  contexte choisit simplement lequel est envoyé.
- Des GitLab sur des hôtes différents ne mélangent pas leurs identifiants. Pour eux, le contexte ne
  change que le nom et l'email des commits.

### PowerShell et `HOME`

Git utilise la variable d'environnement `HOME`. Si elle pointe ailleurs que votre profil Windows
(un lecteur réseau, par exemple), `~/.gitconfig` et `~/.gitctx/` sont à cet endroit. C'est pourquoi
le profil PowerShell lit `$env:HOME` plutôt que `$HOME`.

Pourquoi un script bash, même pour PowerShell ? La stratégie d'exécution `RemoteSigned` bloque les
`.ps1` non signés situés sur un lecteur réseau. La fonction PowerShell appelle donc
`C:\Program Files\Git\bin\bash.exe` avec le script bash : pas de blocage, et une seule
implémentation pour les deux shells.

## Contenu de ce dossier

| Fichier                                    | Installé dans                                                                  |
|--------------------------------------------|--------------------------------------------------------------------------------|
| `gitctx`                                   | `~/.gitctx/gitctx`                                                             |
| `contexts/*.gitconfig.example`             | `~/.gitctx/contexts/<nom>.gitconfig` (à compléter)                             |
| `install/gitconfig-snippet`                | ajouté **à la fin** de `~/.gitconfig` (sauvegarde : `~/.gitconfig.bak-gitctx`) |
| `install/bashrc`                           | `~/.bashrc` (alias `gitctx` pour Git Bash)                                     |
| `install/bash_profile`                     | `~/.bash_profile` (charge `~/.bashrc`)                                         |
| `install/Microsoft.PowerShell_profile.ps1` | ajouté à `$PROFILE` (fonction `gitctx`)                                        |

Vos vrais contextes (`contexts/*.gitconfig`) peuvent aussi être rangés dans ce dossier : le
`.gitignore` les exclut du dépôt.

## Installation (depuis Git Bash)

```sh
cd outils_terminal_linux/gitctx
mkdir -p ~/.gitctx/contexts
cp gitctx ~/.gitctx/ && chmod +x ~/.gitctx/gitctx
for f in contexts/*.gitconfig.example; do
  n="$(basename "$f" .example)"
  [ -f ~/.gitctx/contexts/"$n" ] || cp "$f" ~/.gitctx/contexts/"$n"
done
cp ~/.gitconfig ~/.gitconfig.bak-gitctx
cat install/gitconfig-snippet >> ~/.gitconfig      # doit rester en dernier
cat install/bashrc >> ~/.bashrc
grep -q bashrc ~/.bash_profile 2>/dev/null || cat install/bash_profile >> ~/.bash_profile
# PowerShell : ajouter le contenu de install/Microsoft.PowerShell_profile.ps1 à $PROFILE
```

Rouvrez ensuite le terminal (ou lancez `source ~/.bashrc` / `. $PROFILE`), complétez les contextes
(section suivante), puis activez-en un : `gitctx pro`.

## Compléter les contextes

Remplacez les valeurs d'exemple (`gitctx -e pro`, `gitctx -e github_pro`, `gitctx -e github_perso`) :

- `name` et `email` de chaque contexte ;
- `username` des contextes GitHub : votre login GitHub pro ou perso.

Astuce : pour garder votre email perso privé, utilisez l'adresse GitHub
`<id>+<login>@users.noreply.github.com` (GitHub > Settings > Emails).

Ensuite, connectez chaque compte GitHub une fois à GCM :

```sh
gitctx github_pro   && git credential-manager github login   # se connecter avec le compte pro
gitctx github_perso && git credential-manager github login   # se connecter avec le compte perso
git credential-manager github list                           # doit afficher les deux comptes
```

Le premier `git push` ou `git clone` dans un contexte ouvre aussi la fenêtre de connexion si le
compte n'est pas encore enregistré.

## Ajouter un contexte

Créez `~/.gitctx/contexts/<nom>.gitconfig` au même format que les autres. Toute clé git est permise
(`user.signingkey`, `core.sshCommand`, etc.). Le contexte apparaît tout de suite dans `gitctx`.

## Désinstaller

1. Supprimer le bloc `[include] ~/.gitctx/current.gitconfig` de `~/.gitconfig`
   (ou restaurer `~/.gitconfig.bak-gitctx`).
2. Supprimer `~/.gitctx/`, l'alias dans `~/.bashrc` et la fonction dans le profil PowerShell.

## Variante automatique (option)

Si vous préférez que l'identité suive **le dossier** au lieu d'un choix manuel, git propose
`includeIf`. À ajouter à la fin de `~/.gitconfig`, à la place de l'include de `gitctx` :

```ini
[includeIf "gitdir/i:C:/Users/<vous>/git/github_perso/"]
	path = ~/.gitctx/contexts/github_perso.gitconfig
[includeIf "gitdir/i:C:/Users/<vous>/git/github_pro/"]
	path = ~/.gitctx/contexts/github_pro.gitconfig
```

Les deux approches peuvent coexister : un `includeIf` placé **après** l'include de `gitctx` est
prioritaire dans son dossier.
