# Hurleyus

Catppuccin Mocha for Omarchy, dressed in Hurley rally livery. Mocha everywhere the palette reaches — terminals, editors, shell — with the Audi quattro artwork carrying the rest.

Forked from the stock Omarchy Catppuccin theme. Part of https://github.com/michaelmonetized/dotfiles-quattro.

![Desktop](preview.png)

## Screenshots

| Desktop | Boot unlock |
| --- | --- |
| ![Desktop](preview.png) | ![Boot unlock](preview-unlock.png) |

## Wallpapers

Seven 4K walls, all pre-darkened so the bar and terminals stay readable. Cycle with `omarchy theme bg next` or pick one in Omarchy menu → Style → Background.

| 01 · Canyon run | 02 · Hairpin |
| --- | --- |
| ![Canyon run](backgrounds/1-hurleyus.jpg) | ![Hairpin](backgrounds/2-hurleyus.jpg) |
| **03 · The jump** | **04 · Donuts** |
| ![The jump](backgrounds/3-hurleyus.jpg) | ![Donuts](backgrounds/4-hurleyus.jpg) |
| **05 · Tunnel blast** | **06 · Service park** |
| ![Tunnel blast](backgrounds/5-hurleyus.jpg) | ![Service park](backgrounds/6-hurleyus.jpg) |
| **07 · Last light** | |
| ![Last light](backgrounds/7-hurleyus.jpg) | |

## Install

Stock Omarchy 4.0.2+ drops `hyprland.lua` from anything `omarchy theme install` clones — that's the 20px rounding and gaps. Install it as your own copy:

```bash
git clone https://github.com/michaelmonetized/omarchy-hurleyus-theme \
  ~/.local/share/themes/hurleyus
ln -sfn ~/.local/share/themes/hurleyus ~/.config/omarchy/themes/hurleyus
omarchy theme set hurleyus
```

A symlink (or a directory with no `.git`) is treated as yours. A nested `.git` is treated as a stranger's theme, and the Lua never loads.

If this theme lives in a parent dotfiles repo as a submodule, clone with `--recurse-submodules`. A submodule's `.git` is a file, not a directory, so staging keeps the Lua.

Optional branding after install:

```bash
cp ~/.config/omarchy/themes/hurleyus/branding/about.txt ~/.config/omarchy/branding/about.txt
cp ~/.config/omarchy/themes/hurleyus/branding/screensaver.txt ~/.config/omarchy/branding/screensaver.txt
```

Boot unlock (Plymouth + SDDM on legacy Omarchy 3.x / Plymouth setups; Omarchy 4.x uses `colors.toml` for boot splash):

```bash
omarchy plymouth set by theme hurleyus
```

Or Omarchy menu → Style → Unlock → Hurleyus.

Asahi U-Boot splash (the compiled-in 160×160 logo inside `u-boot-nodtb.bin`):

```bash
~/.config/omarchy/themes/hurleyus/branding/install-uboot-logo.sh
```

## What's in here

| File | What it does |
| --- | --- |
| `colors.toml` | Catppuccin Mocha. Omarchy generates Foot, Ghostty, Kitty, Alacritty, btop, Chromium, the shell, and the rest from this. |
| `backgrounds/` | 7× 3840×2160 JPEG walls |
| `branding/` | About + screensaver ASCII, logo, U-Boot splash |
| `hyprland.lua` | 20px rounding, 20px gaps, Mocha borders |
| `neovim.lua` | Catppuccin |
| `vscode.json` | Catppuccin Mocha |
| `icons.theme` | Yaru-purple |
| `preview.png` | Theme picker preview |
| `unlock.png` | Plymouth / SDDM boot-unlock logo |
| `preview-unlock.png` | Style → Unlock picker preview |

## Customize

This is the jump-off point. Change `colors.toml`, drop art in `backgrounds/` (jpg, png, webp all work), tweak rounding in `hyprland.lua`, swap branding, then:

```bash
omarchy theme set hurleyus
```

Do not ship Foot/Ghostty/Alacritty palettes in the theme. Those files block Omarchy's templates and you get a black terminal. `colors.toml` is the palette.

## Validation

Run the offline local CI checks (TOML/JSON/Lua/Bash syntax, required theme files, README links, and `gitleaks`):

```bash
./scripts/ci-local.sh --strict
```

## Credits

[Catppuccin](https://github.com/catppuccin/catppuccin). [Omarchy](https://omarchy.org).
