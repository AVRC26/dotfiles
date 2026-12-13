#!/usr/bin/env python3
"""
render-theme.py — Apply dotfiles color themes from palettes.json.

Subcommands:
  apply       Render starship, dircolors, and git color templates
  set-theme   Validate theme/flavor, write nvim config, then apply templates
  help        List available themes and flavors

Usage:
  render-theme.py apply --palette FILE --theme THEME --flavor FLAVOR --sep CHAR \\
                        --starship-template FILE --starship-output FILE \\
                        --dircolors-template FILE --dircolors-output FILE \\
                        --git-template FILE --git-output FILE [--nvim FILE]

  render-theme.py set-theme --palette FILE --theme THEME [--flavor FLAVOR] \\
                            --sep CHAR (same file flags) [--nvim FILE]

  render-theme.py help --palette FILE
"""

from __future__ import annotations

import argparse
import colorsys
import contextlib
import json
import logging
import os
import re
import sys
import tempfile
import tomllib
from typing import Any, cast

logger = logging.getLogger("render-theme")


# ── Logging ────────────────────────────────────────────────────────────────────


class _ColorFormatter(logging.Formatter):
    _COLORS: dict[int, str] = {
        logging.DEBUG: "\033[2m",
        logging.INFO: "\033[32m",
        logging.WARNING: "\033[33m",
        logging.ERROR: "\033[31m",
    }
    _RESET = "\033[0m"

    def format(self, record: logging.LogRecord) -> str:
        color = self._COLORS.get(record.levelno, "")
        return f"{color}{super().format(record)}{self._RESET}" if color else super().format(record)


def _setup_logging(verbose: bool = False) -> None:
    handler = logging.StreamHandler(sys.stderr)
    handler.setFormatter(_ColorFormatter("%(levelname)s: %(message)s"))
    logging.basicConfig(level=logging.DEBUG if verbose else logging.INFO, handlers=[handler])


# ── Palette loading ────────────────────────────────────────────────────────────


def _load_palette(path: str) -> dict[str, Any]:
    try:
        with open(path, encoding="utf-8") as f:
            data: Any = json.load(f)
    except FileNotFoundError:
        logger.error(f"palettes.json not found: {path}")
        sys.exit(2)
    except json.JSONDecodeError as e:
        logger.error(f"palettes.json is not valid JSON: {e}")
        sys.exit(2)
    if not isinstance(data, dict):
        logger.error("palettes.json must be a JSON object at the top level")
        sys.exit(2)
    return cast(dict[str, Any], data)


def _resolve_theme_flavor(
    data: dict[str, Any], theme: str, flavor: str
) -> tuple[dict[str, Any], dict[str, Any], str]:
    """Return (theme_dict, flavor_dict, resolved_flavor). Exits on error."""
    t: Any = data.get(theme)
    if not t:
        avail = " ".join(sorted(k for k in data if not k.startswith("_")))
        logger.error(f"Unknown theme '{theme}'. Available: {avail}")
        sys.exit(1)

    if not flavor:
        flavor = t.get("_default_flavor", "")

    valid: list[str] = [k for k in t if not k.startswith("_")]
    if flavor not in valid:
        logger.error(f"Unknown flavor '{flavor}' for {theme}. Available: {' '.join(sorted(valid))}")
        sys.exit(1)

    return t, t[flavor], flavor


# ── Color helpers ──────────────────────────────────────────────────────────────


def _validate_hex(value: object) -> bool:
    """Return True if value is a valid #rrggbb color string."""
    if not isinstance(value, str) or len(value) != 7 or not value.startswith("#"):
        return False
    try:
        int(value[1:], 16)
        return True
    except ValueError:
        return False


def _hex_to_rgb_escape(hex_color: str) -> str:
    """Convert #rrggbb to dircolors 38;2;R;G;B escape sequence."""
    if not _validate_hex(hex_color):
        return "38;2;128;128;128"
    h = hex_color[1:]
    return f"38;2;{int(h[0:2], 16)};{int(h[2:4], 16)};{int(h[4:6], 16)}"


def _blend_hex(fg: str, bg: str, alpha: float) -> str:
    """Blend fg over bg at alpha opacity, return #rrggbb."""
    if not (_validate_hex(fg) and _validate_hex(bg)):
        return bg if _validate_hex(bg) else "#808080"
    fr, fg_, fb = int(fg[1:3], 16), int(fg[3:5], 16), int(fg[5:7], 16)
    br, bg_g, bb = int(bg[1:3], 16), int(bg[3:5], 16), int(bg[5:7], 16)
    r = int(fr * alpha + br * (1 - alpha))
    g = int(fg_ * alpha + bg_g * (1 - alpha))
    b = int(fb * alpha + bb * (1 - alpha))
    return f"#{r:02x}{g:02x}{b:02x}"


def _is_dark(hex_color: str) -> bool:
    """Return True if the hex color has low perceived luminance."""
    if not _validate_hex(hex_color):
        return True
    r, g, b = int(hex_color[1:3], 16), int(hex_color[3:5], 16), int(hex_color[5:7], 16)
    return (r * 299 + g * 587 + b * 114) // 1000 < 128


def _relative_luminance(hex_color: str) -> float:
    """Compute WCAG 2.1 relative luminance for a #rrggbb color."""
    channels = (int(hex_color[1:3], 16), int(hex_color[3:5], 16), int(hex_color[5:7], 16))
    lin = [c / 255.0 / 12.92 if c / 255.0 <= 0.03928 else ((c / 255.0 + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]


def _contrast_ratio(hex_a: str, hex_b: str) -> float:
    """Compute WCAG 2.1 contrast ratio between two #rrggbb colors."""
    if not (_validate_hex(hex_a) and _validate_hex(hex_b)):
        return 1.0
    la = _relative_luminance(hex_a)
    lb = _relative_luminance(hex_b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def _ensure_contrast(fg_hex: str, bg_hex: str, min_ratio: float) -> str:
    """Nudge fg_hex lightness away from bg_hex until WCAG contrast >= min_ratio.

    Preserves hue and saturation; returns fg_hex unchanged when it already meets
    min_ratio (so legible themes like catppuccin/mocha remain byte-for-byte intact).

    Args:
        fg_hex: Foreground hex color.
        bg_hex: Background hex color.
        min_ratio: Minimum WCAG 2.1 contrast ratio (e.g. 4.5 for text, 3.0 for dimmed).

    Returns:
        Legible ``#rrggbb`` hex color.
    """
    if not (_validate_hex(fg_hex) and _validate_hex(bg_hex)):
        return fg_hex
    if _contrast_ratio(fg_hex, bg_hex) >= min_ratio:
        return fg_hex
    r, g, b = (int(fg_hex[i : i + 2], 16) / 255.0 for i in (1, 3, 5))
    h, l_cur, s = colorsys.rgb_to_hls(r, g, b)
    bg_is_dark = _relative_luminance(bg_hex) < 0.179
    lo, hi = (l_cur, 0.96) if bg_is_dark else (0.04, l_cur)
    best = fg_hex
    for _ in range(16):
        mid = (lo + hi) / 2.0
        nr, ng, nb = colorsys.hls_to_rgb(h, mid, s)
        cand = f"#{round(nr * 255):02x}{round(ng * 255):02x}{round(nb * 255):02x}"
        if _contrast_ratio(cand, bg_hex) >= min_ratio:
            best = cand
            if bg_is_dark:
                hi = mid
            else:
                lo = mid
        else:
            if bg_is_dark:
                lo = mid
            else:
                hi = mid
    return best


def _contrast_fg(bg_hex: str, fg_primary: str, fg_alt: str) -> str:
    """Pick whichever of fg_primary or fg_alt has higher WCAG contrast over bg_hex.

    Args:
        bg_hex: Background hex color (e.g. an accent pill background).
        fg_primary: Preferred foreground hex (typically the theme's FG/BG anchor).
        fg_alt: Alternate foreground hex (typically the theme's TEXT anchor).

    Returns:
        The candidate hex with the higher contrast ratio against bg_hex.
    """
    if not (_validate_hex(bg_hex) and _validate_hex(fg_primary) and _validate_hex(fg_alt)):
        return fg_primary or fg_alt
    l_bg = _relative_luminance(bg_hex)
    l_a = _relative_luminance(fg_primary)
    l_b = _relative_luminance(fg_alt)
    c_a = (max(l_bg, l_a) + 0.05) / (min(l_bg, l_a) + 0.05)
    c_b = (max(l_bg, l_b) + 0.05) / (min(l_bg, l_b) + 0.05)
    return fg_primary if c_a >= c_b else fg_alt


# ── File I/O ───────────────────────────────────────────────────────────────────


def _atomic_write(path: str, content: str) -> None:
    """Write content to path atomically (temp file + rename) to avoid partial writes."""
    target_dir = os.path.dirname(os.path.abspath(path))
    os.makedirs(target_dir, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=target_dir, prefix=".tmp-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        os.replace(tmp, path)
    except Exception:
        with contextlib.suppress(OSError):
            os.unlink(tmp)
        raise


def _derive_yazi_starship(rendered_toml: str) -> str:
    """Derive a single-line Yazi header starship.toml from a rendered shell starship.toml.

    Extracts Row 2 (main prompt line) from the ``format = \"\"\"...\"\"\"`` block,
    drops Row 1 (stats) and Row 3 (cursor), trims dangling mid-frame box-drawing
    connectors (``├╴`` / ``├─``), and forces ``add_newline = false``.

    Args:
        rendered_toml: Full rendered ``starship.toml`` content.

    Returns:
        Single-line ``starship.toml`` content suitable for Yazi's 1-line header.
    """
    m = re.search(r'(?m)^format\s*=\s*"""(.*?)"""', rendered_toml, flags=re.DOTALL)
    if not m:
        return rendered_toml

    parsed_fmt: str = tomllib.loads(rendered_toml).get("format", "")
    if not parsed_fmt:
        return rendered_toml

    segs = parsed_fmt.split("$line_break")
    main_seg = segs[1] if len(segs) > 1 else segs[0]
    # Take only the first non-empty logical line (strips trailing \n[╰─]...$character in pills.toml)
    non_empty = [ln.strip() for ln in main_seg.splitlines() if ln.strip()]
    main_line = non_empty[0] if non_empty else main_seg.strip()
    # Trim dangling mid-frame connectors that normally join to Row 1's ╭
    main_line = re.sub(r"^\[├╴\]\([^)]*\)", "", main_line)
    main_line = main_line.replace("[├─]", "[]", 1)
    # Replace $fill with a single space so starship.yazi never overflows header width and blanks out
    main_line = main_line.replace("$fill", " ")

    escaped = main_line.replace("\\", "\\\\").replace('"""', '\\"\\"\\"')
    derived = rendered_toml[: m.start()] + f'format = """{escaped}"""' + rendered_toml[m.end() :]
    if re.search(r"(?m)^add_newline\s*=", derived):
        derived = re.sub(r"(?m)^add_newline\s*=\s*\w+", "add_newline = false", derived)
    else:
        derived = "add_newline = false\n" + derived
    return derived


def _render_template(template_path: str, output_path: str, substitutions: dict[str, str]) -> None:
    """Read a template file, substitute {{KEY}} placeholders, write output atomically."""
    try:
        with open(template_path, encoding="utf-8") as f:
            content = f.read()
    except FileNotFoundError:
        logger.error(f"Template not found: {template_path}")
        sys.exit(2)
    except OSError as e:
        logger.error(f"Cannot read template {template_path}: {e}")
        sys.exit(2)

    for key, value in substitutions.items():
        content = content.replace("{{" + key + "}}", value)

    try:
        _atomic_write(output_path, content)
    except OSError as e:
        logger.error(f"Cannot write {output_path}: {e}")
        sys.exit(2)
    logger.debug(f"Wrote {output_path}")


# ── Theme application ──────────────────────────────────────────────────────────


def _merge_roles(
    theme_roles: dict[str, Any], flavor_roles: dict[str, Any] | None
) -> dict[str, Any]:
    """Merge a flavor's role overrides on top of its theme's defaults.

    Args:
        theme_roles: The theme-level `_roles` dict (may be empty).
        flavor_roles: The flavor's own `_roles` dict, or None if it has none.
            Keys present here win; any key it omits falls back to `theme_roles`.

    Returns:
        The merged roles dict. A flavor with no `_roles` at all yields the
        theme defaults unchanged.
    """
    return {**theme_roles, **(flavor_roles or {})}


_BAT_BUILTIN_THEMES: frozenset[str] = frozenset({
    "1337",
    "Catppuccin Frappe",
    "Catppuccin Latte",
    "Catppuccin Macchiato",
    "Catppuccin Mocha",
    "Coldark-Cold",
    "Coldark-Dark",
    "DarkNeon",
    "Dracula",
    "GitHub",
    "Monokai Extended",
    "Monokai Extended Bright",
    "Monokai Extended Light",
    "Monokai Extended Origin",
    "Nord",
    "OneHalfDark",
    "OneHalfLight",
    "Solarized (dark)",
    "Solarized (light)",
    "Sublime Snazzy",
    "TwoDark",
    "ansi",
    "base16",
    "base16-256",
    "gruvbox-dark",
    "gruvbox-light",
    "zenburn",
})


def _resolve_syntax_theme(
    theme_dict: dict[str, Any],
    flavor_dict: dict[str, Any],
    bg_hex: str,
    raw_theme: str,
    raw_flavor: str,
    has_bat_template: bool,
) -> tuple[str, bool]:
    """Resolve the bat/delta syntax theme name and whether to generate a .tmTheme.

    Uses the official built-in bat/delta theme when ``_delta.syntax_theme`` is
    bundled (Catppuccin, Gruvbox, Monokai, etc.); otherwise falls back to our
    palette-generated ``dotfiles-<theme>-<flavor>.tmTheme`` when bat templating
    is enabled, or ``TwoDark``/``GitHub`` when rendering gitconfig standalone.

    Args:
        theme_dict: Theme-level palette dictionary.
        flavor_dict: Active flavor palette dictionary.
        bg_hex: Resolved background hex color.
        raw_theme: Theme name string.
        raw_flavor: Flavor name string.
        has_bat_template: Whether bat template and config dir are available.

    Returns:
        Tuple of ``(syntax_theme_name, generate_tmtheme)``.
    """
    delta: dict[str, Any] = flavor_dict.get("_delta") or theme_dict.get("_delta") or {}
    syntax_theme: str = delta.get("syntax_theme", "")
    if syntax_theme == "Monokai Extended" and bg_hex and not _is_dark(bg_hex):
        syntax_theme = "Monokai Extended Light"
    if syntax_theme in _BAT_BUILTIN_THEMES:
        return syntax_theme, False
    if has_bat_template:
        return f"dotfiles-{raw_theme}-{raw_flavor}", True
    return ("TwoDark" if _is_dark(bg_hex) else "GitHub"), False


def _build_terminal_ansi_palette(
    bg_hex: str,
    text_hex: str,
    dc_dimmed: str,
    ok_hex: str,
    warn_hex: str,
    err_hex: str,
    gc_branch: str,
    gc_frag: str,
    seg_hexes: list[str],
) -> dict[str, str]:
    """Derive terminal bg, fg, and 16 ANSI color slots (0..15) from palette roles.

    Args:
        bg_hex: Theme background hex.
        text_hex: Theme primary text hex.
        dc_dimmed: Dimmed/muted hex (contrast-guarded against bg_hex).
        ok_hex: Success/green hex.
        warn_hex: Warning/yellow hex.
        err_hex: Error/red hex.
        gc_branch: Primary accent/blue hex.
        gc_frag: Secondary accent/magenta hex.
        seg_hexes: List of resolved SEG0..SEG6 hex strings.

    Returns:
        Dictionary containing ``BG``, ``FG``, and ``ANSI_0``..``ANSI_15`` hex strings.
    """
    def _seg(idx: int, fallback: str) -> str:
        return seg_hexes[idx] if idx < len(seg_hexes) and seg_hexes[idx] else fallback

    # Guard bright-black against invisible dark-on-dark (e.g. ayu/dark DC_DIMMED=#000000)
    muted_hex = _ensure_contrast(dc_dimmed, bg_hex, 3.0) if _validate_hex(bg_hex) else dc_dimmed

    def _ansi(hx: str) -> str:
        return _ensure_contrast(hx, bg_hex, 4.5) if _validate_hex(bg_hex) else hx

    bright_white_anchor = "#ffffff" if _is_dark(bg_hex) else "#000000"
    return {
        "BG": bg_hex,
        "FG": text_hex,
        "ANSI_0": _blend_hex(text_hex, bg_hex, 0.12),
        "ANSI_1": _ansi(err_hex or _seg(0, text_hex)),
        "ANSI_2": _ansi(ok_hex or _seg(3, text_hex)),
        "ANSI_3": _ansi(warn_hex or _seg(5, text_hex)),
        "ANSI_4": _ansi(gc_branch or _seg(4, text_hex)),
        "ANSI_5": _ansi(gc_frag or _seg(2, text_hex)),
        "ANSI_6": _ansi(_seg(4, gc_branch or text_hex)),
        "ANSI_7": text_hex,
        "ANSI_8": muted_hex,
        "ANSI_9": _ansi(_seg(0, err_hex or text_hex)),
        "ANSI_10": _ansi(_seg(3, ok_hex or text_hex)),
        "ANSI_11": _ansi(_seg(1, warn_hex or text_hex)),
        "ANSI_12": _ansi(_seg(4, gc_branch or text_hex)),
        "ANSI_13": _ansi(_seg(2, gc_frag or text_hex)),
        "ANSI_14": _ansi(_seg(5, gc_branch or text_hex)),
        "ANSI_15": _blend_hex(bright_white_anchor, text_hex, 0.15),
    }


def _render_osc_palette_sh(term_pal: dict[str, str]) -> str:
    """Build a guarded shell snippet emitting OSC 4/10/11/12 for live terminal theming.

    Works on Termius, Alacritty, WezTerm, Kitty, Ghostty, Tabby, Windows Terminal,
    and iTerm2; safely no-ops on non-TTY pipes and ``TERM=dumb``, and wraps sequences
    in DCS passthrough when inside ``tmux``.

    Args:
        term_pal: Hex palette dict from ``_build_terminal_ansi_palette``.

    Returns:
        POSIX/Bash shell script text safe to source from ``.bashrc``.
    """
    lines = [
        "# Generated by set-theme — do not edit directly.",
        "# Push active theme (fg/bg/cursor + ANSI 0..15) via OSC 4/10/11/12.",
        "[ -t 1 ] || return 0 2>/dev/null || exit 0",
        '[ "${TERM:-dumb}" = "dumb" ] && { return 0 2>/dev/null || exit 0; }',
        "_dot_osc() {",
        '    if [ -n "${TMUX:-}" ]; then',
        r"        printf '\033Ptmux;\033\033]%s\007\033\\' " + '"$1"',
        "    else",
        r"        printf '\033]%s\007' " + '"$1"',
        "    fi",
        "}",
        f'_dot_osc "10;{term_pal["FG"]}"',
        f'_dot_osc "11;{term_pal["BG"]}"',
        f'_dot_osc "12;{term_pal["FG"]}"',
    ]
    for idx in range(16):
        lines.append(f'_dot_osc "4;{idx};{term_pal[f"ANSI_{idx}"]}"')
    lines.append("unset -f _dot_osc")
    return "\n".join(lines) + "\n"


def _apply_templates(
    theme_dict: dict[str, Any],
    flavor_dict: dict[str, Any],
    sep: str,
    args: argparse.Namespace,
) -> None:
    """Render starship, dircolors, and git color templates from role mappings."""
    palette: dict[str, str] = {k: v for k, v in flavor_dict.items() if not k.startswith("_")}

    if not palette:
        fallback_name: str = flavor_dict.get("_terminal_fallback", "")
        if fallback_name and fallback_name in theme_dict:
            logger.warning(
                f"No terminal colors for this flavor — using '{fallback_name}' for terminal rendering."
            )
            original_delta: dict[str, Any] | None = flavor_dict.get("_delta")
            flavor_dict = dict(theme_dict[fallback_name])
            if original_delta is not None:
                flavor_dict["_delta"] = original_delta
            palette = {k: v for k, v in flavor_dict.items() if not k.startswith("_")}
        else:
            logger.warning(
                "No palette colors for this flavor — skipping starship/dircolors/git templates (nvim-only mode)."
            )
            return

    roles: dict[str, Any] = _merge_roles(theme_dict.get("_roles", {}), flavor_dict.get("_roles"))

    def color(role_name: str) -> str:
        val = palette.get(role_name, "")
        if val and not _validate_hex(val):
            logger.warning(f"Invalid hex in palette for '{role_name}': {val!r}")
            return ""
        return val

    # Starship prompt colors
    starship_subs: dict[str, str] = {
        "SEP_TRANS": sep,
    }
    for i, name in enumerate(roles.get("SEG", [])):
        starship_subs[f"COLOR_SEG{i}"] = color(name)
    for role in ("FG", "OK", "ERR", "WARN", "BG", "TEXT"):
        starship_subs[f"COLOR_{role}"] = color(roles.get(role, ""))
    # Elevated pill surface (14% toward TEXT) so bg pills stay distinct from live OSC 11 BG
    bg_hex = starship_subs["COLOR_BG"]
    text_hex_starship = starship_subs["COLOR_TEXT"]
    starship_subs["COLOR_SURFACE"] = (
        _blend_hex(text_hex_starship, bg_hex, 0.14) if bg_hex and text_hex_starship else bg_hex
    )
    _render_template(args.starship_template, args.starship_output, starship_subs)

    def fg_safe(hex_val: str, min_ratio: float = 4.5) -> str:
        return _ensure_contrast(hex_val, bg_hex, min_ratio) if bg_hex else hex_val

    # Dircolors: hex → 38;2;R;G;B (contrast-guarded against BG)
    dc_subs: dict[str, str] = {
        k: _hex_to_rgb_escape(fg_safe(color(v), 3.0 if k == "DC_DIMMED" else 4.5))
        for k, v in roles.items()
        if k.startswith("DC_")
    }
    if dc_subs:
        _render_template(args.dircolors_template, args.dircolors_output, dc_subs)

    # Resolve bat/delta syntax theme once so git-delta and bat (Yazi) stay in sync
    bat_tmpl: str | None = getattr(args, "bat_template", None)
    bat_cfg_dir: str | None = getattr(args, "bat_config_dir", None)
    has_bat_template: bool = bool(bat_tmpl and bat_cfg_dir and os.path.isfile(bat_tmpl))
    raw_theme: str = getattr(args, "theme", "theme")
    raw_flavor: str = getattr(args, "flavor", "") or theme_dict.get("_default_flavor", "default")
    syntax_theme, generate_tmtheme = _resolve_syntax_theme(
        theme_dict, flavor_dict, bg_hex, raw_theme, raw_flavor, has_bat_template
    )

    # Git diff colors: raw hex
    gc_subs: dict[str, str] = {k: color(v) for k, v in roles.items() if k.startswith("GC_")}
    if gc_subs:
        new_hex = gc_subs.get("GC_NEW", "")
        old_hex = gc_subs.get("GC_OLD", "")
        gc_subs["GC_PLUS_BG"] = _blend_hex(new_hex, bg_hex, 0.15)
        gc_subs["GC_MINUS_BG"] = _blend_hex(old_hex, bg_hex, 0.15)
        gc_subs["GC_PLUS_EMPH_BG"] = _blend_hex(new_hex, bg_hex, 0.30)
        gc_subs["GC_MINUS_EMPH_BG"] = _blend_hex(old_hex, bg_hex, 0.30)
        gc_subs["DELTA_SYNTAX_THEME"] = syntax_theme
        _render_template(args.git_template, args.git_output, gc_subs)

    # Shared resolved colors for Lazygit and Yazi templates
    fg_hex = color(roles.get("FG", ""))
    text_hex = color(roles.get("TEXT", "")) or fg_hex
    ok_hex = color(roles.get("OK", ""))
    warn_hex = color(roles.get("WARN", ""))
    err_hex = color(roles.get("ERR", ""))
    seg_list: list[str] = roles.get("SEG", [])
    seg0_hex = color(seg_list[0]) if len(seg_list) > 0 else ""
    seg1_hex = color(seg_list[1]) if len(seg_list) > 1 else ""
    seg2_hex = color(seg_list[2]) if len(seg_list) > 2 else ""
    seg3_hex = color(seg_list[3]) if len(seg_list) > 3 else ""
    seg4_hex = color(seg_list[4]) if len(seg_list) > 4 else ""
    seg5_hex = color(seg_list[5]) if len(seg_list) > 5 else ""
    seg6_hex = color(seg_list[6]) if len(seg_list) > 6 else ""
    gc_branch = color(roles.get("GC_BRANCH", "")) or seg4_hex or ok_hex
    gc_frag = color(roles.get("GC_FRAG", "")) or seg2_hex or warn_hex
    gc_old = color(roles.get("GC_OLD", "")) or err_hex
    dc_dimmed = color(roles.get("DC_DIMMED", "")) or seg6_hex or text_hex
    surface_hex = _blend_hex(text_hex, bg_hex, 0.10)

    # Lazygit config + theme (optional)
    lg_tmpl: str | None = getattr(args, "lazygit_template", None)
    lg_out: str | None = getattr(args, "lazygit_output", None)
    if lg_tmpl and lg_out and os.path.isfile(lg_tmpl):
        lg_cherry_bg = seg4_hex or gc_branch
        lg_subs: dict[str, str] = {
            "LG_ACTIVE_BORDER": gc_branch,
            "LG_INACTIVE_BORDER": dc_dimmed,
            "LG_SEARCH_BORDER": warn_hex,
            "LG_OPTIONS_TEXT": gc_branch,
            "LG_SELECTED_BG": _blend_hex(gc_branch, bg_hex, 0.20),
            "LG_INACTIVE_SELECTED_BG": surface_hex,
            "LG_CHERRY_BG": lg_cherry_bg,
            "LG_CHERRY_FG": _contrast_fg(lg_cherry_bg, fg_hex, text_hex),
            "LG_MARKED_BG": warn_hex,
            "LG_MARKED_FG": _contrast_fg(warn_hex, fg_hex, text_hex),
            "LG_UNSTAGED": gc_old,
            "LG_TEXT": text_hex,
        }
        _render_template(lg_tmpl, lg_out, lg_subs)

    # Yazi theme.toml (optional)
    yz_tmpl: str | None = getattr(args, "yazi_template", None)
    yz_out: str | None = getattr(args, "yazi_output", None)
    if yz_tmpl and yz_out and os.path.isfile(yz_tmpl):
        yz_dimmed = fg_safe(dc_dimmed, 3.0)
        yz_accent = fg_safe(gc_branch)
        yz_ok = fg_safe(ok_hex)
        yz_warn = fg_safe(warn_hex)
        yz_err = fg_safe(err_hex)
        yz_subs: dict[str, str] = {
            "YZ_BG": bg_hex,
            "YZ_FG": fg_hex,
            "YZ_TEXT": text_hex,
            "YZ_SURFACE": surface_hex,
            "YZ_SEL_BG": _blend_hex(gc_branch, bg_hex, 0.25),
            "YZ_BORDER": yz_dimmed,
            "YZ_DIMMED": yz_dimmed,
            "YZ_CWD": yz_accent,
            "YZ_ACCENT": yz_accent,
            "YZ_ACCENT2": fg_safe(gc_frag),
            "YZ_OK": yz_ok,
            "YZ_WARN": yz_warn,
            "YZ_ERR": yz_err,
            "YZ_ON_ACCENT": _contrast_fg(yz_accent, fg_hex, text_hex),
            "YZ_ON_OK": _contrast_fg(yz_ok, fg_hex, text_hex),
            "YZ_ON_WARN": _contrast_fg(yz_warn, fg_hex, text_hex),
            "YZ_ON_ERR": _contrast_fg(yz_err, fg_hex, text_hex),
            "YZ_DIR": fg_safe(color(roles.get("DC_DIR", "")) or gc_branch),
            "YZ_LINK": fg_safe(color(roles.get("DC_LINK", "")) or gc_frag),
            "YZ_EXEC": fg_safe(color(roles.get("DC_EXEC", "")) or ok_hex),
            "YZ_SOURCE": fg_safe(color(roles.get("DC_SOURCE", "")) or ok_hex),
            "YZ_IMAGE": fg_safe(color(roles.get("DC_IMAGE", "")) or err_hex),
            "YZ_MEDIA": fg_safe(color(roles.get("DC_MEDIA", "")) or gc_frag),
            "YZ_ARCHIVE": fg_safe(color(roles.get("DC_ARCHIVE", "")) or warn_hex),
            "YZ_DOC": fg_safe(color(roles.get("DC_DOC", "")) or gc_branch),
            "YZ_DC_TEXT": fg_safe(color(roles.get("DC_TEXT", "")) or warn_hex),
        }
        _render_template(yz_tmpl, yz_out, yz_subs)
        # Derive a single-line yazi/starship.toml from the active rendered starship.toml
        if os.path.isfile(args.starship_output):
            with open(args.starship_output, encoding="utf-8") as sf:
                yazi_starship = _derive_yazi_starship(sf.read())
            yazi_starship_path = os.path.join(
                os.path.dirname(os.path.abspath(yz_out)), "starship.toml"
            )
            _atomic_write(yazi_starship_path, yazi_starship)

    # eza theme.yml (optional)
    ez_tmpl: str | None = getattr(args, "eza_template", None)
    ez_out: str | None = getattr(args, "eza_output", None)
    if ez_tmpl and ez_out and os.path.isfile(ez_tmpl):
        ez_subs: dict[str, str] = {
            "EZ_TEXT": text_hex,
            "EZ_DIMMED": fg_safe(dc_dimmed, 3.0),
            "EZ_DIR": fg_safe(color(roles.get("DC_DIR", "")) or gc_branch),
            "EZ_LINK": fg_safe(color(roles.get("DC_LINK", "")) or gc_frag),
            "EZ_EXEC": fg_safe(color(roles.get("DC_EXEC", "")) or ok_hex),
            "EZ_BRANCH": fg_safe(gc_branch),
            "EZ_FRAG": fg_safe(gc_frag),
            "EZ_ADDED": fg_safe(color(roles.get("GC_ADDED", "")) or ok_hex),
            "EZ_CHANGED": fg_safe(color(roles.get("GC_CHANGED", "")) or warn_hex),
            "EZ_OLD": fg_safe(gc_old),
            "EZ_OK": fg_safe(ok_hex),
            "EZ_WARN": fg_safe(warn_hex),
            "EZ_ERR": fg_safe(err_hex),
        }
        _render_template(ez_tmpl, ez_out, ez_subs)

    # Universal OSC 4/10/11/12 terminal palette script (optional)
    osc_out: str | None = getattr(args, "osc_output", None)
    if osc_out and _validate_hex(bg_hex) and _validate_hex(text_hex):
        term_pal = _build_terminal_ansi_palette(
            bg_hex=bg_hex,
            text_hex=text_hex,
            dc_dimmed=dc_dimmed,
            ok_hex=ok_hex,
            warn_hex=warn_hex,
            err_hex=err_hex,
            gc_branch=gc_branch,
            gc_frag=gc_frag,
            seg_hexes=[seg0_hex, seg1_hex, seg2_hex, seg3_hex, seg4_hex, seg5_hex, seg6_hex],
        )
        _atomic_write(osc_out, _render_osc_palette_sh(term_pal))

    # Bat config + optional generated .tmTheme (built-in themes used directly when available)
    if has_bat_template and bat_tmpl and bat_cfg_dir:
        themes_dir = os.path.join(bat_cfg_dir, "themes")
        os.makedirs(themes_dir, exist_ok=True)
        for existing in os.listdir(themes_dir):
            if existing.startswith("dotfiles-") and existing.endswith(".tmTheme"):
                with contextlib.suppress(OSError):
                    os.unlink(os.path.join(themes_dir, existing))
        if generate_tmtheme:
            bat_subs: dict[str, str] = {
                "BAT_NAME": syntax_theme,
                "BAT_BG": bg_hex,
                "BAT_TEXT": text_hex,
                "BAT_SELECTION": _blend_hex(gc_branch, bg_hex, 0.25),
                "BAT_COMMENT": dc_dimmed,
                "BAT_KEYWORD": seg2_hex or gc_frag,
                "BAT_STRING": seg3_hex or ok_hex,
                "BAT_NUMBER": seg1_hex or warn_hex,
                "BAT_TYPE": seg5_hex or warn_hex,
                "BAT_FUNC": seg4_hex or gc_branch,
                "BAT_ACCENT": seg0_hex or err_hex,
                "BAT_OK": ok_hex,
                "BAT_WARN": warn_hex,
                "BAT_ERR": err_hex,
            }
            _render_template(
                bat_tmpl, os.path.join(themes_dir, f"{syntax_theme}.tmTheme"), bat_subs
            )
        _atomic_write(
            os.path.join(bat_cfg_dir, "config"),
            f'# Generated by set-theme — do not edit directly.\n--theme="{syntax_theme}"\n--decorations=always\n',
        )
        if yz_out:
            bat_lua_path = os.path.join(os.path.dirname(os.path.abspath(yz_out)), "bat-theme.lua")
            _atomic_write(
                bat_lua_path,
                f'-- Generated by set-theme, do not edit directly.\nreturn "{syntax_theme}"\n',
            )


def _write_nvim_theme(theme_dict: dict[str, Any], flavor: str, nvim_path: str) -> None:
    """Write Neovim theme.lua with the active colorscheme and variant."""
    nv: dict[str, str] = theme_dict.get("_nvim", {})
    theme_name = nv.get("theme", "")
    variant_key = nv.get("variant_key", "")
    lines = [f'vim.g.active_theme = "{theme_name}"\n']
    if variant_key and flavor:
        lines.append(f'vim.g.{variant_key} = "{flavor}"\n')
    try:
        _atomic_write(nvim_path, "".join(lines))
    except OSError as e:
        logger.error(f"Cannot write nvim theme: {e}")
        sys.exit(2)
    logger.debug(f"Wrote nvim theme: {nvim_path}")


# ── Subcommands ────────────────────────────────────────────────────────────────


def cmd_apply(args: argparse.Namespace) -> None:
    """Render templates from palettes.json without any validation side-effects."""
    data = _load_palette(args.palette)
    theme_dict, flavor_dict, flavor = _resolve_theme_flavor(data, args.theme, args.flavor)
    _apply_templates(theme_dict, flavor_dict, args.sep, args)
    if args.nvim:
        _write_nvim_theme(theme_dict, flavor, args.nvim)


def cmd_set_theme(args: argparse.Namespace) -> None:
    """Validate theme/flavor, write nvim config, then apply all templates."""
    data = _load_palette(args.palette)
    theme_dict, flavor_dict, flavor = _resolve_theme_flavor(data, args.theme, args.flavor)
    if args.nvim:
        _write_nvim_theme(theme_dict, flavor, args.nvim)
    _apply_templates(theme_dict, flavor_dict, args.sep, args)
    logger.info(f"Applied: {args.theme}/{flavor}")


def cmd_help(args: argparse.Namespace) -> None:
    """Print available themes and their flavors."""
    data = _load_palette(args.palette)
    print("Usage: set-theme --theme THEME [--flavor FLAVOR] [--starship-template TEMPLATE]")
    print()
    for theme in sorted(data):
        if theme.startswith("_"):
            continue
        t = data[theme]
        default_flavor: str = t.get("_default_flavor", "")
        flavors = sorted(k for k in t if not k.startswith("_"))
        print(f"  {theme:<12} [{' | '.join(flavors)}]  (default: {default_flavor})")


# ── Argument parser ────────────────────────────────────────────────────────────


def _add_render_args(parser: argparse.ArgumentParser) -> None:
    parser.add_argument("--palette", required=True, metavar="FILE", help="Path to palettes.json")
    parser.add_argument(
        "--theme", required=True, metavar="THEME", help="Theme name (e.g. monokai, catppuccin)"
    )
    parser.add_argument(
        "--flavor",
        default="",
        metavar="FLAVOR",
        help="Flavor/variant — omit to use the theme default",
    )
    parser.add_argument(
        "--sep",
        required=True,
        metavar="CHAR",
        help="Separator glyph (U+E0B0 angular or U+E0B4 rounded)",
    )
    parser.add_argument(
        "--starship-template", required=True, metavar="FILE", help="Starship prompt template path"
    )
    parser.add_argument(
        "--starship-output",
        required=True,
        metavar="FILE",
        help="Rendered starship.toml output path",
    )
    parser.add_argument(
        "--dircolors-template", required=True, metavar="FILE", help="Dircolors template path"
    )
    parser.add_argument(
        "--dircolors-output", required=True, metavar="FILE", help="Rendered .dircolors output path"
    )
    parser.add_argument(
        "--git-template", required=True, metavar="FILE", help="Git colors template path"
    )
    parser.add_argument(
        "--git-output", required=True, metavar="FILE", help="Rendered git/theme.conf output path"
    )
    parser.add_argument(
        "--lazygit-template", default=None, metavar="FILE", help="Lazygit config template path (optional)"
    )
    parser.add_argument(
        "--lazygit-output", default=None, metavar="FILE", help="Rendered lazygit/config.yml output path (optional)"
    )
    parser.add_argument(
        "--yazi-template", default=None, metavar="FILE", help="Yazi theme template path (optional)"
    )
    parser.add_argument(
        "--yazi-output", default=None, metavar="FILE", help="Rendered yazi/theme.toml output path (optional)"
    )
    parser.add_argument(
        "--bat-template", default=None, metavar="FILE", help="Bat .tmTheme template path (optional)"
    )
    parser.add_argument(
        "--bat-config-dir", default=None, metavar="DIR", help="Bat config dir for themes/ and config (optional)"
    )
    parser.add_argument(
        "--eza-template", default=None, metavar="FILE", help="eza theme.yml template path (optional)"
    )
    parser.add_argument(
        "--eza-output", default=None, metavar="FILE", help="Rendered eza/theme.yml output path (optional)"
    )
    parser.add_argument(
        "--osc-output",
        default=None,
        metavar="FILE",
        help="Rendered OSC 4/10/11/12 terminal palette shell script path (optional)",
    )
    parser.add_argument("--nvim", metavar="FILE", help="Write nvim/theme.lua (optional)")


def main() -> None:
    parser = argparse.ArgumentParser(
        prog="render-theme.py",
        description="Apply dotfiles color themes from palettes.json",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("--verbose", "-v", action="store_true", help="Enable debug logging")

    subs = parser.add_subparsers(dest="command", metavar="COMMAND")
    subs.required = True

    p_apply = subs.add_parser("apply", help="Render templates (no nvim/validation side-effects)")
    _add_render_args(p_apply)
    p_apply.set_defaults(func=cmd_apply)

    p_set = subs.add_parser("set-theme", help="Validate, write nvim/theme.lua, and apply templates")
    _add_render_args(p_set)
    p_set.set_defaults(func=cmd_set_theme)

    p_help = subs.add_parser("help", help="List available themes and flavors")
    p_help.add_argument("--palette", required=True, metavar="FILE", help="Path to palettes.json")
    p_help.set_defaults(func=cmd_help)

    args = parser.parse_args()
    _setup_logging(getattr(args, "verbose", False))
    args.func(args)


if __name__ == "__main__":
    main()
