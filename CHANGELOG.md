# Revit Export Optimizer for AutoCAD — How It Works and Version History

An AutoLISP utility that audits and cleans DWG geometry so AutoCAD drawings are "Revit-Ready." Aimed at architectural drafters, BIM managers, and CAD/Revit coordination users who need to detect and correct small decimal coordinate errors and nearly off-axis linework before drawings are linked into Revit. It provides three commands: `CHECK_REVIT` audits and creates diagnostic/correction copies, `CLEANUP_REVIT` rounds eligible geometry to integer coordinates, and `EXCLUDE_FIX` protects intended diagonals and curves by marking them blue.

## How it works

- **Purpose and problem:** AutoCAD drawings often contain tiny floating-point coordinate errors and slightly slanted lines that cause problems in Revit or when round-tripping geometry. The tool detects these issues, auto-corrects decimal coordinate errors, and flags off-axis linework for manual review.
- **Inputs:** The active AutoCAD drawing. The tool processes entity types `LINE`, `LWPOLYLINE`, `INSERT`, `ARC`, `CIRCLE`, `SOLID`, and `HATCH` depending on the command. `EXCLUDE_FIX` accepts a user selection set. There are no external file inputs.
- **Key operations:** AutoLISP/Visual LISP functions including `ssget`, `entget`, `entmod`, `entmake`, `entnext`, `entupd`, `tblsearch`, `tblobjname`, `vl-remove-if-not`, `mapcar`, `subst`, `append`, `assoc`, `cons`, `logand`, `angle`, `rem`, `polar`, and `distance`. It edits DXF group codes: `0` entity type, `8` layer, `10`/`11` geometric points, `62` colour, `70` layer flags, and `2` block name. It calls native AutoCAD commands `_.copy` and `_.dimangular`. It creates layers: `REVIT_AUDIT_Slanted`, `REVIT_AUDIT_Decimals`, and `REVIT_CORRECTION_Decimals`. It also sets dimension variables `DIMDEC`, `DIMADEC`, and `DIMZIN`.
- **Workflow:**
  1. Loading the file prints a startup dashboard listing the commands and audit/correction layers.
  2. `CHECK_REVIT` creates the audit/correction layers if they do not already exist.
  3. `CHECK_REVIT` selects all eligible geometry in the drawing with `ssget "_X"`.
  4. It skips blue-coloured entities and, in v2, entities on frozen layers using `_is_layer_frozen`.
  5. It checks `LINE` and `LWPOLYLINE` geometry for off-axis angles within a small angular threshold; otherwise it checks non-slanted lines and polylines for decimal coordinate residues greater than `1e-4`.
  6. For flagged objects, it copies them in place, assigns them to the appropriate audit layer, and colours them red for slanted or yellow for decimal issues. For decimal issues, it also creates a corrected copy on `REVIT_CORRECTION_Decimals` using `_process_geometry`. For slanted lines, it places an angular dimension on the audit layer.
  7. `CLEANUP_REVIT` selects all eligible geometry, skips blue/frozen objects, rounds line endpoints, lightweight polyline vertices, and arc/circle centres to integer coordinates, and processes block definitions once via `entnext`.
  8. `EXCLUDE_FIX` lets the user select objects and changes their colour to blue (`62 . 5`) so cleanup/audit will ignore them.
- **Outputs:** In-drawing diagnostic copies on `REVIT_AUDIT_Slanted` and `REVIT_AUDIT_Decimals`, corrected preview geometry on `REVIT_CORRECTION_Decimals`, angular dimensions for slanted lines, modified block geometry, and command-line count summaries.

## Version history

### v1

- **Development focus:** Initial release of the AutoCAD LISP utility for auditing slanted lines and messy decimal coordinates and for rounding eligible geometry.
- **Improvements:** Initial implementation includes `EXCLUDE_FIX`, `CLEANUP_REVIT`, `CHECK_REVIT`, `_round`, and `_process_geometry`. It creates the three audit/correction layers, copies flagged objects to audit layers, creates corrected decimal copies, adds angular dimensions for slanted lines, and processes nested block geometry.
- **Bugs fixed:** None (initial release).

### v2

- **Development focus:** Added frozen-layer awareness so audit and cleanup commands ignore geometry on frozen layers, plus author/employer attribution in the header and startup banner.
- **Improvements:** Added `_is_layer_frozen`, which uses `tblsearch` and checks layer flag bit 1 with `logand`. `CHECK_REVIT` and `CLEANUP_REVIT` now read each entity's layer and skip entities on frozen layers. The command prompts and startup notes were updated to advertise the frozen-layer behaviour.
- **Bugs fixed:** Delta not determinable from the evidence provided.
