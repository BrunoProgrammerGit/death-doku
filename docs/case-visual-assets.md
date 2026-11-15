# Case visual asset contract

The backend stores stable asset IDs in MongoDB. It must not store Godot
`res://` paths or image bytes. The Godot client resolves IDs through
`data/case_visual_catalog.gd`; adding or renaming an asset ID requires updating
that catalog and exporting the game again.

## Case response

`GET /casos/cases/{id}` may include these optional visual fields:

```json
{
  "visuals": {
    "backgroundId": "background.home.finca",
    "floorId": "floor.grass.center"
  },
  "cells": [
    {
      "x": 0,
      "y": 0,
      "occupable": true,
      "type": "ROOM",
      "name": "Patio",
      "visual": {
        "floorId": "floor.grass.corner.top_left",
        "obstacleId": null
      }
    },
    {
      "x": 1,
      "y": 0,
      "occupable": false,
      "type": "FIXED_OBJECT",
      "name": "Arbusto",
      "visual": {
        "floorId": "floor.grass.center",
        "obstacleId": "obstacle.bush"
      }
    }
  ],
  "characters": [
    {
      "id": "personaje-01",
      "name": "Elena Cruz",
      "role": "SUSPECT",
      "description": "Testigo del caso",
      "visualId": "character.woman.mujer1"
    }
  ]
}
```

The sample shows only two cells for brevity. A real case must provide exactly
`rows * columns` cells, with one unique coordinate per cell. Coordinates are
zero-based, with `(0, 0)` at the top-left. `occupable` remains authoritative:
an obstacle or a visual ID does not change whether a character can be placed.

`visuals.floorId` is the fallback floor tile for cells without their own
`visual.floorId`. `visuals.backgroundId` selects a full-scene background.
`cells[].visual.obstacleId` is nullable. Character `visualId` is separate from
the character's database `id`.

The existing case DTO mapper should explicitly copy these visual fields. It
must continue to omit `solution` and `hints`; those are handled only by their
respective endpoints.

## Available catalog IDs

Use the exact IDs in `data/case_visual_catalog.gd`. Current groups include:
The previous character and obstacle IDs have been replaced; the backend must
send the IDs listed below for these images to render.

- Floors: `floor.snow.*`, `floor.soil.*`, `floor.stone.*`, `floor.grass.*`
- Obstacles: `obstacle.carpet`, `obstacle.carpet.double`, `obstacle.bush`,
  `obstacle.box`, `obstacle.car`, `obstacle.car.double`, `obstacle.bookcase`,
  `obstacle.statue`, `obstacle.table`, `obstacle.table.double`,
  `obstacle.plant`, `obstacle.armchair`, and `obstacle.television`
- Characters: `character.man.hombre1` through `character.man.hombre5` and
  `character.woman.mujer1` through `character.woman.mujer5`

The repository currently has no full-scene background images. The
`background.*` IDs in the catalog are reserved and resolve only after the
matching files are added under `Imagenes/Fondos/`. Until then, the interface
uses its category tint fallback. Do not assign those background IDs to
published cases until the corresponding files are included in the web export.
