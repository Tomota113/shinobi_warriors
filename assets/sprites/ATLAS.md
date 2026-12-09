# Contrat d'atlas des sprites — Shinobi Warriors: Dual Era

Ce document définit le format stable des spritesheets, métadonnées JSON, effets visuels et portraits.
Tout remplacement ultérieur par du pixel art définitif (Aseprite / LibreSprite) doit respecter ce contrat pour fonctionner sans modifier le code Godot.

---

## 1. Spritesheets de combattants

- **Chemin PNG** : `assets/sprites/fighters/<fighter>_<form>.png` (correspondant à `FormData.id`, ex. `hayato_s1.png`).
- **Chemin JSON** : `assets/sprites/fighters/<fighter>_<form>.json` (même base de nom).
- **Format image** : PNG RGBA avec fond transparent.
- **Taille de frame** : `64×64` pixels.
- **Disposition** : **une ligne par animation** (`row` 0-indexé de haut en bas), frames successives de gauche à droite (`col` 0 à `frames - 1`).
- **Orientation** : personnage tourné vers la **droite** (`facing = 1`). Le moteur applique `flip_h` lorsque `facing = -1`.
- **Point d'ancrage** : les **pieds** au pixel **`(32, 60)`** dans chaque cellule `64×64` (marge de 4 px sous les pieds et marge latérale permettant aux shaders d'aura de déborder sans couper la frame).

### Format JSON

```json
{
  "frame_size": [64, 64],
  "anchor": [32, 60],
  "animations": {
    "idle": { "row": 0, "frames": 4, "fps": 8, "loop": true }
  }
}
```

### Animations obligatoires (22 lignes)

| Ligne (`row`) | Nom | Frames | FPS | Boucle (`loop`) | Usage |
|---|---|---|---|---|---|
| 0 | `idle` | 4 | 8 | `true` | Garde / attente au sol |
| 1 | `run` | 6 | 12 | `true` | Course au sol |
| 2 | `jump` | 2 | 10 | `false` | Saut montant (`velocity.y < 0`) |
| 3 | `fall` | 2 | 10 | `true` | Chute en l'air (`velocity.y >= 0`) |
| 4 | `dash` | 3 | 14 | `false` | Chakra Dash 360° |
| 5 | `jab` | 3 | 16 | `false` | 1er coup du combo |
| 6 | `jab2` | 3 | 16 | `false` | 2e coup du combo |
| 7 | `kick` | 3 | 15 | `false` | 3e coup du combo |
| 8 | `finisher` | 4 | 14 | `false` | 4e coup du combo |
| 9 | `smash` | 4 | 14 | `false` | Smash d'éjection |
| 10 | `air_attack` | 3 | 15 | `false` | Attaque aérienne |
| 11 | `dash_attack` | 3 | 15 | `false` | Attaque en dash |
| 12 | `throw` | 3 | 14 | `false` | Lancer de projectile rapide |
| 13 | `sp` | 4 | 14 | `false` | Techniques spéciales (SP1, SP2, Ultime) |
| 14 | `guard` | 1 | 8 | `false` | Garde et Blockstun |
| 15 | `hitstun` | 2 | 12 | `false` | Coup subi au sol / en l'air |
| 16 | `launched` | 2 | 10 | `true` | Projection en l'air (`Launched`) |
| 17 | `ko` | 2 | 6 | `false` | Mise KO au sol |
| 18 | `charge` | 4 | 12 | `true` | Charge de chakra |
| 19 | `transform` | 4 | 10 | `false` | Transformation de stade |
| 20 | `levitate` | 4 | 8 | `true` | Lévitation libre (stade 3) |
| 21 | `kawarimi` | 2 | 14 | `false` | Permutation |

---

## 2. Effets visuels (`assets/sprites/fx/`)

Chaque effet est composé d'une paire `<nom>.png` + `<nom>.json` sur 1 ligne (`row: 0`, animation `"play"`, 4 frames).

| Fichier | Taille frame | Ancrage | Frames | FPS | Boucle | Description |
|---|---|---|---|---|---|---|
| `rafale_orb` | `32×32` | `[16, 16]` | 4 | 16 | `true` | Boule de rafale (projectile rapide, teintable) |
| `major_wave` | `48×48` | `[24, 24]` | 4 | 14 | `true` | Vague majeure (projectile SP tourné à droite) |
| `hit_spark` | `32×32` | `[16, 16]` | 4 | 20 | `false` | Étincelle d'impact radiale blanc et jaune |
| `kawarimi_log` | `48×48` | `[24, 44]` | 4 | 10 | `false` | Rondin de bois + nuage « POOF » |
| `transform_wave` | `96×96` | `[48, 48]` | 4 | 14 | `false` | Onde de choc radiale de transformation |

---

## 3. Portraits (« Face Set »)

- **Chemin** : `assets/sprites/portraits/<fighter>_<form>.png` (ex. `hayato_s1.png`).
- **Taille** : `48×48` pixels, PNG RGBA fond transparent.
- **Style** : buste/visage orienté légèrement vers la droite, ombrage 2 tons et double contour (`1 px` `#0d101a` puis `1 px` `#f8fafc`).
