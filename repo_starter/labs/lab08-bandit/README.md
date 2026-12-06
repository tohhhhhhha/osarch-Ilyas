# Lab 8 — Bandit 0–12

Played from the macOS host over SSH. Passwords are kept in `~/bandit-pass.txt`, outside the repository.

| Level | Command | Reasoning |
|-------|---------|-----------|
| 0 | `ssh bandit0@bandit.labs.overthewire.org -p 2220`, then `ls`, `cat readme` | The server listens on port 2220, not the default 22, so the port has to be given with `-p`; inside, `ls` showed one file and `cat` prints a file's contents. |
| 1 | `cat ./-` | `cat` reads a lone `-` as standard input and just waits for the keyboard, so I gave a path, `./-`, which can only mean a file. |
| 2 | `cat ./"--spaces in this filename--"` | Unquoted, the shell splits the name into several words at the spaces, and a name starting with `--` looks like an option; the quotes keep it one word and `./` makes it a path. |
| 3 | `ls -la inhere`, then `cat inhere/...Hiding-From-You` | A name that begins with a dot is hidden from plain `ls`; `-a` lists every entry. |
| 4 | `file inhere/*` | The ten names `-file00`…`-file09` say nothing about the contents; `file` reads the bytes, and only one file was "ASCII text". |
| 5 | `find inhere -type f -size 1033c ! -executable` | The goal gave the file's properties, not its name, and `find` tests exactly those in every subdirectory: regular file, exactly 1033 bytes (`c` = bytes), not executable. Only one hidden file, `maybehere07/.file2`, matched. |
| 6 | `find / -user bandit7 -group bandit6 -size 33c 2>/dev/null` | Searching the whole tree by owner, group and size finds one file; `2>/dev/null` discards the hundreds of "Permission denied" errors, so only the match is printed. |
| 7 | `grep millionth data.txt` | The file has thousands of "word password" lines; `grep` prints only the line with that word, and the password is its second field. |
| 8 | `sort data.txt \| uniq -u` | `uniq` only compares neighbouring lines, so `sort` first puts duplicates next to each other; `uniq -u` then prints the one line that occurs once. |
| 9 | `strings data.txt \| grep '==='` | The file is mostly binary; `strings` keeps only the printable runs of characters, and `grep` keeps those that follow several `=` signs, as the goal said. |
| 10 | `base64 -d data.txt` | The text used only A–Z, a–z, 0–9, `+`, `/` and ended in `=`, which is base64; `-d` decodes it back. |
| 11 | `tr 'A-Za-z' 'N-ZA-Mn-za-m' < data.txt` | Every letter was rotated 13 places (ROT13); `tr` maps each letter 13 places on, and since the alphabet has 26 letters the same mapping decodes it. |
| 12 | `cd "$(mktemp -d)"`, `cp ~/data.txt .`, `xxd -r data.txt > data`, then `file data` and unpack, repeated | `xxd -r` turned the hex dump back into bytes. Then I repeated one loop: `file data` reads the format from the first bytes, not from the name; I renamed the file to the matching extension and unpacked it (`gunzip`, `bunzip2`, or `tar xf` + rename) until `file` said ASCII text. 8 layers: gzip → bzip2 → gzip → tar → tar → bzip2 → tar → gzip. |

## The script

The command I typed thirteen times was `ssh banditN@bandit.labs.overthewire.org -p 2220` with only N changing.
`scripts/bandit.sh` takes N as its only argument:

- no argument (or more than one) → usage message on stderr, exit code 1;
- `abc`, `5x` → error message on stderr, exit code 1. The test `^[0-9]+$` is anchored at both ends, so `5x` does not pass just because it starts with a digit;
- every variable is in double quotes; no password in the file — `ssh` asks for it at the prompt.

## Evidence

- `evidence/script-run-no-argument.txt` — the refusal and `exit code: 1`
- `evidence/script-run-level-5.txt` — a recorded session: `whoami`, `pwd`, `ls -la`, `exit` as bandit5
- `evidence/shellcheck-clean.txt` — ShellCheck result: no issues

## Notes

- macOS `script` has no `-c`; the session was recorded with `script -q evidence/script-run-level-5.txt ./scripts/bandit.sh 5`.
- ShellCheck is not installed on the Mac, so the script was checked on shellcheck.net, as the brief allows.
- `setlocale: LC_CTYPE … (UTF-8)` warnings on every login are harmless: macOS sends a locale name the server does not have.
