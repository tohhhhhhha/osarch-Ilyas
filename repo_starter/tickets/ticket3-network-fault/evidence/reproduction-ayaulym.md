# Review of Ticket 3 README — reviewer: Ayaulym Amangeldi

**Scope:** I followed section 3 of Tohzhan Ilyas's README and transcript on my own virtual machine to check that the fix works on a machine that is not hers. **Overall: both fixes worked.**

- **Reviewer:** Ayaulym Amangeldi, CYB26-1
- **Author reviewed:** Tohzhan Ilyas
- **Date:** 02.01.2027
- **My machine:** Ubuntu 26.04 Server (`lab01`), VMware NAT, network 192.168.245.0/24, gateway 192.168.245.2 — a different machine and network from the author's (192.168.246.0/24). I took a snapshot first, introduced the fault with the author's script, then diagnosed it using her README and `transcript-linux.md`. The whole session is recorded in `session.log`.

## What I did

1. **Fault introduced** — ran the author's base64 script. It printed `done`.
2. **Checked it was broken** — `ip route` had no `default` line; `ping 8.8.8.8` and `ping google.com` both said `Network is unreachable`.
3. **Found the first fault** — `systemctl list-units … | grep tune` showed `net-tune.service` ("Network tuning"); `systemctl cat` and `cat /usr/local/sbin/net-tune.sh` revealed a loop running `ip route del default` every 20 seconds, with `Restart=always` and start at boot.
4. **Found the second fault** — `getent hosts google.com` returned `10.13.37.5`, and `/etc/hosts` had a planted line mapping google.com and www.google.com to that dead address.
5. **Fixed, in the README's order** — `sudo systemctl disable --now net-tune.service`, then `sudo ip route add default via 192.168.245.2`, then `sudo sed -i '/10.13.37.5/d' /etc/hosts`.
6. **Verified** — `ping 8.8.8.8` 3/3, `getent hosts google.com` gave a real Google address (142.251.20.139), `ping google.com` 3/3.
7. **Rebooted and checked again** — `net-tune.service` is `disabled`, the default route came back from DHCP on its own, and `ping google.com` still worked 3/3.

**Result:** the fault and both fixes reproduce exactly as written. I did not get stuck on anything in the README.

## What I liked

- **The two-part fault is well designed.** A persistent service that re-breaks the route, plus a planted hosts entry, is harder and more realistic than a single static setting.
- **The README is honest about the order of reasoning** — it admits the route was patched before the service was found, and draws the right lesson: a fix that does not survive a reboot is not a real fix.
- **The diagnosis uses the right tools** — `systemctl cat` to read the service and `getent hosts` to catch the planted name (which `nslookup` would have missed, since it skips `/etc/hosts`).
- **Disabling the service before re-adding the route** is the correct sequence, and the README gets it right.

## Suggestion

The README text itself does not show the exact command lines (they are in `transcript-linux.md`). One line in the README pointing the reader there, plus a note that the reader's gateway will differ (mine was `192.168.245.2`, not `192.168.246.2`), would make it easier to follow on a different machine.

## Small improvements

1. **Disabling the service leaves its files behind.** `systemctl disable --now` stops it and works, but `/etc/systemd/system/net-tune.service` and `/usr/local/sbin/net-tune.sh` are still on disk. A line on removing them (or at least noting they remain) would be cleaner.
2. **Say why `getent` and not `ping` or `nslookup`** for the hosts fault — `getent` and `ping` read `/etc/hosts`, but `nslookup` does not, so a reader using `nslookup` alone could miss the planted entry.
3. **Note that the route returns from DHCP after reboot** once the service is off, so no manual `ip route add` is needed after a reboot — which is what proves the fix is permanent.

## Evidence

All output was saved while I worked (`| tee` per command), and the whole session is recorded.

- [session.log](session.log) - the full recorded session: fault, diagnosis, fix and the checks after the reboot
- [ilyas-01-route.txt](ilyas-01-route.txt) - no default route after the fault
- [ilyas-02-ping-ip.txt](ilyas-02-ping-ip.txt) - `Network is unreachable` by IP
- [ilyas-04-service.txt](ilyas-04-service.txt) - the net-tune service and its route-deleting script
- [ilyas-05-hosts.txt](ilyas-05-hosts.txt) - the planted /etc/hosts line (google.com → 10.13.37.5)
- [ilyas-06-fixed-route.txt](ilyas-06-fixed-route.txt) - default route restored
- [ilyas-08-fixed-name.txt](ilyas-08-fixed-name.txt) - google.com resolves to a real address again
- [ilyas-09-after-reboot.txt](ilyas-09-after-reboot.txt) - after the reboot: service disabled, route from DHCP, google.com works
