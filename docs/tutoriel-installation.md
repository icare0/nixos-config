# Tutoriel d'Installation : Configurer un Nouveau PC avec NixOS

Ce guide vous explique étape par étape comment configurer entièrement un nouveau PC (bureau ou portable) en utilisant cette configuration NixOS basée sur les Flakes.

Cette configuration utilise ZFS (avec impermanence en option) et sops-nix pour la gestion des secrets.

## Prérequis

1.  **Un PC cible** (connecté à internet via Ethernet de préférence, ou Wi-Fi).
2.  **Une clé USB bootable NixOS** (téléchargez l'ISO depuis [nixos.org](https://nixos.org/download) et flashez-la avec un outil comme Rufus ou BalenaEtcher).
3.  **Des connaissances de base** en ligne de commande Linux.

---

## Étape 1 : Démarrer sur la clé USB et préparer l'environnement

1.  Insérez votre clé USB bootable dans le nouveau PC et démarrez dessus.
2.  Choisissez l'option d'installation (avec interface graphique ou en ligne de commande).
3.  Une fois sur le bureau ou dans le terminal, passez en root :
    ```bash
    sudo -i
    ```
4.  Si vous n'êtes pas branché en Ethernet, connectez-vous au Wi-Fi. Si vous utilisez l'installateur graphique, utilisez l'interface réseau en haut à droite. En ligne de commande, utilisez `nmtui`.

---

## Étape 2 : Préparer la configuration matérielle (depuis le nouveau PC)

Avant d'installer, nous devons générer la configuration matérielle spécifique à votre nouveau PC.

1.  Générez la configuration matérielle par défaut de NixOS :
    ```bash
    nixos-generate-config --show-hardware-config > hardware-configuration.nix
    ```
    *(Gardez ce fichier de côté, nous allons devoir l'intégrer à notre dépôt principal).*

---

## Étape 3 : Créer la nouvelle machine dans le dépôt (depuis un PC existant ou via chroot)

Il est plus facile de préparer les fichiers sur votre PC actuel (celui où vous avez déjà cloné ce dépôt), puis de pousser les changements.

1.  **Créez le dossier de la machine :**
    Allez dans le dossier racine de votre dépôt (là où se trouve `flake.nix`) et créez un dossier pour votre nouvelle machine (ex: `mon-pc`).
    ```bash
    mkdir machines/mon-pc
    cd machines/mon-pc
    ```

2.  **Ajoutez la configuration matérielle :**
    Copiez le contenu du fichier `hardware-configuration.nix` généré à l'Étape 2 dans ce dossier `machines/mon-pc/hardware-configuration.nix`.

3.  **Créez le fichier de configuration principal (`default.nix`) :**
    Dans `machines/mon-pc`, créez un fichier `default.nix` avec ce contenu de base (adaptez selon vos besoins) :

    ```nix
    {
      inputs,
      outputs,
      lib,
      config,
      pkgs,
      ...
    }: {
      imports = [
        # Inclure la configuration matérielle générée
        ./hardware-configuration.nix
      ];

      # Version d'état (ne pas changer sauf si vous savez ce que vous faites)
      dc-tec.stateVersion = "24.05";

      # Informations utilisateur
      dc-tec.user = {
        name = "votre-nom-d-utilisateur";
        fullName = "Votre Nom Complet";
        email = "votre@email.com";
      };

      # Activer les modules souhaités (Bureau, développement, etc.)
      dc-tec = {
        desktop.enable = true; # Activer l'environnement de bureau
        development = {
          enable = true;
          languages = {
            go.enable = true;
            python.enable = true;
            nodejs.enable = true;
          };
        };
      };

      # Nom d'hôte de la machine sur le réseau
      networking.hostName = "mon-pc";
    }
    ```

4.  **Déclarer la machine dans le `flake.nix` :**
    Ouvrez le fichier `flake.nix` à la racine du dépôt. Trouvez la section `nixosConfigurations` et ajoutez votre machine :

    ```nix
    nixosConfigurations = {
      # ... autres machines existantes ...

      mon-pc = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs outputs;
          lib = lib "x86_64-linux";
        };
        modules = sharedModules ++ nixosModules ++ [ ./machines/mon-pc/default.nix ];
      };
    };
    ```

5.  **Poussez (commit) ces changements sur votre dépôt Git.** (Nix requiert que les fichiers soient trackés par Git).

---

## Étape 4 : Gestion des Secrets avec SOPS (Obligatoire)

Cette configuration utilise SOPS pour chiffrer les secrets (mots de passe, clés SSH). Vous devez générer une clé pour votre nouvelle machine.

1.  **Générer la clé Age sur le nouveau PC :**
    Sur le nouveau PC (toujours sur la clé USB), générez une clé :
    ```bash
    mkdir -p ~/.config/sops/age
    age-keygen -o ~/.config/sops/age/keys.txt
    ```
    *(Notez l'emplacement de ce fichier, vous devrez le placer au même endroit une fois le système installé, ou le restaurer via vos sauvegardes).*

2.  **Récupérer la clé publique :**
    ```bash
    age-keygen -y ~/.config/sops/age/keys.txt
    ```
    Copiez cette clé publique (elle ressemble à `age1...`).

3.  **Ajouter la clé publique au `.sops.yaml` (sur votre PC principal) :**
    Ouvrez le fichier `.sops.yaml` à la racine de votre dépôt et ajoutez la clé :

    ```yaml
    keys:
      - &mon_pc_key age1votre_cle_publique_ici
    creation_rules:
      - path_regex: secrets/secrets.yaml$
        key_groups:
          - age:
              - *mon_pc_key
    ```

4.  **Mettre à jour les secrets (sur votre PC principal) :**
    Pour que la nouvelle machine puisse lire les secrets, mettez à jour le fichier chiffré :
    ```bash
    sops updatekeys secrets/secrets.yaml
    ```
    Poussez (commit) les modifications de `.sops.yaml` et `secrets/secrets.yaml` sur votre dépôt.

---

## Étape 5 : Installation finale sur le nouveau PC

Maintenant que votre dépôt est prêt et contient la configuration de `mon-pc`, nous pouvons procéder à l'installation.

1.  **Partitionnement :**
    Si vous utilisez ZFS avec impermanence comme les machines `chad` ou `legion`, vous devrez partitionner votre disque manuellement ou utiliser un script adapté (référez-vous aux fichiers existants de ces machines). Si vous utilisez un partitionnement classique (ext4/btrfs), assurez-vous qu'il est bien reflété dans `hardware-configuration.nix`.
    *Si vous utilisez l'installateur graphique de l'ISO NixOS, vous pouvez le laisser partitionner et monter les disques, puis générer le `hardware-configuration.nix` après le partitionnement.*

2.  **Cloner votre dépôt sur la clé USB :**
    Sur le nouveau PC (toujours dans l'environnement Live USB) :
    ```bash
    git clone https://github.com/VOTRE_UTILISATEUR/VOTRE_DEPOT.git /mnt/etc/nixos/flake
    cd /mnt/etc/nixos/flake
    ```

3.  **Lancer l'installation (Flake) :**
    Exécutez la commande d'installation en pointant vers la configuration de votre nouvelle machine (`mon-pc`) :
    ```bash
    nixos-install --flake .#mon-pc
    ```

4.  **Mot de passe root et utilisateur :**
    L'installateur vous demandera de définir un mot de passe pour l'utilisateur root. Les mots de passe utilisateurs sont gérés par SOPS (assurez-vous d'avoir configuré les mots de passe dans `secrets/secrets.yaml`).

5.  **Redémarrage :**
    Une fois l'installation terminée sans erreur, retirez la clé USB et redémarrez :
    ```bash
    reboot
    ```

---

## Étape 6 : Post-Installation

1.  **Connectez-vous** avec votre utilisateur.
2.  **Restauration de la clé SOPS :**
    Pour que le système puisse lire les secrets à l'avenir, vous devez replacer la clé privée `keys.txt` générée à l'Étape 4 dans le dossier `/home/votre-utilisateur/.config/sops/age/keys.txt`.
3.  **Mises à jour futures :**
    Maintenant que le système est installé, pour appliquer de nouvelles modifications de votre Flake, vous pouvez utiliser l'utilitaire `nh` (s'il est configuré) ou la commande standard :
    ```bash
    # Si nh est activé
    nh os switch

    # Ou la commande standard NixOS
    sudo nixos-rebuild switch --flake .#mon-pc
    ```

Félicitations, votre nouveau PC tourne sous NixOS avec votre configuration centralisée !
