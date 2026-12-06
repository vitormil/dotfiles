function rm
    # Paths that must never be removed. Compared after resolving symlinks,
    # `.`/`..` segments, duplicate and trailing slashes.
    set -l protected / $HOME (path dirname -- $HOME) \
        /Users /home /root \
        /System /Library /Applications /Volumes \
        /bin /sbin /usr /etc /var /tmp /private /opt /dev
    set -l protected_resolved (path resolve -- $protected)

    # Ask for confirmation above this many paths (e.g. an expanded glob)
    set -l confirm_threshold 10
    if string match -qr -- '^[0-9]+$' "$SAFE_RM_THRESHOLD"
        set confirm_threshold $SAFE_RM_THRESHOLD
    end

    set -l paths
    set -l end_of_opts 0
    for arg in $argv
        if test $end_of_opts -eq 0
            if test "$arg" = --
                set end_of_opts 1
                continue
            end
            # Skip flags like -r / -rf
            if string match -q -- '-?*' $arg
                continue
            end
        end

        if test -z "$arg"; or test "$arg" = block-rm-test
            echo "🚫 Refusing to remove critical path: '$arg'" >&2
            return 1
        end

        # Check both the path as given (what trash receives) and with a
        # literal (quoted) leading ~ expanded, in case that was the intent
        set -l expanded (string replace -r -- '^~(?=/|$)' $HOME $arg)
        for candidate in $arg $expanded
            set -l resolved (path resolve -- $candidate)
            if contains -- $resolved $protected_resolved
                echo "🚫 Refusing to remove critical path: $arg (-> $resolved)" >&2
                return 1
            end
        end

        set -a paths $arg
    end

    set -l count (count $paths)
    if test $count -gt $confirm_threshold
        if not isatty stdin
            echo "🚫 Refusing to remove $count paths without a terminal to confirm" >&2
            return 1
        end
        echo "⚠️  About to move $count paths to the trash:" >&2
        printf '   %s\n' $paths[1..5] >&2
        echo "   ... and "(math $count - 5)" more" >&2
        read -l -P "Continue? [y/N] " answer
        if not string match -qi -- y $answer
            echo "Aborted." >&2
            return 1
        end
    end

    # Pass only paths: rm flags (-r, -f, ...) are not valid trash flags, and
    # some trash flags (-e, -s) would empty the trash instead
    if test (uname) = Darwin
        command trash -- $paths
    else
        command trash put -- $paths
    end
end
