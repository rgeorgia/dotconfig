# dotconfig

This is my personal collection of "dot files" for NetBSD and OpenBSD; however, some of them could be used for some Linux distros. The reason for this repo was born from the fact that I install, configure, tear down and build again many **many** OpenBSD and NetBSD desktops. I used to tar up the various ``.config/config_dir`` and save them on a FreeBSD server. The with each fresh install I would `scp` the `.tar.gz` file and *untar* the file into the `.config` directory. As you can imagine that becomes unwieldy and error prone. Watching Tony Banters YouTube video I noticed he had dedicated repositories for each configuration directory/file. I thought, "Hey! That's a good idea." However, I want all my config files in one repository, so I asked *the oracle* and it pointed me towards `stow`.

The directory layout is designed to work with [GNU Stow](https://www.gnu.org/software/stow/), which manages configuration files using symbolic links rather than copying them into my home directory.

```bash

    $ perldoc /usr/local/bin/stow

    <snip>

     However Stow is still used not only for software package management, but also for other purposes, 
     such as facilitating a more controlled approach to management of configuration files in the user's 
     home directory, especially when coupled with version control systems.
     
    <snip>
```

## Read the perldoc!

nuff said.

## Configurations

| Directory | Application | Purpose |
| :--- | :--- | :--- |
| [`alacritty`](alacritty/) | [Alacritty](https://alacritty.org/) | Terminal emulator |
| [`awesome`](awesome/) | [awesome](https://awesomewm.org/) | Tiling window manager |
| [`fvwm3`](fvwm3/) | [FVWM3](https://www.fvwm.org/) | Highly configurable window manager |
| [`nbnvim`](nbnvim/) | [Neovim](https://neovim.io/) | Alternative Neovim configuration |
| [`nvim`](nvim/) | [Neovim](https://neovim.io/) | Neovim editor configuration |
| [`picom`](picom/) | [Picom](https://github.com/yshui/picom) | X11 compositor |
| [`rofi`](rofi/) | [Rofi](https://github.com/davatorium/rofi) | Application launcher and window switcher |

## Repository layout

Each configuration is organized as a separate Stow package and mirrors the path it will occupy in the home directory.

```text
dotconfig/
├── alacritty/.config/alacritty/
├── awesome/.config/awesome/
├── fvwm3/.config/fvwm3/
├── nbnvim/.config/nvim/
├── nvim/.config/nvim/
├── picom/.config/picom/
├── rofi/.config/rofi/
├── LICENSE
└── README.md
```

## Getting started

### Prerequisites

- Git
- GNU Stow
- The applications whose configurations you wish to use

Install Git and Stow with your system's package manager if needed:

| System | Command |
| :--- | :--- |
| OpenBSD | `doas pkg_add git stow` |
| NetBSD | `sudo pkgin install git stow` |
| FreeBSD | `sudo pkg install git stow` |
| Gentoo | `sudo emerge --ask dev-vcs/git app-admin/stow` |
| Arch Linux / Artix Linux | `sudo pacman -S git stow` |
| Chemira | `apk add stow`|
Use your preferred privilege escalation tool, or run package installation as root where appropriate.

### Clone the repository

```sh
git clone https://github.com/rgeorgia/dotconfig.git ~/dotconfig
cd ~/dotconfig
```

### Install a configuration

First, preview the symbolic links Stow will create:

```sh
stow -n -v -t "$HOME" alacritty
```

If the preview reports no conflicts, apply the configuration:

```sh
stow -v -t "$HOME" alacritty
```

Select multiple packages as needed. For example, an X11 desktop using awesome:

```sh
stow -n -v -t "$HOME" awesome picom rofi
stow -v -t "$HOME" awesome picom rofi
```

> [!IMPORTANT]
> Avoiding the foot gun. I need to make sure I backup my existing config files **before** using `stow` to install the new dotfiles. Also, I need to make myself do the `stow` dry runs first and (gasp) pay attention to any messages or warnings.

### Choose a Neovim configuration

The `nvim` and `nbnvim` packages both target `~/.config/nvim`. Choose **one**, not both.

```sh
stow -v -t "$HOME" nvim
```

To switch from `nvim` to `nbnvim`:

```sh
stow -D -v -t "$HOME" nvim
stow -n -v -t "$HOME" nbnvim
stow -v -t "$HOME" nbnvim
```

## Keeping things up to date

Stow uses symbolic links, so any edits are reflected in the repository. That eliminates me making wanted changes and failing to update the repository.

To retrieve updates:

```sh
cd ~/dotconfig
git status
git pull --ff-only
```

If files have been added or removed within a package, restow it to refresh the links:

```sh
stow -R -v -t "$HOME" alacritty
```

## Removing a configuration

Unstow the package to remove its managed links without deleting the original files in this repository:

```sh
cd ~/dotconfig
stow -D -v -t "$HOME" alacritty
```

## Notes

Feel free to browse, borrow, and adapt these configurations to suit your own workflow.

## License

This repository is licensed under the [BSD 3-Clause License](LICENSE).
