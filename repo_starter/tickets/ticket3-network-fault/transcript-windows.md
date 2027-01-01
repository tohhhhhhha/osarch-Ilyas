# Ticket 3 — Windows transcript

Machine: Windows 11, CMD (Command Prompt) as Administrator.
The table keeps the dead ends too, in the order I ran the commands.

| Command | Expected | Got | Concluded |
|---|---|---|---|
| `ipconfig /all` | address, gateway, a sensible DNS | IPv4 192.168.246.145, gateway 192.168.246.2, DNS 10.13.37.53 | address and gateway are normal, but the DNS server 10.13.37.53 is on a foreign network and looks wrong |
| `ping 8.8.8.8` | replies | 4 replies, 0% loss | the internet by IP works, routing and gateway are fine, the fault is higher up in names |
| `ping google.com` | resolves to a real IP and replies | `google.com [10.13.37.5]`, Request timed out | dead end: the name resolves to a fake address 10.13.37.5 |
| `nslookup google.com` | an answer from the DNS server | `DNS request timed out`, Server UnKnown 10.13.37.53 | the DNS server 10.13.37.53 is dead and does not answer |
| `type C:\Windows\System32\drivers\etc\hosts` | only the default commented sample | a live line `10.13.37.5 google.com www.google.com ya.ru` | second fault: a planted hosts line hijacks google.com and ya.ru |
| `netsh interface ip set dnsservers name="Ethernet" source=dhcp` | DNS back to automatic | no error | DNS server reset to DHCP (automatic) |
| `findstr /v "10.13.37.5" hosts > %TEMP%\hosts.new` then `move /y %TEMP%\hosts.new hosts` | remove the fake line | `1 file(s) moved` | removed the planted hosts line |
| `ipconfig /flushdns` | clear the name cache | `Successfully flushed the DNS Resolver Cache` | cache cleared |
| `nslookup google.com` | a real Google IP from a working server | Server 192.168.246.2, Addresses 142.251.20.101 and 102 | DNS resolves correctly now |
| `ping google.com` | resolves to a real IP and replies | `google.com [142.251.20.101]`, 0% loss | name resolution works end to end |

Two faults on this machine:
1. The DNS server was set to 10.13.37.53, a dead address, so no name could resolve.
2. A fake line in the hosts file sent google.com and ya.ru to a dead address.
