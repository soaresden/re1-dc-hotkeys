# Historique des versions

*[English version](CHANGELOG.md)*

## v1.3.0 — 2026-12-28

### Nouveautés
- **Couteau rapide** : **L1** donne un coup de couteau avec n'importe quelle arme en main (ou à mains nues), puis l'arme revient. **Bas** maintenu : coup bas. Il faut le couteau dans l'inventaire. Mêmes dégâts que le couteau du jeu.
- **Saut de porte** : pas d'animation de porte entre deux salles, environ 2 secondes gagnées par porte. Le modèle et les sons de la porte ne sont plus chargés du tout.
- **Deux réglages du couteau, éteints par défaut** car ils changent l'équilibre du jeu. Ils valent pour le couteau rapide et pour le vrai :
  - **Dégâts du couteau x5** : un zombie tombe en deux coups au plus, souvent en un ;
  - **Vitesse du couteau x2** : des coups deux fois plus rapides, et un zombie peut être touché de nouveau pendant qu'il recule.
- **Menu d'options sur deux niveaux** : trois thèmes (armes et soins, écran, déplacements et inventaire), puis les options du thème. **Start** revient aux thèmes, puis au jeu. La page du patcheur suit les mêmes groupes.
- **Nouvel habillage du patcheur**, d'après l'écran d'inventaire du jeu (entièrement dessiné, sans élément du jeu) : l'électrocardiogramme indique si ton image du jeu est reconnue.

### Corrections
- Les actions rapides (changement d'arme, soin, demi-tour, rechargement) sont refusées pendant qu'un zombie te tient.

### Limites connues
- Couteau rapide : le premier coup met le jeu en pause un instant (le couteau est lu sur le disque) ; le coup est muet avec une autre arme en main.
- Les dégâts x5 valent pour tous les ennemis, boss compris.
- Testé dans PCSX-Redux seulement (trois versions, Jill ; Chris pour le couteau). Pas testé sur console, ni avec Rebecca.

### Développement
- `feat_doorskip.S`, `feat_quickknife.S`, `feat_knifemods.S` ; les zones de code hors du bloc principal sont listées dans `build_patch.ZONES`.
- `tools/re/deadcode.py` ne s'arrête plus au `break` des contrôles de division (il déclarait mort du code vivant ; les zones utilisées par le mod ne sont pas concernées).

## v1.2.0 — 2026-10-11

### Nouveautés
- **Le patcheur lit les .chd** : choisis directement ton .chd d'origine (plus besoin de `chdman extractcd`). La version est reconnue et le patcheur produit le **.ppf**, au nom de ton .chd : place-le à côté et active *Apply Image Patches* dans DuckStation. Seuls les ~40 blocs compressés qui contiennent l'exécutable du jeu sont lus (codecs CD LZMA et deflate), en une fraction de seconde. Depuis un .chd, le patcheur produit uniquement le .ppf (écrire tout un .chd patché dans le navigateur n'est pas possible).
- Une image déjà patchée (.bin ou .chd) est reconnue et refusée : choisis l'originale.

### Développement
- `src/patcher/chd.js` (lecteur CHD v5 : table compressée, décodeur LZMA, contrôle CRC de chaque bloc), `tools/test_chd.js` (secteurs lus dans le .chd = secteurs du .bin, pour les trois versions).

## v1.1.0 — 2026-10-11

### Nouveautés
- **Versions US prises en charge** : Resident Evil – Director's Cut (USA, SLUS-00551) et Director's Cut – Dual Shock Ver. (USA, SLUS-00747), en plus de la version française (SLES-00970). Toutes les options fonctionnent de la même façon sur les trois versions.
- **Menu d'options en jeu** : maintiens **Select 5 secondes** en jeu. Le jeu se met en pause sur sa dernière image et un menu liste les options du mod : **Haut / Bas** pour choisir, **Croix** (ou Gauche / Droite) pour passer ON / OFF, **Start** (ou Triangle / Select) pour revenir. Les changements s'appliquent tout de suite ; ils ne sont pas sauvegardés (le choix du patcheur revient au démarrage suivant). Le menu est en anglais dans toutes les versions.
- **Rechargement rapide** : **R1 + Rond** remplit l'arme équipée jusqu'à sa capacité (Beretta 15, fusil à pompe / Colt / bazooka 6) avec les munitions de son type que tu portes. Les piles vidées disparaissent et l'inventaire se tasse, comme après une combinaison.
- **Munitions portées dans le HUD** : à côté des balles chargées (en vert), les munitions de ce type portées, en bleu, toutes les piles additionnées (par exemple deux piles de 30 et 15 cartouches affichent 45).
- **Patcheur** :
  - reconnaît la version tout seul (taille de l'image, puis somme de contrôle de l'exécutable) ;
  - accepte la version Dual Shock en .bin unique (par exemple extrait d'un .chd) ou en fichier Redump *(Track 1)* (le .cue généré garde la piste audio d'origine) ;
  - choix anglais / français ;
  - deux nouvelles options : le menu en jeu et le rechargement rapide (8 options en tout).
- **Un xdelta par version** dans `patch/` (toutes les options).

### Corrigé
- **Chris (inventaire de 6 cases)** : les flèches des cases rapides et la surbrillance de l'objet pris étaient dessinées une rangée trop haut ; elles suivent maintenant la grille de 6 cases du jeu.

### Modifié
- Le code ne contient plus aucune adresse du jeu : chaque version a sa table (`src/versions.py`) et la construction refuse une adresse qui ne collerait pas à une version.
- Le menu d'options et l'overlay L2 sont maintenant placés dans du code du jeu que rien ne peut atteindre (fonctions de bibliothèque jamais appelées, trouvées par analyse et vérifiées dans l'émulateur), ce qui libère de la place dans le bloc principal.
- Fichiers de patch renommés : `<nom du jeu> [Hotkeys].xdelta`. L'ancien `… - Raccourcis.xdelta` disparaît.
- Outils de développement : `tools/re/port.py` (retrouve les adresses dans une autre version), `tools/re/deadcode.py` (code inatteignable), `tools/re/iso.py` (fichiers du disque), choix de la version dans le banc de test.

### Limites connues
- Pas encore testé sur console, ni avec Rebecca.
- Les capacités utilisées par le rechargement rapide sont celles habituelles du jeu ; signale-nous une erreur.

## v1.0.0 — 2026-10-11

Première version publique, version française (SLES-00970) seulement.

- **Cases rapides L2 + croix** : les quatre cases du haut de l'inventaire sont associées à ↑ ↓ ← →. Une arme est équipée, un soin (spray, plantes, mélanges, sérum) est utilisé comme avec « Utiliser ». Des flèches translucides marquent ces cases dans l'inventaire.
- **Overlay L2** : tant que L2 est maintenu, les quatre cases rapides en bas de l'écran (icônes, quantités, arme équipée teintée).
- **Vie** : en haut à gauche, une croix et la santé en chiffres, dans la couleur de l'état du jeu (vert, jaune, orange, rouge).
- **Arme équipée et munitions** : sous la vie, l'icône de l'arme et ses balles chargées (en rouge à zéro).
- **Demi-tour** : Carré + Bas, comme dans RE3.
- **Déplacer les objets dans l'inventaire** : Carré prend un objet, Carré sur un autre les échange ; l'arme équipée suit son objet.
- **Patcheur dans le navigateur** : choisis le .bin d'origine, coche les options, récupère un .bin + .cue patché ou un .ppf pour DuckStation. Aucune donnée du jeu dedans : il lit l'exécutable sur ton disque. Aussi en ligne sur GitHub Pages.
- Affichage masqué dans les menus, les cinématiques et les portes.

## Avant la v1.0.0 (non publié)

- **2026-10-10** — Correctif : après un changement d'arme avec L2, des stries apparaissaient en haut de l'écran jusqu'à la salle suivante (les sons de l'arme étaient chargés par-dessus la copie du décor de la salle). Chaîne de construction rendue utilisable sous Windows et vérifiée octet par octet contre la version précédente.
- **2026-09-30** — Première version : cases rapides L2 + croix (équiper, soigner), Carré pour déplacer les objets de l'inventaire, flèches sur les cases rapides. Testé dans PCSX-Redux.
