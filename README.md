# phanes

Automated CTF environment bootstrap for a **fresh ParrotOS** install.

Run once after a fresh install — idempotent, safe to re-run anytime. Already-installed tools are detected and skipped.

## Quick start

```bash
git clone https://github.com/DallasXCV/phanes
cd phanes
chmod +x phanes.sh
sudo ./phanes.sh
```

After it finishes:

```bash
source /etc/profile.d/ctf-aliases.sh
```

## What gets installed

| Category | Tools |
|---|---|
| **Recon** | nmap, rustscan, masscan, amass, whatweb, wafw00f, dnsrecon, dnsenum, enum4linux |
| **Web** | ffuf, feroxbuster, gobuster, dirb, sqlmap, nikto, wfuzz |
| **Exploitation** | metasploit, searchsploit/exploitdb, pwncat-cs |
| **Active Directory** | impacket, certipy-ad, bloodhound-python, netexec, evil-winrm |
| **Password attacks** | hashcat, john, hydra, medusa |
| **PrivEsc** | linPEAS/winPEAS, lse.sh, pspy64, GTFOBins (local) |
| **Tunneling** | chisel, ligolo-ng, socat |
| **RE / Forensics** | gdb + pwndbg, radare2, binwalk, foremost, steghide, exiftool |
| **Crypto** | pwntools, pycryptodome, CyberChef (offline) |
| **Wordlists** | rockyou.txt (unzipped), SecLists (~1 GB, prompted) |
| **QoL** | zellij, neovim, fzf, bat, ripgrep, oh-my-zsh, CTF aliases |

Optional (prompted during install):
- BloodHound GUI + Neo4j
- Ghidra

## Useful aliases (loaded after sourcing)

| Alias | Does |
|---|---|
| `tun` | Shows tun0 IP (VPN check) |
| `www` | Python HTTP server on :8080 |
| `peass` | Copies linpeas.sh to CWD + starts HTTP server |
| `nse <term>` | Searches nmap scripts |
| `seclists` | Lists SecLists categories |
| `ipp` | Clean IP address overview |

## Directory layout

```
/opt/tools/
├── PEASS-ng/           # linPEAS, winPEAS
├── GTFOBins/           # local reference
├── pwndbg/             # GDB plugin
└── CyberChef.html      # offline CyberChef

/usr/share/wordlists/
├── rockyou.txt
└── seclists/           # SecLists
```

## Adding your own tools

Edit the script under any section. Each tool follows the same pattern:

```bash
if cmd_exists mytool; then
    ok "mytool — already installed"
else
    # install steps
fi
```

## Re-running / updating

```bash
sudo ./phanes.sh      # skips installed, updates cloned repos
```
