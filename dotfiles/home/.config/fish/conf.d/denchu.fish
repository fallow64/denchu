set -g fish_greeting
set -g fish_color_command d6ddd2 --bold
set -g fish_color_param b9c4b6
set -g fish_color_quote d6ac30
set -g fish_color_error e26870
set -g fish_color_comment 6a6272
set -g fish_color_autosuggestion 6a6272
set -g fish_color_operator 76aaa4
set -g fish_color_redirection a078a6
set -g fish_color_valid_path --underline
alias ll 'ls -lh --color=auto'
# CachyOS's own fish settings already start fastfetch
if status is-interactive; and not set -q DENCHU_SEEN; and not test -e /usr/share/cachyos-fish-config/cachyos-config.fish
    set -gx DENCHU_SEEN 1
    type -q fastfetch; and fastfetch
end
