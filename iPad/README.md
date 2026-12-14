<img src="../docs/brand/Yoru-04-icon.png" width="96" alt="Chat endormi dans un croissant de lune" />

# Yoru pour iPad · 1.5.4 bêta 10

Le [logo de Yoru](../docs/brand/Yoru-04-app.svg) reprend le chat endormi dans la lune. La barre en dessine une version compacte en SwiftUI.

Lecteur vidéo avec bibliothèque par série et saison, téléchargements BitTorrent sélectifs et reprise de lecture. Cible iPad ARM64 sous iPadOS 15 ou ultérieur. Les versions précédentes ont été testées sur iPad Air 2 sous iPadOS 15.8.5. Le rendu de la barre de cette bêta reste à confirmer sur appareil. Les performances du décodage logiciel, en particulier en AV1, dépendent du modèle et du fichier.

## Comparer le français et le japonais

Dans le lecteur, touche **FR** ou **JP** pour basculer entre les pistes de dialogue disponibles. Maintiens 300 ms pour consulter l’autre langue, puis relâche pour retrouver la piste initiale et son décalage. Si la piste manque, un toucher ouvre le menu sans désactiver les sous-titres. La bulle à côté donne accès à toutes les pistes, y compris les panneaux et les chansons. Cette bêta utilise les pistes détectées par VLC. La recherche Jimaku et le double affichage sont disponibles sur la [branche Mac](https://github.com/TaoEffects/yoru/tree/mac/fr-jp).

## Compiler sur Mac

Installer Xcode avec le SDK iOS, les outils de ligne de commande, CMake, XcodeGen et Python 3. Depuis la racine du dépôt, sur la branche `ios/ipad-beta`, lancer les commandes suivantes.

```sh
cd iPad
./prepare.sh
open YoruPad.xcodeproj
```

Le script télécharge les dépendances, vérifie leurs empreintes SHA-256, compile OpenSSL et libtorrent pour iOS, prépare MobileVLCKit et génère le projet. Prévoir plusieurs Go libres. Les bibliothèques visent un appareil physique.

Dans Xcode, sélectionner la cible Yoru et son équipe dans Signing & Capabilities, choisir un identifiant disponible puis lancer sur l’iPad. Cette installation standard reste à valider sur d’autres modèles. Utiliser un identifiant distinct si une autre édition de Yoru est installée. Les données sont propres à chaque installation.

Pour générer les paquets locaux, lancer `./yoru build`. Le dossier Build contient une IPA signée localement et un paquet pour Sileo rootless. L’IPA nécessite une signature de développement appropriée pour une installation standard. Pour mettre à jour l’édition Sileo, fermer Yoru puis ouvrir le .deb dans Sileo sans désinstaller la version précédente.

## Utilisation

La version 1.5.2 partage la barre de navigation entre le lecteur et les autres onglets. Toucher un autre onglet enregistre la position et ferme le lecteur. Toucher Lecture rouvre le dernier épisode. La transition est à vérifier sur appareil, notamment en cas de changement rapide pendant un téléchargement.

- Dans Réglages → Stockage, vérifier le dossier. En cas de refus, choisir dans Fichiers un dossier local vide et accessible. Conserver cette sélection lors des mises à jour.
- Importer un fichier .torrent ou chercher une série. Déplier les variantes du pack ou les épisodes et sélectionner les vidéos. Garder Yoru au premier plan pendant le transfert. Utiliser des contenus dont le partage est autorisé. Les pairs BitTorrent peuvent voir votre adresse IP.
- Dans la bibliothèque, toucher le titre pour déplier la série ou la vignette pour reprendre. La suppression individuelle est disponible après la fin du transfert. Annuler un transfert supprime tout son lot.
- Dans Réglages → Lecture, activer les gestes latéraux pour ajuster la luminosité à gauche et le volume du lecteur à droite.
- Les chapitres du fichier servent à détecter les génériques. Le menu audio et vidéo permet aussi de définir les repères à la main. Le bouton de saut reste disponible pendant le générique détecté.

## Services et dépendances

Les recommandations et les affiches utilisent AniList. La recherche de téléchargements interroge Nyaa. Pour compléter les chapitres, Yoru peut chercher le titre sur AniList puis envoyer l’identifiant MyAnimeList et le numéro d’épisode à AniSkip. Cette option se désactive dans Réglages → Lecture.

Les licences des polices et des bibliothèques figurent dans Resources. Le rendu de compatibilité utilise MobileVLCKit 3.7.5. Vérifier le pont de rendu en cas de changement de version.

## Vérification

Sur Mac Apple Silicon, installer FFmpeg, Ninja et CMake puis lancer `./yoru test`. La première exécution prépare les dépendances macOS du dépôt. Les tests emploient des vidéos synthétiques et deux pairs locaux. Ils couvrent le stockage, la sélection, la reprise, la suppression, les regroupements, les gestes et les repères des génériques.

Avec libimobiledevice et pkg-config, `./yoru status` vérifie la version et le partage de Documents de l’édition Sileo. Ce partage peut être refusé même si la lecture fonctionne. `./yoru logs` filtre les événements de développement Yoru. Avec plusieurs iPad, préciser la cible dans YORU_DEVICE.
