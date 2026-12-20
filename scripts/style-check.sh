#!/usr/bin/env bash
# Check shell files for the layout rules of the YSAP bash style guide
# (https://style.ysap.sh) that shellcheck does not cover:
#
#   - no line over 80 columns, counting a tab as 8
#   - no more than one blank line in a row
#   - no trailing spaces or tabs
#   - indentation is tabs, optionally followed by exactly 4 spaces for a
#     continuation line; heredoc bodies are exempt
#
# usage: scripts/style-check.sh <file>...
# Prints file:line: problem for each one found and exits 1 if there were any.
# Needs a UTF-8 locale, or box-drawing characters count as 3 columns each.

MAX_COLUMNS=80
TAB_WIDTH=8

# count characters, not bytes, even where the locale is plain C (as in a
# bare container). C.UTF-8 exists on glibc systems; elsewhere, run this
# under a UTF-8 locale yourself.
if [[ ${LC_ALL:-${LC_CTYPE:-$LANG}} != *[Uu][Tt][Ff]*8* ]]; then
	{ export LC_ALL=C.UTF-8; } 2>/dev/null
fi

# columns <line>: how many columns a line takes, with tabs expanded
columns() {
	local rest=$1 expanded='' pad spaces
	while [[ $rest == *$'\t'* ]]; do
		expanded+=${rest%%$'\t'*}
		rest=${rest#*$'\t'}
		pad=$((TAB_WIDTH - ${#expanded} % TAB_WIDTH))
		printf -v spaces '%*s' "$pad" ''
		expanded+=$spaces
	done
	expanded+=$rest
	echo "${#expanded}"
}

# check_file <file>: print every problem in it; fail if there were any
check_file() {
	local file=$1 line width
	local n=0 blank=0 ok=true
	local heredoc='' strip=false
	local heredoc_re="<<(-?)[[:space:]]*['\"]?([A-Za-z_][A-Za-z0-9_]*)"
	local indent_re=$'^\t*(    )?[^[:blank:]]'

	while IFS= read -r line || [[ -n $line ]]; do
		((n++))

		width=$(columns "$line")
		if ((width > MAX_COLUMNS)); then
			echo "$file:$n: $width columns," \
			    "over $MAX_COLUMNS"
			ok=false
		fi

		if [[ -z $line ]]; then
			((blank++))
			if ((blank == 2)); then
				echo "$file:$n: more than one blank line" \
				    'in a row'
				ok=false
			fi
		else
			blank=0
		fi

		if [[ $line == *[[:blank:]] ]]; then
			echo "$file:$n: trailing whitespace"
			ok=false
		fi

		# heredoc bodies are data: their indentation is their own
		if [[ -n $heredoc ]]; then
			if $strip; then
				line=${line#"${line%%[!$'\t']*}"}
			fi
			if [[ $line == "$heredoc" ]]; then
				heredoc=''
			fi
			continue
		fi

		if [[ -n $line && ! $line =~ $indent_re ]]; then
			echo "$file:$n: indent with tabs" \
			    '(plus 4 spaces for a continuation line)'
			ok=false
		fi

		if [[ $line != *'<<<'* && $line =~ $heredoc_re ]]; then
			heredoc=${BASH_REMATCH[2]}
			strip=false
			if [[ -n ${BASH_REMATCH[1]} ]]; then
				strip=true
			fi
		fi
	done < "$file"

	$ok
}

if (($# == 0)); then
	echo 'usage: scripts/style-check.sh <file>...' >&2
	exit 2
fi

failed=false
for file in "$@"; do
	if [[ ! -f $file ]]; then
		echo "style-check: no such file: $file" >&2
		failed=true
		continue
	fi
	check_file "$file" || failed=true
done

if $failed; then
	exit 1
fi
