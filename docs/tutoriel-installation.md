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

## Étape 2 : Partitionnement et préparation des fichiers (depuis le Live USB)

Vous pouvez tout faire directement depuis la clé USB, sans avoir besoin d'un autre PC. Nix nécessite cependant que tous les fichiers utilisés par un Flake soient suivis par Git.

1.  **Partitionnement et montage :**
    **C'est une étape critique avant de générer la configuration matérielle.**
    Vous devez partitionner votre disque et monter les partitions sous `/mnt`.
    Si vous utilisez ZFS avec impermanence (comme pour `chad`), utilisez vos scripts ou procédures habituelles de partitionnement. Si vous utilisez l'installateur graphique de l'ISO NixOS, vous pouvez le laisser partitionner et monter les disques pour vous.

2.  **Cloner votre dépôt :**
    Une fois les disques montés sous `/mnt`, clonez votre dépôt.
    ```bash
    mkdir -p /mnt/etc/nixos/flake
    git clone https://github.com/VOTRE_UTILISATEUR/VOTRE_DEPOT.git /mnt/etc/nixos/flake
    cd /mnt/etc/nixos/flake
    ```

3.  **Créer le dossier de la nouvelle machine :**
    Créez un dossier pour votre nouvelle machine (ex: `mon-pc`).
    ```bash
    mkdir -p machines/mon-pc
    ```

4.  **Générer la configuration matérielle :**
    Une fois les partitions montées sous `/mnt`, générez la configuration spécifique à votre nouveau matériel (les montages seront détectés automatiquement) :
    ```bash
    nixos-generate-config --root /mnt --dir /tmp/nixos
    cp /tmp/nixos/hardware-configuration.nix machines/mon-pc/
    ```

5.  **Créez le fichier de configuration principal (`default.nix`) :**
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

6.  **Déclarer la machine dans le `flake.nix` :**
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

7.  **Ajouter les fichiers à Git :**
    **C'est une étape cruciale !** Nix Flakes ignore les fichiers qui ne sont pas dans Git. Vous n'avez pas besoin de commit, mais vous devez les ajouter à l'index Git :
    ```bash
    git add .
    ```

---

## Étape 3 : Gestion des Secrets avec SOPS (Obligatoire)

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

4.  **Mettre à jour les secrets :**
    Pour que la nouvelle machine puisse lire les secrets, mettez à jour le fichier chiffré :
    ```bash
    sops updatekeys secrets/secrets.yaml
    ```
    N'oubliez pas d'ajouter les modifications à Git :
    ```bash
    git add .sops.yaml secrets/secrets.yaml
    ```

---

## Étape 4 : Installation finale

Maintenant que votre dépôt local est prêt et contient la configuration de `mon-pc`, nous pouvons procéder à l'installation.

1.  **Lancer l'installation (Flake) :**
    Exécutez la commande d'installation en pointant vers la configuration locale de votre nouvelle machine (`mon-pc`) :
    ```bash
    # Assurez-vous d'être dans le dossier de votre dépôt cloné
    nixos-install --flake .#mon-pc
    ```

2.  **Mot de passe root et utilisateur :**
    L'installateur vous demandera de définir un mot de passe pour l'utilisateur root. Les mots de passe utilisateurs sont gérés par SOPS (assurez-vous d'avoir configuré les mots de passe dans `secrets/secrets.yaml`).

3.  **Redémarrage :**
    Une fois l'installation terminée sans erreur, retirez la clé USB et redémarrez :
    ```bash
    reboot
    ```

---

## Étape 5 : Post-Installation

1.  **Connectez-vous** avec votre utilisateur.
2.  **Restauration de la clé SOPS :**
    Pour que le système puisse lire les secrets à l'avenir, vous devez replacer la clé privée `keys.txt` générée à l'Étape 3 dans le dossier `/home/votre-utilisateur/.config/sops/age/keys.txt`.
3.  **Mises à jour futures :**
    Maintenant que le système est installé, pour appliquer de nouvelles modifications de votre Flake, vous pouvez utiliser l'utilitaire `nh` (s'il est configuré) ou la commande standard :
    ```bash
    # Si nh est activé
    nh os switch

    # Ou la commande standard NixOS
    sudo nixos-rebuild switch --flake .#mon-pc
    ```

Félicitations, votre nouveau PC tourne sous NixOS avec votre configuration centralisée !
