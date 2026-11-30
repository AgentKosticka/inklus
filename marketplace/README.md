# Inklus Marketplace

The marketplace distributes freely licensed paper templates, color palettes, and stickers. This directory is the source for the standalone marketplace repository. Inklus downloads its catalog through jsDelivr at the URL defined by `MarketplaceService.defaultBaseUrl`. The bundled catalog is available offline.

## Publish a pack

1. Fork the marketplace repository and create `packs/<id>/manifest.json`. Use lowercase letters, numbers, and hyphens in the ID.
2. Put the pack's images in the same directory. Use PNG, JPEG, or WebP. The limits are 5 MB per image and 20 MB per pack.
3. Run `dart pub get` and `dart run bin/build_catalog.dart --check`.
4. Open a pull request. The marketplace workflow generates `catalog.json` after the changes reach `main`.

The catalog includes file sizes and SHA-256 checksums. Inklus checks both when installing a pack. Edit the manifest and source assets directly.

- **Templates** use parameters or a background image. Supported parameter types include `blank`, `sheet`, `ruled`, `grid`, `dots`, `music`, `planner`, and `habit`. See the [classic notebook pack](packs/cuadernos-clasicos/manifest.json).
- **Palettes** contain 2–16 colors in `#RRGGBB` format. See the [high-contrast palette](packs/paleta-contraste/manifest.json).
- **Stickers** use transparent PNGs. See the [study sticker pack](packs/stickers-estudio/manifest.json).

Submit original or freely licensed work under CC0-1.0, CC-BY-4.0, or CC-BY-SA-4.0. Packs must exclude trademarks, offensive content, and personal information. For copyright removal, open an issue with the `retirada` label.
