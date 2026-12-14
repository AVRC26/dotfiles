"""Tests for zero-Python Gogh + 16-color ANSI dotfiles configs and Bash set-theme."""

from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
import tomllib
import unittest
from pathlib import Path

import yaml

_REPO = Path(__file__).resolve().parent.parent.parent
_SRC = _REPO / "src"
_BASHRC = _SRC / ".bashrc"

_SAMPLE_TSV = "\n".join(
    [
        "Monokai Pro|dark|#2d2a2e|#fcfcfa|#fcfcfa|#2d2a2e|#ff6188|#a9dc76|#ffd866|#fc9867|#ab9df2|#78dce8|#fcfcfa|#727072|#ff6188|#a9dc76|#ffd866|#fc9867|#ab9df2|#78dce8|#fcfcfa",
        "Catppuccin Mocha|dark|#1e1e2e|#cdd6f4|#f5e0dc|#45475a|#f38ba8|#a6e3a1|#f9e2af|#89b4fa|#f5c2e7|#94e2d5|#bac2de|#585b70|#f38ba8|#a6e3a1|#f9e2af|#89b4fa|#f5c2e7|#94e2d5|#a6adc8",
        "Catppuccin Latte|light|#eff1f5|#4c4f69|#dc8a78|#5c5f77|#d20f39|#40a02b|#df8e1d|#1e66f5|#ea76cb|#179299|#acb0be|#6c6f85|#de293e|#49af3d|#eea02d|#456eff|#fe85d8|#2d9fa8|#bcc0cc",
        "Gruvbox Light|light|#fbf1c7|#3c3836|#3c3836|#fbf1c7|#cc241d|#98971a|#d79921|#458588|#b16286|#689d6a|#7c6f64|#928374|#9d0006|#79740e|#b57614|#076678|#8f3f71|#427b58|#3c3836",
    ]
) + "\n"


class TestStaticAnsiConfigs(unittest.TestCase):
    """Validate all static 16-color ANSI configuration files."""

    def test_starship_templates_are_static_ansi_and_valid_toml(self) -> None:
        """All 8 Starship templates have no COLOR_* placeholders and parse as valid TOML."""
        templates = sorted((_SRC / ".config" / "starship").glob("*.toml"))
        self.assertEqual(len(templates), 8)
        for tmpl in templates:
            raw = tmpl.read_text(encoding="utf-8")
            self.assertNotIn("{{COLOR_", raw, f"Leftover COLOR placeholder in {tmpl.name}")
            parsed = tomllib.loads(raw.replace("{{SEP_TRANS}}", ""))
            self.assertIn("palettes", parsed)

    def test_yazi_theme_is_valid_toml_without_placeholders(self) -> None:
        """Static yazi/theme.toml has no template placeholders and parses cleanly."""
        path = _SRC / ".config" / "yazi" / "theme.toml"
        raw = path.read_text(encoding="utf-8")
        self.assertNotIn("{{", raw)
        parsed = tomllib.loads(raw)
        self.assertIn("filetype", parsed)

    def test_lazygit_and_eza_configs_are_valid_yaml(self) -> None:
        """Static lazygit/config.yml and eza/theme.yml parse as valid YAML without placeholders."""
        for rel in ("lazygit/config.yml", "eza/theme.yml"):
            raw = (_SRC / ".config" / rel).read_text(encoding="utf-8")
            self.assertNotIn("{{", raw, f"Leftover placeholder in {rel}")
            data = yaml.safe_load(raw)
            self.assertIsInstance(data, dict)

    def test_bat_git_dircolors_static_configs(self) -> None:
        """Static bat/config, git/theme.conf, and dircolors use ANSI without placeholders."""
        bat_cfg = (_SRC / ".config" / "bat" / "config").read_text(encoding="utf-8")
        self.assertIn("--theme=ansi", bat_cfg)
        git_cfg = (_SRC / ".config" / "git" / "theme.conf").read_text(encoding="utf-8")
        self.assertIn("syntax-theme                 = ansi", git_cfg)
        self.assertNotIn("{{", git_cfg)
        dc = (_SRC / ".config" / "dircolors").read_text(encoding="utf-8")
        self.assertNotIn("{{", dc)
        self.assertIn("DIR    0;34", dc)

    def test_nvim_lua_files_parse_cleanly(self) -> None:
        """Neovim init.lua and colors/ansi.lua have valid Lua syntax."""
        if not shutil.which("nvim"):
            self.skipTest("nvim not installed")
        for rel in ("nvim/init.lua", "nvim/colors/ansi.lua"):
            lua_path = str(_SRC / ".config" / rel)
            res = subprocess.run(
                ["nvim", "--headless", "--clean", "-c", f'lua assert(loadfile("{lua_path}"))', "-c", "qa"],
                capture_output=True,
                text=True,
                timeout=15,
            )
            self.assertEqual(res.returncode, 0, f"Lua error in {rel}: {res.stderr}")


class TestBashGoghSetTheme(unittest.TestCase):
    """End-to-end tests for pure-Bash set-theme / get-theme in src/.bashrc."""

    def setUp(self) -> None:
        """Create an isolated temporary HOME with fixture gogh-themes.tsv and Starship templates."""
        self.tmp = Path(tempfile.mkdtemp(prefix="dotfiles-gogh-test-"))
        cfg = self.tmp / ".config"
        (cfg / "starship").mkdir(parents=True)
        (cfg / "yazi").mkdir(parents=True)
        (cfg / "gogh-themes.tsv").write_text(_SAMPLE_TSV, encoding="utf-8")
        for tmpl in (_SRC / ".config" / "starship").glob("*.toml"):
            shutil.copy(tmpl, cfg / "starship" / tmpl.name)

    def tearDown(self) -> None:
        """Remove temporary HOME directory."""
        shutil.rmtree(self.tmp, ignore_errors=True)

    def _run_bash(self, cmd: str) -> subprocess.CompletedProcess[str]:
        """Run a bash command after sourcing src/.bashrc in interactive-bypass mode."""
        # Strip the interactive-only early return guard so bash -c can source .bashrc functions
        script = f"""
        eval "$(sed '3,6d' '{_BASHRC}')"
        {cmd}
        """
        env = {**os.environ, "HOME": str(self.tmp), "TERM": "xterm-256color"}
        return subprocess.run(["bash", "-c", script], env=env, capture_output=True, text=True, timeout=15)

    def test_apply_theme_by_name_and_slug(self) -> None:
        """set-theme resolves exact and slugified names, writes osc-palette.sh and dotfiles-theme."""
        res = self._run_bash('set-theme --theme "catppuccin-latte"')
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("Applied: Catppuccin Latte (light)", res.stdout)

        osc = (self.tmp / ".config" / "osc-palette.sh").read_text(encoding="utf-8")
        self.assertIn('export DOTFILES_THEME_VARIANT="light"', osc)
        self.assertIn('_dot_osc "11;#eff1f5"', osc)
        self.assertIn('_dot_osc "10;#4c4f69"', osc)
        self.assertIn('_dot_osc "4;0;#5c5f77"', osc)
        self.assertIn('_dot_osc "4;15;#bcc0cc"', osc)

        theme_meta = (self.tmp / ".config" / "dotfiles-theme").read_text(encoding="utf-8").strip()
        self.assertEqual(theme_meta, "Catppuccin Latte|light")

    def test_unknown_theme_returns_nonzero(self) -> None:
        """Unknown theme name fails cleanly with non-zero exit code."""
        res = self._run_bash('set-theme --theme "NoSuchTheme999"')
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("not found", res.stderr)

    def test_list_search_and_variant_filters(self) -> None:
        """--search and --variant filter the Gogh catalog accurately."""
        res = self._run_bash('set-theme --search catppuccin --variant light')
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("Catppuccin Latte", res.stdout)
        self.assertNotIn("Catppuccin Mocha", res.stdout)

    def test_random_with_variant(self) -> None:
        """--random --variant dark applies a dark theme."""
        res = self._run_bash("set-theme --random --variant dark")
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("(dark)", res.stdout)

    def test_starship_template_switch_and_yazi_derivation(self) -> None:
        """--starship-template renders valid starship.toml and 1-line yazi/starship.toml."""
        res = self._run_bash("set-theme --starship-template sanmue --theme 'Monokai Pro'")
        self.assertEqual(res.returncode, 0, res.stderr)

        starship_txt = (self.tmp / ".config" / "starship.toml").read_text(encoding="utf-8")
        self.assertNotIn("{{SEP_TRANS}}", starship_txt)
        tomllib.loads(starship_txt)

        yazi_txt = (self.tmp / ".config" / "yazi" / "starship.toml").read_text(encoding="utf-8")
        self.assertIn("add_newline = false", yazi_txt)
        self.assertNotIn("$fill", yazi_txt)
        tomllib.loads(yazi_txt)

        gt = self._run_bash("get-theme")
        self.assertEqual(gt.returncode, 0, gt.stderr)
        self.assertIn("Monokai Pro", gt.stdout)
        self.assertIn("dark", gt.stdout)
        self.assertIn("sanmue", gt.stdout)


if __name__ == "__main__":
    unittest.main()
