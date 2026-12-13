# Shinobi Warriors: Dual Era

Jeu de combat 2D pixel art nerveux et aérien développé avec **Godot 4.7.2** et **GDScript** pour PC (clavier, manette) et Android (commandes tactiles et export APK `arm64-v8a`), dans un univers shinobi à deux époques : l'**Ère des Pactes** et l'**Ère Néo-Astrale**.

## Aperçus

| Combat | Menu principal | Commandes tactiles Android |
|---|---|---|
| ![Combat](docs/preview/battle_1d.png) | ![Menu principal](docs/preview/main_menu_1d.png) | ![Commandes tactiles Android](docs/preview/phone_touch_2.png) |

## Fonctionnalités

- **Moteur de combat déterministe (60 ticks/s)** : résolution manuelle des hitboxes/hurtboxes `Rect2` dans `CombatWorld`, machine à états complète, *hitstop*, shaders d'aura et flash d'impact.
- **Hayato Kazama (3 stades)** : *Shinobi des Bourrasques*, *Manteau du Tigre Blanc* et *Cœur Supernova* (lévitation), avec Kawarimi, Chakra Dash 360°, projectiles, techniques SP1/SP2 et Sceau Doré.
- **Arène & HUD** : *Sanctuaire Suspendu de Kaza-Dake* en parallaxe, HUD à 12 segments multi-couches, police pixel personnalisée et annonces de match.
- **Multijoueur local & IA** : mode J1 contre J2 sur le même écran (clavier partagé ou manettes avec gestion du débranchement à chaud) et IA sur 4 niveaux (`Easy` à `Very Hard`).
- **Support Android** : joystick flottant, grille tactile 2×3 + SP2, descente rapide, bouton Étoile quand le chakra est plein, et export APK `arm64-v8a` testé sur appareil physique.
- **Suite de tests** : 275 tests automatisés en mode headless.

## Commandes

| Joueur / Plateforme | Déplacement | Actions | Spéciales / Étoile | Swap |
|---|---|---|---|---|
| **Clavier J1** | `ZQSD` | `F`, `G`, `H` / `V`, `B`, `N` | `T` | `R` |
| **Clavier J2** | Flèches | `Num 4`, `5`, `6` / `Num 1`, `2`, `3` | `Num 8` | `Num 7` |
| **Manette** | Stick / Croix | Boutons d'action standards | Bouton Ultime | Tag / Swap |
| **Tactile Android** | Joystick flottant gauche | Grille tactile droite 2×3 | Bouton Étoile | Bouton Swap |

- **Pause** : `Échap`, `Start`, bouton `||` à l'écran ou bouton Retour Android.

## Lancement, tests et export Android

```bash
# Lancer le jeu
godot4 --path .

# Exécuter les 275 tests headless
godot4 --headless --fixed-fps 60 --path . -s tests/run_tests.gd

# Exporter l'APK Android de debug
godot4 --headless --path . --export-debug "Android" dist/shinobi_warriors.apk
```

## Documentation et structure

- [DESIGN.md](DESIGN.md) : document de conception complet (roster, physique, architecture, contrôles).
- [PROGRESS.md](PROGRESS.md) : journal d'avancement et notes techniques.

```text
.
├── project.godot       # Configuration Godot (640×360, autoloads, rendu Nearest)
├── scenes/             # Scènes principales, arènes et écrans d'interface
├── scripts/            # Logique de combat, états, IA, entrées et autoloads
├── data/               # Ressources (.tres) : formes, coups et profils d'IA
├── assets/             # Spritesheets, shaders et ressources audio
├── locale/             # Traductions FR / EN
├── tests/              # Suite de tests headless (tests/run_tests.gd)
└── tools/              # Utilitaires (génération de sprites et captures)
```

## Licence

Ce projet est distribué sous licence [MIT](LICENSE).
