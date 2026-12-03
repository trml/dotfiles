ZSH=$HOME/.zsh
ZCACHE=$ZSH/cache
[[ ! -d "$ZSH" ]] && mkdir $ZSH
[[ ! -d "$ZCACHE" ]] && mkdir -p $ZCACHE

HISTFILE=$ZSH/.histfile
HISTSIZE=20000
SAVEHIST=$HISTSIZE

LOCATE_DB=$HOME/.locate.db

setopt inc_append_history
setopt extendedglob nomatch completealiases interactivecomments always_to_end
setopt prompt_subst globdots
setopt hist_expire_dups_first hist_ignore_dups hist_ignore_all_dups hist_ignore_space hist_find_no_dups hist_save_no_dups
unsetopt beep notify list_beep flow_control menu_complete
bindkey -e
typeset -A key
bindkey -s " " " "						# replace nbsp (e.g. from alt-space) with space
bindkey '^[[Z' reverse-menu-complete	# enable shift-tab for completion

_comp_options+=(globdots)

autoload -Uz vcs_info
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' formats ' %b'
precmd() { vcs_info }
PROMPT='%F{cyan}%2~%F{red}${vcs_info_msg_0_}%F{3}> %f'

HISTORY_IGNORE="(ls|cd|pwd|exit|whoami|vim * +*|nvim * +*)"

export EDITOR=nvim
export SUDO_EDITOR=$EDITOR
export VISUAL=$EDITOR
export REPORTTIME=1
export TERM=xterm
export LESS=Rx4
typeset -U path PATH
export PATH=$PATH:~/.local/bin

zshaddhistory()
{
	emulate -L zsh
	local cmd="${1%%$'\n'}"
	if [[ "$cmd" == $EDITOR\ * ]]; then
		cmd="${cmd% +<->}"
	fi
	[[ $cmd != ${~HISTORY_IGNORE} ]] && print -sr -- "$cmd"
	return 1
}

str_abbrev() {
	abbr="${1[1,$2]}.."              # abbreviate $1 to to $2 characters,
	if [ "$#abbr" -ge "$#1" ]; then
		print "$1"
	else
		print "$abbr" # return abbreviated if shorter than original
	fi
}

if [ -n "$SSH_CLIENT" ] || [ -n "$SSH_TTY" ]; then
	USERSTR=$(str_abbrev "$USER" 9)
	HOSTSTR=$(str_abbrev "$HOST" 9)
	PROMPT="%F{red}$USERSTR@$HOSTSTR $PROMPT"
fi

#if [ -n "$DESKTOP_SESSION" ];then
#export SSH_AUTH_SOCK=
#fi

if [[ "$XDG_CURRENT_DESKTOP" == *"GNOME" ]]; then
	dconf write /org/gnome/desktop/input-sources/xkb-options "['caps:escape', 'nbsp:none']"
	dconf write /org/gnome/desktop/interface/enable-animations "false"
	dconf write /org/gnome/desktop/search-provider/disable-external "true"
	dconf write /org/gnome/SessionManager/logout-prompt "false"
fi

function ztrim() { sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$@" }

function zstrrep() {
  local from to
  from=$(printf %s "$1" | sed 's/[][\.*^$/]/\\&/g')
  to=$(printf %s "$2" | sed 's/[\&/]/\\&/g')
  sed "s/$from/$to/g" "${@:3}"
}

alias reswap='sudo swapoff -a && sudo swapon -a'
alias git='noglob git'
alias viless='/usr/share/nvim/runtime/scripts/less.sh'
alias ls='ls -AF --color=auto'
alias sudo='sudo '
alias sourcesh="source $HOME/.zshrc"
alias vim='nvim'
alias grep="rg --no-heading"
alias grem="rg --no-heading --color ansi -g '*.{py,m,jl,sh,lua}'"
alias grec="rg --no-heading --color ansi -g '*.{c,h,cpp,hpp,rs,zig,nim}'"
function greb() { rg -aPo --no-mmap --line-buffered --trim --column --color=never ".{0,60}$1.{0,60}" ${@:2} | while read -r line; do; echo $line | strings -w -s " " | ztrim; done }
alias history='history 1'
! command -v bat > /dev/null && command -v batcat > /dev/null && echo 'To use bat run "ln -s /usr/bin/batcat /usr/bin/bat"'
! command -v fd > /dev/null && command -v fdfind > /dev/null && echo 'To use fd run "ln -s /usr/bin/fdfind /usr/bin/fd"'

[[ -f /etc/zsh_command_not_found ]] && source /etc/zsh_command_not_found

function updatedb()
{
	/usr/bin/updatedb --require-visibility 0 -o $LOCATE_DB --prune-bind-mounts no
}
function pacfiles()
{
	if (( $# > 0 )); then
		pacman -Qlq "$@" | grep -v '/$' | xargs -r du -h | sort -h
	else
		echo "error: specify at least one package"
		return 1
	fi
}
function locate()
{
	/usr/bin/locate --database=$LOCATE_DB "$@"
}

function show_mb()
{
	ps -eo size,pid,user,command --sort -size | \
	awk '{ printf("%13.2f ",$1/1024) } { for ( x=4 ; x<=NF ; x++ ) { printf("%s ",$x) } print "" }' | cut -d "-" -f1
}

function show_git_eol()
{
	# List all file extensions used in the repo along with file counts per EOL type (lf, crlf, ...), first in working tree (how the editor sees them), then in index (how git sees them)
	typeset -A entry counts
	while IFS=$'\t' read -r info filename; do
		base=${filename:t}
		if [[ $base == .* && ${base#.} != *.* ]]; then ext=dotfile; else ext=${${filename:e}:-none}; fi
		eol_parts=(${=info})
		eol_index=${eol_parts[1]#i/}; eol_work=${eol_parts[2]#w/}
		entry[$ext]=$filename
		(( counts[${ext}:w:${eol_work}]++ ))
		(( counts[${ext}:i:${eol_index}]++ ))
	done < <(git ls-files --eol)
	for ext in ${(ko)entry}; do
		sides=()
		for side in w i; do
			nums=()
			for eol_cur in lf crlf mixed none -text; do nums+=${counts[${ext}:${side}:${eol_cur}]:-0}; done
			sides+=$(printf 'lf:%-3d  crlf:%-3d  mix:%-2d  none:%d,%d' $nums)
		done
		printf '%-8s  %-37s  index: %-37s  %s\n' $ext $sides[1] $sides[2] $entry[$ext]
	done
}

# enable completion
zstyle ':completion:*' completer _expand _complete _ignored _correct _list _oldlist 
zstyle ':completion:*' completions 1 glob 1 insert-unambiguous 1 rehash 1
zstyle ':completion::complete:*' use-cache 1 cache-path $ZCACHE
zstyle :compinstall filename "$HOME/.zshrc"
autoload -Uz compinit promptinit
[[ -f /usr/share/fzf/completion.zsh ]] && source /usr/share/fzf/completion.zsh
compinit -d $ZCACHE/.zcompdump-$ZSH_VERSION
promptinit

autoload -U select-word-style
select-word-style bash

###########################################################
#### zle functions and shortcuts (history search, etc) ####
###########################################################
autoload -Uz zargs
zle_highlight=('paste:none')

function commandline-execute {
	BUFFER="$@"
	zle accept-line
}

function relativepath {
	file="${1:a}"
	[[ "$#"  == "2" ]] && ref="${2:a}" || ref="${PWD:a}"
	file=(${(@s:/:)file})
	ref=(${(@s:/:)ref})
	while [[ "$file" && "$ref" && ${file[1]} == ${ref[1]} ]]; do
		file=(${file[2,-1]})
		ref=(${ref[2,-1]})
	done
	echo $(repeat ${#ref} printf "../")${(j:/:)file}
}

######### Search for and goto git repository #############
function _print-git-repo-name-and-status {
	DIR="$@"
	[[ $(basename "$DIR") == ".git" ]] && DIR=$(dirname "$DIR")
	cd $DIR
	MOD=$(git status --untracked-files=no --ignore-submodules=all --short | cut -c1-3)
	NUM=$(echo $MOD | rg . | wc -l)
	if [ $NUM -eq 0 ]; then
		if [ $(git log origin/$(git branch --show-current)..HEAD 2>&1 | wc -l) -gt 0 ]; then
			ST=" (unpushed)"
			ST="\e[0;33m$ST\e[0m"
		else
			ST=""
		fi
	elif [ $( echo $MOD | cut -c2-2 | grep "M" | wc -l) -gt 0 ]; then
		ST=" (modified:$NUM)"
		ST="\e[0;31m$ST\e[0m"
	elif [ $( echo $MOD | grep "M  " | wc -l) -gt 0 ]; then
		ST=" (staged:$NUM)"
		ST="\e[0;32m$ST\e[0m"
	else
		ST=" (??:$NUM)"
		ST="\e[0;31m$ST\e[0m"
	fi
	print "$DIR\t${DIR/$HOME/\~}$ST"
}
function locate-git-repos {
	zargs -P 32 -I {} -- $(locate --existing "/.git" | rg "/.git\$" | rg -v "/\..*/|/_|_bak/|.bak/") -- dirname {}
}
function locate-git-repos-and-status {
	zargs -P 32 -I {} -- $(locate --existing "/.git" | rg "/.git\$" | rg -v "/\..*/|/_|_bak/|.bak/") -- _print-git-repo-name-and-status {}
}
function _goto-git-repo {
	local REPORTTIME=-1
	FILE=$(locate-git-repos-and-status | sort -r | fzf --exact --no-sort --cycle --ansi --no-mouse --with-nth=2.. | cut -f1) && [ -d "$FILE" ] && commandline-execute "cd $FILE"
}
zle -N _goto-git-repo
bindkey "^G" _goto-git-repo # goto git repo

####### Search-in-files -- search filenames and file contents, open accepted file in editor (at selected line) #######
function _ls-files-git-with-status {
	FILT="(^|/)\.?[^\.^/]+($|\.txt$)"
	GITROOTDIR=$(git rev-parse --show-toplevel 2>/dev/null) && \
		cd "$GITROOTDIR" && \
		GITFILES=$(git ls-files "$GITROOTDIR" --exclude-standard | rg -Fxvf  <(git config --file .gitmodules --name-only --get-regexp path | awk '{print $2}' ) ) && \
		GITFILES=$({ echo $GITFILES | rg -e $FILT ; echo $GITFILES | rg -ve $FILT}) && \
		MODIFIED=$(git -c color.status=always status --untracked-files=no --ignore-submodules=all | rg "\t.* " | sed -E 's@\t(.*[0-9]+m)(.*): +(.*)(\x1b.*)@\1(\2)\4  \3@' | sort | sort -t ')' -k 2 -u -r | sort -t ")" -k 1,1 ) && \
		UNMODIFIED=$(rg -Fvxf <(echo $MODIFIED | awk '{print $NF}') <(echo $GITFILES) | sed 's/^/    /' | tac) && \
		{echo $MODIFIED ; echo $UNMODIFIED} | rg . --color=never
}
function _ls-files-git {
	_ls-files-git-with-status | awk -F ' ' '{print $NF}' | tr -d ' '
}
function _search-and-edit-file-git {
	local REPORTTIME=-1
	FILE=$(_ls-files-git-with-status | fzf --no-sort --exact --cycle | awk -F ':' '{print $NF}' | tr -d ' ') && \
		[[ -n "$FILE" ]] && commandline-execute "$EDITOR $FILE"
}

function _search-and-edit-line-git {
	local REPORTTIME=-1
	local -a out
	local CMD KEY FILE LINE DIR
	if [[ $BUFFER == "cd"* ]]; then
		CMD=cd
		DIR=$PWD
		local FILES_CMD='fd -t d -i "$q"'
		out=("${(@f)$(fzf --ansi --exact --smart-case --cycle --no-sort --no-mouse \
			--with-shell 'zsh -c' \
			--bind "start,change:reload:sleep 0.05; q={q}; $FILES_CMD || true" \
			--expect=ctrl-e,enter)}")
		KEY=${out[1]}
		FILE=${out[2]}
		LINE=
	else
		local RG_CMD='rg -F --color=always --colors "match:none" --smart-case --field-match-separator :"\0"'
		CMD=$EDITOR
		DIR=$(git rev-parse --show-toplevel 2>/dev/null)
		if [[ -z $DIR ]]; then
			DIR=$PWD
			local FILES_CMD='fd -t f -i "$q" | '$RG_CMD' "$q"'
		else
			export GITFILES=$(_ls-files-git-with-status)
			local FILES_CMD='echo $GITFILES | '$RG_CMD' "$q"'
		fi
		local SEARCH_CMD='cd '"$DIR"'; [[ -n "$q" ]] && '$RG_CMD' --column --line-number --no-heading --sort-files -- "$q"'
		local RELOAD="sleep 0.05; q={q}; { $FILES_CMD; $SEARCH_CMD } || true"
		local PREVIEW='FILE='$DIR'/$(echo {1} | awk '\''{print $NF}'\''); [ -z {2} ] && LINE=0 || LINE={2}; '
		command -v bat > /dev/null && PREVIEW=$PREVIEW' bat --color=always $FILE --highlight-line $LINE' || PREVIEW=$PREVIEW' less $FILE'
		local TR_RESIZE='if (( FZF_LINES > 18 && (FZF_COLUMNS < 5*FZF_LINES || FZF_COLUMNS <= 150) )); then; echo "change-preview-window:up,50%,border-bottom"
	elif (( FZF_COLUMNS > 150 )); then; echo "change-preview-window:right,50%,border-left";
	else echo "+change-preview-window:hidden"; fi'
		out=("${(@f)$(fzf --ansi --exact --smart-case --cycle --no-sort --no-mouse \
			--color "hl:-1:underline:bold,hl+:-1:underline:reverse" \
			--with-shell 'zsh -c' \
			--preview "$PREVIEW" \
			--preview-window 'hidden,+{2}+3/3,~3' \
			--bind "start,change:reload:$RELOAD" \
			--bind 'focus,resize:transform:'"$TR_RESIZE" \
			--nth '-1' \
			--expect=ctrl-e,enter \
			--delimiter ':\x00' \
			--accept-nth $'{1}\t{2}')}")
		KEY=${out[1]}
		local -a hit; hit=("${(@ps:\t:)out[2]}")
		FILE=${${hit[1]}##* }
		LINE=${hit[2]}
		unset GITFILES
	fi

	[[ -z $FILE ]] && return
	FILE=$(relativepath "$DIR/$FILE")
	if [[ $KEY != enter ]]; then
		zle kill-whole-line && zle -U "$FILE"
	else
		print -s "$CMD $FILE"
		[[ -n $LINE ]] && LINE="+$LINE"
		$CMD $FILE $LINE
	fi
}
zle -N _search-and-edit-line-git
bindkey "^F" _search-and-edit-line-git # search-in-files

############## Reverse history search ################
function _reverse-history-search {
	local REPORTTIME=-1
	LINE=$(fc -lnr 0 | fzf --exact --no-sort --bind=ctrl-e:accept) && \
		zle kill-whole-line && zle -U $LINE
	}
zle -N _reverse-history-search
bindkey "^R" _reverse-history-search # Ctrl-R reverse history search

###### replicate bash behaviour for IGNOREEOF on ctrl-d #########
setopt ignore_eof
function _bash-ctrl-d() {
	if [[ $CURSOR == 0 && -z $BUFFER ]]
	then
		[[ -z $IGNOREEOF || $IGNOREEOF == 0 ]] && exit
		if [[ "$LASTWIDGET" == "_bash-ctrl-d" ]]
		then
			(( --__BASH_IGNORE_EOF <= 0 )) && exit
		else
			echo "Press ctrl-d again to exit... (IGNOREEOF:$IGNOREEOF)"
			(( __BASH_IGNORE_EOF = IGNOREEOF ))
		fi
	fi
}
zle -N _bash-ctrl-d
bindkey "^D" _bash-ctrl-d

###################################################################
#### start background jobs on init (update plocate, gitindex) #####
###################################################################

function _zsh-background-init {
    /usr/bin/updatedb --require-visibility 0 -o $LOCATE_DB --prune-bind-mounts no
    locate-git-repos-and-status
}
function _zsh-background-init-fork {
    _zsh-background-init &
}

ZCACHE_LAST_BG_INIT=$ZSH/last_bg_init
[ -f "$ZCACHE_LAST_BG_INIT" ] && LAST_BG_INIT=$(<$ZCACHE_LAST_BG_INIT)
if [[ -z "$LAST_BG_INIT" || $(date +%s) -gt $(( ${LAST_BG_INIT:-0}+3600 )) ]]; then
    echo $(date +%s) > $ZCACHE_LAST_BG_INIT
    _zsh-background-init-fork > /dev/null 2>&1
fi

# activate python venv if exists
[[ -f ~/.venv/bin/activate ]] && source ~/.venv/bin/activate

# if mojo is installed
export LD_LIBRARY_PATH=$HOME/.local/lib/mojo${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
