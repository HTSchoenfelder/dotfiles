source $HOME/.zshrc_core
source $HOME/.zshrc_cloud

alias d='docker'
alias dps='docker ps --format "table {{printf \"%.20s\" .Names}}\t{{.Image}}\t{{.Command}}\t{{.ID}}\t{{printf \"%.15s\" .Status}}"'
alias dv='curl --unix-socket /var/run/docker.sock http://localhost/version | jq'
alias k='kubectl'
alias kns='kubectl config set-context --current --namespace='
alias dotnet-install='curl -sSL https://dot.net/v1/dotnet-install.sh | bash /dev/stdin'
# use without arguments to install latest sdk and runtime
# dotnet-install --runtime dotnet --channel 7.0
alias ls='eza --icons --group-directories-first'
alias ll='eza -algF --icons --group-directories-first'
alias l='eza -alF --no-user --icons --group-directories-first'

alias x='exec zsh'
alias cd='z'
alias cdc='cd'
if [[ "$OSTYPE" == darwin* ]]; then
  alias c='pbcopy'
  alias lsdev='diskutil list'
else
  alias c='wl-copy'
  alias lsdev='lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINT'
fi
alias myip='curl -s ifconfig.io | tee >(c)'

alias code='code --profile Default'
if [[ "$OSTYPE" == linux* ]]; then
  alias code="${aliases[code]} --enable-features=WebRTCPipeWireCapturer --ozone-platform-hint=wayland"
fi
alias proj='cd ~/projects'
alias lg='lazygit'
alias dot='cd ~/dotfiles/'

alias aza='az account show --output tsv --query "name"'
alias azas='az account set --subscription'

alias nixupdate='nix flake update --flake $HOME/dotfiles/setup/nixos'
alias nixupdatemac='nix flake update --flake ~/dotfiles/setup/macos/'
alias nixbuildmac='sudo darwin-rebuild switch --flake ~/dotfiles/setup/macos#macbook'
alias nixupdatelatest='nix flake update nixpkgs-latest --flake $HOME/dotfiles/setup/nixos'
alias nixupdatestable='nix flake update nixpkgs-stable --flake $HOME/dotfiles/setup/nixos'
alias nixrepl='nix repl -f flake:nixpkgs'
alias brewbundle='brew bundle install --file ~/dotfiles/setup/macos/Brewfile'
alias shl='start-hyprland'

function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd exit_status
	if [[ -n "${ZELLIJ:-}" ]] && command -v kitty-desktop &> /dev/null \
			&& [[ "$OSTYPE" == darwin* || -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; then
		kitty-desktop wait Yazi \
			env -u ZELLIJ -u ZELLIJ_SESSION_NAME -u ZELLIJ_PANE_ID \
			"$(command -v yazi)" "$@" --cwd-file="$tmp"
	else
		command yazi "$@" --cwd-file="$tmp"
	fi
	exit_status=$?
	IFS= read -r -d '' cwd < "$tmp"
	[ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
	rm -f -- "$tmp"
	return "$exit_status"
}

nixsh() {
    export NIXPKGS_ALLOW_UNFREE=1
    nix shell $(printf "nixpkgs#%s " "$@")
}

nixbuild() {
    local configuration="${1:-}"
    local verbose="${2:-}"
    local profile_file="$HOME/.config/dotfiles/nixos-profile"
    if [[ "$configuration" == "-v" ]]; then
        configuration=""
        verbose="-v"
    fi

    if [[ -z "$configuration" ]]; then
        if [[ ! -r "$profile_file" ]]; then
            echo "No NixOS profile configured. Run initial setup or pass a profile." >&2
            return 1
        fi
        IFS= read -r configuration < "$profile_file"
    fi

    if [[ -z "$configuration" ]]; then
        echo "The NixOS profile is empty." >&2
        return 1
    fi

    local flags=()
    if [[ "$verbose" == "-v" ]]; then
        flags=(--show-trace --print-build-logs --verbose)
    fi

    sudo nixos-rebuild switch --flake "$HOME/dotfiles/setup/nixos#$configuration" "${flags[@]}"
}

nixbuildv() {
    nixbuild "${1:-}" -v
}

brew-orphans() {
    brew deps --installed | \
    awk -F'[: ]+' \
    '{
        packages[$1]++
        for (i = 2; i <= NF; i++)
            dependencies[$i]++
    }
    END {
        for (package in packages)
            if (!(package in dependencies))
                print package
    }'
}

alias sshcp='echo "source <(wget -qO- gagelpuh.de/sh)" | wl-copy'
alias gitlc='export LATEST_COMMIT=$(git rev-parse HEAD)'
alias hyprevents='socat - UNIX-CONNECT:$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock'

tfarm() {
  export ARM_SUBSCRIPTION_ID=$(az account show | jq -r .id)
  echo "ARM_SUBSCRIPTION_ID set to: $ARM_SUBSCRIPTION_ID"
}

export PATH=~/.dotnet:$PATH
export PATH=~/.dotnet/tools:$PATH
export PATH=~/.local/bin:$PATH
export PATH=$PATH:/usr/local/go/bin
export PATH=$PATH:/home/henrik/.dapr/bin
# export DOTNET_ROOT=/home/henrik/.dotnet
export JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
export EDITOR=nvim
bindkey -e

fpath=(~/.docker/completions $fpath)

# Load and initialize the Zsh completion library
autoload -Uz compinit
compinit

# zsh parameter completion for the dotnet CLI
_dotnet_zsh_complete()
{
  local completions=("$(dotnet complete "$words")")

  # If the completion list is empty, just continue with filename selection
  if [ -z "$completions" ]
  then
    _arguments '*::arguments: _normal'
    return
  fi

  # This is not a variable assignment, don't remove spaces!
  _values = "${(ps:\n:)completions}"
}
compdef _dotnet_zsh_complete dotnet

export FZF_DEFAULT_OPTS=" \
--color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8 \
--color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc \
--color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8 \
--color=selected-bg:#45475a \
--multi"

source <(fzf --zsh)
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt appendhistory

if ! nix --version &> /dev/null; then
  source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  source /usr/share/zsh/plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh
fi

source <(kubectl completion zsh)

eval "$(direnv hook zsh)"

eval "$(zoxide init zsh)"

eval "$(starship init zsh)"

autoload -Uz edit-command-line
zle -N edit-command-line
zstyle :zle:edit-command-line editor nvim
bindkey -M emacs '^X^E' edit-command-line

if [[ "$START_ZELLIJ" == 1 ]]; then
  eval "$(zellij setup --generate-auto-start zsh)"
fi

# pnpm
export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end
