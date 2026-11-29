;;; ===========================================================================
;;; Created by Keith Wong  |  The BIM Catalyst
;;; ===========================================================================
;;; REVIT EXPORT OPTIMIZER FOR AUTOCAD
;;; ---------------------------------------------------------------------------
;;; A professional utility for architectural drafting to ensure DWG files
;;; are perfectly "Revit-Ready" by fixing precision and orientation errors.
;;; ===========================================================================

(defun c:EXCLUDE_FIX (/ ss i ent)
  (princ "\n[EXCLUDE_FIX] Select intended diagonals or curves to PROTECT from the cleaner: ")
  (if (setq ss (ssget '((0 . "LINE,LWPOLYLINE,INSERT,ARC,CIRCLE"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq ent (entget (ssname ss i)))
        (if (assoc 62 ent)
          (setq ent (subst (cons 62 5) (assoc 62 ent) ent))
          (setq ent (append ent (list (cons 62 5))))
        )
        (entmod ent)
        (setq i (1+ i))
      )
      (princ (strcat "\n" (itoa i) " objects marked Blue (Excluded). They will not be modified by CLEANUP_REVIT."))
    )
  )
  (princ)
)

;; Robust Rounding Function
;; Snaps to nearest integer: 15179.9999 -> 15180.0
(defun _round (n)
  (fix (+ n (if (minusp n) -0.5 0.5)))
)

;; Helper function to check if a layer is frozen
(defun _is_layer_frozen (layname / laydata)
  (setq laydata (tblsearch "LAYER" layname))
  (if laydata
    (= (logand (cdr (assoc 70 laydata)) 1) 1)
    nil
  )
)

;; Helper function to round coordinates
(defun _process_geometry (ent tolerance / p1 p2 new-p1 new-p2 etype modified)
  (setq etype (cdr (assoc 0 ent)) modified nil)
  (cond 
    ((= etype "LINE")
      (progn
        (setq p1 (cdr (assoc 10 ent)))
        (setq p2 (cdr (assoc 11 ent)))
        
        ;; Rounding to nearest integer
        (setq new-p1 (list (float (_round (car p1))) (float (_round (cadr p1))) (float (_round (caddr p1)))))
        (setq new-p2 (list (float (_round (car p2))) (float (_round (cadr p2))) (float (_round (caddr p2)))))

        ;; Check if any change occurred (using a tighter tolerance for comparison)
        (if (or (not (equal p1 new-p1 1e-6)) (not (equal p2 new-p2 1e-6)))
          (progn
            (setq ent (subst (cons 10 new-p1) (assoc 10 ent) ent))
            (setq ent (subst (cons 11 new-p2) (assoc 11 ent) ent))
            (setq modified t)
          )
        )
      )
    )
    ((= etype "LWPOLYLINE")
      (progn
        (setq new-ent '())
        (foreach item ent
          (if (= (car item) 10)
            (progn
              (setq p1 (cdr item))
              (setq new-p1 (list (float (_round (car p1))) (float (_round (cadr p1)))))
              (if (not (equal p1 new-p1 1e-6)) (setq modified t))
              (setq new-ent (append new-ent (list (cons 10 new-p1))))
            )
            (setq new-ent (append new-ent (list item)))
          )
        )
        (if modified (setq ent new-ent))
      )
    )
    ((or (= etype "ARC") (= etype "CIRCLE"))
      (progn
        (setq p1 (cdr (assoc 10 ent)))
        (setq new-p1 (list (float (_round (car p1))) (float (_round (cadr p1))) (float (_round (caddr p1)))))
        (if (not (equal p1 new-p1 1e-6))
          (progn
            (setq ent (subst (cons 10 new-p1) (assoc 10 ent) ent))
            (setq modified t)
          )
        )
      )
    )
  )
  (if modified
    (progn
      ;; Set color to ByLayer for correction preview/result
      (if (assoc 62 ent) (setq ent (subst (cons 62 256) (assoc 62 ent) ent)) (setq ent (append ent (list (cons 62 256)))))
      ent
    )
    nil
  )
)

(defun c:CLEANUP_REVIT (/ ss i ent tolerance color bname blk_ent mod_count blk_mod_count processed_blocks new_ent layname)
  (princ "\n[CLEANUP_REVIT] Correcting decimal precision (skipping frozen layers)...")
  (setq mod_count 0 blk_mod_count 0 processed_blocks '())
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,INSERT,ARC,CIRCLE"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq ent (entget (ssname ss i)))
        (setq color (cdr (assoc 62 ent)))
        (setq layname (cdr (assoc 8 ent)))
        
        ;; Check if excluded (Blue) or on a Frozen Layer
        (if (and (/= color 5) (not (_is_layer_frozen layname)))
          (progn
            (if (= (cdr (assoc 0 ent)) "INSERT")
              (progn
                (setq bname (cdr (assoc 2 ent)))
                (if (not (member bname processed_blocks))
                  (progn
                    (setq blk_ent (entnext (tblobjname "BLOCK" bname)))
                    (while blk_ent
                      (setq new_ent (_process_geometry (entget blk_ent) 0.0))
                      (if new_ent (progn (entmod new_ent) (setq blk_mod_count (1+ blk_mod_count))))
                      (setq blk_ent (entnext blk_ent))
                    )
                    (setq processed_blocks (cons bname processed_blocks))
                  )
                )
                (entupd (ssname ss i))
              )
              (progn
                (setq new_ent (_process_geometry ent 0.0))
                (if new_ent (progn (entmod new_ent) (setq mod_count (1+ mod_count))))
              )
            )
          )
        )
        (setq i (1+ i))
      )
      (princ (strcat "\nCleanup Finished:"
                     "\n - " (itoa mod_count) " objects rounded to integers."
                     "\n - " (itoa blk_mod_count) " nested objects corrected."))
    )
  )
  (princ)
)

(defun c:CHECK_REVIT (/ ss i ent p1 p2 ang is-off-axis is-messy-decimal tolerance color etype midpt ortho-p2 r-ang plist j target-layer corr-layer corr-color new_ent processed_ent dim_ent layname)
  (princ "\n[CHECK_REVIT] Auditing issues (ignoring frozen layers)...")
  
  (setq precision_tolerance 1e-6)
  (setq angle_threshold (/ (* 5.0 pi) 180.0))
  
  ;; Initialize Layers
  (foreach lay '(("REVIT_AUDIT_Slanted" 1 "Continuous")
                 ("REVIT_AUDIT_Decimals" 2 "Dashed")
                 ("REVIT_CORRECTION_Decimals" 130 "Continuous"))
    (if (not (tblsearch "LAYER" (car lay)))
      (entmake (list '(0 . "LAYER") 
                     '(100 . "AcDbSymbolTableRecord") 
                     '(100 . "AcDbLayerTableRecord") 
                     (cons 2 (car lay)) 
                     '(70 . 0) 
                     (cons 62 (cadr lay)) 
                     (cons 6 (caddr lay))))
    )
  )
  
  (setvar "DIMDEC" 6)
  (setvar "DIMADEC" 6)
  (setvar "DIMZIN" 0)

  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,INSERT,ARC,CIRCLE,SOLID,HATCH"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq ent (entget (ssname ss i)))
        (setq etype (cdr (assoc 0 ent)))
        (setq color (cdr (assoc 62 ent)))
        (setq layname (cdr (assoc 8 ent)))
        (setq target-layer nil)
        
        ;; Process only if not excluded (Blue) AND not on a Frozen layer
        (if (and (/= color 5) (not (_is_layer_frozen layname)))
          (progn
            (setq is-off-axis nil is-messy-decimal nil)
            
            ;; Check for Slanted
            (cond 
              ((= etype "LINE")
                (progn
                  (setq p1 (cdr (assoc 10 ent)))
                  (setq p2 (cdr (assoc 11 ent)))
                  (setq ang (angle p1 p2))
                  (setq r-ang (rem ang (/ pi 2.0)))
                  (if (> r-ang (/ pi 4.0)) (setq r-ang (abs (- r-ang (/ pi 2.0)))))
                  (if (and (> (abs r-ang) precision_tolerance) (<= (abs r-ang) angle_threshold))
                    (setq is-off-axis t)
                  )
                )
              )
              ((= etype "LWPOLYLINE")
                (progn
                  (setq plist (mapcar 'cdr (vl-remove-if-not '(lambda (x) (= (car x) 10)) ent)))
                  (setq j 0)
                  (while (and (not is-off-axis) (< j (1- (length plist))))
                    (setq p1 (nth j plist))
                    (setq p2 (nth (1+ j) plist))
                    (setq ang (angle p1 p2))
                    (setq r-ang (rem ang (/ pi 2.0)))
                    (if (> r-ang (/ pi 4.0)) (setq r-ang (abs (- r-ang (/ pi 2.0)))))
                    (if (and (> (abs r-ang) precision_tolerance) (<= (abs r-ang) angle_threshold))
                      (setq is-off-axis t)
                    )
                    (setq j (1+ j))
                  )
                )
              )
            )

            ;; Check for Decimals (if not already flagged as slanted)
            (if (not is-off-axis)
              (cond 
                ((= etype "LINE")
                  (foreach pt (list (cdr (assoc 10 ent)) (cdr (assoc 11 ent)))
                    (if (or (> (abs (- (car pt) (float (_round (car pt))))) 1e-4)
                            (> (abs (- (cadr pt) (float (_round (cadr pt))))) 1e-4))
                      (setq is-messy-decimal t)
                    )
                  )
                )
                ((= etype "LWPOLYLINE")
                  (foreach pt (mapcar 'cdr (vl-remove-if-not '(lambda (x) (= (car x) 10)) ent))
                    (if (or (> (abs (- (car pt) (float (_round (car pt))))) 1e-4)
                            (> (abs (- (cadr pt) (float (_round (cadr pt))))) 1e-4))
                      (setq is-messy-decimal t)
                    )
                  )
                )
              )
            )
            
            (if is-off-axis 
              (setq target-layer "REVIT_AUDIT_Slanted")
              (if is-messy-decimal (setq target-layer "REVIT_AUDIT_Decimals" corr-layer "REVIT_CORRECTION_Decimals" corr-color 130))
            )

            (if target-layer
              (progn
                ;; Audit Copy
                (command "_.copy" (ssname ss i) "" "0,0,0" "0,0,0")
                (setq ent (entget (entlast)))
                (setq ent (subst (cons 8 target-layer) (assoc 8 ent) ent))
                (if (assoc 62 ent)
                  (setq ent (subst (cons 62 (if (= target-layer "REVIT_AUDIT_Slanted") 1 2)) (assoc 62 ent) ent))
                  (setq ent (append ent (list (cons 62 (if (= target-layer "REVIT_AUDIT_Slanted") 1 2)))))
                )
                (entmod ent)
                
                ;; Correction Copy (Decimals only)
                (if (= target-layer "REVIT_AUDIT_Decimals")
                  (progn
                    (command "_.copy" (ssname ss i) "" "0,0,0" "0,0,0")
                    (setq new_ent (entget (entlast)))
                    (setq processed_ent (_process_geometry new_ent 0.0))
                    (if processed_ent (setq new_ent processed_ent))
                    (setq new_ent (subst (cons 8 corr-layer) (assoc 8 new_ent) new_ent))
                    (if (assoc 62 new_ent)
                      (setq new_ent (subst (cons 62 corr-color) (assoc 62 new_ent) new_ent))
                      (setq new_ent (append new_ent (list (cons 62 corr-color))))
                    )
                    (entmod new_ent)
                  )
                )

                ;; Angular Deviation Dims
                (if (and is-off-axis (= etype "LINE"))
                  (progn
                    (setq p1 (cdr (assoc 10 ent)) p2 (cdr (assoc 11 ent)))
                    (setq ang (angle p1 p2))
                    (setq midpt (list (/ (+ (car p1) (car p2)) 2.0) (/ (+ (cadr p1) (cadr p2)) 2.0)))
                    (setq ortho-p2 (polar p1 
                                          (cond 
                                            ((or (< (abs ang) 0.785) (> (abs ang) 5.497)) 0.0)
                                            ((and (> (abs ang) 0.785) (< (abs ang) 2.356)) (/ pi 2.0))
                                            ((and (> (abs ang) 2.356) (< (abs ang) 3.927)) pi)
                                            (t (* 1.5 pi))
                                          ) 
                                          (distance p1 p2)))
                    (command "_.dimangular" "" p1 ortho-p2 p2 midpt)
                    (setq dim_ent (entget (entlast)))
                    (entmod (subst (cons 8 target-layer) (assoc 8 dim_ent) dim_ent))
                  )
                )
              )
            )
          )
        )
        (setq i (1+ i))
      )
      (princ (strcat "\nAudit complete. Red = Slanted (Fix Manually) | Yellow = Decimals (Auto-Fixed)."))
    )
  )
  (princ)
)

;;; ===========================================================================
;;; STARTUP DASHBOARD
;;; ===========================================================================
(princ "\n ")
(princ "\n**************************************************************************")
(princ "\n* REVIT EXPORT OPTIMIZER - APPLICATION LOADED                            *")
(princ "\n* Author: Keith Wong   | The BIM Catalyst                                 *")
(princ "\n**************************************************************************")
(princ "\n COMMANDS:")
(princ "\n  1. CHECK_REVIT   - Audit drawing for slanted lines and messy decimals")
(princ "\n  2. EXCLUDE_FIX   - Mark selected objects as BLUE to ignore them")
(princ "\n  3. CLEANUP_REVIT - Auto-repair coordinates for NON-slanted objects")
(princ "\n ")
(princ "\n AUDIT LAYERS (The Problems):")
(princ "\n  [REVIT_AUDIT_Slanted]  : Off-axis lines in RED. MUST FIX MANUALLY.")
(princ "\n  [REVIT_AUDIT_Decimals] : Messy coordinates in YELLOW.")
(princ "\n ")
(princ "\n CORRECTION LAYERS (The Proposed Solution):")
(princ "\n  [REVIT_CORRECTION_Decimals] : Rounded coordinate preview in AQUA.")
(princ "\n ")
(princ "\n TECHNICAL NOTES:")
(princ "\n  - [NEW] Commands now automatically IGNORE objects on FROZEN layers.")
(princ "\n  - Coordinate rounding uses robust mathematical snap to integers.")
(princ "\n  - Slanted lines (Red) are preserved exactly to avoid unintended shifts.")
(princ "\n  - Use EXCLUDE_FIX (Blue) for intended diagonals or site boundaries.")
(princ "\n**************************************************************************")
(princ)