FROM kalilinux/kali-rolling

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=America/Sao_Paulo

# ============================================================
# ATUALIZAÇÃO DO KALI
# ============================================================

RUN apt-get update && \
    apt-get full-upgrade -y

# ============================================================
# LOCALE PT-BR + XFCE + TIGERVNC + FERRAMENTAS
# ============================================================

RUN apt-get install -y \
    locales \
    dbus \
    dbus-x11 \
    sudo \
    kali-desktop-xfce \
    xfce4 \
    xfce4-goodies \
    tigervnc-standalone-server \
    tigervnc-tools \
    nmap \
    chromium \
    curl \
    wget \
    git \
    nano \
    vim \
    unzip \
    zip \
    ca-certificates \
    gnupg \
    net-tools \
    iproute2 \
    procps \
    psmisc \
    xterm \
    fonts-noto \
    fonts-noto-cjk \
    && rm -rf /var/lib/apt/lists/*

# ============================================================
# PORTUGUÊS DO BRASIL
# ============================================================

RUN sed -i 's/^# *pt_BR.UTF-8 UTF-8/pt_BR.UTF-8 UTF-8/' /etc/locale.gen && \
    locale-gen pt_BR.UTF-8 && \
    update-locale \
        LANG=pt_BR.UTF-8 \
        LANGUAGE=pt_BR:pt \
        LC_ALL=pt_BR.UTF-8

ENV LANG=pt_BR.UTF-8
ENV LANGUAGE=pt_BR:pt
ENV LC_ALL=pt_BR.UTF-8

# ============================================================
# USUÁRIO BENDEV
# ============================================================

RUN useradd \
    --create-home \
    --shell /bin/bash \
    BenDev && \
    echo 'BenDev:kali123' | chpasswd && \
    usermod -aG sudo BenDev && \
    echo 'BenDev ALL=(ALL) NOPASSWD:ALL' \
    > /etc/sudoers.d/BenDev && \
    chmod 440 /etc/sudoers.d/BenDev

# ============================================================
# ARMAZENAMENTO PERSISTENTE
#
# Monte um Railway Volume em /data
# ============================================================

RUN mkdir -p /data/home/BenDev && \
    chown -R BenDev:BenDev /data

RUN rm -rf /home/BenDev && \
    ln -s /data/home/BenDev /home/BenDev

# ============================================================
# GOOGLE CHROME OFICIAL
# ============================================================

RUN wget -O /tmp/google-chrome.deb \
    'https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb' && \
    apt-get update && \
    apt-get install -y /tmp/google-chrome.deb && \
    rm -f /tmp/google-chrome.deb && \
    rm -rf /var/lib/apt/lists/*

# ============================================================
# DISCORD OFICIAL
# ============================================================

RUN wget -O /tmp/discord.deb \
    'https://discord.com/api/download?platform=linux&format=deb' && \
    apt-get update && \
    apt-get install -y /tmp/discord.deb && \
    rm -f /tmp/discord.deb && \
    rm -rf /var/lib/apt/lists/*

# ============================================================
# TAILSCALE
# ============================================================

RUN curl -fsSL https://tailscale.com/install.sh | sh

# ============================================================
# CONFIGURAÇÃO DO STARTUP
# ============================================================

RUN cat > /usr/local/bin/start-kali.sh <<'EOF'
#!/bin/bash

set -e

USER_NAME="BenDev"
USER_HOME="/home/BenDev"

export HOME="$USER_HOME"
export USER="$USER_NAME"

export LANG=pt_BR.UTF-8
export LANGUAGE=pt_BR:pt
export LC_ALL=pt_BR.UTF-8

echo "=========================================="
echo "        KALI LINUX - RAILWAY"
echo "=========================================="
echo ""
echo "[+] Usuário: $USER_NAME"
echo "[+] Idioma: Português (Brasil)"
echo "[+] XFCE4: ativado"
echo "[+] TigerVNC: ativado"
echo ""

# ============================================================
# DIRETÓRIOS
# ============================================================

mkdir -p "$USER_HOME/.vnc"
mkdir -p "$USER_HOME/.config"
mkdir -p /data/home/BenDev

chown -R BenDev:BenDev /data/home/BenDev

# ============================================================
# CONFIGURAÇÃO DO XFCE
# ============================================================

cat > "$USER_HOME/.vnc/xstartup" <<'XSTARTUP'
#!/bin/sh

unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS

export LANG=pt_BR.UTF-8
export LANGUAGE=pt_BR:pt
export LC_ALL=pt_BR.UTF-8

export XDG_SESSION_TYPE=x11
export XDG_CURRENT_DESKTOP=XFCE

dbus-launch --exit-with-session startxfce4
XSTARTUP

chmod +x "$USER_HOME/.vnc/xstartup"
chown BenDev:BenDev "$USER_HOME/.vnc/xstartup"

# ============================================================
# SENHA DO VNC
#
# Configure VNC_PASSWORD nas variáveis do Railway.
# ============================================================

if [ -n "$VNC_PASSWORD" ]; then

    echo "[+] Configurando senha do VNC..."

    rm -f "$USER_HOME/.vnc/passwd"

    su - BenDev -c \
        "printf '%s\n' \"$VNC_PASSWORD\" | vncpasswd -f > '$USER_HOME/.vnc/passwd'"

    chmod 600 "$USER_HOME/.vnc/passwd"
    chown BenDev:BenDev "$USER_HOME/.vnc/passwd"

else

    echo ""
    echo "[!] AVISO:"
    echo "[!] VNC_PASSWORD não foi configurada."
    echo "[!] O TigerVNC não poderá autenticar normalmente."
    echo ""

fi

# ============================================================
# ENCERRA VNC ANTIGO
# ============================================================

su - BenDev -c \
    "vncserver -kill :1" \
    2>/dev/null || true

# ============================================================
# INICIA TIGERVNC
# ============================================================

echo "[+] Iniciando TigerVNC..."

su - BenDev -c \
    "vncserver :1 \
    -geometry 1600x900 \
    -depth 24 \
    -localhost no"

echo ""
echo "[+] TigerVNC iniciado!"
echo "[+] Display: :1"
echo "[+] Porta VNC: 5901"
echo ""

# ============================================================
# TAILSCALE
# ============================================================

if [ -n "$TS_AUTHKEY" ]; then

    echo "[+] Iniciando Tailscale..."

    mkdir -p /var/lib/tailscale
    mkdir -p /var/run/tailscale

    tailscaled \
        --state=/var/lib/tailscale/tailscaled.state \
        --socket=/var/run/tailscale/tailscaled.sock \
        &

    sleep 5

    tailscale up \
        --authkey="$TS_AUTHKEY" \
        --hostname="kali-railway" \
        --accept-dns=false \
        || true

    echo ""
    echo "[+] Status do Tailscale:"
    tailscale status || true

    echo ""
    echo "[+] IP Tailscale:"
    tailscale ip -4 || true

else

    echo ""
    echo "[!] TS_AUTHKEY não configurada."
    echo "[!] Tailscale não será conectado."
    echo ""

fi

# ============================================================
# INFORMAÇÕES
# ============================================================

echo ""
echo "=========================================="
echo "          KALI PRONTO"
echo "=========================================="
echo ""
echo "Usuário Linux : BenDev"
echo "XFCE4         : OK"
echo "TigerVNC      : OK"
echo "VNC           : 5901"
echo "Nmap          : OK"
echo "Chromium      : OK"
echo "Google Chrome : OK"
echo "Discord       : OK"
echo "Tailscale     : configurado se TS_AUTHKEY existir"
echo "Idioma        : Português (Brasil)"
echo ""
echo "=========================================="

# Mantém o container funcionando
tail -f /dev/null
EOF

RUN chmod +x /usr/local/bin/start-kali.sh

# ============================================================
# PORTA TIGERVNC
# ============================================================

EXPOSE 5901

# ============================================================
# INICIALIZAÇÃO
# ============================================================

CMD ["/usr/local/bin/start-kali.sh"]
