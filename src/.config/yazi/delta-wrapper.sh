#!/bin/sh
# Wrapper for whatchanged.yazi: strips --no-gitconfig / --dark / --light so
# delta honors ~/.gitconfig and ~/.config/git/theme.conf ([delta "theme-colors"]).
n=$#
while [ "$n" -gt 0 ]; do
    a=$1
    shift
    n=$((n - 1))
    case "$a" in
        --no-gitconfig|--dark|--light) ;;
        *) set -- "$@" "$a" ;;
    esac
done
exec delta --config "$HOME/.gitconfig" "$@"
