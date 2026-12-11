# Interactive zsh. PATH is set in ~/.zprofile. Put anything specific to one
# machine in ~/.zshrc.local, which isn't in git.

# ── History ──────────────────────────────────────────────────────────────────
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000
setopt EXTENDED_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS SHARE_HISTORY
setopt AUTO_CD INTERACTIVE_COMMENTS

# ── Completion (Homebrew installs completions for brew, gh, aws, docker...) ──
if [[ -n "$HOMEBREW_PREFIX" ]]; then
  fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)
fi
autoload -Uz compinit
# On a second account, Homebrew's completions belong to the account that
# installed it, and compinit would ask about them in every new shell. -u
# loads them without asking.
if [[ -n "$HOMEBREW_PREFIX" && ! -O "$HOMEBREW_PREFIX" ]]; then
  compinit -u
else
  compinit
fi
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' menu select

# ── Tools ────────────────────────────────────────────────────────────────────
(( $+commands[mise] ))     && eval "$(mise activate zsh)"
(( $+commands[starship] )) && eval "$(starship init zsh)"
(( $+commands[zoxide] ))   && eval "$(zoxide init zsh)"
(( $+commands[direnv] ))   && eval "$(direnv hook zsh)"
(( $+commands[fzf] ))      && source <(fzf --zsh)

# ── Aliases ──────────────────────────────────────────────────────────────────
if (( $+commands[eza] )); then
  alias ll='eza -l --git --group-directories-first'
  alias la='eza -la --git --group-directories-first'
  alias lt='eza --tree --level=2 --group-directories-first'
fi
alias mac-setup='cd ~/Developer/mac-setup'

# ── Homebrew shared between accounts ─────────────────────────────────────────
# After a brew command that changes something, give what it added to the admin
# group, so other accounts on this Mac can upgrade and remove it too. Does
# nothing until scripts/share-homebrew.sh --all has run once.
_share_homebrew="${${(%):-%x}:A:h:h}/scripts/share-homebrew.sh"
if [[ -n "$HOMEBREW_PREFIX" && -x "$_share_homebrew" ]]; then
  brew() {
    command brew "$@"
    local rc=$?
    case "$1" in
      install|reinstall|upgrade|uninstall|remove|rm|update|bundle|tap|untap|link|unlink|cleanup|autoremove|migrate|postinstall)
        "$_share_homebrew" ;;
    esac
    return $rc
  }
fi

# ── This machine only ────────────────────────────────────────────────────────
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"

# ── Plugins (syntax highlighting must load last) ─────────────────────────────
if [[ -n "$HOMEBREW_PREFIX" ]]; then
  [[ -f "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]] &&
    source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  [[ -f "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]] &&
    source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
