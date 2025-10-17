# tint-background

Subtle, buffer-local background tint for Emacs — theme-aware and configurable. 

Perfect for visually distinguishing terminals or REPL buffers from text/code buffers. Dark themes can be darkened, light themes can be lightened, or you can invert or disable the behavior entirely.

---

## Features

- Works seamlessly with any theme (Modus, Doom themes, etc.).
- Automatically detects if your current theme is dark or light.
- Lets you choose what to do for each case:
  - `darken`, `lighten`, or `none`
- Optionally tints the `fringe` to match.
- Fully buffer-local (no impact on other buffers or global theme).

---

## Installation (Doom Emacs / straight.el)

Add this to your `~/.doom.d/packages.el`:

```elisp
(package! tint-background
  :recipe (:host github :repo "pablocobelli/tint-background"))
```

Then run:

```bash
doom sync
```

and restart Emacs.

---

## Usage

```elisp
;; Typical setup (apply a subtle 8% tint in console-like buffers)
(add-hook 'eshell-mode-hook (tint-background-hook 8))
(add-hook 'vterm-mode-hook  (tint-background-hook 8))
(add-hook 'term-mode-hook   (tint-background-hook 8))

;; Toggle manually per buffer:
;; M-x tint-background-mode

;; Revert tint in current buffer:
;; M-x untint-background
```

---

## Configuration

```elisp
;; Default behavior (dark theme → darken, light theme → lighten)
(setq tint-background-action-when-dark  'darken
      tint-background-action-when-light 'lighten
      tint-background-default-percent   6
      tint-background-tint-fringe       t)

;; Invert logic (e.g., always lighten on dark themes)
;; (setq tint-background-action-when-dark  'lighten
;;       tint-background-action-when-light 'darken)

;; Only apply on dark themes
;; (setq tint-background-action-when-dark  'darken
;;       tint-background-action-when-light 'none)

;; Don’t tint the fringe
;; (setq tint-background-tint-fringe nil)
```

---

## Public API

| Function | Description |
|-----------|--------------|
| `tint-background` | Apply the tint in the current buffer. |
| `untint-background` | Remove any tint from the current buffer. |
| `tint-background-hook` | Return a lambda suitable for use in mode hooks. |
| `tint-background-mode` | Minor mode that toggles tinting per buffer. |

---

## License

See the LICENSE file for details.

