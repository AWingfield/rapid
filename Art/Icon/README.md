# App icon

Cut-paper castell at dusk: four tiers of castellers (3, 2, 1 and the enxaneta with a raised hand) in front of a gold paper sun, over the plaça rooftops. Same palette and die-cut edges as the style guide.

`make_icon.py` writes the SVGs (A = this icon; B and C are the other options). Render each at 1024 × 1024 with no transparency and no rounded corners; iOS masks the shape.

## Alternate icons

Players can earn five more icons in Trophies (App icon row). They live in the asset catalog as
`AppIcon-Night`, `AppIcon-Poster`, `AppIcon-Stack`, `AppIcon-Card` and `AppIcon-Speed`
(listed in `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`), with small `IconPreview-*` images for the
Trophies tiles. Sources are the round 3 riffs (2B night, 2C poster, 4A À stack, 4B castell card, 4C speed).
