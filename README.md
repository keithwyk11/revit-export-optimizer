# Revit Export Optimizer for AutoCAD

![Revit Export Optimizer for AutoCAD](social-preview.png)

An AutoLISP utility that audits and cleans DWG geometry so AutoCAD drawings are "Revit-Ready" before they are linked into Revit.

## The problem

AutoCAD drawings often carry tiny floating-point coordinate errors and slightly slanted, near off-axis linework. These defects are almost invisible in AutoCAD but cause real problems in Revit and when geometry is round-tripped between the two. Finding them by eye across a whole drawing is impractical.

## How it works

The utility provides three commands. The design principle is audit before cleanup: checking never modifies your original geometry — it works on copies.

- **`CHECK_REVIT`** — audits all eligible geometry. Slanted lines and polylines are copied onto the `REVIT_AUDIT_Slanted` layer in red, with an angular dimension showing the deviation. Geometry with decimal coordinate residue is copied onto `REVIT_AUDIT_Decimals` in yellow, and a corrected preview is generated on `REVIT_CORRECTION_Decimals`.
- **`CLEANUP_REVIT`** — rounds eligible geometry (line endpoints, polyline vertices, arc/circle centres, and block definition geometry) to integer coordinates.
- **`EXCLUDE_FIX`** — lets you select intended diagonals and curves and marks them blue; blue entities are always skipped by both the audit and the cleanup, so deliberate geometry is protected.

Version 2 adds frozen-layer awareness: entities on frozen layers are ignored by both `CHECK_REVIT` and `CLEANUP_REVIT`.

## How to use

1. In AutoCAD, load `RevitExportOptimizer_v2.lsp` (for example with `APPLOAD`). A startup banner lists the commands and the audit/correction layers.
2. Run `CHECK_REVIT` to see what the audit finds, review the flagged copies, then run `CLEANUP_REVIT` when you are ready to round coordinates.
3. Use `EXCLUDE_FIX` first on any geometry that must not be touched.

## Version

This is v2. The v1 file is not included in this showcase; the full "how it works" record and per-version history, including what changed in v2, are in [CHANGELOG.md](CHANGELOG.md).

---

© Keith Wong. All rights reserved. Published for viewing only — for use or licensing, contact The BIM Catalyst.
