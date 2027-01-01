# Add deno completions to search path
if [[ ":$FPATH:" != *":/Users/kenta.takahashi/.config/zsh/completions:"* ]]; then export FPATH="/Users/kenta.takahashi/.config/zsh/completions:$FPATH"; fi
### paths ###
typeset -gU PATH path
typeset -gU FPATH fpath

path=(
    '/usr/local/bin'(N-/)
    '/usr/bin'(N-/)
    '/bin'(N-/)
    '/usr/local/sbin'(N-/)
    '/usr/sbin'(N-/)
    '/sbin'(N-/)
    '/opt/homebrew/bin'(N-/)
    '/opt/homebrew/opt/mysql/bin'(N-/)
    '$HOME/.venv/bin'(N-/)
)

path=(
    "$HOME/.local/bin"(N-/)
    "$CARGO_HOME/bin"(N-/)
    "$GOROOT/bin"(N-/)
    "$GOPATH/bin"(N-/)
    "$DENO_INSTALL/bin"(N-/)
    "$GEM_HOME/bin"(N-/)
    "$GHRED_DATA_HOME/bin"(N-/)
    "$XDG_CONFIG_HOME/scripts/bin"(N-/)
    "$MISE_DATA_DIR/shims"(N-/)
    "$path[@]"
)

fpath=(
    "$GHRED_DATA_HOME/completions"(N-/)
    "$XDG_DATA_HOME/zsh/completions"(N-/)
    "$fpath[@]"
)

### history ###
export HISTFILE="$XDG_STATE_HOME/zsh_history"
export HISTSIZE=12000
export SAVEHIST=10000

setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt GLOBDOTS
setopt APPEND_HISTORY
setopt EXTENDED_HISTORY
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt HIST_SAVE_NO_DUPS
setopt INTERACTIVE_COMMENTS
setopt NO_SHARE_HISTORY
setopt MAGIC_EQUAL_SUBST
setopt PRINT_EIGHT_BIT
setopt NO_FLOW_CONTROL

### source ###
source() {
    local input="$1"
    local cache="$input.zwc"
    if [[ ! -f "$cache" || "$input" -nt "$cache" ]]; then
        zcompile "$input"
    fi
    \builtin source "$@"
}

### hooks ###
zshaddhistory() {
    local line="${1%%$'\n'}"
    [[ ! "$line" =~ "^(cd|history|jj?|lazygit|la|ll|ls|rm|rmdir|trash)($| )" ]]
}

ghq-fzf() {
  local src=$(ghq list | fzf --preview "ls -laTp $(ghq root)/{} | tail -n+4 | awk '{print \$9\"/\"\$6\"/\"\$7 \" \" \$10}'")
  if [ -n "$src" ]; then
    BUFFER="cd $(ghq root)/$src"
    zle accept-line
  fi
  zle -R -c
}

# Prompt {{{
local grey='246'
local red='1'
local yellow='3'
local blue='4'
local magenta='5'
local cyan='6'
local white='7'

function prompt_anyenv() {
  local ruby_version python_version node_version

  if which rbenv > /dev/null 2>&1; then
    ruby_version="Ruby-$(rbenv version-name)"
  fi
  if which pyenv > /dev/null 2>&1; then
    if [[ -n "$VIRTUAL_ENV" ]]; then
      python_version="Python-venv"
    else
      python_version="Python-$(pyenv version-name)"
    fi
  fi
  if which nodenv > /dev/null 2>&1; then
    node_version="Node-$(nodenv version-name)"
  fi
  p10k segment -f white -t "[%{$MAGENTA%}${ruby_version}%{$DEFAULT%} %{$GREEN%}${python_version}%{$DEFAULT%} %{$BLUE%}${node_version}%{$DEFAULT%}]"
}

function prompt_venv() {
  local venv
  venv=""
  if [[ -n "$VIRTUAL_ENV" ]]; then
    venv="venv:$(basename $VIRTUAL_ENV)"
    p10k segment -f white -t "[%F{72}${venv}%f]"
  fi
}

function prompt_rebasing() {
  if [[ -d ".git/rebase-merge" ]] || [[ -d ".git/rebase-apply" ]]; then
    p10k segment -f red -e -t ' Rebasing '
  fi
}

function prompt_conflicting() {
  if [[ -f ".git/MERGE_HEAD" ]]; then
    p10k segment -f red -e -t ' Conflicting '
  fi
}

function prompt_show_buffer_stack() {
  p10k segment -f white -e -t '$COMMAND_BUFFER_STACK'
}

typeset -g POWERLEVEL9K_LEFT_PROMPT_ELEMENTS=(
  dir
  vcs
  conflicting
  rebasing
  newline
  venv
  prompt_char
)

typeset -g POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS=(
  show_buffer_stack
)

function p10k-on-pre-prompt() { p10k display '1'=show }
function p10k-on-post-prompt() { p10k display '1'=hide }

typeset -g POWERLEVEL9K_BACKGROUND=
typeset -g POWERLEVEL9K_{LEFT,RIGHT}_{LEFT,RIGHT}_WHITESPACE=
typeset -g POWERLEVEL9K_{LEFT,RIGHT}_SUBSEGMENT_SEPARATOR=
typeset -g POWERLEVEL9K_{LEFT,RIGHT}_SEGMENT_SEPARATOR=
typeset -g POWERLEVEL9K_VISUAL_IDENTIFIER_EXPANSION=

typeset -g POWERLEVEL9K_PROMPT_ADD_NEWLINE=true

typeset -g POWERLEVEL9K_PROMPT_CHAR_OK_{VIINS,VICMD,VIVIS}_FOREGROUND=$white
typeset -g POWERLEVEL9K_PROMPT_CHAR_ERROR_{VIINS,VICMD,VIVIS}_FOREGROUND=$red
typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIINS_CONTENT_EXPANSION='$'
typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VICMD_CONTENT_EXPANSION='$'
typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIVIS_CONTENT_EXPANSION='$'
typeset -g POWERLEVEL9K_DIR_FOREGROUND=$blue
typeset -g POWERLEVEL9K_VCS_CONTENT_EXPANSION='$(gitprompt)'

ZSH_THEME_GIT_PROMPT_PREFIX=""
ZSH_THEME_GIT_PROMPT_SUFFIX=" "
ZSH_THEME_GIT_PROMPT_SEPARATOR="|"
ZSH_THEME_GIT_PROMPT_DETACHED="%{$fg_bold[cyan]%}:"
ZSH_THEME_GIT_PROMPT_BRANCH="%{$fg_bold[white]%} "
ZSH_THEME_GIT_PROMPT_UPSTREAM_PREFIX="%{$fg[magenta]%}->%{$fg[cyan]%}"
ZSH_THEME_GIT_PROMPT_UPSTREAM_SUFFIX=" "
ZSH_THEME_GIT_PROMPT_BEHIND="%{$fg_bold[cyan]%}↓ "
ZSH_THEME_GIT_PROMPT_AHEAD="%{$fg_bold[cyan]%}↑ "
ZSH_THEME_GIT_PROMPT_UNMERGED=" %{$fg[red]%}X:"
ZSH_THEME_GIT_PROMPT_STAGED=" %{$fg[green]%}M:"
ZSH_THEME_GIT_PROMPT_UNSTAGED=" %{$fg[red]%}M:"
ZSH_THEME_GIT_PROMPT_UNTRACKED=" %{$fg[red]%}?:"
ZSH_THEME_GIT_PROMPT_CLEAN=" %{$fg_bold[green]%}✔ "
ZSH_THEME_GIT_PROMPT_STASHED=" %{$fg[blue]%}Stash:"
ZSH_GIT_PROMPT_SHOW_UPSTREAM=full
ZSH_GIT_PROMPT_SHOW_STASH=1
ZSH_GIT_PROMPT_FORCE_BLANK=1
# }}}

### aliases ###
alias em='emacsclient -c -a "" .'

### key bindings ###
widget::history() {
    local selected="$(history -inr 1 | fzf --exit-0 --query "$LBUFFER" | cut -d' ' -f4- | sed 's/\\n/\n/g')"
    if [[ -n "$selected" ]]; then
        BUFFER="$selected"
        CURSOR=$#BUFFER
    fi
    zle -R -c # refresh screen
}

widget::ghq::source() {
    local session color icon green="\e[32m" blue="\e[34m" reset="\e[m" checked="󰄲" unchecked="󰄱"
    local sessions=($(tmux list-sessions -F "#S" 2>/dev/null))

    ghq list | sort | while read -r repo; do
        session="${repo//[:. ]/-}"
        color="$blue"
        icon="$unchecked"
        if (( ${+sessions[(r)$session]} )); then
            color="$green"
            icon="$checked"
        fi
        printf "$color$icon %s$reset\n" "$repo"
    done
}
widget::ghq::select() {
    local root="$(ghq root)"
    widget::ghq::source | fzf --ansi --exit-0 --preview="fzf-preview-git ${(q)root}/{+2}" --preview-window="right:60%" | cut -d' ' -f2-
}
widget::ghq::dir() {
    local selected="$(widget::ghq::select)"
    if [[ -z "$selected" ]]; then
        return
    fi

    local repo_dir="$(ghq list --exact --full-path "$selected")"
    BUFFER="cd ${(q)repo_dir}"
    zle accept-line
    zle -R -c # refresh screen
}
widget::ghq::session() {
    local selected="$(widget::ghq::select)"
    if [[ -z "$selected" ]]; then
        return
    fi

    local repo_dir="$(ghq list --exact --full-path "$selected")"
    local session_name="${selected//[:. ]/-}"

    if [[ -z "$TMUX" ]]; then
        BUFFER="tmux new-session -A -s ${(q)session_name} -c ${(q)repo_dir}"
        zle accept-line
    elif [[ "$(tmux display-message -p "#S")" != "$session_name" ]]; then
        tmux new-session -d -s "$session_name" -c "$repo_dir" 2>/dev/null
        tmux switch-client -t "$session_name"
    else
        BUFFER="cd ${(q)repo_dir}"
        zle accept-line
    fi
    zle -R -c # refresh screen
}

gwt() {
    local dir
    dir=$(command gwt "$@") || return $?
    cd "$dir"
}

# Create a detached tmux session: shell on the left, claude on the right (focused).
_wt_new_claude_session() {
    local session_name="$1" dir="$2"
    tmux new-session -d -s "$session_name" -c "$dir"
    tmux split-window -h -t "=$session_name:" -c "$dir" claude
}

# Create a detached tmux session with claude as its only pane. A shell takes
# over when claude quits: as the last pane, claude alone would close the
# session with it. claude is named after the tmux session, so its prompt box,
# terminal title, and /resume picker show the same label as `tmux ls`.
_bd_new_claude_session() {
    local session_name="$1" dir="$2"
    tmux new-session -d -s "$session_name" -c "$dir" -- \
        sh -c 'claude --name "$1"; exec "$SHELL" -l' sh "$session_name"
}

# A beads branch is "<repo>-<hash>-<slug>", so "<repo>/<branch>" says the repo
# name twice. Drop the repeated prefix but keep the hash, which is what makes
# the label unique: "kauche-app/kauche-app-5ld7-farm-storybook-stories-plan"
# becomes "kauche-app/5ld7-farm-storybook-stories-plan". The branch itself is
# untouched — bd-plan and bd-go still read the issue id off it.
_wt_short_branch() {
    local repo="$1" branch="$2"
    [[ "$branch" == "$repo"-* ]] && branch=${branch#"$repo"-}
    print -r -- "$branch"
}

# Print tmux session name for a worktree dir: "<repo>/<short branch>".
_wt_session_name_for() {
    local dir="$1" main_root prefix top label
    main_root=$(dirname "$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir)") || return 1
    prefix=$(basename "$main_root")
    top=$(git -C "$dir" rev-parse --show-toplevel) || return 1
    if [[ "$top" == "$main_root/.worktree/"* ]]; then
        # Name it after the directory gwt cut, not after HEAD: a -work worktree
        # checks out a different child branch per PR, and the session has to keep
        # the name it was created with or wt-cd will open a second one.
        label=${top#"$main_root/.worktree/"}
    else
        label=$(git -C "$dir" rev-parse --abbrev-ref HEAD) || return 1
    fi
    printf '%s/%s\n' "$prefix" "$(_wt_short_branch "$prefix" "$label")"
}

wt-new() {
    git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "Not in a git repo"; return 1; }

    echo -n "Branch name: "
    local branch
    read branch
    [[ -z "$branch" ]] && return

    local dir
    dir=$(command gwt "$branch") || return

    local session_name
    session_name=$(_wt_session_name_for "$dir") || return

    _wt_new_claude_session "$session_name" "$dir"
    if [[ -n "$TMUX" ]]; then
        tmux switch-client -t "$session_name"
        return
    fi

    tmux attach-session -t "=$session_name"
}
widget::wt::new() {
    BUFFER="wt-new"
    zle accept-line
    zle -R -c
}

# Slugify an issue title for branch/session names. ASCII only: non-ASCII in a
# branch name makes GitHub flag the PR head ref ("hidden characters") and the
# worktree dir inherits it. Japanese-only titles slug to empty → branch is the
# bare issue id.
_bd_slugify() {
    local s="$1"
    s=${s//[^[:ascii:]]/}
    s=${s//[^[:alnum:]]/-}
    s=${(L)s}
    while [[ "$s" == *--* ]]; do s=${s//--/-}; done
    s=${s#-}; s=${s%-}
    print -r -- "${s[1,40]}"
}

# Start a worktree + claude tmux session from a beads issue.
# Session name: "<repo>/<issue-id>-<title-slug>" so it's readable in the session list.
bd-dev() {
    git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "Not in a git repo"; return 1; }

    local id title
    if [[ -n "$1" ]]; then
        id="$1"
        title=$(bd show "$id" --json | jq -r '.[0].title') || return
    else
        local line
        line=$(bd list --json --status open,in_progress \
            | jq -r '.[] | "\(.id)\t\(.title)"' \
            | fzf --prompt="beads issue> ") || return
        [[ -z "$line" ]] && return
        id=${line%%$'\t'*}
        title=${line#*$'\t'}
    fi

    local slug branch
    slug=$(_bd_slugify "$title")
    # -plan suffix: this is the plan worktree; /bd-go cuts the matching -work one
    branch="$id${slug:+-$slug}-plan"

    local dir
    dir=$(command gwt "$branch") || return

    local session_name
    session_name=$(_wt_session_name_for "$dir") || return

    _bd_new_claude_session "$session_name" "$dir"

    # Record where this epic lives so anything outside the shell (Emacs, an
    # agent) can go issue -> worktree without re-deriving the naming convention.
    # The path is relative to the main repo root on purpose: .beads/config.yaml
    # carries a sync.remote, so issue data leaves this machine and must not
    # contain $HOME or a username.
    local main_root rel
    main_root=$(dirname "$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir)")
    rel=${dir#"$main_root"/}
    bd update "$id" --status in_progress \
        --set-metadata "plan_worktree=$rel" \
        --set-metadata "plan_session=$session_name" >/dev/null

    if [[ -n "$TMUX" ]]; then
        tmux switch-client -t "=$session_name"
        return
    fi
    tmux attach-session -t "=$session_name"
}
widget::gwt::cd() {
    git rev-parse --show-toplevel >/dev/null 2>&1 || { zle -M "not in a git repo"; return; }
    local selected
    selected=$(git worktree list | awk '{print $1}' | fzf --query "$LBUFFER" --prompt="worktree> ")
    [[ -z "$selected" ]] && return

    local session_name
    session_name=$(_wt_session_name_for "$selected")
    if [[ -z "$session_name" ]]; then
        BUFFER="cd ${(q)selected}"
        zle accept-line
        zle -R -c
        return
    fi

    if [[ -n "$TMUX" ]]; then
        if ! tmux has-session -t "=$session_name" 2>/dev/null; then
            _wt_new_claude_session "$session_name" "$selected"
        fi
        tmux switch-client -t "$session_name"
        zle -R -c
        return
    fi

    if tmux has-session -t "=$session_name" 2>/dev/null; then
        BUFFER="tmux attach-session -t ${(q)session_name}"
    else
        BUFFER="_wt_new_claude_session ${(q)session_name} ${(q)selected} && tmux attach-session -t =${(q)session_name}"
    fi
    zle accept-line
    zle -R -c
}
widget::tmux::attach() {
    local selected
    # most recently used first; --no-sort keeps that order while typing a query
    selected=$(tmux list-sessions -F '#{session_activity} #{session_name}' 2>/dev/null \
        | sort -rn | cut -d' ' -f2- \
        | fzf --reverse --no-sort \
              --preview 'tmux capture-pane -ept {}:.0 -p 2>/dev/null | tail -n 80' \
              --preview-window=right:45%)
    if [[ -z "$selected" ]]; then
        zle -R -c
        return
    fi

    if [[ -n "$TMUX" ]]; then
        tmux switch-client -t "$selected"
        zle -R -c
        return
    fi

    BUFFER="tmux attach-session -t ${(q)selected}"
    zle accept-line
    zle -R -c
}
widget::gwt::remove() {
    git rev-parse --show-toplevel >/dev/null 2>&1 || { zle -M "not in a git repo"; return; }

    local selected
    selected=$(git worktree list | awk '{print $1}' | fzf --reverse --prompt="remove worktree> ")
    [[ -z "$selected" ]] && { zle reset-prompt; return; }

    local main_wt
    main_wt=$(git worktree list | awk 'NR==1 {print $1}')
    if [[ "$selected" == "$main_wt" ]]; then
        zle -M "refusing to remove main worktree"
        return
    fi

    local session_name branch has_session=0
    session_name=$(_wt_session_name_for "$selected") || session_name=""
    # ask git, not the session name: the session label drops the issue prefix
    branch=$(git -C "$selected" rev-parse --abbrev-ref HEAD 2>/dev/null)
    [[ -n "$session_name" ]] && tmux has-session -t "=$session_name" 2>/dev/null && has_session=1

    if (( has_session )) && [[ -n "$TMUX" ]]; then
        local cur
        cur=$(tmux display-message -p '#{session_name}' 2>/dev/null)
        if [[ "$cur" == "$session_name" ]]; then
            zle -M "current tmux session — use 'wt-rm-here' instead"
            return
        fi
    fi

    print
    print "Worktree: $selected"
    [[ -n "$branch" ]] && print "Branch:   $branch"
    if (( has_session )); then
        print "Session:  $session_name (will be killed)"
    else
        print "Session:  (none)"
    fi

    local ans flags=""
    print -n "Remove? [y/N/f=force] "
    read -k 1 ans
    print
    case "$ans" in
        y|Y) ;;
        f|F) flags="--force" ;;
        *) zle reset-prompt; return ;;
    esac

    if ! git worktree remove ${flags:+$flags} "$selected"; then
        zle -M "git worktree remove failed"
        return
    fi

    (( has_session )) && tmux kill-session -t "=$session_name" 2>/dev/null

    if [[ -n "$branch" ]]; then
        print -n "Delete branch '$branch'? [y/N/f=force] "
        read -k 1 ans
        print
        case "$ans" in
            y|Y) git branch -d "$branch" ;;
            f|F) git branch -D "$branch" ;;
        esac
    fi

    zle reset-prompt
}

# Remove the worktree for the current tmux session:
# switch the client to another session, then kill the current session
# and git-worktree-remove its directory.
wt-rm-here() {
    local force=0
    [[ "${1:-}" == "-f" ]] && force=1

    git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "not in a git repo" >&2; return 1; }

    local wt main_wt
    wt=$(git rev-parse --show-toplevel)
    main_wt=$(git worktree list | awk 'NR==1 {print $1}')
    if [[ "$wt" == "$main_wt" ]]; then
        echo "refusing to remove main worktree: $wt" >&2
        return 1
    fi

    local session_name branch
    session_name=$(_wt_session_name_for "$wt") || session_name=""
    branch=$(git -C "$wt" rev-parse --abbrev-ref HEAD 2>/dev/null)

    echo "Worktree: $wt"
    [[ -n "$branch" ]] && echo "Branch:   $branch"
    if [[ -n "$session_name" ]] && tmux has-session -t "=$session_name" 2>/dev/null; then
        echo "Session:  $session_name (current — will switch away and kill)"
    else
        echo "Session:  (none)"
        session_name=""
    fi

    if (( ! force )); then
        echo -n "Remove? [y/N] "
        local ans; read -r ans
        [[ "$ans" == "y" || "$ans" == "Y" ]] || { echo "cancelled"; return 1; }
    fi

    cd "$main_wt" || return 1

    if ! git -C "$main_wt" worktree remove $( (( force )) && echo --force) "$wt"; then
        echo "git worktree remove failed" >&2
        return 1
    fi

    if [[ -n "$branch" ]]; then
        if (( force )); then
            git -C "$main_wt" branch -D "$branch" 2>/dev/null
        else
            git -C "$main_wt" branch -d "$branch" 2>/dev/null
        fi
    fi

    if [[ -n "$session_name" ]] && [[ -n "$TMUX" ]]; then
        local target main_session
        main_session=$(_wt_session_name_for "$main_wt" 2>/dev/null)
        if [[ -n "$main_session" ]] && tmux has-session -t "=$main_session" 2>/dev/null; then
            target="$main_session"
        else
            target=$(tmux list-sessions -F '#{session_name}' 2>/dev/null \
                | grep -vx "$session_name" | head -n1)
        fi
        if [[ -n "$target" ]]; then
            tmux switch-client -t "=$target"
        fi
        tmux kill-session -t "=$session_name" 2>/dev/null
    fi
}

zle -N widget::history
zle -N widget::ghq::dir
zle -N widget::ghq::session
zle -N widget::wt::new
zle -N widget::tmux::attach
zle -N widget::gwt::cd
zle -N widget::gwt::remove
zle -N forward-kill-word
zle -N ghq-fzf

bindkey "^R"        widget::history                 # C-r
bindkey "^G"        widget::ghq::session            # C-g
bindkey "^[g"       widget::ghq::dir                # Alt-g
bindkey "^[n"       widget::wt::new                 # Alt-n (worktree + new tmux session)
bindkey "^[m"       widget::tmux::attach            # Alt-m (pick tmux session + switch)
bindkey "^[w"       widget::gwt::cd                 # Alt-w (worktree -> switch/attach)
bindkey "^[d"       widget::gwt::remove             # Alt-d (pick worktree + remove)
bindkey "^A"        beginning-of-line               # C-a
bindkey "^E"        end-of-line                     # C-e
bindkey '^B'        backward-char
bindkey '^F'        forward-char
bindkey '^P'        up-line-or-history
bindkey '^N'        up-line-or-beginning-search
bindkey '^D'        delete-char
bindkey "^K"        kill-line                       # C-k
bindkey "^Q"        push-line-or-edit               # C-q
bindkey "^W"        vi-backward-kill-word           # C-w
bindkey "^]"        ghq-fzf                         # C-]
bindkey "^?"        backward-delete-char            # backspace
bindkey "^[[3~"     delete-char                     # delete

# sheldon
sheldon::load() {
    local profile="$1"
    local plugins_file="$SHELDON_CONFIG_DIR/plugins.toml"
    local cache_file="$XDG_CACHE_HOME/sheldon/$profile.zsh"
    if [[ ! -f "$cache_file" || "$plugins_file" -nt "$cache_file" ]]; then
        mkdir -p "$XDG_CACHE_HOME/sheldon"
        sheldon --profile="$profile" source >"$cache_file"
        zcompile "$cache_file"
    fi
    \builtin source "$cache_file"
}

sheldon::update() {
    sheldon --profile="eager" lock --update
    sheldon --profile="lazy" lock --update
}

sheldon::load eager

# Google Cloud SDK (installed via Homebrew)
if [ -f '/opt/homebrew/share/google-cloud-sdk/path.zsh.inc' ]; then . '/opt/homebrew/share/google-cloud-sdk/path.zsh.inc'; fi
if [ -f '/opt/homebrew/share/google-cloud-sdk/completion.zsh.inc' ]; then . '/opt/homebrew/share/google-cloud-sdk/completion.zsh.inc'; fi

. "/Users/kenta.takahashi/.local/share/deno/env"
# Initialize zsh completions (added by deno install script)
autoload -Uz compinit
compinit
export PATH="$HOME/.local/bin:$PATH"

# Wrappers that must shadow anything else on PATH, ~/.local/bin included —
# so this stays the last PATH change. See config/scripts/wrap/claude.
path=("$XDG_CONFIG_HOME/scripts/wrap"(N-/) "$path[@]")
