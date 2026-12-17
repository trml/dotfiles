#zmodload zsh/zprof
ZSH=$HOME/.zsh
ZCACHE=$ZSH/cache
[[ ! -d "$ZSH" ]] && mkdir $ZSH
[[ ! -d "$ZCACHE" ]] && mkdir -p $ZCACHE

HISTFILE=$ZSH/.histfile
HISTSIZE=20000
SAVEHIST=$HISTSIZE

LOCATE_DB=$HOME/.locate.db

setopt extendedglob nomatch completealiases interactivecomments always_to_end prompt_subst globdots
setopt extended_history inc_append_history hist_ignore_dups hist_ignore_all_dups hist_find_no_dups hist_ignore_space hist_save_no_dups hist_reduce_blanks
unsetopt beep notify list_beep flow_control menu_complete
bindkey -e
bindkey -s " " " "						# replace nbsp (e.g. from alt-space) with space
bindkey '^[[Z' reverse-menu-complete	# enable shift-tab for completion

zmodload zsh/datetime

autoload -Uz add-zsh-hook vcs_info
add-zsh-hook precmd vcs_info
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' formats ' %b'
PROMPT='%F{cyan}%2~%F{red}${vcs_info_msg_0_}%F{3}> %f'

HISTORY_IGNORE="(ls|cd|pwd|exit|whoami)"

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
	if (( $#1 <= $2 )); then
		print -r -- "$1"
	elif (( $2 < 3 )); then
		print -r -- "${1[1,$2]}"
	else
		print -r -- "${1[1,$2-2]}.."
	fi
}

if [ -n "$SSH_CLIENT" ] || [ -n "$SSH_TTY" ]; then
	USERSTR=$(str_abbrev "$USER" 11)
	HOSTSTR=$(str_abbrev "$HOST" 11)
	PROMPT="%F{red}$USERSTR@$HOSTSTR $PROMPT"
fi

#if [ -n "$DESKTOP_SESSION" ];then
#export SSH_AUTH_SOCK=
#fi

if [[ "$XDG_CURRENT_DESKTOP" == *GNOME* && -z $ZCACHE/.dconf_done(#qN.mh-24) ]]; then
	dconf write /org/gnome/desktop/input-sources/xkb-options "['caps:escape', 'nbsp:none']"
	dconf write /org/gnome/desktop/interface/enable-animations "false"
	dconf write /org/gnome/desktop/search-provider/disable-external "true"
	dconf write /org/gnome/SessionManager/logout-prompt "false"
	touch $ZCACHE/.dconf_done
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
		pacman -Qlq "$@" | rg -v '/$' | xargs -r du -h | sort -h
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
	ps -eo size,pid,user,command --sort=-size | awk '{ printf "%8.1f MB  %s %s %s\n", $1/1024, $2, $3, substr($0, index($0,$4)) }'
}

function show_git_eol()
{
	# List all file extensions used in the repo along with file counts per EOL type (lf, crlf, ...), first in working tree (how the editor sees them), then in index (how git sees them)
	local base eol_parts eol_index entry counts info filename ext sides nums
	typeset -A entry counts
	while IFS=$'\t' read -r info filename; do
		base=${filename:t}
		if [[ $base == .* && ${base#.} != *.* ]]; then ext=dotfile; else ext=${${filename:e}:-none}; fi
		eol_parts=(${=info})
		eol_index=${eol_parts[1]#i/}; eol_work=${eol_parts[2]#w/}
		entry[$ext]=$filename
		(( counts[${ext}:w:${eol_work}]++ ))
		(( counts[${ext}:i:${eol_index}]++ ))
	done < <(git --no-pager ls-files --eol)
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

function lsdrives() {
	df -hT -x squashfs -x tmpfs -x devtmpfs -x efivarfs -x overlay -x fuse.gvfsd-fuse
	local gvfs=${XDG_RUNTIME_DIR:-/run/user/$UID}/gvfs
	local -a mounts=($gvfs/*(N/))
	(( $#mounts )) || return 0
	local d entry size free used pct fstype
	for d in $mounts; do
		fstype= size= free= used= pct=
		for entry in ${(f)"$(gio info -f -a filesystem::type,filesystem::size,filesystem::free "$d" 2>/dev/null)"}; do
			case $entry in
				*filesystem::type:*) fstype="${entry##* }" ;;
				*filesystem::size:*) size="${entry##* }" ;;
				*filesystem::free:*) free="${entry##* }" ;;
			esac
		done
		[[ -n $fstype ]] && fstype=$(str_abbrev "$fstype" 5)
		if [[ -n $size && -n $free ]] && (( size > 0 )); then
			used=$((size-free))
			pct=$(( (100*used + size - 1) / size ))"%"
		fi
		size=${size:+$(numfmt --to=iec $size)}
		free=${free:+$(numfmt --to=iec $free)}
		used=${used:+$(numfmt --to=iec $used)}
		printf '%-13s %5s %5s %5s %5s %4s %s\n' "${${d:t}%%:*}" "${fstype:--}" "${size:--}" "${used:--}" "${free:--}" "${pct:--}" "$d"
	done
}

# enable completion
zstyle ':completion:*' completer _expand _complete _ignored _correct _list _oldlist
zstyle ':completion:*' completions 1 glob 1 insert-unambiguous 1 rehash 1
zstyle ':completion::complete:*' use-cache 1 cache-path $ZCACHE
autoload -Uz compinit promptinit
ZCOMPDUMP=$ZCACHE/.zcompdump-$ZSH_VERSION
if [[ -n $ZCOMPDUMP(#qN.mh-24) ]]; then
	compinit -C -d $ZCOMPDUMP
else
	compinit -d $ZCOMPDUMP
	touch $ZCOMPDUMP
	zcompile $ZCOMPDUMP
fi
_comp_options+=(globdots)

#command -v fzf > /dev/null && source <(fzf --zsh) # fzf completions on e.g. cd **<tab>
if [[ $(command -v fzf) ]]; then # zsh 5.10 will support ${command -v fzf}
	FZF_INIT=$ZCACHE/fzf_init.zsh
	[[ ! -e $FZF_INIT || $(which fzf) -nt $FZF_INIT ]] && fzf --zsh > $FZF_INIT 2>/dev/null
	[[ -s $FZF_INIT ]] && source $FZF_INIT
	unset FZF_INIT
fi

# promptinit # enable if built-in prompt themes are to be used

autoload -U select-word-style
select-word-style bash

# tic+toc style timing in zshrc (a la matlab)
function tic() {
	typeset -g _TIC_START=$EPOCHREALTIME
}
function toc() {
	if [[ -z $_TIC_START ]]; then
		print -u2 "toc: timer not started (run 'tic' first)"
		return 1
	fi
	LC_NUMERIC=C printf "%.3f seconds\n" $(( EPOCHREALTIME - _TIC_START ))
}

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
	local file ref
	file="${1:a}"
	[[ "$#"  == "2" ]] && ref="${2:a}" || ref="${PWD:a}"
	file=(${(@s:/:)file})
	ref=(${(@s:/:)ref})
	while [[ "$file" && "$ref" && ${file[1]} == ${ref[1]} ]]; do
		file=(${file[2,-1]})
		ref=(${ref[2,-1]})
	done
	echo $(repeat $#ref printf "../")${(j:/:)file}
}

######### Search for and goto git repository #############
function _print-git-repo-name-and-status {
	local REPORTTIME=-1
	local DIR="$@"
	[[ "${DIR:t}" == ".git" ]] && DIR="${DIR:h}"
	local MOD=$(git --no-pager -C "$DIR" status --porcelain --untracked-files=no --ignore-submodules 2>/dev/null)
	MOD=(${(f)MOD})
	local NUM=$#MOD
	local ST=""
	if [ $NUM -eq 0 ]; then
		if git --no-pager -C "$DIR" log @{u}..HEAD --oneline 2>&1 | rg -q .; then
			ST=" (unpushed)"
			ST="\e[0;33m$ST\e[0m"
		fi
	elif [[ -n ${(M)MOD:#?M*} ]]; then
		ST=" (modified:$NUM)"
		ST="\e[0;31m$ST\e[0m"
	elif [[ -n ${(M)MOD:#M *} ]]; then
		ST=" (staged:$NUM)"
		ST="\e[0;32m$ST\e[0m"
	else
		ST=" (??:$NUM)"
		ST="\e[0;31m$ST\e[0m"
	fi
	print "${DIR/$HOME/\~}$ST"
}

function locate-git-repos {
	locate --existing "/.git" | rg "/.git\$" | rg -v "/\..*/|/_|_bak/|.bak/" | sed 's@/.git@@g'
}
function locate-git-repos-and-status {
	zargs -P 32 -I {} -- $(locate-git-repos) -- _print-git-repo-name-and-status {}
}
function _goto-git-repo {
	local REPORTTIME=-1 KEY DIR
	local -a out
	out=("${(@f)$(locate-git-repos-and-status | sort -r | fzf --exact --no-sort --cycle --ansi --no-mouse --accept-nth 1 --expect=ctrl-e)}")
	DIR=${out[2]/#\~/$HOME}
	if [[ -d $DIR ]]; then
		KEY=$out[1]
		if [[ $KEY == ctrl-e ]]; then
			zle kill-whole-line && zle -U "$DIR"
		else
			commandline-execute "cd ${(q)DIR}"
		fi
	fi
}
zle -N _goto-git-repo
bindkey "^G" _goto-git-repo # goto git repo

####### Search-in-files -- search filenames and file contents, open accepted file in editor (at selected line) #######
function _ls-files-git-with-status {
	local GITROOTDIR FILT SUBS GITFILES MODIFIED UNMODIFIED
	GITROOTDIR=$(git --no-pager rev-parse --show-toplevel 2>/dev/null) || return 1
	FILT="(^|/)\.?[^\.^/]+($|\.txt$)"
	SUBS=$(git --no-pager -C "$GITROOTDIR" config --file .gitmodules --name-only --get-regexp path 2>/dev/null | awk '{print $2}')
	GITFILES=$(git --no-pager -C "$GITROOTDIR" ls-files --exclude-standard)
	[[ -n $SUBS ]] && GITFILES=$(echo "$GITFILES" | rg -Fxvf  <(print -l -- $SUBS))
	GITFILES=$({ echo $GITFILES | rg -e $FILT ; echo $GITFILES | rg -ve $FILT})
	MODIFIED=$(git --no-pager -C "$GITROOTDIR" -c color.status=always status --untracked-files=no --ignore-submodules=all | rg "^\t.*:" | sed -E 's@^\t(.*[0-9]+m)(.*): +(.*)(\x1b.*)@\1(\2)\4  \3@' | sort -t ")" -k 1,1 | awk '!seen[$NF]++')
	[[ -n $MODIFIED ]] && print -r -- "$MODIFIED"
	UNMODIFIED=$(rg -Fvxf <(print -r -- "$MODIFIED" | awk '{print $NF}') <(echo $GITFILES) | sed 's/^/    /' | tac)
	[[ -n $UNMODIFIED ]] && echo "$UNMODIFIED"
}

function _search-and-edit-line-git {
	local REPORTTIME=-1
	local -a out
	local CMD KEY FILE LINE DIR
	if [[ $BUFFER == "cd" || $BUFFER == "cd "* ]]; then
		CMD=cd
		DIR=$PWD
		local FILES_CMD='fd -t d -i "$w"'
		out=("${(@f)$(fzf --ansi --exact --smart-case --cycle --no-sort --no-mouse \
			--with-shell 'zsh -c' \
			--bind "start,change:reload:sleep 0.05; q={q}; w=\${\${=q}[1]}; $FILES_CMD || true" \
			--expect=ctrl-e,enter)}")
		KEY=${out[1]}
		FILE=${out[2]}
		LINE=
	else
		local RG_CMD='rg -F --color=always --colors "match:none" --smart-case --field-match-separator :"\0"'
		CMD=$EDITOR
		DIR=$(git --no-pager rev-parse --show-toplevel 2>/dev/null)
		if [[ -z $DIR ]]; then
			DIR=$PWD
			local FILES_CMD='fd -t f -i "$w" | '$RG_CMD' "$w"'
		else
			local -x GITFILES=$(_ls-files-git-with-status)
			local FILES_CMD='echo $GITFILES | '$RG_CMD' "$w"'
		fi
		local SEARCH_CMD='cd '${(q)DIR}'; [[ -n "$w" ]] && '$RG_CMD' --column --line-number --no-heading --sort-files -- "$w"'
		local RELOAD="sleep 0.05; q={q}; w=\${\${=q}[1]}; { $FILES_CMD; $SEARCH_CMD } || true"
		local PREVIEW='FILE='${(q)DIR}'/$(echo {1} | awk '\''{print $NF}'\''); [ -z {2} ] && LINE=0 || LINE={2}; '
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
	fi

	[[ -z $FILE ]] && return
	FILE=$(relativepath "$DIR/$FILE")
	if [[ $KEY != enter ]]; then
		zle kill-whole-line && zle -U "$FILE"
	else
		commandline-execute "$CMD ${(q)FILE}${LINE:+ +$LINE}"
	fi
}
zle -N _search-and-edit-line-git
bindkey "^F" _search-and-edit-line-git # search-in-files

############## Reverse history search ################
function _reverse-history-search {
	local REPORTTIME=-1
	LINE=$(fc -lnr 0 | fzf --exact --no-sort --bind=ctrl-e:accept) && zle kill-whole-line && zle -U $LINE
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
	updatedb
	locate-git-repos-and-status
}
function _zsh-background-init-fork {
	_zsh-background-init &!
}

ZCACHE_LAST_BG_INIT=$ZSH/last_bg_init
[[ -f "$ZCACHE_LAST_BG_INIT" ]] && LAST_BG_INIT=$(<$ZCACHE_LAST_BG_INIT)
if (( EPOCHSECONDS > ${LAST_BG_INIT:-0} + 3600 )); then
	print $EPOCHSECONDS > $ZCACHE_LAST_BG_INIT
	_zsh-background-init-fork > /dev/null 2>&1
fi

###################################################################
####     add installed frameworks to path (e.g. python)       #####
###################################################################

# python venv
if [[ -f $HOME/.venv/bin/activate ]]; then
	source $HOME/.venv/bin/activate
elif [[ -f $HOME/.venv/venv/bin/activate ]]; then
	source $HOME/.venv/venv/bin/activate
fi

# mojo
if [[ -d $HOME/.local/lib/mojo ]]; then
	export LD_LIBRARY_PATH=$HOME/.local/lib/mojo:$LD_LIBRARY_PATH
fi

# nvm, lazily loaded
if [[ -d $HOME/.nvm ]]; then
	export NVM_DIR="$HOME/.nvm"
	() {
		local def ver
		[[ -r $NVM_DIR/alias/default ]] && def=$(<$NVM_DIR/alias/default)
		ver=($NVM_DIR/versions/node/v${def#v}*(N/nOn[1]))
		(( $#ver )) || ver=($NVM_DIR/versions/node/*(N/nOn[1]))
		(( $#ver )) && path=($ver[1]/bin $path)
	}
	function nvm {
		unfunction nvm
		\. "$NVM_DIR/nvm.sh" --no-use
		nvm "$@"
	}

	[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
fi

# micromamba
if [[ -f $HOME/.local/bin/micromamba ]]; then
	export MAMBA_EXE=$HOME/.local/bin/micromamba
	export MAMBA_ROOT_PREFIX=$HOME/micromamba
	MAMBA_HOOK=$ZCACHE/micromamba_hook.zsh
	unalias micromamba 2>/dev/null
	if [[ ! -e $MAMBA_HOOK || $MAMBA_EXE -nt $MAMBA_HOOK ]]; then
		"$MAMBA_EXE" shell hook --shell zsh --root-prefix "$MAMBA_ROOT_PREFIX" > $MAMBA_HOOK 2>/dev/null || rm -f $MAMBA_HOOK
	fi
	if [[ -s $MAMBA_HOOK ]]; then
		source $MAMBA_HOOK
	else
		alias micromamba=$MAMBA_EXE  # fallback if the hook couldn't be generated
	fi
	unset MAMBA_HOOK
fi

# bun
if [[ -d $HOME/.bun ]]; then
	[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"
	export BUN_INSTALL="$HOME/.bun"
	export PATH="$BUN_INSTALL/bin:$PATH"
fi

###################################################################
####          Other, e.g. machine local settings              #####
###################################################################

if [[ -f $HOME/.zshrc_local ]]; then
	source $HOME/.zshrc_local
fi

#zprof
