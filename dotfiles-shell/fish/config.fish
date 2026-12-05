# Detectar si estamos en el dev container (distrobox) y setear BUNKER
if test -n "$DISTROBOX_HOST_HOME"
    set -gx BUNKER 1
end

if status is-interactive
    # Commands to run in interactive sessions can go here
    # Install Fisher if not installed
    if not functions -q fisher
        curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source
        fisher install jorgebucaran/fisher
    end

end

# Detect Termux
set -l IS_TERMUX 0
if test -n "$TERMUX_VERSION"; or test -d /data/data/com.termux
    set IS_TERMUX 1
end

if test $IS_TERMUX -eq 1
    # Termux - use PREFIX for binaries
    set -x PATH $PREFIX/bin $HOME/.local/bin $HOME/.cargo/bin $PATH
else if test (uname) = Darwin
    # macOS - check for Apple Silicon vs Intel
    if test -f /opt/homebrew/bin/brew
        # Apple Silicon (M1/M2/M3)
        set BREW_BIN /opt/homebrew/bin/brew
    else if test -f /usr/local/bin/brew
        # Intel Mac
        set BREW_BIN /usr/local/bin/brew
    end
    set -x PATH $HOME/.local/bin $HOME/.opencode/bin $HOME/.volta/bin $HOME/.bun/bin $HOME/.nix-profile/bin /nix/var/nix/profiles/default/bin /usr/local/bin $HOME/.config $HOME/.cargo/bin /usr/local/lib/* $PATH
else
    # Linux
    set BREW_BIN /home/linuxbrew/.linuxbrew/bin/brew
    set -x PATH $HOME/scripts $HOME/.local/bin $HOME/.opencode/bin $HOME/.volta/bin $HOME/.bun/bin $HOME/.nix-profile/bin /nix/var/nix/profiles/default/bin /usr/local/bin $HOME/.config $HOME/.cargo/bin /usr/local/lib/* $PATH
end

# Only eval brew shellenv if brew is installed (not on Termux)
if test $IS_TERMUX -eq 0; and set -q BREW_BIN; and test -f $BREW_BIN
    eval ($BREW_BIN shellenv)
    # Ensure system and user binaries (/usr/bin, ~/.local/bin) take precedence over Homebrew
    if set -q HOMEBREW_PREFIX
        set -l path_no_brew
        for p in $PATH
            if not string match -q "$HOMEBREW_PREFIX*" $p
                set -a path_no_brew $p
            end
        end
        set -gx PATH $path_no_brew $HOMEBREW_PREFIX/bin $HOMEBREW_PREFIX/sbin
    end
end

# Initialize tools
# Starship palette generated from the wallpaper by sky_theme.py, when present.
set -l sky_starship (set -q XDG_STATE_HOME; and echo $XDG_STATE_HOME; or echo $HOME/.local/state)/sky/starship.toml
test -f $sky_starship; and set -gx STARSHIP_CONFIG $sky_starship
starship init fish | source
zoxide init fish | source
atuin init fish | source
fzf --fish | source

# Fastfetch al iniciar shell (se muestra después del primer prompt)
if status is-interactive; and command -q fastfetch
    function __show_fastfetch --on-event fish_prompt
        if not set -q __fastfetch_shown
            set -g __fastfetch_shown true
            fastfetch
            echo
        end
    end
end

set -x PATH $HOME/.cargo/bin $PATH

# Carapace completions
set -Ux CARAPACE_BRIDGES 'zsh,fish,bash,inshellisense'

if not test -d ~/.config/fish/completions
    mkdir -p ~/.config/fish/completions
end

if not test -f ~/.config/fish/completions/.initialized
    if not test -d ~/.config/fish/completions
        mkdir -p ~/.config/fish/completions
    end
    carapace --list | awk '{print $1}' | xargs -I{} touch ~/.config/fish/completions/{}.fish
    touch ~/.config/fish/completions/.initialized
end

carapace _carapace | source

set -g fish_greeting ""

# Enable vi mode
fish_vi_key_bindings

# Set nvim as default editor for opencode and other tools
set -gx EDITOR nvim
set -gx VISUAL nvim

## alias
if test (uname) = Darwin
    alias ls='ls --color=auto'
else
    alias ls='ls --color=auto'
end

alias fzfbat='fzf --preview="bat --theme=gruvbox-dark --color=always {}"'
alias fzfnvim='nvim (fzf --preview="bat --theme=gruvbox-dark --color=always {}")'

# ANSI names only: kitty's palette (generated from the wallpaper) decides the color.
set -l foreground normal
set -l selection brblack
set -l comment brblack
set -l red red
set -l orange bryellow
set -l yellow yellow
set -l green green
set -l purple blue
set -l cyan cyan
set -l pink magenta

# Syntax Highlighting Colors
set -g fish_color_normal $foreground
set -g fish_color_command $cyan
set -g fish_color_keyword $pink
set -g fish_color_quote $yellow
set -g fish_color_redirection $foreground
set -g fish_color_end $orange
set -g fish_color_error $red
set -g fish_color_param $purple
set -g fish_color_comment $comment
set -g fish_color_selection --background=$selection
set -g fish_color_search_match --background=$selection
set -g fish_color_operator $green
set -g fish_color_escape $pink
set -g fish_color_autosuggestion $comment

# Completion Pager Colors
set -g fish_pager_color_progress $comment
set -g fish_pager_color_prefix $cyan
set -g fish_pager_color_completion $foreground
set -g fish_pager_color_description $comment

# Carga de configuraciones específicas según el dominio (Host vs Bunker)
if set -q BUNKER
    # Dev container: cargar todo lo que esté en config/fish/dev/
    for f in $HOME/.config/fish/dev/*.fish
        if test -f $f
            source $f
        end
    end
else
    # Host: cargar todo lo que esté en config/fish/host/
    for f in $HOME/.config/fish/host/*.fish
        if test -f $f
            source $f
        end
    end
end

# User-local overrides (created by dotfiles-shell installer)
if test -f ~/.config/fish.custom; source ~/.config/fish.custom; end

clear

# pnpm
if set -q BUNKER
  set -gx PNPM_HOME "$HOME/dev/.container/.local/share/pnpm"
else
  set -gx PNPM_HOME "$HOME/.local/share/pnpm"
end
if not string match -q -- "$PNPM_HOME/bin" $PATH
  set -gx PATH "$PNPM_HOME/bin" $PATH
end
# pnpm end
fish_add_path $HOME/bin


# Added by Antigravity CLI installer
set -gx PATH "/home/alejandro/.local/bin" $PATH
fish_add_path $HOME/.rokit/bin
