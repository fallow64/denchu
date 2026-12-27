set nocompatible termguicolors number cursorline mouse=a ignorecase smartcase incsearch hlsearch expandtab shiftwidth=4 tabstop=4 laststatus=2 undofile undodir=~/.vim/undo clipboard=unnamedplus
syntax on
filetype plugin indent on
colorscheme denchu
set statusline=\ %f\ %m%=%l:%c\ \ %p%%\ 
silent! call mkdir(expand("~/.vim/undo"),"p")
