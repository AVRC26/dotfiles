"""Unit tests for render-theme.py."""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import tempfile
import unittest
from io import StringIO
from pathlib import Path
from typing import Any
from unittest.mock import patch

# Load the module from its hyphenated filename
_SRC = Path(__file__).parent.parent
spec = importlib.util.spec_from_file_location("render_theme", _SRC / ".config" / "render-theme.py")
assert spec is not None
assert spec.loader is not None
rt: Any = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rt)


# ── Fixtures ───────────────────────────────────────────────────────────────────

MINIMAL_PALETTES: dict[str, Any] = {
    "monokai": {
        "_default_flavor": "spectrum",
        "_nvim": {"theme": "monokai-pro", "variant_key": "monokaipro_filter"},
        "_roles": {
            "SEG": ["accent1", "accent2", "accent3", "accent4", "accent5", "accent6"],
            "FG": "base",
            "OK": "accent4",
            "ERR": "accent1",
            "WARN": "accent2",
            "DC_DIR": "accent5",
            "GC_ADDED": "accent4",
        },
        "spectrum": {
            "accent1": "#fc618d",
            "accent2": "#fd9353",
            "accent3": "#fce566",
            "accent4": "#7bd88f",
            "accent5": "#5ad4e6",
            "accent6": "#948ae3",
            "base": "#f7f1ff",
        },
    },
    "catppuccin": {
        "_default_flavor": "mocha",
        "_nvim": {"theme": "catppuccin"},
        "_roles": {
            "SEG": ["mauve", "blue", "green", "yellow", "peach", "red"],
            "FG": "text",
            "OK": "green",
            "ERR": "red",
            "WARN": "yellow",
        },
        "mocha": {
            "mauve": "#cba6f7",
            "blue": "#89b4fa",
            "green": "#a6e3a1",
            "yellow": "#f9e2af",
            "peach": "#fab387",
            "red": "#f38ba8",
            "text": "#cdd6f4",
        },
    },
}


def make_palettes_file(tmp: str, data: dict[str, Any] | None = None) -> str:
    path = os.path.join(tmp, "palettes.json")
    with open(path, "w") as f:
        json.dump(data or MINIMAL_PALETTES, f)
    return path


def make_template(tmp: str, name: str, content: str) -> str:
    path = os.path.join(tmp, name)
    with open(path, "w") as f:
        f.write(content)
    return path


def make_render_args(
    tmp: str, pal: str, theme: str = "monokai", flavor: str = "spectrum"
) -> argparse.Namespace:
    return argparse.Namespace(
        palette=pal,
        theme=theme,
        flavor=flavor,
        sep=">",
        starship_template=os.path.join(tmp, "starship.tmpl"),
        starship_output=os.path.join(tmp, "starship.toml"),
        dircolors_template=os.path.join(tmp, "dircolors.tmpl"),
        dircolors_output=os.path.join(tmp, "dircolors"),
        git_template=os.path.join(tmp, "git.tmpl"),
        git_output=os.path.join(tmp, "git.conf"),
        nvim=None,
    )


# ── _validate_hex ──────────────────────────────────────────────────────────────


class TestValidateHex(unittest.TestCase):
    def test_valid(self) -> None:
        self.assertTrue(rt._validate_hex("#fc618d"))
        self.assertTrue(rt._validate_hex("#000000"))
        self.assertTrue(rt._validate_hex("#ffffff"))
        self.assertTrue(rt._validate_hex("#ABCDEF"))

    def test_invalid_format(self) -> None:
        self.assertFalse(rt._validate_hex("fc618d"))  # no #
        self.assertFalse(rt._validate_hex("#fc618"))  # too short
        self.assertFalse(rt._validate_hex("#fc618dff"))  # too long
        self.assertFalse(rt._validate_hex("#gggggg"))  # not hex
        self.assertFalse(rt._validate_hex(""))
        self.assertFalse(rt._validate_hex(None))
        self.assertFalse(rt._validate_hex(123))


# ── _hex_to_rgb_escape ─────────────────────────────────────────────────────────


class TestHexToRgb(unittest.TestCase):
    def test_black(self) -> None:
        self.assertEqual(rt._hex_to_rgb_escape("#000000"), "38;2;0;0;0")

    def test_white(self) -> None:
        self.assertEqual(rt._hex_to_rgb_escape("#ffffff"), "38;2;255;255;255")

    def test_color(self) -> None:
        self.assertEqual(rt._hex_to_rgb_escape("#fc618d"), "38;2;252;97;141")

    def test_invalid_returns_fallback(self) -> None:
        self.assertEqual(rt._hex_to_rgb_escape("bad"), "38;2;128;128;128")
        self.assertEqual(rt._hex_to_rgb_escape(""), "38;2;128;128;128")


# ── _load_palette ──────────────────────────────────────────────────────────────


class TestLoadPalette(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()

    def test_valid(self) -> None:
        path = make_palettes_file(self.tmp)
        data = rt._load_palette(path)
        self.assertIn("monokai", data)

    def test_missing_file(self) -> None:
        with self.assertRaises(SystemExit) as ctx:
            rt._load_palette("/nonexistent/palettes.json")
        self.assertEqual(ctx.exception.code, 2)

    def test_invalid_json(self) -> None:
        path = os.path.join(self.tmp, "bad.json")
        with open(path, "w") as f:
            f.write("{not valid json")
        with self.assertRaises(SystemExit) as ctx:
            rt._load_palette(path)
        self.assertEqual(ctx.exception.code, 2)

    def test_non_dict_json(self) -> None:
        path = os.path.join(self.tmp, "list.json")
        with open(path, "w") as f:
            json.dump([1, 2, 3], f)
        with self.assertRaises(SystemExit) as ctx:
            rt._load_palette(path)
        self.assertEqual(ctx.exception.code, 2)


# ── _resolve_theme_flavor ──────────────────────────────────────────────────────


class TestResolveThemeFlavor(unittest.TestCase):
    def setUp(self) -> None:
        self.data = MINIMAL_PALETTES

    def test_valid_explicit_flavor(self) -> None:
        _, f, flavor = rt._resolve_theme_flavor(self.data, "monokai", "spectrum")
        self.assertEqual(flavor, "spectrum")
        self.assertIn("accent1", f)

    def test_default_flavor(self) -> None:
        _, _, flavor = rt._resolve_theme_flavor(self.data, "monokai", "")
        self.assertEqual(flavor, "spectrum")  # _default_flavor

    def test_unknown_theme_exits(self) -> None:
        with self.assertRaises(SystemExit) as ctx:
            rt._resolve_theme_flavor(self.data, "nonexistent", "")
        self.assertEqual(ctx.exception.code, 1)

    def test_unknown_flavor_exits(self) -> None:
        with self.assertRaises(SystemExit) as ctx:
            rt._resolve_theme_flavor(self.data, "monokai", "ghost")
        self.assertEqual(ctx.exception.code, 1)


# ── _atomic_write ──────────────────────────────────────────────────────────────


class TestAtomicWrite(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()

    def test_creates_file(self) -> None:
        path = os.path.join(self.tmp, "out.txt")
        rt._atomic_write(path, "hello world")
        self.assertEqual(Path(path).read_text(), "hello world")

    def test_creates_nested_dirs(self) -> None:
        path = os.path.join(self.tmp, "a", "b", "c.txt")
        rt._atomic_write(path, "deep")
        self.assertTrue(os.path.exists(path))

    def test_overwrites_existing(self) -> None:
        path = os.path.join(self.tmp, "out.txt")
        rt._atomic_write(path, "v1")
        rt._atomic_write(path, "v2")
        self.assertEqual(Path(path).read_text(), "v2")


# ── _render_template ───────────────────────────────────────────────────────────


class TestRenderTemplate(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()

    def test_substitution(self) -> None:
        tmpl = make_template(self.tmp, "t.tmpl", "color = {{MY_COLOR}}")
        out = os.path.join(self.tmp, "out.txt")
        rt._render_template(tmpl, out, {"MY_COLOR": "#ff0000"})
        self.assertEqual(Path(out).read_text(), "color = #ff0000")

    def test_multiple_substitutions(self) -> None:
        tmpl = make_template(self.tmp, "t.tmpl", "a={{A}} b={{B}}")
        out = os.path.join(self.tmp, "out.txt")
        rt._render_template(tmpl, out, {"A": "1", "B": "2"})
        self.assertEqual(Path(out).read_text(), "a=1 b=2")

    def test_missing_template_exits(self) -> None:
        with self.assertRaises(SystemExit) as ctx:
            rt._render_template("/no/such/tmpl", "/tmp/out", {})
        self.assertEqual(ctx.exception.code, 2)


# ── _write_nvim_theme ──────────────────────────────────────────────────────────


class TestWriteNvimTheme(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()

    def test_basic(self) -> None:
        t = {"_nvim": {"theme": "monokai-pro", "variant_key": "filter"}}
        path = os.path.join(self.tmp, "theme.lua")
        rt._write_nvim_theme(t, "spectrum", path)
        content = Path(path).read_text()
        self.assertIn('vim.g.active_theme = "monokai-pro"', content)
        self.assertIn('vim.g.filter = "spectrum"', content)

    def test_no_variant_key(self) -> None:
        t = {"_nvim": {"theme": "catppuccin"}}
        path = os.path.join(self.tmp, "theme.lua")
        rt._write_nvim_theme(t, "mocha", path)
        content = Path(path).read_text()
        self.assertIn('vim.g.active_theme = "catppuccin"', content)
        self.assertNotIn("vim.g.", content.replace("vim.g.active_theme", ""))

    def test_no_nvim_key(self) -> None:
        t: dict[str, Any] = {}
        path = os.path.join(self.tmp, "theme.lua")
        rt._write_nvim_theme(t, "dark", path)
        content = Path(path).read_text()
        self.assertIn("vim.g.active_theme", content)


# ── _apply_templates ───────────────────────────────────────────────────────────


class TestApplyTemplates(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()
        self.pal = make_palettes_file(self.tmp)

    def _make_args(self, theme: str = "monokai", flavor: str = "spectrum") -> argparse.Namespace:
        make_template(
            self.tmp, "starship.tmpl", "sep={{SEP_TRANS}} fg={{COLOR_FG}} seg0={{COLOR_SEG0}}"
        )
        make_template(self.tmp, "dircolors.tmpl", "dir={{DC_DIR}}")
        make_template(self.tmp, "git.tmpl", "added={{GC_ADDED}}")
        return make_render_args(self.tmp, self.pal, theme, flavor)

    def test_starship_rendered(self) -> None:
        args = self._make_args()
        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "monokai", "spectrum")
        rt._apply_templates(t, f, ">", args)
        content = Path(args.starship_output).read_text()
        self.assertIn("sep=>", content)
        self.assertIn("fg=#f7f1ff", content)
        self.assertIn("seg0=#fc618d", content)

    def test_dircolors_rendered(self) -> None:
        args = self._make_args()
        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "monokai", "spectrum")
        rt._apply_templates(t, f, ">", args)
        content = Path(args.dircolors_output).read_text()
        self.assertIn("38;2;", content)  # DC_DIR hex converted to RGB

    def test_terminal_fallback_renders_from_fallback(self) -> None:
        """Nvim-only flavor with _terminal_fallback should render using fallback's colors."""
        data: dict[str, Any] = {
            "monokai": {
                "_roles": {
                    "SEG": ["accent1"],
                    "FG": "base",
                    "OK": "accent1",
                    "ERR": "accent1",
                    "WARN": "accent1",
                    "DC_DIR": "accent1",
                    "GC_ADDED": "accent1",
                    "BG": "base",
                    "TEXT": "base",
                },
                "spectrum": {
                    "accent1": "#fc618d",
                    "base": "#f7f1ff",
                },
                "day": {
                    "_terminal_fallback": "spectrum",
                },
            }
        }
        args = self._make_args()
        theme_dict = data["monokai"]
        day_dict = theme_dict["day"]
        rt._apply_templates(theme_dict, day_dict, ">", args)
        content = Path(args.starship_output).read_text()
        # Should render spectrum's colors, not empty
        self.assertIn("#fc618d", content)

    def test_nvimonly_without_fallback_skips(self) -> None:
        """Nvim-only flavor with no _terminal_fallback should skip template rendering."""
        args = self._make_args()
        flavor_dict: dict[str, Any] = {"_nvim": {"theme": "monokai-pro"}}
        theme_dict: dict[str, Any] = MINIMAL_PALETTES["monokai"]
        rt._apply_templates(theme_dict, flavor_dict, ">", args)
        # starship output should not have been written
        self.assertFalse(Path(args.starship_output).exists())


# ── _merge_roles ───────────────────────────────────────────────────────────────


class TestMergeRoles(unittest.TestCase):
    def test_flavor_with_no_override_inherits_theme_defaults(self) -> None:
        """A flavor with no _roles at all (None) resolves to the theme defaults unchanged."""
        theme = {"BG": "bg", "SEG": ["red", "green"]}
        self.assertEqual(rt._merge_roles(theme, None), theme)

    def test_flavor_partial_override_inherits_missing_keys(self) -> None:
        """A flavor _roles with only one key still inherits every other key from the theme default."""
        theme = {"BG": "bg", "DC_DIR": "cyan", "SEG": ["red", "green"]}
        flavor = {"SEG": ["blue", "yellow"]}
        merged = rt._merge_roles(theme, flavor)
        self.assertEqual(merged, {"BG": "bg", "DC_DIR": "cyan", "SEG": ["blue", "yellow"]})

    def test_apply_templates_resolves_partial_override_end_to_end(self) -> None:
        """A flavor whose _roles only declares SEG must still render DC_DIR/GC_ADDED from the theme default."""
        tmp = tempfile.mkdtemp()
        make_template(tmp, "starship.tmpl", "seg0={{COLOR_SEG0}}")
        make_template(tmp, "dircolors.tmpl", "dir={{DC_DIR}}")
        make_template(tmp, "git.tmpl", "added={{GC_ADDED}}")
        pal = make_palettes_file(tmp)
        args = make_render_args(tmp, pal)
        data = rt._load_palette(args.palette)
        theme_dict, _, _ = rt._resolve_theme_flavor(data, "monokai", "spectrum")
        # Flavor override with only SEG set — DC_DIR/GC_ADDED must come from theme_dict["_roles"].
        partial_flavor_dict = {**theme_dict["spectrum"], "_roles": {"SEG": ["accent2"]}}
        rt._apply_templates(theme_dict, partial_flavor_dict, ">", args)
        starship_content = Path(args.starship_output).read_text()
        dircolors_content = Path(args.dircolors_output).read_text()
        git_content = Path(args.git_output).read_text()
        self.assertIn("seg0=#fd9353", starship_content)  # accent2, from the override
        self.assertIn("38;2;90;212;230", dircolors_content)  # DC_DIR=accent5, from theme default
        self.assertIn("added=#7bd88f", git_content)  # GC_ADDED=accent4, from theme default


# ── cmd_help ───────────────────────────────────────────────────────────────────


class TestCmdHelp(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()

    def test_lists_themes(self) -> None:
        pal = make_palettes_file(self.tmp)
        args = argparse.Namespace(palette=pal)
        with patch("sys.stdout", new_callable=StringIO) as mock_out:
            rt.cmd_help(args)
        output = mock_out.getvalue()
        self.assertIn("monokai", output)
        self.assertIn("catppuccin", output)
        self.assertIn("spectrum", output)
        self.assertIn("default:", output)


# ── cmd_set_theme ──────────────────────────────────────────────────────────────


class TestCmdSetTheme(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()
        self.pal = make_palettes_file(self.tmp)
        make_template(self.tmp, "starship.tmpl", "sep={{SEP_TRANS}}")
        make_template(self.tmp, "dircolors.tmpl", "d={{DC_DIR}}")
        make_template(self.tmp, "git.tmpl", "a={{GC_ADDED}}")

    def _args(self, theme: str = "monokai", flavor: str = "spectrum") -> argparse.Namespace:
        args = make_render_args(self.tmp, self.pal, theme, flavor)
        args.nvim = os.path.join(self.tmp, "theme.lua")
        return args

    def test_applies_and_writes_nvim(self) -> None:
        args = self._args()
        rt.cmd_set_theme(args)
        self.assertTrue(os.path.exists(args.starship_output))
        self.assertTrue(os.path.exists(args.nvim))
        self.assertIn("monokai-pro", Path(args.nvim).read_text())

    def test_default_flavor_resolved(self) -> None:
        args = self._args(flavor="")  # should resolve to "spectrum"
        rt.cmd_set_theme(args)
        self.assertTrue(os.path.exists(args.nvim))

    def test_unknown_theme_exits(self) -> None:
        args = self._args(theme="ghost")
        with self.assertRaises(SystemExit):
            rt.cmd_set_theme(args)


# ── cmd_apply ──────────────────────────────────────────────────────────────────


class TestCmdApply(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()
        self.pal = make_palettes_file(self.tmp)
        make_template(self.tmp, "starship.tmpl", "x={{COLOR_FG}}")
        make_template(self.tmp, "dircolors.tmpl", "d={{DC_DIR}}")
        make_template(self.tmp, "git.tmpl", "a={{GC_ADDED}}")

    def test_renders_without_nvim(self) -> None:
        args = make_render_args(self.tmp, self.pal)
        rt.cmd_apply(args)
        self.assertTrue(os.path.exists(args.starship_output))
        self.assertIsNone(args.nvim)
        self.assertFalse(os.path.exists(os.path.join(self.tmp, "theme.lua")))

    def test_renders_with_nvim(self) -> None:
        args = make_render_args(self.tmp, self.pal)
        args.nvim = os.path.join(self.tmp, "theme.lua")
        rt.cmd_apply(args)
        self.assertTrue(os.path.exists(args.nvim))


# ── _blend_hex ─────────────────────────────────────────────────────────────────


class TestBlendHex(unittest.TestCase):
    def test_full_alpha_returns_fg(self) -> None:
        # alpha=1.0 → result equals fg
        result = rt._blend_hex("#ffffff", "#000000", 1.0)
        self.assertEqual(result, "#ffffff")

    def test_zero_alpha_returns_bg(self) -> None:
        # alpha=0.0 → result equals bg
        result = rt._blend_hex("#ffffff", "#000000", 0.0)
        self.assertEqual(result, "#000000")

    def test_half_alpha_blends(self) -> None:
        # alpha=0.5 → midpoint of white/black = #7f7f7f (int truncation)
        result = rt._blend_hex("#ffffff", "#000000", 0.5)
        # int(255*0.5 + 0*0.5) = 127 = 0x7f
        self.assertEqual(result, "#7f7f7f")

    def test_invalid_fg_returns_bg(self) -> None:
        result = rt._blend_hex("notacolor", "#aabbcc", 0.5)
        self.assertEqual(result, "#aabbcc")

    def test_both_invalid_returns_fallback(self) -> None:
        result = rt._blend_hex("bad", "alsabad", 0.5)
        self.assertEqual(result, "#808080")


# ── _is_dark ───────────────────────────────────────────────────────────────────


class TestIsDark(unittest.TestCase):
    def test_black_is_dark(self) -> None:
        self.assertTrue(rt._is_dark("#000000"))

    def test_white_is_light(self) -> None:
        self.assertFalse(rt._is_dark("#ffffff"))

    def test_dark_hex_is_dark(self) -> None:
        self.assertTrue(rt._is_dark("#1e1e2e"))  # catppuccin mocha base

    def test_invalid_defaults_to_dark(self) -> None:
        self.assertTrue(rt._is_dark("notacolor"))
        self.assertTrue(rt._is_dark(""))


# ── _apply_templates: delta computed placeholders ──────────────────────────────

DELTA_PALETTES: dict[str, Any] = {
    "testtheme": {
        "_default_flavor": "dark",
        "_nvim": {"theme": "testtheme"},
        "_roles": {
            "SEG": ["accent1"],
            "FG": "fg",
            "OK": "green",
            "ERR": "red",
            "WARN": "yellow",
            "BG": "bg",
            "GC_NEW": "green",
            "GC_OLD": "red",
        },
        "dark": {
            "accent1": "#fc618d",
            "fg": "#f7f1ff",
            "bg": "#1e1e2e",
            "green": "#7bd88f",
            "red": "#fc618d",
            "yellow": "#fd9353",
        },
    },
}


class TestApplyTemplatesDelta(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()
        # Write palettes.json with DELTA_PALETTES
        self.pal_path = os.path.join(self.tmp, "palettes.json")
        with open(self.pal_path, "w") as f:
            json.dump(DELTA_PALETTES, f)
        # Write templates
        make_template(self.tmp, "starship.tmpl", "fg={{COLOR_FG}}")
        make_template(self.tmp, "dircolors.tmpl", "dummy=no_dc_roles")
        make_template(
            self.tmp,
            "git.tmpl",
            (
                "plus_bg={{GC_PLUS_BG}} minus_bg={{GC_MINUS_BG}} "
                "plus_emph={{GC_PLUS_EMPH_BG}} minus_emph={{GC_MINUS_EMPH_BG}} "
                "syntax={{DELTA_SYNTAX_THEME}}"
            ),
        )

    def _args(self) -> argparse.Namespace:
        return argparse.Namespace(
            palette=self.pal_path,
            theme="testtheme",
            flavor="dark",
            sep=">",
            starship_template=os.path.join(self.tmp, "starship.tmpl"),
            starship_output=os.path.join(self.tmp, "starship.toml"),
            dircolors_template=os.path.join(self.tmp, "dircolors.tmpl"),
            dircolors_output=os.path.join(self.tmp, "dircolors"),
            git_template=os.path.join(self.tmp, "git.tmpl"),
            git_output=os.path.join(self.tmp, "git.conf"),
            nvim=None,
        )

    def test_delta_computed_placeholders_substituted(self) -> None:
        args = self._args()
        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)
        content = Path(args.git_output).read_text()
        # No literal {{...}} placeholders should remain
        self.assertNotIn("{{GC_PLUS_BG}}", content)
        self.assertNotIn("{{GC_MINUS_BG}}", content)
        self.assertNotIn("{{GC_PLUS_EMPH_BG}}", content)
        self.assertNotIn("{{GC_MINUS_EMPH_BG}}", content)
        self.assertNotIn("{{DELTA_SYNTAX_THEME}}", content)
        # Values should be hex colors or theme name
        self.assertIn("plus_bg=#", content)
        self.assertIn("minus_bg=#", content)
        self.assertIn("syntax=", content)

    def test_delta_syntax_theme_dark_bg(self) -> None:
        args = self._args()
        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)
        content = Path(args.git_output).read_text()
        # bg=#1e1e2e is dark → should use TwoDark
        self.assertIn("syntax=TwoDark", content)

    def test_gitcolors_template_omits_color_diff_section(self) -> None:
        """Verify gitcolors-template omits [color "diff"] so delta owns diff colors."""
        template_path = Path(__file__).resolve().parent.parent / ".config" / "gitcolors-template"
        active_lines = [
            line.strip()
            for line in template_path.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.lstrip().startswith("#")
        ]
        self.assertNotIn('[color "diff"]', active_lines)
        self.assertIn('[delta "theme-colors"]', active_lines)
        self.assertIn('[color "status"]', active_lines)

    def test_lazygit_and_yazi_templates_rendered_completely(self) -> None:
        """Verify real lazygit and yazi templates render with zero leftover placeholders."""
        cfg_dir = Path(__file__).resolve().parent.parent / ".config"
        lg_out = os.path.join(self.tmp, "lazygit.yml")
        yz_out = os.path.join(self.tmp, "yazi.toml")
        args = self._args()
        args.lazygit_template = str(cfg_dir / "lazygit" / "config-template.yml")
        args.lazygit_output = lg_out
        args.yazi_template = str(cfg_dir / "yazi" / "theme-template.toml")
        args.yazi_output = yz_out

        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)

        import tomllib

        lg_content = Path(lg_out).read_text(encoding="utf-8")
        yz_content = Path(yz_out).read_text(encoding="utf-8")
        self.assertNotIn("{{", lg_content)
        self.assertNotIn("{{", yz_content)
        self.assertIn("diffRenderers:", lg_content)
        self.assertIn("delta --paging=never", lg_content)
        self.assertIn('border_style  = { fg = "#', yz_content)
        parsed_yz = tomllib.loads(yz_content)
        self.assertIn("indicator", parsed_yz)
        self.assertTrue(parsed_yz["indicator"]["current"]["bg"].startswith("#"))
        self.assertNotIn("fg", parsed_yz["indicator"]["current"])
        self.assertNotIn("icon", parsed_yz)
        rules = parsed_yz["filetype"]["rules"]
        urls = [r.get("url", "") for r in rules]
        self.assertIn("*/", urls)
        self.assertTrue(any("ts" in u and "json" in u for u in urls))
        self.assertTrue(any("md" in u and "yaml" in u for u in urls))

    def test_bat_tmtheme_config_and_stale_cleanup(self) -> None:
        """Verify bat .tmTheme, config, yazi bat-theme.lua, and stale theme pruning."""
        import xml.etree.ElementTree as ET

        cfg_dir = Path(__file__).resolve().parent.parent / ".config"
        bat_cfg_dir = Path(self.tmp) / "bat"
        stale = bat_cfg_dir / "themes" / "dotfiles-old-stale.tmTheme"
        stale.parent.mkdir(parents=True, exist_ok=True)
        stale.write_text("stale", encoding="utf-8")

        yz_out = os.path.join(self.tmp, "yazi", "theme.toml")
        args = self._args()
        args.yazi_template = str(cfg_dir / "yazi" / "theme-template.toml")
        args.yazi_output = yz_out
        args.bat_template = str(cfg_dir / "bat" / "theme-template.tmTheme")
        args.bat_config_dir = str(bat_cfg_dir)

        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)

        expected_name = "dotfiles-testtheme-dark"
        tmtheme = bat_cfg_dir / "themes" / f"{expected_name}.tmTheme"
        self.assertTrue(tmtheme.exists())
        self.assertFalse(stale.exists())
        tm_content = tmtheme.read_text(encoding="utf-8")
        self.assertNotIn("{{", tm_content)
        ET.fromstring(tm_content)  # valid XML

        bat_cfg_text = (bat_cfg_dir / "config").read_text(encoding="utf-8")
        self.assertIn(f'--theme="{expected_name}"', bat_cfg_text)
        self.assertIn("--decorations=always", bat_cfg_text)
        bat_lua = Path(self.tmp) / "yazi" / "bat-theme.lua"
        self.assertIn(f'return "{expected_name}"', bat_lua.read_text(encoding="utf-8"))
        # git-delta also uses the generated .tmTheme for unsupported themes
        self.assertIn(f"syntax={expected_name}", Path(args.git_output).read_text(encoding="utf-8"))

    def test_bat_and_delta_use_builtin_syntax_theme(self) -> None:
        """Verify built-in bat/delta themes skip .tmTheme generation and sync bat + delta."""
        cfg_dir = Path(__file__).resolve().parent.parent / ".config"
        bat_cfg_dir = Path(self.tmp) / "bat-builtin"
        stale = bat_cfg_dir / "themes" / "dotfiles-old-stale.tmTheme"
        stale.parent.mkdir(parents=True, exist_ok=True)
        stale.write_text("stale", encoding="utf-8")

        yz_out = os.path.join(self.tmp, "yazi-builtin", "theme.toml")
        args = self._args()
        args.yazi_template = str(cfg_dir / "yazi" / "theme-template.toml")
        args.yazi_output = yz_out
        args.bat_template = str(cfg_dir / "bat" / "theme-template.tmTheme")
        args.bat_config_dir = str(bat_cfg_dir)

        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        f = {**f, "_delta": {"syntax_theme": "Catppuccin Mocha"}}
        rt._apply_templates(t, f, ">", args)

        self.assertFalse(stale.exists())
        self.assertEqual(list((bat_cfg_dir / "themes").glob("dotfiles-*.tmTheme")), [])
        self.assertIn('--theme="Catppuccin Mocha"', (bat_cfg_dir / "config").read_text(encoding="utf-8"))
        bat_lua = Path(self.tmp) / "yazi-builtin" / "bat-theme.lua"
        self.assertIn('return "Catppuccin Mocha"', bat_lua.read_text(encoding="utf-8"))
        self.assertIn("syntax=Catppuccin Mocha", Path(args.git_output).read_text(encoding="utf-8"))

    def test_bat_and_delta_fallback_for_unbundled_syntax_theme(self) -> None:
        """Verify unbundled _delta.syntax_theme names (e.g. tokyonight_night) use generated .tmTheme."""
        cfg_dir = Path(__file__).resolve().parent.parent / ".config"
        bat_cfg_dir = Path(self.tmp) / "bat-unbundled"
        yz_out = os.path.join(self.tmp, "yazi-unbundled", "theme.toml")
        args = self._args()
        args.theme = "tokyonight"
        args.flavor = "night"
        args.yazi_template = str(cfg_dir / "yazi" / "theme-template.toml")
        args.yazi_output = yz_out
        args.bat_template = str(cfg_dir / "bat" / "theme-template.tmTheme")
        args.bat_config_dir = str(bat_cfg_dir)

        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        f = {**f, "_delta": {"syntax_theme": "tokyonight_night"}}
        rt._apply_templates(t, f, ">", args)

        expected = "dotfiles-tokyonight-night"
        self.assertTrue((bat_cfg_dir / "themes" / f"{expected}.tmTheme").exists())
        self.assertIn(f'--theme="{expected}"', (bat_cfg_dir / "config").read_text(encoding="utf-8"))
        self.assertIn(f'return "{expected}"', (Path(self.tmp) / "yazi-unbundled" / "bat-theme.lua").read_text(encoding="utf-8"))
        self.assertIn(f"syntax={expected}", Path(args.git_output).read_text(encoding="utf-8"))

    def test_resolve_syntax_theme_monokai_light(self) -> None:
        """Verify Monokai Extended upgrades to Monokai Extended Light on light backgrounds."""
        name, gen = rt._resolve_syntax_theme(
            {"_delta": {"syntax_theme": "Monokai Extended"}},
            {},
            "#fafafa",
            "monokai",
            "light",
            has_bat_template=True,
        )
        self.assertEqual(name, "Monokai Extended Light")
        self.assertFalse(gen)

    def test_derive_yazi_starship_all_templates_single_line(self) -> None:
        """Verify _derive_yazi_starship produces valid 1-line TOML for all 8 templates."""
        import tomllib

        starship_dir = Path(__file__).resolve().parent.parent / ".config" / "starship"
        templates = sorted(starship_dir.glob("*.toml"))
        self.assertEqual(len(templates), 8)
        for tmpl_path in templates:
            rendered = tmpl_path.read_text(encoding="utf-8").replace("{{SEP_TRANS}}", ">")
            derived = rt._derive_yazi_starship(rendered)
            parsed = tomllib.loads(derived)
            self.assertFalse(parsed.get("add_newline"), f"{tmpl_path.name} must disable add_newline")
            fmt = parsed["format"]
            self.assertNotIn("$line_break", fmt, f"{tmpl_path.name} leaked $line_break")
            self.assertNotIn("$character", fmt, f"{tmpl_path.name} leaked $character")
            self.assertNotIn("$fill", fmt, f"{tmpl_path.name} leaked $fill")
            self.assertNotIn("$memory_usage", fmt, f"{tmpl_path.name} leaked stats row")
            self.assertNotIn("\n", fmt.strip(), f"{tmpl_path.name} must be single-line")
            self.assertIn("$directory", fmt, f"{tmpl_path.name} missing $directory")
            self.assertIn("$git_branch", fmt, f"{tmpl_path.name} missing $git_branch")

    def test_eza_template_rendered_completely(self) -> None:
        """Verify eza theme-template.yml renders with zero leftover placeholders."""
        cfg_dir = Path(__file__).resolve().parent.parent / ".config"
        ez_out = os.path.join(self.tmp, "eza", "theme.yml")
        args = self._args()
        args.eza_template = str(cfg_dir / "eza" / "theme-template.yml")
        args.eza_output = ez_out

        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)

        content = Path(ez_out).read_text(encoding="utf-8")
        self.assertNotIn("{{", content)
        self.assertNotIn('""', content)
        self.assertIn("colourful: true", content)
        self.assertIn("git_repo:", content)

    def test_contrast_fg_picks_higher_contrast_candidate(self) -> None:
        """Verify _contrast_fg picks dark text on bright cyan even on light themes."""
        # Light theme: light FG (#ddd3b7) vs dark TEXT (#1f2430) on bright cyan (#97e0da)
        self.assertEqual(rt._contrast_fg("#97e0da", "#ddd3b7", "#1f2430"), "#1f2430")

    def test_osc_palette_sh_generated_with_guards_and_16_ansi_slots(self) -> None:
        """Verify --osc-output emits guarded OSC 4/10/11/12 script with all 16 ANSI colors."""
        osc_out = os.path.join(self.tmp, "osc-palette.sh")
        args = self._args()
        args.osc_output = osc_out

        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)

        osc_text = Path(osc_out).read_text(encoding="utf-8")
        self.assertIn("[ -t 1 ]", osc_text)
        self.assertIn('"dumb"', osc_text)
        self.assertIn("TMUX", osc_text)
        self.assertNotIn(r'\"$1\"', osc_text)
        self.assertIn(' "$1"', osc_text)
        self.assertIn('"10;#', osc_text)
        self.assertIn('"11;#', osc_text)
        self.assertIn('"12;#', osc_text)
        for idx in range(16):
            self.assertIn(f'"4;{idx};#', osc_text)

    def test_terminal_ansi_bright_black_contrast_guard(self) -> None:
        """Verify dark-on-dark DC_DIMMED (#000000 on #0b0e14) is lightened for ANSI slot 8."""
        pal = rt._build_terminal_ansi_palette(
            bg_hex="#0b0e14",
            text_hex="#bfbdb6",
            dc_dimmed="#000000",
            ok_hex="#aad94c",
            warn_hex="#ff8f40",
            err_hex="#d95757",
            gc_branch="#59c2ff",
            gc_frag="#cb9ff8",
            seg_hexes=["#d95757", "#ff8f40", "#d2a6ff", "#aad94c", "#39bae6", "#e6b450", "#636a72"],
        )
        self.assertNotEqual(pal["ANSI_8"].lower(), "#000000")
        self.assertGreaterEqual(rt._contrast_ratio(pal["ANSI_8"], "#0b0e14"), 3.0)

    def test_ensure_contrast_preserves_passing_and_nudges_failing(self) -> None:
        """Verify _ensure_contrast leaves passing colors untouched and fixes low-contrast ones."""
        # catppuccin/mocha sky on mocha BG (10.54:1) -> untouched
        self.assertEqual(rt._ensure_contrast("#89dceb", "#1e1e2e", 4.5), "#89dceb")
        # ayu/light pale orange on white BG (2.23:1) -> darkened to >= 4.5:1
        fixed_light = rt._ensure_contrast("#fa8d3e", "#f8f9fa", 4.5)
        self.assertNotEqual(fixed_light.lower(), "#fa8d3e")
        self.assertGreaterEqual(rt._contrast_ratio(fixed_light, "#f8f9fa"), 4.5)
        # dark blue on dark BG -> lightened to >= 4.5:1
        fixed_dark = rt._ensure_contrast("#101521", "#1f2430", 4.5)
        self.assertGreaterEqual(rt._contrast_ratio(fixed_dark, "#1f2430"), 4.5)
        # Dark theme: dark FG (#1e1e2e) vs light TEXT (#cdd6f4) on bright sky (#89dceb)
        self.assertEqual(rt._contrast_fg("#89dceb", "#1e1e2e", "#cdd6f4"), "#1e1e2e")

    def test_lazygit_and_yazi_skipped_when_omitted(self) -> None:
        """Verify omitting optional lazygit/yazi args does not error or create files."""
        args = self._args()
        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "testtheme", "dark")
        rt._apply_templates(t, f, ">", args)
        self.assertFalse(os.path.exists(os.path.join(self.tmp, "lazygit.yml")))
        self.assertFalse(os.path.exists(os.path.join(self.tmp, "yazi.toml")))


# ── _apply_templates: nvim-only flavor (empty palette) ────────────────────────


NVIM_ONLY_PALETTES: dict[str, Any] = {
    "nvimonly": {
        "_default_flavor": "dark",
        "_nvim": {"theme": "somecolorscheme"},
        "_roles": {},
        "dark": {
            "_delta": {"syntax_theme": "Dracula"},
        },
    },
}


class TestApplyTemplatesNvimOnly(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()
        self.pal_path = os.path.join(self.tmp, "palettes.json")
        with open(self.pal_path, "w") as f:
            json.dump(NVIM_ONLY_PALETTES, f)
        make_template(self.tmp, "starship.tmpl", "fg={{COLOR_FG}}")
        make_template(self.tmp, "dircolors.tmpl", "dummy=x")
        make_template(self.tmp, "git.tmpl", "a={{GC_ADDED}}")

    def test_nvim_only_no_output_files(self) -> None:
        args = argparse.Namespace(
            palette=self.pal_path,
            theme="nvimonly",
            flavor="dark",
            sep=">",
            starship_template=os.path.join(self.tmp, "starship.tmpl"),
            starship_output=os.path.join(self.tmp, "starship.toml"),
            dircolors_template=os.path.join(self.tmp, "dircolors.tmpl"),
            dircolors_output=os.path.join(self.tmp, "dircolors"),
            git_template=os.path.join(self.tmp, "git.tmpl"),
            git_output=os.path.join(self.tmp, "git.conf"),
            nvim=None,
        )
        data = rt._load_palette(args.palette)
        t, f, _ = rt._resolve_theme_flavor(data, "nvimonly", "dark")
        rt._apply_templates(t, f, ">", args)
        # No output files should have been written
        self.assertFalse(os.path.exists(args.starship_output))
        self.assertFalse(os.path.exists(args.dircolors_output))
        self.assertFalse(os.path.exists(args.git_output))


# ── main() entry point ─────────────────────────────────────────────────────────


class TestMainEntryPoint(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.mkdtemp()
        self.pal = make_palettes_file(self.tmp)
        make_template(self.tmp, "starship.tmpl", "sep={{SEP_TRANS}}")
        make_template(self.tmp, "dircolors.tmpl", "d={{DC_DIR}}")
        make_template(self.tmp, "git.tmpl", "a={{GC_ADDED}}")

    def _apply_argv(self, extra: list[str]) -> list[str]:
        return [
            "render-theme.py",
            "apply",
            "--palette",
            self.pal,
            "--theme",
            "monokai",
            "--flavor",
            "spectrum",
            "--sep",
            ">",
            "--starship-template",
            os.path.join(self.tmp, "starship.tmpl"),
            "--starship-output",
            os.path.join(self.tmp, "starship.toml"),
            "--dircolors-template",
            os.path.join(self.tmp, "dircolors.tmpl"),
            "--dircolors-output",
            os.path.join(self.tmp, "dircolors"),
            "--git-template",
            os.path.join(self.tmp, "git.tmpl"),
            "--git-output",
            os.path.join(self.tmp, "git.conf"),
        ] + extra

    def test_main_apply_subcommand(self) -> None:
        with patch("sys.argv", self._apply_argv([])):
            rt.main()
        self.assertTrue(os.path.exists(os.path.join(self.tmp, "starship.toml")))

    def test_starship_color_surface_elevated_from_bg(self) -> None:
        """Verify `{{COLOR_SURFACE}}` is computed by blending BG 14% toward TEXT."""
        pal_path = os.path.join(self.tmp, "surface-palettes.json")
        Path(pal_path).write_text(
            json.dumps(
                {
                    "monokai": {
                        "_default_flavor": "spectrum",
                        "_roles": {"SEG": ["c0"], "BG": "bg", "TEXT": "text", "FG": "bg"},
                        "spectrum": {"bg": "#1e1e2e", "text": "#cdd6f4", "c0": "#89b4fa"},
                    }
                }
            ),
            encoding="utf-8",
        )
        make_template(self.tmp, "starship.tmpl", "bg={{COLOR_BG}} surface={{COLOR_SURFACE}}")
        argv = self._apply_argv([])
        argv[argv.index("--palette") + 1] = pal_path
        with patch("sys.argv", argv):
            rt.main()
        rendered = Path(self.tmp, "starship.toml").read_text(encoding="utf-8")
        self.assertNotIn("{{COLOR_SURFACE}}", rendered)
        bg_val = rendered.split("bg=")[1].split(" ")[0]
        surface_val = rendered.split("surface=")[1].strip()
        self.assertEqual(bg_val, "#1e1e2e")
        self.assertNotEqual(bg_val, surface_val)
        self.assertTrue(rt._validate_hex(surface_val))

    def test_main_set_theme_subcommand(self) -> None:
        nvim_path = os.path.join(self.tmp, "theme.lua")
        argv = [
            "render-theme.py",
            "set-theme",
            "--palette",
            self.pal,
            "--theme",
            "monokai",
            "--flavor",
            "spectrum",
            "--sep",
            ">",
            "--starship-template",
            os.path.join(self.tmp, "starship.tmpl"),
            "--starship-output",
            os.path.join(self.tmp, "starship.toml"),
            "--dircolors-template",
            os.path.join(self.tmp, "dircolors.tmpl"),
            "--dircolors-output",
            os.path.join(self.tmp, "dircolors"),
            "--git-template",
            os.path.join(self.tmp, "git.tmpl"),
            "--git-output",
            os.path.join(self.tmp, "git.conf"),
            "--nvim",
            nvim_path,
        ]
        with patch("sys.argv", argv):
            rt.main()
        self.assertTrue(os.path.exists(nvim_path))

    def test_main_help_subcommand(self) -> None:
        with (
            patch("sys.argv", ["render-theme.py", "help", "--palette", self.pal]),
            patch("sys.stdout", new_callable=StringIO) as mock_out,
        ):
            rt.main()
        self.assertIn("monokai", mock_out.getvalue())

    def test_main_no_subcommand_exits(self) -> None:
        with patch("sys.argv", ["render-theme.py"]), self.assertRaises(SystemExit):
            rt.main()


if __name__ == "__main__":
    unittest.main()
