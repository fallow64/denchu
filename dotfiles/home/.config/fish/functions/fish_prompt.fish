# ~/dev/project  main >
function fish_prompt
    set -l failed $status

    set_color --bold d8ddd4
    echo -n (prompt_pwd --full-length-dirs 3)

    set -l branch (git branch --show-current 2>/dev/null)
    if test -n "$branch"
        set_color normal
        set_color 8b8c96
        echo -n "  $branch"
    end

    # the arrow turns red when the last command failed
    test $failed -eq 0; and set_color --bold 86b8ab; or set_color --bold e26870
    echo -n ' > '
    set_color normal
end
