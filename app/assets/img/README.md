# Image Assets Audit & Compression Policy

- `poses/` (**279** WebP files, `9,718.2 KB`): Verified with Pillow recompression (`q=76`); already well-compressed (`0` files shrink ≥20%). Note: `h25-2.webp` is MD5-identical to `h25-1.webp` (`41,742 B`).
- `decor/` (**27** WebP files, `716.9 KB`): Verified with Pillow (`q=78`, `method=4`); `0` files shrink ≥20% (`0.0 KB` potential savings).
- `islands/` (**24** files, `1,023.9 KB`) & `trees/` (**60** files, `1,015.4 KB`): Keep `cacheWidth` / `cacheHeight` sized to display dimensions when adding new `Image.asset` widgets.
- `drawer_brand_mark.png`: Renamed from `embedded-a0c6a4bf15ad.png` (`#45`).
- `nav_bog.webp`: Removed via `DELETE.txt` (`#70`).
