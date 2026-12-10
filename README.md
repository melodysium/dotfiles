# dotfiles

my dotfiles!

-   synced with [yadm](https://yadm.io/)
-   OS: macOS, plus a headless Ubuntu/Debian profile (VPS, devbox)
-   shell: ZSH, with plugins loaded by [sheldon](https://sheldon.cli.rs/)
-   packages: Homebrew on macOS (with Brewfile); apt and upstream releases on Linux
-   per-device differences use yadm [classes](#classes)
-   "natural" shell text manipulation using [zsh-shift-select](https://github.com/jirutka/zsh-shift-select), [iterm2 config](./.config/iterm2/com.googlecode.iterm2.plist), and some other configs
-   [shell abbreviations](./.config/zsh-abbr/user-abbreviations) using [zsh-abbr](https://github.com/olets/zsh-abbr)
-   [keyboard shortcuts](./.config/karabiner/karabiner.json) using [karabiner-elements](https://karabiner-elements.pqrs.org/)
-   [git custom commands](./my-git-custom-commands/), especially:
    -   [git switch-fzf](./my-git-custom-commands/git-switch-fzf)
    -   [git merge-default](./my-git-custom-commands/git-merge-default), [git switch-default](./my-git-custom-commands/git-switch-default)
-   [“fuzzy” cd command](./.config/zsh/.zshrc_prompt) using [zoxide](https://github.com/ajeetdsouza/zoxide)
-   [VSCode editor wrapper script](./.local/bin/code-term-editor) which returns to the shell once VS Code is closed
-   re-install bootstrap scripts for [macOS](./.config/yadm/bootstrap##class.macos) (using [brew bundle/Brewfile](https://docs.brew.sh/Brew-Bundle-and-Brewfile)) and [Linux](./.config/yadm/bootstrap##class.linux), run by [yadm bootstrap](https://yadm.io/docs/bootstrap)
-   [git pre-push hook](./my-git-template-dir/hooks/pre-push.stash-verify-stashpop) to stash uncommitted changes and run `mvn clean verify`

## Classes

Devices pick their files with yadm [alternates](https://yadm.io/docs/alternates): `file##class.<name>` is linked to `file` on devices that have that class.

| Class | For |
|---|---|
| `macos` | every Mac |
| `linux` | Linux devices (headless Ubuntu/Debian VPS or devbox) |
| `personal` | graphical day-to-day devices with the personal environment (extra Brewfile packages) |

Set them once per device, before the first `yadm alt` or `yadm bootstrap`:

```sh
yadm config --add local.class macos
yadm config --add local.class personal
```

### Setting up a Linux box

```sh
yadm clone --no-bootstrap -b linux <repo-url>
yadm checkout -- ~   # clone leaves existing files that differ (Ubuntu's stock ~/.bashrc, ~/.profile) alone; this replaces them
yadm config --add local.class linux
yadm alt
yadm bootstrap
```

