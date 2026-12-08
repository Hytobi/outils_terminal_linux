# Outils terminal

Petits outils en bash pour Git Bash (Windows) et Linux. Chaque dossier a son propre README, avec l'installation et l'utilisation.

| Outil | À quoi il sert | Commande |
|-------|----------------|----------|
| [gitctx](gitctx/README.md) | Changer d'identité git (nom, email, compte GitHub) entre plusieurs contextes, comme `kubectx` | `gitctx github_perso` |
| [init_ssh_key](init_ssh_key/README.md) | Créer une clé SSH par VM listée dans `.env` (protégée par phrase de passe), la déposer sur la VM, écrire les alias SSH ; en option, sudo sans mot de passe | `./run.sh --sudo` |
| [sshctx](sshctx/README.md) | Menu pour se connecter aux VM créées par init_ssh_key (`sshctx <groupe>`, `sshctx -g`) | `sshctx` |
| [pentest](pentest/README.md) | Auditer des mots de passe avec John the Ripper : infos connues sur la personne + rockyou (usage autorisé) | `./crack.sh` |

`init_ssh_key` et `sshctx` vont ensemble : lancer d'abord `init_ssh_key`, puis se connecter avec `sshctx`.
