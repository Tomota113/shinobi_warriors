# Règles pour les agents (Antigravity, Claude Code)

1. Lis `DESIGN.md` avant toute tâche. C'est la source de vérité. Si une demande le contredit, signale-le au lieu d'improviser.
2. Une tâche à la fois, et uniquement celle qu'on t'a donnée. Pas de fonctionnalité en plus, pas de swarm ni de sous-agents en parallèle sans demande explicite.
3. Ne modifie rien en dehors de ce dossier, sauf l'installation de Godot dans `~/.local/`, et seulement si la tâche la demande.
4. Godot 4 + GDScript **typé** (`var x: int`, fonctions avec types de retour). Une classe par fichier. Pas de code mort ni de TODO vagues.
5. Respecte l'architecture de `DESIGN.md` §5 :
   - machine à états par fichier ;
   - coups et formes en Resources `.tres` ;
   - hitbox et hurtbox en `Area2D` pilotées par l'`AnimationPlayer` ;
   - logique dans `_physics_process`.
6. Assets générés = placeholders. Respecte le format d'atlas documenté pour qu'ils restent remplaçables.
7. Avant de rendre la main :
   - lance `godot --headless --path . --quit` (aucune erreur de parsing) et les tests avec `godot4 --headless --fixed-fps 60 --path . -s tests/run_tests.gd` ;
   - donne la liste des fichiers créés ou modifiés et le résultat des tests.
8. Ne fais pas de commit git : c'est le relecteur qui commit après validation.
9. Dans le code et les textes du jeu, utilise uniquement les noms de l'univers de `DESIGN.md` §4.
