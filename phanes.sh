#!/usr/bin/env bash
# =============================================================================
#  phanes.sh — CTF environment bootstrap for ParrotOS
#  https://github.com/DallasXCV/phanes
# =============================================================================
#  Usage:
#    chmod +x phanes.sh && sudo ./phanes.sh
#
#  Re-run at any time — already-installed tools are skipped.
# =============================================================================

set -euo pipefail

# ── Colours ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

ok()   { echo -e "${GREEN}[+]${RESET} $*"; }
info() { echo -e "${CYAN}[*]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
err()  { echo -e "${RED}[-]${RESET} $*"; }
hdr()  { echo -e "\n${BOLD}${CYAN}══ $* ══${RESET}"; }

# ── Root check ────────────────────────────────────────────────────────────────
if [[ $EUID -ne 0 ]]; then
    err "Run as root: sudo ./phanes.sh"
    exit 1
fi

# Keep track of the real user's home (for pip/gem installs)
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
TOOLS_DIR="/opt/tools"

# ── Config ───────────────────────────────────────────────────────────────────
WORDLIST_DIR="/usr/share/wordlists"
SECLISTS_DIR="$WORDLIST_DIR/seclists"

mkdir -p "$TOOLS_DIR"

# =============================================================================
# HELPERS
# =============================================================================

pkg_installed() { dpkg -s "$1" &>/dev/null; }
cmd_exists()    { command -v "$1" &>/dev/null; }
pip_installed() { pip3 show "$1" &>/dev/null 2>&1; }
gem_installed() { gem list | grep -q "^$1 "; }

apt_install() {
    local pkg="$1"
    if pkg_installed "$pkg"; then
        ok "(apt) $pkg — already installed"
    else
        info "Installing $pkg ..."
        apt-get install -y "$pkg" &>/dev/null && ok "$pkg — installed" || warn "$pkg — FAILED"
    fi
}

pip_install() {
    local pkg="$1"
    if pip_installed "$pkg"; then
        ok "(pip) $pkg — already installed"
    else
        info "pip installing $pkg ..."
        pip3 install "$pkg" --break-system-packages -q && ok "$pkg — installed" || warn "$pkg — FAILED"
    fi
}

gem_install() {
    local pkg="$1"
    if gem_installed "$pkg"; then
        ok "(gem) $pkg — already installed"
    else
        info "gem installing $pkg ..."
        gem install "$pkg" -q && ok "$pkg — installed" || warn "$pkg — FAILED"
    fi
}

github_clone() {
    # github_clone <repo_url> <target_dir> [install_cmd...]
    local repo="$1"; local dest="$2"; shift 2
    if [[ -d "$dest/.git" ]]; then
        ok "(git) $(basename "$dest") — already cloned, pulling..."
        git -C "$dest" pull -q
    else
        info "Cloning $(basename "$dest") ..."
        git clone --depth=1 -q "$repo" "$dest" && ok "$(basename "$dest") — cloned"
    fi
    # Optional post-clone install command
    if [[ $# -gt 0 ]]; then
        pushd "$dest" &>/dev/null
        "$@" &>/dev/null || warn "Post-install command failed for $(basename "$dest")"
        popd &>/dev/null
    fi
}

# =============================================================================
# 1. SYSTEM UPDATE
# =============================================================================
hdr "System Update"
info "Updating apt package lists..."
apt-get update -q
ok "Package lists updated"

# =============================================================================
# 2. ESSENTIAL DEPENDENCIES
# =============================================================================
hdr "Essential Dependencies"
for pkg in curl wget git python3 python3-pip python3-venv ruby ruby-dev \
           build-essential libssl-dev libffi-dev libpcap-dev \
           net-tools iputils-ping dnsutils tree jq unzip p7zip-full \
           smbclient ftp netcat-traditional rlwrap ncat; do
    apt_install "$pkg"
done

# =============================================================================
# 3. RECON & SCANNING
# =============================================================================
hdr "Recon & Scanning"
for pkg in nmap masscan whatweb wafw00f dnsrecon dnsenum enum4linux \
           nbtscan onesixtyone snmp smbmap amass recon-ng; do
    apt_install "$pkg"
done

# rustscan — not in apt, use cargo or binary
if cmd_exists rustscan; then
    ok "rustscan — already installed"
else
    info "Installing rustscan from GitHub release..."
    RUSTSCAN_VER=$(curl -s https://api.github.com/repos/RustScan/RustScan/releases/latest \
        | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/RustScan/RustScan/releases/download/${RUSTSCAN_VER}/rustscan_${RUSTSCAN_VER#v}_amd64.deb" \
        -O /tmp/rustscan.deb
    dpkg -i /tmp/rustscan.deb &>/dev/null && ok "rustscan — installed" || warn "rustscan — FAILED"
fi

# =============================================================================
# 4. WEB EXPLOITATION
# =============================================================================
hdr "Web Exploitation"
for pkg in sqlmap nikto wfuzz dirb; do
    apt_install "$pkg"
done

# ffuf
if cmd_exists ffuf; then
    ok "ffuf — already installed"
else
    info "Installing ffuf..."
    FFUF_VER=$(curl -s https://api.github.com/repos/ffuf/ffuf/releases/latest | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/ffuf/ffuf/releases/download/${FFUF_VER}/ffuf_${FFUF_VER#v}_linux_amd64.tar.gz" \
        -O /tmp/ffuf.tar.gz
    tar xf /tmp/ffuf.tar.gz -C /usr/local/bin ffuf && ok "ffuf — installed" || warn "ffuf — FAILED"
fi

# feroxbuster
if cmd_exists feroxbuster; then
    ok "feroxbuster — already installed"
else
    info "Installing feroxbuster..."
    curl -sL https://raw.githubusercontent.com/epi052/feroxbuster/main/install-nix.sh \
        | bash -s /usr/local/bin &>/dev/null && ok "feroxbuster — installed" || warn "feroxbuster — FAILED"
fi

# gobuster
if cmd_exists gobuster; then
    ok "gobuster — already installed"
else
    apt_install gobuster
fi

# Burp Suite Community — skip if headless, just check
if cmd_exists burpsuite; then
    ok "burpsuite — already present"
else
    warn "Burp Suite not found — install manually from https://portswigger.net/burp/releases"
fi

# =============================================================================
# 5. EXPLOITATION FRAMEWORKS
# =============================================================================
hdr "Exploitation Frameworks"

# Metasploit
if cmd_exists msfconsole; then
    ok "Metasploit — already installed"
else
    info "Installing Metasploit..."
    curl -s https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb \
        > /tmp/msfinstall
    chmod +x /tmp/msfinstall && /tmp/msfinstall &>/dev/null && ok "Metasploit — installed" || warn "Metasploit — FAILED"
fi

# ExploitDB / searchsploit
if cmd_exists searchsploit; then
    ok "searchsploit — already installed"
else
    apt_install exploitdb
fi

# Update exploitdb
info "Updating searchsploit database..."
searchsploit -u &>/dev/null && ok "searchsploit db updated" || warn "searchsploit update skipped"

# pwncat-cs
pip_install pwncat-cs

# =============================================================================
# 6. ACTIVE DIRECTORY
# =============================================================================
hdr "Active Directory"
for pkg in ldap-utils krb5-user; do
    apt_install "$pkg"
done

# Impacket
pip_install impacket

# Certipy-AD
pip_install certipy-ad

# bloodhound-python ingestor
pip_install bloodhound

# NetExec (successor to CrackMapExec)
if cmd_exists netexec || cmd_exists nxc; then
    ok "netexec — already installed"
else
    pip_install netexec
fi

# Evil-WinRM
if cmd_exists evil-winrm; then
    ok "evil-winrm — already installed"
else
    gem_install evil-winrm
fi

# BloodHound + Neo4j (GUI) — optional, large install
read -r -p "  Install BloodHound GUI + Neo4j? [y/N] " bh_choice
if [[ "${bh_choice,,}" == "y" ]]; then
    info "Installing Neo4j..."
    wget -q -O - https://debian.neo4j.com/neotechnology.gpg.key | apt-key add - &>/dev/null
    echo "deb https://debian.neo4j.com stable latest" > /etc/apt/sources.list.d/neo4j.list
    apt-get update -q
    apt_install neo4j
    info "Installing BloodHound..."
    apt_install bloodhound
    ok "BloodHound + Neo4j installed. Run: sudo neo4j start && bloodhound"
fi

# =============================================================================
# 7. PASSWORD ATTACKS
# =============================================================================
hdr "Password Attacks"
for pkg in hashcat john hydra medusa; do
    apt_install "$pkg"
done

# hcxtools for WPA
apt_install hcxtools 2>/dev/null || true

# =============================================================================
# 8. PRIVILEGE ESCALATION TOOLS
# =============================================================================
hdr "Privilege Escalation"

# linPEAS / winPEAS — clone PEASS-ng
github_clone https://github.com/carlospolop/PEASS-ng "$TOOLS_DIR/PEASS-ng"
ok "linPEAS/winPEAS at $TOOLS_DIR/PEASS-ng"

# linux-smart-enumeration
if [[ ! -f /usr/local/bin/lse.sh ]]; then
    wget -q https://raw.githubusercontent.com/diego-treitos/linux-smart-enumeration/master/lse.sh \
        -O /usr/local/bin/lse.sh
    chmod +x /usr/local/bin/lse.sh
    ok "lse.sh installed to /usr/local/bin"
else
    ok "lse.sh — already installed"
fi

# pspy (process monitor, no root)
if [[ ! -f /usr/local/bin/pspy64 ]]; then
    PSPY_VER=$(curl -s https://api.github.com/repos/DominicBreuker/pspy/releases/latest | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/DominicBreuker/pspy/releases/download/${PSPY_VER}/pspy64" \
        -O /usr/local/bin/pspy64
    chmod +x /usr/local/bin/pspy64
    ok "pspy64 installed"
else
    ok "pspy64 — already installed"
fi

# GTFOBins quick reference
github_clone https://github.com/GTFOBins/GTFOBins.github.io "$TOOLS_DIR/GTFOBins"

# =============================================================================
# 9. FILE TRANSFERS & TUNNELING
# =============================================================================
hdr "File Transfers & Tunneling"
for pkg in openssh-client sshpass socat; do
    apt_install "$pkg"
done

pip_install updog

# Chisel
if cmd_exists chisel; then
    ok "chisel — already installed"
else
    CHISEL_VER=$(curl -s https://api.github.com/repos/jpillora/chisel/releases/latest | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/jpillora/chisel/releases/download/${CHISEL_VER}/chisel_${CHISEL_VER#v}_linux_amd64.gz" \
        -O /tmp/chisel.gz
    gunzip /tmp/chisel.gz
    mv /tmp/chisel /usr/local/bin/chisel
    chmod +x /usr/local/bin/chisel
    ok "chisel installed"
fi

# ligolo-ng
if [[ ! -f /usr/local/bin/ligolo-proxy ]]; then
    LIGOLO_VER=$(curl -s https://api.github.com/repos/nicocha30/ligolo-ng/releases/latest | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/nicocha30/ligolo-ng/releases/download/${LIGOLO_VER}/ligolo-ng_proxy_${LIGOLO_VER#v}_Linux_64bit.tar.gz" \
        -O /tmp/ligolo.tar.gz
    tar xf /tmp/ligolo.tar.gz -C /usr/local/bin proxy agent 2>/dev/null || \
    tar xf /tmp/ligolo.tar.gz -C /usr/local/bin
    chmod +x /usr/local/bin/ligolo-proxy /usr/local/bin/ligolo-agent 2>/dev/null
    ok "ligolo-ng installed"
else
    ok "ligolo-ng — already installed"
fi

# =============================================================================
# 10. REVERSE ENGINEERING & FORENSICS
# =============================================================================
hdr "Reverse Engineering & Forensics"
for pkg in binwalk foremost steghide stegseek exiftool file strings \
           ltrace strace gdb radare2 checksec; do
    apt_install "$pkg" 2>/dev/null || true
done

# pwndbg (GDB plugin)
if [[ ! -d "$TOOLS_DIR/pwndbg" ]]; then
    github_clone https://github.com/pwndbg/pwndbg "$TOOLS_DIR/pwndbg" ./setup.sh
    ok "pwndbg installed"
else
    ok "pwndbg — already present"
fi

# Ghidra — optional, big download
read -r -p "  Install Ghidra? [y/N] " ghidra_choice
if [[ "${ghidra_choice,,}" == "y" ]]; then
    if [[ -d /opt/ghidra ]]; then
        ok "Ghidra — already installed"
    else
        info "Downloading Ghidra (may take a while)..."
        GHIDRA_VER=$(curl -s https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest \
            | grep tag_name | cut -d'"' -f4)
        GHIDRA_ZIP="ghidra_${GHIDRA_VER#Ghidra_}_PUBLIC.zip"
        wget -q "https://github.com/NationalSecurityAgency/ghidra/releases/download/${GHIDRA_VER}/${GHIDRA_ZIP}" \
            -O /tmp/ghidra.zip
        unzip -q /tmp/ghidra.zip -d /opt/
        mv /opt/ghidra_*/ /opt/ghidra 2>/dev/null || true
        ln -sf /opt/ghidra/ghidraRun /usr/local/bin/ghidra
        ok "Ghidra installed → run: ghidra"
    fi
fi

# =============================================================================
# 11. CRYPTO & ENCODING
# =============================================================================
hdr "Crypto & Encoding"
pip_install pycryptodome
pip_install pwntools

# CyberChef (local, optional)
if [[ ! -f "$TOOLS_DIR/CyberChef.html" ]]; then
    info "Downloading CyberChef offline..."
    CHEF_VER=$(curl -s https://api.github.com/repos/gchq/CyberChef/releases/latest | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/gchq/CyberChef/releases/download/${CHEF_VER}/CyberChef_${CHEF_VER}.zip" \
        -O /tmp/cyberchef.zip
    unzip -q /tmp/cyberchef.zip -d "$TOOLS_DIR/"
    mv "$TOOLS_DIR/CyberChef_${CHEF_VER}.html" "$TOOLS_DIR/CyberChef.html" 2>/dev/null || true
    ok "CyberChef offline: $TOOLS_DIR/CyberChef.html"
else
    ok "CyberChef — already downloaded"
fi

# =============================================================================
# 12. WORDLISTS
# =============================================================================
hdr "Wordlists"
mkdir -p "$WORDLIST_DIR"

# rockyou.txt
if [[ -f "$WORDLIST_DIR/rockyou.txt" ]]; then
    ok "rockyou.txt — already present"
elif [[ -f "$WORDLIST_DIR/rockyou.txt.gz" ]]; then
    info "Decompressing rockyou.txt..."
    gunzip "$WORDLIST_DIR/rockyou.txt.gz" && ok "rockyou.txt decompressed"
else
    apt_install wordlists
    [[ -f "$WORDLIST_DIR/rockyou.txt.gz" ]] && \
        gunzip "$WORDLIST_DIR/rockyou.txt.gz" && ok "rockyou.txt ready"
fi

# SecLists
if [[ -d "$SECLISTS_DIR/.git" ]]; then
    ok "SecLists — already cloned, pulling..."
    git -C "$SECLISTS_DIR" pull -q
elif pkg_installed seclists; then
    ok "SecLists — installed via apt"
else
    read -r -p "  Install SecLists? (~1 GB) [Y/n] " sl_choice
    if [[ "${sl_choice,,}" != "n" ]]; then
        info "Cloning SecLists (this takes a while)..."
        git clone --depth=1 -q https://github.com/danielmiessler/SecLists "$SECLISTS_DIR" && \
            ok "SecLists cloned to $SECLISTS_DIR" || \
            warn "SecLists clone failed"
    fi
fi

# kaonashi wordlist (NTHASH-cracking friendly, optional)
# dirbuster lists come with kali/parrot already

ok "Wordlists directory: $WORDLIST_DIR"
ls "$WORDLIST_DIR" 2>/dev/null

# =============================================================================
# 13. SHELL & ENVIRONMENT
# =============================================================================
hdr "Shell & Environment Quality of Life"
for pkg in vim neovim fzf bat fd-find ripgrep; do
    apt_install "$pkg" 2>/dev/null || true
done

# zellij — terminal multiplexer
if cmd_exists zellij; then
    ok "zellij — already installed"
else
    info "Installing zellij..."
    ZELLIJ_VER=$(curl -s https://api.github.com/repos/zellij-org/zellij/releases/latest | grep tag_name | cut -d'"' -f4)
    wget -q "https://github.com/zellij-org/zellij/releases/download/${ZELLIJ_VER}/zellij-x86_64-unknown-linux-musl.tar.gz" \
        -O /tmp/zellij.tar.gz
    tar xf /tmp/zellij.tar.gz -C /usr/local/bin zellij && ok "zellij — installed" || warn "zellij — FAILED"
fi

# oh-my-zsh (for the real user, if zsh is default)
if cmd_exists zsh && [[ ! -d "$REAL_HOME/.oh-my-zsh" ]]; then
    info "Installing oh-my-zsh for $REAL_USER..."
    sudo -u "$REAL_USER" sh -c \
        "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
        "" --unattended &>/dev/null && ok "oh-my-zsh installed"
else
    ok "oh-my-zsh — already present or zsh not default"
fi

# aliases helpers
ALIAS_FILE="/etc/profile.d/ctf-aliases.sh"
if [[ ! -f "$ALIAS_FILE" ]]; then
    cat > "$ALIAS_FILE" << 'ALIASES'
# CTF quality-of-life aliases
alias ll='ls -lah --color=auto'
alias nse='ls /usr/share/nmap/scripts/ | grep'
alias www='python3 -m http.server 8080'
alias ipp='ip -br addr show | grep -v lo'
alias tun='ip -br addr show tun0 2>/dev/null || echo "No tun0 — not connected to VPN"'
alias msfdb-init='msfdb init && msfconsole'
alias peass='cp /opt/tools/PEASS-ng/linPEAS/linpeas.sh . && python3 -m http.server 8080'
alias seclists='ls /usr/share/wordlists/seclists/'
ALIASES
    ok "CTF aliases written to $ALIAS_FILE (source /etc/profile.d/ctf-aliases.sh)"
fi

# =============================================================================
# 14. SUMMARY
# =============================================================================
hdr "Summary"
echo ""
echo -e "${BOLD}Directories:${RESET}"
echo "  Tools:     $TOOLS_DIR"
echo "  Wordlists: $WORDLIST_DIR"
echo ""
echo -e "${BOLD}Key commands:${RESET}"
echo "  source /etc/profile.d/ctf-aliases.sh   # load aliases now"
echo "  tun                                      # check VPN IP"
echo "  www                                      # quick HTTP server on :8080"
echo "  peass                                    # serve linpeas.sh from cwd"
echo "  searchsploit <term>                      # local exploitdb search"
echo "  nxc smb <target>                         # netexec"
echo "  updog                                    # file server (upload capable)"
echo ""
echo -e "${GREEN}${BOLD}CTF environment ready!${RESET}"
echo ""
