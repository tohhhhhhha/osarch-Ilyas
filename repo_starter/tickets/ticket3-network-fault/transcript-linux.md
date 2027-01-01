# Ticket 3 — Linux (Debian) transcript

Machine: Debian forky/sid, bash, over ssh from the Mac.
The table keeps the dead ends too, in the order I ran the commands.

| Command | Expected | Got | Concluded |
|---|---|---|---|
| `ip route` | a line `default via 192.168.246.2` | only `192.168.246.0/24`, no `default` line | no road out of the local network |
| `ping -c 3 8.8.8.8` | replies | `Network is unreachable` | the machine cannot leave its local network |
| `ping -c 3 192.168.246.2` | replies from the gateway | 3 received, 0% loss | card, address and gateway are fine, only the route is gone |
| `sudo ip route add default via 192.168.246.2` | the route is added | no error | added the missing default route by hand |
| `ping -c 3 8.8.8.8` | replies | replies, 0% loss, about 85 ms | the internet works once the route is there |
| `sleep 30; ip route` | the `default` line is still there | only `192.168.246.0/24`, `default` gone again | dead end: something keeps deleting the route, a manual fix will not last |
| `systemctl --type=service --state=running` | only normal services | the list has `net-tune.service` (Network tuning) | a service with a strange name is running |
| `systemctl cat net-tune.service` | what it runs | runs `/usr/local/sbin/net-tune.sh`, `Restart=always`, starts at boot | it runs a script, restarts always and starts every boot |
| `cat /usr/local/sbin/net-tune.sh` | the script | `while true; do ip route del default; sleep 20; done` | root cause: it deletes the default route every 20 seconds |
| `sudo systemctl disable --now net-tune.service` | stop it and turn off autostart | `Removed .../net-tune.service` | the bad service is stopped and off at boot |
| `sudo ip route add default via 192.168.246.2` | put the route back | no error | default route restored |
| `sleep 30; ip route` | the `default` line stays | `default via 192.168.246.2` still there | fixed, the route does not disappear now, so it survives a reboot |
| `getent hosts google.com` | a real Google address | `10.13.37.5` | dead end on names: google.com points to a fake address |
| `cat /etc/hosts` | only the normal localhost lines | an extra line `10.13.37.5 google.com www.google.com` | second fault: a planted hosts line hijacks google.com |
| `sudo sed -i '/10.13.37.5/d' /etc/hosts` | remove the fake line | done | removed the planted hosts line |
| `getent hosts google.com` | a real Google address | `142.251.13.113 google.com` | google.com resolves correctly now |

Two faults on this machine:
1. A service (net-tune.service) that deleted the default route every 20 seconds.
2. A fake line in /etc/hosts that sent google.com to a dead address.
