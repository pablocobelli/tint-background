;;; tint-background.el --- Theme-agnostic buffer-local background tint -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2025 Pablo Cobelli
;;
;; Author: Pablo Cobelli <pablo.cobelli@gmail.com>
;; Maintainer: Pablo Cobelli <pablo.cobelli@gmail.com>
;; Created: October 15, 2025
;; Modified: October 15, 2025
;; Version: 0.0.1
;; Keywords: faces, convenience, ui
;; Homepage: https://github.com/pablocobelli/tint-background
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;; Apply a subtle, buffer-local background tint, configurable per theme kind.
;; - When the base background is dark, you can choose to darken, lighten, or do nothing.
;; - When the base background is light, same options.
;;
;; User options:
;; - `tint-background-default-percent'    (integer)
;; - `tint-background-action-when-dark'   (darken | lighten | none)
;; - `tint-background-action-when-light'  (darken | lighten | none)
;; - `tint-background-tint-fringe'        (t or nil)
;;
;; Logging (configurable):
;; - `tint-background-enable-logging'     (t or nil)
;; - `tint-background-log-quiet-echo'     (t or nil)  ; if t, log only to *Messages* (no echo)
;; - `tint-background-log-prefix'         (string)
;;
;; Public API:
;; - `tint-background'         ; apply tint in current buffer
;; - `untint-background'       ; remove tint in current buffer
;; - `tint-background-hook'    ; helper to apply via mode hooks
;; - `tint-background-mode'    ; minor mode to toggle per buffer
;;
;; Example:
;;   (add-hook 'eshell-mode-hook (tint-background-hook 8))

;;; Code:

(require 'color)
(require 'cl-lib)

(defgroup tint-background nil
  "Buffer-local background tinting."
  :group 'faces
  :prefix "tint-background-")

;;;; --------------------------------------------------------------------------
;;;; Customization
;;;; --------------------------------------------------------------------------

(defcustom tint-background-default-percent 6
  "Default percentage for the background adjustment."
  :type 'integer
  :group 'tint-background)

(defcustom tint-background-action-when-dark 'darken
  "Action when base background is dark: `darken', `lighten', or `none'."
  :type '(choice (const darken) (const lighten) (const none))
  :group 'tint-background)

(defcustom tint-background-action-when-light 'lighten
  "Action when base background is light: `darken', `lighten', or `none'."
  :type '(choice (const darken) (const lighten) (const none))
  :group 'tint-background)

(defcustom tint-background-tint-fringe t
  "Whether to tint the `fringe' face alongside `default'."
  :type 'boolean
  :group 'tint-background)

(defcustom tint-background-enable-logging t
  "If non-nil, emit log messages when applying/reverting tint."
  :type 'boolean
  :group 'tint-background)

(defcustom tint-background-log-quiet-echo t
  "If non-nil, suppress echo-area messages while still logging to `*Messages*'.
This uses `inhibit-message' around `message'."
  :type 'boolean
  :group 'tint-background)

(defcustom tint-background-log-prefix "[tint-background] "
  "Prefix for all log messages."
  :type 'string
  :group 'tint-background)

(defvar-local tint-background--cookies nil
  "List of cookies returned by `face-remap-add-relative' for this buffer.")

;;;; --------------------------------------------------------------------------
;;;; Logging helper
;;;; --------------------------------------------------------------------------

(defun tint-background--log (fmt &rest args)
  "Log `FMT' with `ARGS', honoring logging-related user options."
  (when tint-background-enable-logging
    (let ((inhibit-message tint-background-log-quiet-echo)
          (message-log-max t))     ;; ensure it goes to *Messages*
      (apply #'message (concat tint-background-log-prefix fmt) args))))

;;;; --------------------------------------------------------------------------
;;;; Helpers
;;;; --------------------------------------------------------------------------

(defun tint-background--normalize-hex (color)
  "Return COLOR as #RRGGBB or nil if unknown."
  (when (and color (stringp color) (color-defined-p color))
    (apply #'color-rgb-to-hex
           (append (color-name-to-rgb color) (list 2)))))

(defun tint-background--dark-p (color)
  "Return non-nil if COLOR (name or #RRGGBB) is perceptually dark.
Uses Rec. 709 luma: 0.2126 R + 0.7152 G + 0.0722 B."
  (let ((rgb (and (stringp color) (color-name-to-rgb color))))
    (when rgb
      (cl-destructuring-bind (r g b) rgb
        (< (+ (* 0.2126 r) (* 0.7152 g) (* 0.0722 b)) 0.5)))))

(defun tint-background--apply (bg percent action)
  "Return BG adjusted by PERCENT according to ACTION."
  (when (and bg (stringp bg) (color-defined-p bg))
    (pcase action
      ('darken  (color-darken-name  bg percent))
      ('lighten (color-lighten-name bg percent))
      ('none    nil)
      (_        nil))))

(defun tint-background--apply-remap-or-buffer-face (hex)
  "Try remap; on error, fall back to `buffer-face-set'."
  (let (cookie-default cookie-fringe)
    (condition-case _
        (progn
          (setq cookie-default (face-remap-add-relative 'default :background hex))
          (when tint-background-tint-fringe
            (setq cookie-fringe (face-remap-add-relative 'fringe :background hex)))
          (when cookie-default (push cookie-default tint-background--cookies))
          (when cookie-fringe (push cookie-fringe tint-background--cookies))
          :remap)
      (error
       (buffer-face-set `(:background ,hex))
       :buffer-face))))

;;;; --------------------------------------------------------------------------
;;;; Public API
;;;; --------------------------------------------------------------------------

;;;###autoload
(defun tint-background (&optional percent face)
  "Tint the background in the current buffer."
  (interactive)
  (let* ((p  (or percent tint-background-default-percent))
         (f  (or face 'default))
         (bg (face-background f nil t)))
    (when (and (stringp bg) (color-defined-p bg))
      (let* ((bg-hex (tint-background--normalize-hex bg))
             (dark?  (and bg-hex (tint-background--dark-p bg-hex)))
             (action (if dark? tint-background-action-when-dark
                       tint-background-action-when-light))
             (new    (and bg-hex (tint-background--apply bg-hex p action))))
        (when new
          (let ((how (tint-background--apply-remap-or-buffer-face new)))
            (tint-background--log "%s -> %s (%s %d%%; base %s via %s)"
                                  bg-hex new (symbol-name action) p
                                  (if dark? "dark" "light")
                                  (if (eq how :remap) "remap" "buffer-face"))))))))

;;;###autoload
(defun untint-background ()
  "Remove any tint previously applied in the current buffer."
  (interactive)
  (when tint-background--cookies
    (dolist (cookie tint-background--cookies)
      (face-remap-remove-relative cookie))
    (setq tint-background--cookies nil))
  ;; If we fell back to buffer-face-set, neutralize it:
  (when (boundp 'buffer-face-mode-face)
    (when buffer-face-mode
      (buffer-face-set nil)))
  (tint-background--log "reverted"))

;;;###autoload
(defun tint-background-hook (&optional percent face)
  "Return a function suitable for hooks that calls `tint-background'."
  (let ((p percent) (f face))
    (lambda () (tint-background p f))))

;;;###autoload
(define-minor-mode tint-background-mode
  "Toggle buffer-local background tinting."
  :init-value nil :lighter " TintBG"
  (if tint-background-mode (tint-background) (untint-background)))

;;;; --------------------------------------------------------------------------
;;;; Refresh on theme change
;;;; --------------------------------------------------------------------------

(defun tint-background--refresh-current-buffer ()
  "Recompute tint for current buffer if active or cookies present."
  (when (or tint-background-mode tint-background--cookies)
    ;; Recalculate from the new theme's base background:
    (untint-background)
    (tint-background)))

(defun tint-background-refresh-all ()
  "Recompute tint in every buffer that has it enabled/applied."
  (interactive)
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (tint-background--refresh-current-buffer))))

(defun tint-background--on-theme-change (&rest _)
  "Hook/advice target to refresh tint after a theme change."
  ;; Run *after* the theme is enabled, so faces are final.
  (tint-background-refresh-all))

;; Prefer Emacs 29+'s theme hooks when available.
;; (Functions in `enable-theme-functions' are called with the THEME symbol.)
(if (boundp 'enable-theme-functions)
    (add-hook 'enable-theme-functions #'tint-background--on-theme-change)
  ;; Fallback: advise theme-enabling functions.
  (if (fboundp 'advice-add)
      (progn
        (with-no-warnings
          (advice-add 'load-theme   :after #'tint-background--on-theme-change)
          (advice-add 'enable-theme :after #'tint-background--on-theme-change)))
    ;; Legacy fallback for very old Emacsen (pre-24.4):
    (with-no-warnings
      (defadvice load-theme (after tint-background--after-load-theme activate)
        (tint-background--on-theme-change))
      (defadvice enable-theme (after tint-background--after-enable-theme activate)
        (tint-background--on-theme-change)))))

(provide 'tint-background)
;;; tint-background.el ends here
