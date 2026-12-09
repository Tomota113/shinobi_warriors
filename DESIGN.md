# Shinobi Warriors: Dual Era — Document de conception

Source unique de vérité du projet. Toute session (Claude Code, Antigravity) repart de ce fichier.
Dernière mise à jour : 2026-12-09.

---

## 1. Vision

Jeu de combat 2D pixel art, nerveux et aérien, dans l'esprit de **Power Warriors** (Arielazo), transposé dans un univers shinobi à deux époques :
l'**Ère des Pactes** (génération mystique) et l'**Ère Néo-Astrale** (un siècle plus tard, techno-spirituelle).
Projet personnel : usage privé, pas de publication prévue.

---

## 2. Recherche sur la référence : Power Warriors v20.0

Synthèse des recherches web et de l'inspection de la chaîne YouTube `@powerwarriors` faites par Antigravity le 2026-12-08.
Captures d'écran locales : `docs/reference/power_warriors/` (non versionnées).

### Moteur
- Fait sous **Unity** avec **NGUI** et **Mobile Input** (barres d'outils visibles dans les vidéos du développeur).
- Plateforme : Android, contrôles tactiles.

### Contrôles tactiles
- **Gauche** : joystick analogique 360° (sol et air).
  - Bouton **Étoile** conditionnel au-dessus du joystick, qui apparaît quand l'emblème de la jauge passe à l'or : ultime, burst ou transformation.
  - Bouton **⮇** (descente rapide), vu en Team Battle.
- **Droite** : grille de 2 colonnes × 3 lignes.

  | | Colonne gauche | Colonne droite |
  |---|---|---|
  | Haut | Dash / Rush | SP (spéciales, transformation) |
  | Milieu | Charge d'énergie | Garde |
  | Bas | Projectile rapide | Mêlée |

- **Ligne au-dessus de la grille** : Swap 🔄 (Tag) et Lock-On (cible, en mêlée à plusieurs).

### HUD
- Coins haut-gauche et haut-droite : portrait carré encadré (« Face Set »).
- **Barre de vie de 12 segments, en plusieurs couches empilées** (rose → cyan → vert → jaune).
- Fine barre d'énergie dessous.
- **Emblème** au bout de la jauge : rouge par défaut, or quand le seuil est atteint.
- Pause au centre en haut. Pas de chrono ni de compteur de combo visible.
- **Team Battle** : bandeau de 3 mini-portraits sous la jauge principale, chacun avec une mini barre de vie verte et une mini barre d'énergie cyan.
  - Bordure cyan sur le combattant actif ; coéquipiers KO assombris.
- **Mêlée à plusieurs** : barres flottantes au-dessus des sprites ; flèches vertes ou rouges au bord de l'écran pour les combattants hors champ.

### Combat
- Passage fluide du sol au vol libre 2D (montée dans les nuages, dash diagonal avec un sillage conique).
- Boucle de jeu :
  - enchaînements de mêlée qui finissent par un smash d'éjection ;
  - poursuite aérienne par dash ou vanish dans le dos de l'adversaire ;
  - la charge d'énergie alimente les projectiles, les SP, les transformations et le bouton Étoile.
- **Transformations connectées en plein match** : changent le sprite, l'aura, les stats et les SP.
- Stats affichées à la sélection : HEALTH, KI, ATTACK, ENERGY, SPECIAL.
- Ressources : vie, énergie (et, selon certaines sources, une endurance consommée par le dash, le vanish et la garde : **non confirmé visuellement**).
- **Beam clash : absent du jeu actuel** (demandé par la communauté). Pour nous, c'est une **fonction qui nous démarque**.
- **IA Very Hard** : dash aérien agressif, vanish instantané, combos, punit les ouvertures.

### Rendu visuel
- Sprites compacts de style « pocket pixel », hauts de 1/5 à 1/7 de l'écran selon le zoom.
- Contour sombre de 1 px et ombrage à fort contraste.
- Auras dentelées animées en plusieurs frames, sphères et vagues d'énergie, disques, lasers.
- Caméra dynamique : zoom sur les échanges, montée vers les couches de nuages en parallaxe.
- **Impact** : flash, éclat radial blanc ou jaune, **hitstop**, petit zoom brusque de la caméra. Pas de cinématique plein écran : c'est le zoom et l'aura qui portent l'effet.

### Menus
- Sélection : grille de portraits 4×5 sur plusieurs pages, bouton aléatoire, 5 barres de stats.
- Sélection d'arène : 12 vignettes et un choix de musique.
- Boutique : pièces, personnages verrouillés.

---

## 3. Décisions validées

| # | Sujet | Décision |
|---|---|---|
| Q1 | Moteur | **Godot 4 (dernière 4.x stable) + GDScript**, dossier `shinobi_warriors`, PC (clavier, manette, tactile testable) + **APK Android** |
| Q2 | Physique | **Hybride** : sol + air (double ou triple saut, Chakra Dash 360° à tête chercheuse, piqué rapide ⮇, Kawarimi), **lévitation libre réservée au stade 3** |
| Q3 | Roster | **4 ninjas originaux × 3 stades** = 12 formes jouables |
| Q4 | Modes v1 | Duel 1v1, Team Tag 2v2 (Swap), Arcade, Survie, Entraînement, IA en 4 niveaux (Easy → Very Hard).<br>Tout est débloqué ; les Ryō sont comptés pour une future boutique cosmétique.<br>Mêlée simultanée et Tag 3v3 attendront la v2. |
| Q6 | Multijoueur local | **J1 contre J2 sur le même écran** dans tous les modes versus (Duel 1v1, Tag 2v2), dès la vertical slice. Voir §5.7. |
| Q5 | Identité | Titre « Shinobi Warriors: Dual Era », interface FR + EN, pixel art 16:9 à double contour (1 px sombre + 1 px clair), shaders d'aura, HUD de 12 segments avec emblème Sceau Doré, 4 arènes liées aux personnages |

---

## 4. Roster (12 formes) et arènes

### 4.1 Hayato Kazama — Ère des Pactes, porteur du Tigre des Tempêtes
- **Histoire** : orphelin des monastères des cimes, lié par pacte à *Byakko-Rai*, un fauve céleste scellé dans son bras tatoué.
- **Style** : corps-à-corps ultra-rapide, clones de bourrasque, sphères de pression d'air.
- **Stades** :
  1. *Shinobi des Bourrasques* : écharpe blanche, rafales azur.
  2. *Manteau du Tigre Blanc* : aura or-cyan, griffes d'air, vitesse accrue.
  3. *Cœur Supernova* : lévitation. Chaque coup brûle un pourcentage de la vie adverse ; en échange, il perd lentement sa propre vie.
- **Arène — Sanctuaire Suspendu de Kaza-Dake** : monastère aérien sur des pitons au-dessus d'une mer de nuages orageux, moulins géants, ponts de corde. Palette azur, ivoire et or.

### 4.2 Kurogane Shinonome — Ère des Pactes, dernier sabreur d'obsidienne
- **Histoire** : héritier d'un clan de forgerons-sabreurs anéanti. Sa pupille prismatique anticipe les coups et cristallise la foudre en verre volcanique.
- **Style** : escrime précise, éclairs pourpres, flammes noires vitrifiantes.
- **Stades** :
  1. *Lame du Crépuscule* : katana rapide, estocs foudroyants.
  2. *Pupille d'Obsidienne* : flammes de verre noir qui restent au sol et brûlent dans la durée, contre-attaque éclair.
  3. *Shogun Spectral* : lévitation. Un buste d'armure spectrale améthyste géant l'entoure ; ses entailles traversent tout l'écran.
- **Arène — Fonderie Brisée de Shinonome** : forge-citadelle en ruines dans une caldeira côtière, enclumes fendues, colonnes de basalte, pluie de cendres. Palette basalte, braise et améthyste.

### 4.3 Sora Kazama — Ère Néo-Astrale, rebelle au Stigmate d'Éclipse
- **Histoire** : descendant d'Hayato, cent ans plus tard, dans la mégalopole verticale d'Aether-Kyô. Un fragment d'étoile a gravé le Stigmate d'Éclipse dans sa paume.
- **Style** : sabre court rétractable, disques furtifs, vortex orbital.
- **Stades** :
  1. *Lame Urbaine* : projectiles d'éther furtifs, combos agiles.
  2. *Stigmate d'Éclipse V1* : runes cyan, absorption de projectiles (transformés en chakra), Vortex Orbital.
  3. *Monarque Stellaire V2* : lévitation, corne cristalline, téléportation sur sa lame lancée, pluie de lances stellaires.
- **Arène — Gare Céleste d'Aether-Kyô** : quai sur le toit d'une tour-pagode sous la pluie nocturne, hologrammes, trains suspendus en parallaxe. Palette indigo, cyan et magenta.

### 4.4 Veyron Kai — Ère Néo-Astrale, fugitif du Secteur-09
- **Histoire** : cobaye cyber-runique évadé de laboratoires sous-marins, avec un bras mécanique qui change de forme et un Stigmate d'Antimatière artificiel.
- **Style** : combattant lourd à mi-distance, canon cinétique, pieux, écrasement gravitationnel.
- **Stades** :
  1. *Sujet 09* : bras extensible qui brise la garde, décharges ambrées.
  2. *Surcharge d'Antimatière V1* : bouclier thermique qui absorbe, contre-rayon.
  3. *Séraphin du Vide V2* : lévitation, esquive courte par déphasage, monolithes de gravité.
- **Arène — Réacteur Abyssal Secteur-09** : salle engloutie sous un dôme de verre fissuré, faune bioluminescente, anneaux de plasma. Palette acier sombre, ambre et turquoise.

Convention : dans le code et les textes du jeu, on utilise uniquement les noms de cet univers.

---

## 5. Architecture technique (plan d'Antigravity + corrections de revue)

### 5.1 Projet Godot
- **Résolution** : interne de **640×360**, `stretch/mode = canvas_items`, `aspect = expand`, filtre de texture `Nearest`. L'image s'agrandit proprement ×2, ×3 et ×4.
- **Zoom caméra** : de 0.72× à 1.12×. Un zoom non entier déforme légèrement les pixels ; c'est un compromis assumé.
- **Logique** : toute la logique de combat tourne dans `_physics_process` à **60 ticks par seconde fixes**.
- **Entrées par joueur** : voir §5.7. Les combattants ne lisent **jamais** `Input` directement. Actions logiques :
  - déplacement : `move_*`, `jump`, `fast_drop` ;
  - attaque : `attack_melee`, `attack_projectile` ;
  - énergie et défense : `chakra_charge`, `guard_kawarimi`, `chakra_dash` ;
  - spéciales : `jutsu_sp1`, `jutsu_sp2`, `awaken_ultimate` ;
  - équipe : `tag_swap`.
- **Autoloads** : `GameState`, `LocaleManager` (FR/EN via `TranslationServer` et un CSV), `AudioManager`.
- **Sauvegarde** : `user://save_data.json` (langue, difficulté, record de Survie, Ryō).

### 5.2 Cœur du combat (correction n°1 : base technique obligatoire)
- **Machine à états** pour chaque combattant, un état par fichier : `Idle`, `Run`, `Jump`, `Fall`, `Dash`, `Attack`, `Guard`, `Hitstun`, `Blockstun`, `Launched`, `Kawarimi`, `Transform`, `Charge`, `Levitate`, `KO`.
  - `Fighter.gd` reste mince : physique, ressources et délégation aux états.
- **Movesets décrits par des données** : une `Resource` (`.tres`) par coup.
  - Animation, **frame data** (démarrage, frames actives, récupération).
  - Dégâts, hitstun, blockstun, vecteur de recul, coût en chakra, annulations possibles.
- **`FormData`** (`.tres`) par stade : spritesheet, couleur d'aura, 5 stats, liste de coups, droit de léviter.
- **Hitbox et hurtbox** : des rectangles (`Rect2`) décrits dans les données, testés à la main par un `CombatWorld`, à chaque tick, après le déplacement des combattants.
  - Les fenêtres actives d'une hitbox sont données en **ticks** dans le `MoveData`.
  - L'`AnimationPlayer` ne sert qu'à l'affichage.
  - Choix fait le 2026-12-09, à la place de `Area2D` : résultat **déterministe** (pas de décalage d'une frame dû au moteur physique) et testable sans affichage.
- **Un coup ne touche qu'une fois** : un registre « coup en cours → cibles déjà touchées » est remis à zéro à chaque nouveau coup.
- **Ordre d'un tick** : `InputRouter` (autoload, tourne en premier) → mise à jour des états et des déplacements des combattants → `CombatWorld.resolve_hits()` → caméra.
- **Invincibilité** au début du Kawarimi et pendant l'onde de choc de transformation.
- **Effets d'impact** : hitstop (gel des deux combattants, de 3 à 8 ticks selon la force du coup, avec un compteur par combattant), tremblement d'écran, flash blanc par shader.
- **Choc de Jutsu** : quand deux projectiles « majeurs » se rencontrent, zoom, jauge de duel et 2,5 s de *mash* ; l'explosion part vers le perdant.

### 5.3 Visuels et audio (corrections n°2 et n°3 : contenus provisoires remplaçables)
- `tools/generate_sprites.py` (Pillow) ne produit que des **placeholders** :
  - formes lisibles, couleurs de chaque stade, double contour ;
  - frames de 64×64, une ligne par animation.
- **Format d'atlas documenté et stable**, pour remplacer les PNG par du vrai pixel art (Aseprite ou LibreSprite) **sans toucher au code**.
- Audio : sons provisoires générés ou sons **CC0** (OpenGameArt, Freesound). Aucun nom de fichier audio n'est écrit en dur dans la logique : tout passe par `AudioManager`.

### 5.4 Interface
- `BattleHUD` : HUD décrit en section 2, avec l'emblème Sceau Doré et le bandeau Tag 2v2.
- `TouchControls` : disposition décrite en section 2, multitouch, masqué automatiquement quand une manette est détectée.
- Écrans : menu principal, sélection des ninjas (aperçu des 3 stades et des 5 stats), sélection d'arène, pause, résultats.

### 5.5 IA
- `AIController` produit les **mêmes inputs** qu'un joueur, qui passent par la même machine à états. L'IA ne triche pas sur la physique.
- Paramètres par niveau : temps de réaction, probabilité de garder, de faire un Kawarimi ou de poursuivre en dash, longueur des combos, gestion de la transformation, Swap en 2v2.

### 5.6 Android
- Correction n°5 : **dernière version 4.x stable** de Godot, avec **vérification SHA-512** des téléchargements. Installation dans `~/.local/` sans `sudo`.
- Export standard (sans Gradle), `arm64-v8a` + `armeabi-v7a`, paysage, package `com.dualera.shinobiwarriors`, signé avec la clé de debug.
- SDK déjà présent dans `~/Android/Sdk` (build-tools et platform 34). Il faudra ajouter la platform 35 si la version de Godot l'exige.

---

### 5.7 Multijoueur local (J1 contre J2, même écran)
Objectif : jouer à deux sur un seul PC, ou sur un seul téléphone avec des manettes.

- **`FighterInput`** : objet par combattant qui contient l'état des actions logiques à chaque tick, plus un **buffer d'inputs** (environ 8 frames).
  - Il est rempli soit par l'`InputRouter` (humain), soit par l'`AIController`.
  - Le combattant ne sait pas qui le contrôle.
- **`InputRouter`** (autoload) : relie les **périphériques** aux **slots joueur** (J1, J2).
  - Périphériques possibles : `keyboard_left`, `keyboard_right`, `joypad:<id>`, `touch`.
  - Lit les événements et remplit le `FighterInput` du slot concerné.
  - Gère le branchement et le débranchement des manettes à chaud (`Input.joy_connection_changed`). Une manette débranchée met le jeu en pause.
  - **À corriger à l'étape 1** : aujourd'hui, une manette débranchée libère son slot. Il faut plutôt garder le slot réservé, le marquer « déconnecté » (signal pour la pause), puis le reprendre automatiquement quand la même manette se rebranche.
- **Clavier partagé par défaut** :
  - J1 : déplacement `ZQSD` (AZERTY) ; actions `F G H` / `V B N` ; `T` (Étoile) ; `R` (Swap).
  - J2 : flèches ; actions `Num 4 5 6` / `Num 1 2 3` ; `Num 8` (Étoile) ; `Num 7` (Swap).
  - Les touches sont reconfigurables plus tard.
- **Écran « Appuie sur un bouton pour rejoindre »** avant la sélection : chaque joueur appuie sur un bouton de son périphérique pour prendre J1 ou J2.
  - Un slot sans humain est pris par l'IA.
- **Sélection des ninjas à deux curseurs**, comme en arcade.
- **Android** : J1 et J2 avec deux manettes Bluetooth, ou J1 en tactile et J2 à la manette. Pas de tactile partagé sur un téléphone, il n'y a pas la place.
- **Plus tard (v2)** :
  - coopération à deux contre l'IA (Survie en duo), qui demande deux combattants du même camp à l'écran en même temps, comme la mêlée simultanée ;
  - jeu en réseau local (deux téléphones sur le même Wi-Fi).

## 6. Ordre de construction (correction n°4 : pas de swarm tant que le cœur n'est pas validé)

| Étape | Contenu | Validation |
|---|---|---|
| **0. Bootstrap** | Godot installé et vérifié, `project.godot`, autoloads, **`InputRouter` + `FighterInput` avec 2 slots** et clavier partagé, structure de dossiers, test headless | `godot --headless` tourne sans erreur |
| **1. Vertical slice** | **Hayato** (3 stades), **Kaza-Dake**, Duel 1v1 **contre l'IA Normal ou contre J2 en local** (clavier partagé ou manettes), sur PC, avec un HUD minimal | **Ibrahim y joue** et valide les sensations (vitesse, impact, dash, Kawarimi, transformation) |
| 2. Tactile et APK | `TouchControls` + export APK de la slice | Test sur téléphone |
| 3. Roster | Kurogane, Sora, Veyron + leurs arènes | Tests headless des 12 formes + test manuel |
| 4. Modes | Tag 2v2, Arcade, Survie, Entraînement, menus complets, FR/EN | Parcours complet de chaque mode |
| 5. Polish | Choc de Jutsu, IA Very Hard, effets, audio, équilibrage | Tests manuels |

Le travail en parallèle (plusieurs agents) n'est autorisé qu'à partir de l'étape 3, une fois les interfaces `Fighter`, `MoveData` et `FormData` figées.

---

## 7. Organisation du travail

- **Claude Code = chef de projet et relecteur.** Il découpe les tâches, les envoie à Antigravity (`agy -p` dans ce dossier), relit les modifications, lance les tests et valide.
- **Antigravity = développeur.** Il exécute une tâche à la fois, en respectant `AGENTS.md`.
- **git** : un commit par tâche validée. Aucune modification hors de ce dossier.
- **Ibrahim** joue à chaque étape jouable et donne son avis.
