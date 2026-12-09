# Avancement — Shinobi Warriors: Dual Era

Journal tenu par le coordinateur (Claude Code). Les détails sont dans `DESIGN.md` et l'historique git.

| Étape | Statut | Commit | Notes |
|---|---|---|---|
| Conception | ✅ | `4a8d9be`, `1361d3d`, `2abe91c` | DESIGN.md, multijoueur local, hitbox Rect2 |
| 0. Bootstrap | ✅ | `66a3bcd` | Godot 4.7.2 (SHA-512 vérifié), InputRouter/FighterInput, 64 tests |
| 1a. Cœur de combat | ✅ | `3778bb5` | 10 états, frame data Hayato S1, CombatWorld, caméra, 108 tests |
| 1b. Hayato 3 stades | ✅ | `f602b79` | charge, projectiles, SP, transformation, Kawarimi, lévitation, Supernova, 173 tests |
| 1c-1. Visuels des combattants | ✅ | `6b0f703` | sprites générés (3 stades, 22 animations), FighterVisual, shaders aura et hit-flash, 193 tests |
| 1c-2. Arène et HUD | ✅ | `3d61928` | Kaza-Dake en parallaxe, HUD 12 segments, Sceau Doré, police pixel, annonces, 237 tests. Capture : `docs/preview/battle_1c2.png` |
| 1d. IA et déroulé du match | ✅ | `0e03b2a` | Fait par Claude (Antigravity à court de crédits). IA 4 niveaux, intro, pause, K.O. ralenti, résultats et revanche, Ryō, menu J1/J2, couleur alternative de J2. 255 tests |
| 2. Tactile et APK | ✅ | (ce commit) | Fait par Claude. Joystick flottant (haut = saut), grille 2×3 + SP2, descente rapide, Étoile quand le chakra est plein ; APK arm64 testé sur Galaxy A55 ; menus centrés sur écran large ; bouton retour Android = pause. 275 tests |

## Façon de travailler
- Antigravity (`agy -p`, modèle `gemini-pro-orchestrator`, `--mode accept-edits`) est lancé depuis le **vrai chemin** `/home/ibrahim-tomota/Projects/Applications/shinobi_warriors`. `~/Documents/Projet` est un lien symbolique, et Antigravity refuse d'écrire à travers.
- Les autorisations sont données pour la session seulement (`--settings`) : commandes simples, aucun accès réseau, écriture limitée au dossier du jeu. Les réglages d'Antigravity d'Ibrahim interdisent `curl` et `gh` : les téléchargements sont faits par Claude.
- Après chaque tâche, Claude relit le code, lance `godot4 --headless --fixed-fps 60 --path . -s tests/run_tests.gd` (le `--fixed-fps 60` rend la suite 35 fois plus rapide : moins d'une seconde) et les scènes en headless (`--quit-after`), puis fait le commit.

## Relecture visuelle
- `godot4 --path . -s tools/capture_screenshot.gd -- <scene.tscn> <sortie.png> [frames]` ouvre une fenêtre quelques secondes et enregistre une capture.

## Points à reprendre plus tard
- Les scripts lancés avec `-s` (tests) ne voient pas les noms globaux des autoloads : `Battle.gd` et `Main.gd` les récupèrent par `get_node("/root/...")`.
- IA : réglages dans `data/ai/*.tres`. Elle réagit aux projectiles, mais ne peut pas garder un jab de 3 frames par réflexe (comme un humain). À affiner à l'équilibrage, en jouant contre elle.
- Menus : Échap, Start ou le bouton `||` mettent en pause ; une manette débranchée met en pause et la partie reprend quand on la rebranche.
- Les combattants commencent avec 50 de chakra (max/2), choix d'Antigravity pour les tests. À revoir à l'équilibrage.
- APK : `godot4 --headless --path . --export-debug "Android" dist/shinobi_warriors.apk` puis `~/Android/Sdk/platform-tools/adb install -r dist/shinobi_warriors.apk`. Clé de debug : `~/.android/debug.keystore` (réglée dans les paramètres de l'éditeur Godot).
- Tactile : J1 joue au tactile par défaut sur téléphone ; une manette Bluetooth qui rejoint prend J2.
