<img src="docs/brand/Yoru-04-icon.png" alt="Logo de Yoru, un chat endormi dans un croissant de lune rose" width="104" />

# Yoru

Le logo **04** représente un chat endormi dans un croissant de lune, sous une étoile. Le symbole compact est dessiné directement dans la barre de navigation pour rester lisible en mode clair et sombre. [Icône vectorielle](docs/brand/Yoru-04-app.svg) · [Logo avec le nom Yoru](docs/brand/Yoru-04-wordmark-light.svg)

Un lecteur vidéo et une bibliothèque d’animés pour macOS. Yoru lit notamment les fichiers MKV, MP4 et WebM, reprend au dernier passage regardé et regroupe les épisodes par saison.

## Télécharger

[Télécharger la dernière version publiée](https://github.com/TaoEffects/yoru/releases/latest) pour Mac Intel ou Apple Silicon sous macOS Ventura 13 ou ultérieur. La version 1.3.1 du DMG porte encore le nom « Yoru Public ». Dans cette branche, la version 1.4.1 s’appelle **Yoru**.

Glisse l’application du DMG dans Applications. Pour conserver une autre édition déjà nommée Yoru, crée d’abord un sous-dossier `Applications/TaoEffects` et dépose la version GitHub dedans. Si le Finder propose de remplacer l’autre édition, annule. Le repère **GitHub** en bas des réglages et l’identifiant `io.github.taoeffects.yoru` permettent de reconnaître cette édition. Ses dossiers de données gardent leur ancien nom pour conserver l’historique.

Le lecteur vidéo et le moteur BitTorrent sont inclus. **IINA et VLC ne sont pas nécessaires**, ni pour l’installation ni pour la lecture. Cette édition est signée localement et n’est pas notariée par Apple. Selon la version de macOS, l’ouverture peut demander une autorisation dans Réglages Système. [Aide macOS sur l’ouverture d’une app téléchargée](https://support.apple.com/fr-fr/guide/mac-help/mh40616/mac)

## Deux interfaces sur Mac

**Réglages → Apparence → Style de Yoru** permet de passer de Yoru classique à Mia pendant la lecture. Le style classique reste sélectionné par défaut et conserve son thème.

Avec **Mia**, la barre latérale se replie dans les fenêtres étroites. Elle donne accès aux épisodes en cours. Les points sous l’image d’accueil permettent de feuilleter la sélection. Dans la bibliothèque, le bouton près du choix des saisons alterne entre la liste et la grille. Les modes Système, Clair et Sombre se combinent avec les palettes Violette, Sauge et Ambre. La bibliothèque, la progression et les téléchargements restent communs aux deux interfaces.

Pendant la lecture, Mia réduit la barre latérale à ses icônes et regroupe les commandes sous la vidéo. Clique sur la durée à droite de la barre de progression pour afficher le temps restant. Le lecteur mémorise ce choix. En mode **FR + JP**, les deux lignes de dialogue se déplacent pour laisser de la place au titre et aux commandes.

## Version Nintendo Switch 2 (homebrew hors ligne)

Une version expérimentale pour **Nintendo Switch 2** (`libounce` / `kaiHEN`, format `.nro`) est également disponible dans les Releases ([télécharger Yoru Switch 2 v0.5.1](https://github.com/TaoEffects/yoru/releases/tag/switch2-v0.5.1)) : copier le dossier `switch/yoru/` de l’archive sur la carte SD et lancer `Yoru.nro` depuis `hbmenu`.

**Ce qui est inclus sur Switch 2 :**
- Interface reconstruite depuis l’application Mac (accueil avec reprise, bibliothèque, lecteur, réglages) et les **7 thèmes** du Mac (Framboise par défaut).
- Affichage **120 Hz + VRR**, défilement inertiel, matériaux translucides **Liquid Glass** en OpenGL ES (flou Kawase hors écran) et animations temporelles.
- Lecture locale hors ligne depuis la carte SD (`sdmc:/` complet ou dossier choisi, hors dossiers système) avec décodage vidéo, **aperçu vidéo PiP en direct** au-dessus du mini-lecteur, sous-titres stylés `.ass`, cycle sur toutes les pistes FR/JP/EN (avec priorité aux dialogues complets sur les pistes OP/ED), saut des chapitres OP/ED et maintien ×2.
- Navigation manette **et** tactile (boutons, recherche, sélection de dossier, bouton quitter vers `hbmenu`).

**Ce qui n’est pas inclus sur Switch 2 (spécifique à macOS) :**
- **Aucun moteur BitTorrent**, aucun téléchargement ni serveur réseau/WebDAV/Jellyfin/IPTV (`YORU_OFFLINE`).
- **Aucune récupération en ligne** : pas d’AniList, AniZip, AniSkip, Nautiljon, Jimaku ni OpenSubtitles (les affiches facultatives se placent localement près des vidéos ou dans `switch/yoru/config/artwork/`).
- Pas encore de build Android dans ce dépôt.

## Aperçu

![Accueil de Yoru avec reprise de lecture, affiches et mini-lecteur](docs/screenshots/01-accueil.jpg)

![Lecteur de Yoru avec sous-titres et commandes transparentes](docs/screenshots/02-lecteur.jpg)

<details>
<summary>Réglages et écran de bienvenue</summary>

![Réglages de Yoru et aperçu des thèmes](docs/screenshots/03-reglages.jpg)

![Écran de bienvenue avec les modes Lecteur, Bibliothèque et Complet](docs/screenshots/04-bienvenue.jpg)

</details>

La scène du lecteur est une illustration originale créée pour la démo. Les affiches de l’accueil viennent du catalogue AniList.

## Commencer

Au premier lancement, choisis **Lecteur** pour ouvrir directement des vidéos, **Bibliothèque** pour les classer et suivre ta progression, ou **Complet** pour ajouter les fiches, les recommandations et les téléchargements. Tu peux changer de mode dans **Réglages → Apparence**.

1. Glisse une vidéo sur Yoru, ou utilise **⌘O**.
2. Pour voir tes séries, ouvre **Bibliothèque** et choisis le dossier qui contient tes vidéos.
3. Pour télécharger, ouvre un fichier `.torrent`, cherche un titre ou lance le téléchargement depuis une recommandation. Yoru peut choisir un pack complet ou les épisodes disponibles d’une série en cours parmi les sources activées. Tu peux aussi choisir une version à la main. Les vidéos terminées apparaissent dans la bibliothèque et le torrent sort de la liste des transferts.

- Maintiens **Espace** ou le centre de l’image pour passer temporairement en **×2** ; relâche pour retrouver la vitesse précédente.
- **Espace** met en pause et **F** bascule en plein écran. La barre de navigation flotte au-dessus de la vidéo et se révèle dans la moitié supérieure en plein écran. Fais défiler la barre à la molette ou au trackpad pour changer d’onglet.
- Par défaut, en lecture, **← / →** reculent ou avancent de cinq secondes et **↑ / ↓** règlent le volume. En pause, les flèches déplacent le focus et **Entrée** valide. Les manettes compatibles macOS utilisent le pavé directionnel, **A** pour valider et **B** pour revenir.
- Le bouton **Image dans l’image** se trouve près des sous-titres. En changeant d’onglet, tu peux garder les commandes dans une bulle, ouvrir la vidéo flottante ou masquer le mini-lecteur.
- Survole la barre du lecteur pour voir l’horodatage et, avec FFmpeg, une image de la scène. Les intros et génériques reconnus sont indiqués sur la barre.
- Un clic sur les sous-titres ou la touche **C** bascule entre FR et JP. Maintenir le bouton ou C pendant 350 ms affiche temporairement l’autre piste si elle est chargée. Relâcher restaure la piste et son décalage. Le clic droit ou **Maj+C** donne accès aux autres pistes, à « Aucun » et aux réglages de décalage.
- Dans le menu des sous-titres, **FR + JP** affiche les kanji en haut et le français en bas pour cet épisode. Les deux pistes de dialogue doivent être chargées. Le décalage se règle séparément. Clique à nouveau pour revenir au français seul. **Copier FR** et **Copier JP** copient la réplique présente à cet instant sur les pistes texte.
- Le mode **Anti-spoiler** masque les vignettes des épisodes non vus dans la bibliothèque et la file, et conserve les numéros et la progression. Un clic droit sur une carte révèle son image. Sur les fiches, clique sur l’œil barré pour révéler un titre si l’épisode n’est pas reconnu comme vu.
- Dans **Réglages → Sous-titres**, le préchargement Jimaku est facultatif. Avec une clé configurée, à l’ouverture d’un épisode en sous-titres français sans piste JP, Yoru cherche une correspondance unique de nom de fichier et prépare la piste japonaise en arrière-plan. Les cas ambigus restent à choisir manuellement. Le préchargement ne vérifie pas le calage temporel.
- Une deuxième option Jimaku traite les nouveaux téléchargements terminés, vidéo par vidéo, une fois le lot indexé. Elle vérifie les pistes locales, les fichiers annexes et le cache avant la recherche. Les fichiers non identifiés ou ambigus restent à traiter manuellement. Les deux options sont désactivées par défaut.
- Dans une saison, glisse sur les vignettes ou utilise **Maj + clic** pour changer le statut de plusieurs épisodes en une fois.
- La fiche d’une série reprend le dernier épisode entamé dans la saison choisie. **Corbeille** déplace les vidéos sélectionnées après confirmation.

L’interface propose le français, l’anglais, le japonais, l’espagnol et le coréen. La langue suit le système et se change dans l’écran de bienvenue ou dans **Réglages → Apparence**. Cette première traduction est automatique, avec une correction des principaux termes de navigation ; les retours de locuteurs natifs sont bienvenus. Les titres et synopsis du catalogue conservent leur langue de source. Le Liquid Glass natif est disponible à partir de macOS 26. Les vignettes vidéo utilisent FFmpeg s’il est installé. Les recherches de sous-titres en ligne utilisent tes propres accès Jimaku ou OpenSubtitles, configurables dans les réglages.

## Personnaliser

- **Apparence** propose sept thèmes, les libellés en minuscules, les fonds floutés et l’interface légère.
- **Lecture** permet de choisir la sortie audio et d’afficher son bouton dans le lecteur. Tu peux aussi personnaliser les flèches, les animations des boutons, les sauts, les intros et le mini-lecteur.
- **Sous-titres** permet de choisir la langue préférée et d’inclure l’anglais dans le cycle du bouton.
- **Bibliothèque** permet de masquer les recommandations. **Téléchargements** permet de désactiver le choix automatique des versions et de personnaliser les sources et le minimum de seeders.

## Données et services

Chaque installation publique utilise son propre historique et ses propres réglages. Elle démarre dans `~/Movies/Yoru Public`. Les données de progression restent dans `~/Library/Application Support/Yoru Public`. Les identifiants de services sont dans le Trousseau macOS. La lecture locale ne nécessite ni clé de service ni mot de passe du Trousseau. Les accès automatiques aux clés restent silencieux ; si macOS refuse l’accès à une ancienne entrée, ouvre **Réglages → Sous-titres → Services en ligne → Autoriser l’accès au trousseau**. macOS peut alors demander une autorisation, notamment après une mise à jour de cette application signée localement. Un refus conserve les identifiants existants.

En mode Complet, importe tes exports CSV **Vus** et **À voir** dans **Réglages → Bibliothèque → Nautiljon**. Les titres vus sont écartés des suggestions. **Voir plus** ouvre une galerie avec recherche. Les affiches se chargent au fil du défilement. Un clic ouvre la fiche et ses options de téléchargement.

Yoru utilise AniList pour les fiches et les recommandations, AniZip pour les titres d’épisodes, AniSkip pour certains repères et Nyaa pour les recherches de torrents. Les synopsis peuvent être traduits en français par macOS à partir de la version 15. macOS peut demander de télécharger la langue à la première utilisation. Les sous-titres en ligne utilisent les accès que tu configures.

## Compiler

Sur un Mac avec Xcode 26 ou plus récent sélectionné en ligne de commande, installe *cmake*, *ninja*, *pkg-config* et Python 3. Depuis la racine du dépôt, exécute les trois scripts dans cet ordre.

```sh
./prepare-mpv.sh
./prepare-torrent.sh
./build.sh
```

L’app est créée dans `build/Yoru.app`. La compilation vérifie automatiquement les bibliothèques embarquées et leurs dépendances sur Intel et Apple Silicon : un lien externe vers IINA ou Homebrew, ou une bibliothèque manquante, bloque la livraison. Pour vérifier une app déjà compilée :

```sh
python3 tools/check-bundle.py "build/Yoru.app"
```

Tests des accès au Trousseau (backend simulé, sans lire les clés personnelles) et de la vérification du bundle :

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests -p 'test_*.py'
xcrun swiftc -swift-version 5 Sources/Vault.swift tests/VaultTests.swift -o /tmp/yoru-vault-tests
/tmp/yoru-vault-tests
```

Le montage des moteurs et les textes de licence sont décrits dans [THIRD-PARTY.md](THIRD-PARTY.md).

Pour créer le DMG, utilise [dmgbuild](https://dmgbuild.readthedocs.io/en/stable/) avec la configuration fournie.

```sh
swift packaging/render-dmg-background.swift Resources/Fonts build/installer-background.png
dmgbuild -s packaging/dmg-settings.py -D "app=$PWD/build/Yoru.app" \
  -D "background=$PWD/build/installer-background.png" Yoru build/Yoru-macOS-universal.dmg
```
