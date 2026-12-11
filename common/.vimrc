set nocompatible
syntax on
filetype plugin indent on

" hi Normal ctermbg=None guibg=None
" hi NonText ctermbg=None guibg=None

set number
set relativenumber
set ruler
set showcmd
set hidden
set wildmenu
set ignorecase
set smartcase
set incsearch
set hlsearch
set tabstop=4
set shiftwidth=4
set softtabstop=4
set clipboard=unnamedplus
set mouse=a
set expandtab
set autoindent

" Neovim already defaults to the first three; these make Vim match.
" Backspace deletes auto-indent, line breaks, and text from before insert mode.
set backspace=indent,eol,start
" Status line (file name, position) always, not only when split.
set laststatus=2
" No beeps or screen flashes on errors.
set belloff=all
" Keep 5 lines of context above and below the cursor.
set scrolloff=5
" Hide the start screen shown when Vim opens without a file.
set shortmess+=I

" Undo history survives closing the file. Vim and Neovim write incompatible
" undo files, so each keeps its own folder: Neovim uses its default
" (~/.local/state/nvim/undo), Vim gets the matching path below.
set undofile
if !has('nvim')
    let s:undodir = expand('~/.local/state/vim/undo')
    if !isdirectory(s:undodir)
        call mkdir(s:undodir, 'p', 0700)
    endif
    let &undodir = s:undodir . '//'
    unlet s:undodir
endif

" In Vim, Q opens Ex mode, which is easy to hit by accident. Neovim uses Q to
" replay the last macro, which is worth keeping, so turn it off in Vim only.
if !has('nvim')
    nnoremap Q <Nop>
endif

if has('termguicolors') && $COLORTERM ==# 'truecolor'
    set termguicolors
endif

" --- Ctrl+/ toggles comments, like VS Code -----------------------------------
" Ctrl+/ in normal, insert or visual mode, or N Ctrl+/ for N lines, or
" :'<,'>ToggleComment. Behaves like VS Code's "Toggle Line Comment":
"   - uses the language's line comment, the same marker VS Code uses
"   - if every non-blank line is already commented it uncomments, otherwise it
"     comments them all (so a mixed selection gets commented first)
"   - puts the marker at the block's indentation, followed by one space,
"     and leaves blank lines alone
"   - accepts the marker with or without the space when uncommenting
"   - keeps the cursor on the same character, and undoes in one step
"   - languages without line comments (CSS, HTML, XML) wrap each line in
"     a block comment
"
" The table below wins over 'commentstring', because Vim's own settings
" differ from VS Code for some languages (C and C++ are /* */ in Vim 9.1).
" Unlisted filetypes fall back to 'commentstring', then to '#'.
let s:comment_markers = {}
for s:ft in ['c', 'cpp', 'cs', 'cuda', 'objc', 'objcpp', 'rust', 'go', 'java',
            \ 'javascript', 'javascriptreact', 'typescript', 'typescriptreact',
            \ 'kotlin', 'swift', 'scala', 'groovy', 'dart', 'php', 'zig', 'd',
            \ 'proto', 'jsonc', 'json5', 'glsl', 'hlsl', 'wgsl', 'solidity',
            \ 'verilog', 'systemverilog', 'scss', 'less', 'arduino',
            \ 'odin', 'jsonnet', 'qml', 'stylus']
    let s:comment_markers[s:ft] = ['//', '']
endfor
for s:ft in ['sh', 'bash', 'zsh', 'fish', 'python', 'ruby', 'perl', 'r', 'julia',
            \ 'elixir', 'nim', 'crystal', 'yaml', 'toml', 'make', 'cmake',
            \ 'dockerfile', 'conf', 'nix', 'terraform', 'hcl', 'ps1', 'awk',
            \ 'tcl', 'tmux', 'gitconfig', 'gitignore', 'nginx', 'sshconfig',
            \ 'sshdconfig', 'desktop', 'requirements', 'meson', 'starlark', 'bzl',
            \ 'gdscript', 'coffee', 'graphql', 'kitty', 'just', 'sed', 'fstab',
            \ 'crontab', 'systemd', 'apache', 'hyprlang']
    let s:comment_markers[s:ft] = ['#', '']
endfor
for s:ft in ['lua', 'sql', 'mysql', 'plsql', 'haskell', 'elm', 'purescript',
            \ 'ada', 'vhdl', 'applescript', 'agda', 'idris']
    let s:comment_markers[s:ft] = ['--', '']
endfor
for s:ft in ['tex', 'plaintex', 'bib', 'erlang', 'matlab', 'octave', 'prolog',
            \ 'postscr']
    let s:comment_markers[s:ft] = ['%', '']
endfor
for s:ft in ['lisp', 'scheme', 'racket', 'clojure', 'fennel', 'asm', 'nasm',
            \ 'dosini', 'autohotkey']
    let s:comment_markers[s:ft] = [';', '']
endfor
let s:comment_markers.vim = ['"', '']
let s:comment_markers.fortran = ['!', '']
let s:comment_markers.vb = ["'", '']
let s:comment_markers.bat = ['REM', '']
let s:comment_markers.css = ['/*', '*/']
let s:comment_markers.ocaml = ['(*', '*)']
for s:ft in ['html', 'xml', 'xhtml', 'svg', 'markdown', 'vue', 'svelte', 'astro',
            \ 'htmldjango', 'jinja', 'handlebars']
    let s:comment_markers[s:ft] = ['<!--', '-->']
endfor
unlet s:ft

function! s:CommentParts() abort
    " Compound filetypes such as 'javascript.jsx' use their first part.
    let ft = split(&filetype, '\.')
    let ft = empty(ft) ? '' : ft[0]
    if has_key(s:comment_markers, ft)
        return s:comment_markers[ft]
    endif
    let cs = &commentstring
    if cs !~# '%s'
        let cs = '# %s'
    endif
    let parts = split(cs, '%s', 1)
    return [trim(parts[0]), trim(get(parts, 1, ''))]
endfunction

" A line counts as commented when, after its indentation, it starts with the
" marker (and, for block markers, ends with the closing one).
function! s:IsCommented(line, left, right) abort
    let text = trim(a:line)
    if stridx(text, a:left) != 0
        return 0
    endif
    return empty(a:right) || text[-len(a:right):] ==# a:right
endfunction

function! s:ToggleComment(first, last) abort
    let [left, right] = s:CommentParts()
    let lines = getline(a:first, a:last)
    let code = filter(copy(lines), 'v:val =~# "\\S"')
    if empty(code)
        return
    endif

    let commented = 1
    for line in code
        if !s:IsCommented(line, left, right)
            let commented = 0
            break
        endif
    endfor

    let indent = min(map(copy(code), 'len(matchstr(v:val, "^\\s*"))'))
    let out = []
    for line in lines
        if line !~# '\S'
            call add(out, line)
        elseif commented
            let ws = matchstr(line, '^\s*')
            let rest = strpart(line, len(ws) + len(left))
            if rest[0] ==# ' '
                let rest = rest[1:]
            endif
            if !empty(right)
                let rest = substitute(rest, '\s*\V' . escape(right, '\') . '\m\s*$', '', '')
            endif
            call add(out, ws . rest)
        else
            call add(out, strpart(line, 0, indent) . left . ' ' . strpart(line, indent)
                        \ . (empty(right) ? '' : ' ' . right))
        endif
    endfor

    " Keep the cursor on the same character: shift it by however much its
    " line grew or shrank before the cursor's position.
    let lnum = line('.')
    let col = col('.')
    if lnum >= a:first && lnum <= a:last
        let old = lines[lnum - a:first]
        let new = out[lnum - a:first]
        let ws = len(matchstr(old, '^\s*'))
        " Only the opening marker sits before the cursor; a closing marker is
        " at the end of the line, so it never moves the cursor.
        if old !=# new && col > (commented ? ws : indent)
            if commented
                let shift = len(left) + (old[ws + len(left)] ==# ' ')
                let col = max([col - shift, ws + 1])
            else
                let col += len(left) + 1
            endif
        endif
    endif
    call setline(a:first, out)
    call cursor(lnum, col)
endfunction

command! -range ToggleComment call s:ToggleComment(<line1>, <line2>)

" Terminals send Ctrl+/ as Ctrl+_ (the same byte), and that is also what
" tmux passes on. Neovim in kitty can see it as a distinct <C-/>, so map both.
for s:key in has('nvim') ? ['<C-_>', '<C-/>'] : ['<C-_>']
    execute 'nnoremap <silent> ' . s:key . ' :ToggleComment<CR>'
    execute 'xnoremap <silent> ' . s:key . ' :ToggleComment<CR>gv'
    execute 'inoremap <silent> ' . s:key . ' <Cmd>ToggleComment<CR>'
endfor
unlet s:key
