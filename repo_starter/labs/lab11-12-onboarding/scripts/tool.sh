#!/usr/bin/env bash
set -euo pipefail
trap 'echo "tool.sh: error on line $LINENO" >&2' ERR

# ---------- help ----------
usage() {
    cat <<'USAGE'
Usage: tool.sh [entry] [user]
  disk            show disk usage
  users           show who is logged on
  check USER      show one account and its groups
  newuser USER    onboard a new employee (run with sudo)
  -h              show this help
With no entry the tool shows a menu.
USAGE
}

# one line a person can act on, exit code 2
fail() {
    echo "tool.sh: $1" >&2
    exit 2
}

# user name must be given and must look right
need_user() {
    local user="${1:-}"
    if [[ -z "$user" ]]; then
        fail "give a user name, for example: tool.sh check dabenova"
    fi
    if [[ ! "$user" =~ ^[a-z][a-z0-9]{2,15}$ ]]; then
        fail "user name must be 3-16 lowercase letters or digits, got '$user'"
    fi
}

# ---------- entry 1 ----------
do_disk() {
    df -h
}

# ---------- entry 2 ----------
do_users() {
    who
}

# ---------- entry 3 ----------
do_check() {
    local user="$1"
    if ! id "$user" &>/dev/null; then
        echo "tool.sh: account '$user' does not exist"
        exit 1
    fi
    id "$user"
    getent passwd "$user"
    if [[ -d "/home/$user" ]]; then
        ls -ld "/home/$user"
    fi
    if [[ $EUID -eq 0 ]]; then
        chage -l "$user"
    fi
}

# ---------- entry 4 ----------
do_newuser() {
    local user="$1"
    if [[ $EUID -ne 0 ]]; then
        echo "tool.sh: newuser needs root, run: sudo ./tool.sh newuser $user" >&2
        exit 4
    fi
    if id "$user" &>/dev/null; then
        echo "tool.sh: account '$user' already exists - nothing changed" >&2
        exit 3
    fi
    getent group staff >/dev/null || groupadd staff
    useradd -m -s /bin/bash -G staff "$user"
    chmod 750 "/home/$user"
    echo "Set the first password for $user:"
    passwd "$user"
    chage -d 0 "$user"
    echo "tool.sh: account '$user' created, password must be changed at first login"
}

# ---------- menu ----------
menu() {
    echo "1) disk   2) users   3) check   4) newuser   q) quit"
    read -r -p "Choose: " choice
    case "$choice" in
        1|disk)    do_disk ;;
        2|users)   do_users ;;
        3|check)   read -r -p "User name: " u; need_user "$u"; do_check "$u" ;;
        4|newuser) read -r -p "User name: " u; need_user "$u"; do_newuser "$u" ;;
        q)         exit 0 ;;
        *)         fail "'$choice' is not an entry. Use disk, users, check or newuser." ;;
    esac
}

# ---------- main ----------
entry="${1:-}"
case "$entry" in
    "")        menu ;;
    -h|--help) usage ;;
    disk)      do_disk ;;
    users)     do_users ;;
    check)     need_user "${2:-}"; do_check "$2" ;;
    newuser)   need_user "${2:-}"; do_newuser "$2" ;;
    *)         usage >&2; fail "'$entry' is not an entry. Use disk, users, check or newuser." ;;
esac
