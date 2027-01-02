# Ticket 3 — Network fault diagnosis

Note on how I did this ticket: the two broken virtual machines were not given out, so I could not find them. I asked an AI to secretly break the network on my own Debian and Windows VMs instead. It made the changes in a coded form, so I did not know what was broken before I started. Then I found and fixed both machines myself from the command line. The AI explained what each command showed and helped me write this report. I took a snapshot of each VM first so I could undo everything.

## 1. What was asked

From: Madina S. (Accounts)
Subject: internet not working on the new machines

"The intern cannot open the shared folder and says the internet is broken. I checked on my machine and everything is fine. Both new computers have the problem. It was working on Friday. Please fix today, we have reporting."

## 2. What was actually needed

"The internet is broken" is a feeling, not a diagnosis. The request did not say which part was broken, and it was not even the same problem on the two machines. On the Windows one the internet by IP was fine and only names did not work. On the Linux one there was no road to the outside at all. So "fix the internet" was the wrong way to ask. The real job was to go layer by layer on each machine and find the first layer that fails.

What I would have asked Madina: can the intern reach anything by its IP number, or is it only website names that fail, and did anyone install or change something on Friday. She could not tell me, so I assumed nothing and checked every layer myself, from the network card up to names.

> This section carries 6 of the 20 marks and is the one most often left empty.

## 3. What I did

I worked from the bottom up on each machine and wrote every command in a table, the dead ends too. The full tables are in transcript-linux.md and transcript-windows.md.

Debian (bash). The machine had an address and could reach its gateway, but ip route had no default line, so it could not leave the local network. I added the route by hand and the internet came back, but 30 seconds later it was gone again. That was the real clue. A service called net-tune.service was running a small script that deleted the default route every 20 seconds. I turned the service off and put the route back, and this time it stayed. There was also a fake line in /etc/hosts that sent google.com to a dead address, and I removed it.

Windows (CMD). The machine could ping 8.8.8.8, so routing was fine, but ping google.com went to a fake address and nslookup timed out. The DNS server was set to 10.13.37.53, which is dead. I set the DNS back to automatic. The hosts file also had a fake line for google.com and ya.ru, and I removed it. After flushing the cache, names worked again.

Which shell made the search easier. For me bash was easier. On Linux I could read the one service with systemctl cat and then cat the script and see the exact line that broke it, all in plain text, in two steps. On Windows the same search needed more separate tools, ipconfig then nslookup then netsh, and the wrong DNS setting was harder to spot. So bash let me follow the clue down to the root cause in fewer steps.

Another person reproduced this. Ayaulym Amangeldi ran the same fault on her own machine, a different computer on a different network (her gateway was 192.168.245.2, not mine), and found and fixed both faults by following this report and transcript-linux.md. She rebooted and checked again: the service stayed disabled and the default route came back from DHCP on its own, so the fix is permanent on her machine too. Her review and her full recorded session are in evidence/.

## 4. Evidence

- [transcript-linux.md](transcript-linux.md) the four column table for Debian, with dead ends
- [transcript-windows.md](transcript-windows.md) the four column table for Windows, with dead ends
- [explanation.md](explanation.md) three sentences for Madina
- [evidence/linux-session.txt](evidence/linux-session.txt) the real bash output
- [evidence/windows-session.txt](evidence/windows-session.txt) the real CMD output
- [evidence/reproduction-ayaulym.md](evidence/reproduction-ayaulym.md) a classmate reproduced the fault and both fixes on a different machine and network, following this report
- [evidence/session.log](evidence/session.log) her full recorded session: fault, diagnosis, fix and the checks after a reboot

## 5. What I would do differently

I added the default route by hand before I checked why it was missing, so I fixed the symptom first and only then found the service that was the real cause. Next time I would look for what changed, a new service or a new line in a file, before patching the symptom, because a fix that does not survive a reboot is not really a fix. I would also write down the starting state and take the snapshot before touching anything.

## AI use

I used an AI (Claude). It set up the faults in a coded form so I could not see them first, explained what each command meant, and helped me write this report. I ran every command myself and checked every result.
