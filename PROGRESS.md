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
| 1d. IA et déroulé du match | ⏳ | | IA (4 niveaux), intro, pause, résultats et revanche, portrait J2, couleur alternative de J2 |

## Façon de travailler
- Antigravity (`agy -p`, modèle `gemini-pro-orchestrator`, `--mode accept-edits`) est lancé depuis le **vrai chemin** `/home/ibrahim-tomota/Projects/Applications/shinobi_warriors`. `~/Documents/Projet` est un lien symbolique, et Antigravity refuse d'écrire à travers.
- Les autorisations sont données pour la session seulement (`--settings`) : commandes simples, aucun accès réseau, écriture limitée au dossier du jeu. Les réglages d'Antigravity d'Ibrahim interdisent `curl` et `gh` : les téléchargements sont faits par Claude.
- Après chaque tâche, Claude relit le code, lance `godot4 --headless --path . -s tests/run_tests.gd` et les scènes en headless (`--quit-after`), puis fait le commit.

## Relecture visuelle
- `godot4 --path . -s tools/capture_screenshot.gd -- <scene.tscn> <sortie.png> [frames]` ouvre une fenêtre quelques secondes et enregistre une capture.

## Points à reprendre plus tard
- `Battle.gd` accède à `InputRouter` avec `call()` plutôt que par l'autoload typé : à nettoyer.
- Les combattants commencent avec 50 de chakra (max/2), choix d'Antigravity pour les tests. À revoir à l'équilibrage.
