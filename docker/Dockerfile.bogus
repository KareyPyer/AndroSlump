# Dockerfile pour Android Security Research Platform
# Version: 2.4 - Formatage corrigé

FROM ubuntu:24.04

LABEL maintainer="androsec"
LABEL description="Android Security Research Platform"

# Variables d'environnement
ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Europe/Paris
ENV ANDROID_HOME=/opt/android
ENV ANDROID_SDK_ROOT=/opt/android
ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
ENV GRADLE_HOME=/opt/gradle
ENV GHIDRA_HOME=/opt/ghidra
ENV VIRTUAL_ENV=/opt/venv
ENV PATH=$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/tools/bin:$PATH
ENV PATH=$GRADLE_HOME/bin:$PATH
ENV PATH=$GHIDRA_HOME/bin:$PATH
ENV PATH=$VIRTUAL_ENV/bin:$PATH
ENV PATH=/opt/tools:$PATH:/usr/local/go/bin:/root/.cargo/bin

# Mise à jour et dépendances système
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        curl \
        wget \
        git \
        vim \
        nano \
        sudo \
        zip \
        unzip \
        tar \
        xz-utils \
        build-essential \
        cmake \
        ninja-build \
        pkg-config \
        net-tools \
        iproute2 \
        dnsutils \
        jq \
        tree \
        htop \
        tmux \
        libgl1-mesa-dri \
        libglib2.0-0 \
        libxext6 \
        libxrender1 \
        libxtst6 \
        libxi6 \
        libfreetype6 \
        libfontconfig1 \
        libstdc++6 \
        openjdk-21-jdk \
        python3 \
        python3-pip \
        python3-venv \
        python3-dev \
        && rm -rf /var/lib/apt/lists/* \
        && apt-get clean

# ============================================
# Android SDK
# ============================================
RUN mkdir -p $ANDROID_HOME/cmdline-tools $ANDROID_HOME/platforms $ANDROID_HOME/build-tools

RUN cd /tmp && \
    wget -q https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip && \
    unzip -q commandlinetools-linux-*.zip && \
    mv cmdline-tools $ANDROID_HOME/cmdline-tools/latest && \
    rm commandlinetools-linux-*.zip

RUN yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --licenses || true

RUN $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager \
    "platform-tools" \
    "platforms;android-34" \
    "platforms;android-33" \
    "build-tools;34.0.0" \
    "ndk;26.3.11579264" \
    "cmake;3.22.1" || true

# ============================================
# Gradle
# ============================================
RUN cd /tmp && \
    wget -q https://services.gradle.org/distributions/gradle-8.10.2-bin.zip && \
    unzip -q gradle-8.10.2-bin.zip && \
    mv gradle-8.10.2 $GRADLE_HOME && \
    rm gradle-8.10.2-bin.zip

# ============================================
# Outils Reverse Engineering
# ============================================
RUN mkdir -p /opt/tools

# JADX
RUN cd /opt/tools && \
    wget -q https://github.com/skylot/jadx/releases/download/v1.4.7/jadx-1.4.7.zip && \
    unzip -q jadx-1.4.7.zip && \
    rm jadx-1.4.7.zip && \
    mv jadx-1.4.7 jadx && \
    chmod +x jadx/bin/jadx jadx/bin/jadx-gui

# apktool
RUN cd /opt/tools && \
    wget -q https://raw.githubusercontent.com/iBotPeaches/Apktool/master/scripts/linux/apktool && \
    wget -q https://bitbucket.org/iBotPeaches/apktool/downloads/apktool_2.9.3.jar && \
    chmod +x apktool && \
    mv apktool /usr/local/bin/ && \
    mv apktool_*.jar /usr/local/bin/

# dex2jar
RUN cd /opt/tools && \
    wget -q https://github.com/pxb1988/dex2jar/releases/download/v2.4/dex-tools-2.4.zip && \
    unzip -q dex-tools-*.zip && \
    rm dex-tools-*.zip && \
    mv dex-tools-* dex2jar && \
    chmod +x dex2jar/*.sh

# smali/baksmali
RUN cd /opt/tools && \
    wget -q https://github.com/JesusFreke/smali/releases/download/v3.0.6/smali-3.0.6.jar && \
    wget -q https://github.com/JesusFreke/smali/releases/download/v3.0.6/baksmali-3.0.6.jar && \
    mv *.jar /usr/local/bin/

# Radare2
RUN cd /tmp && \
    git clone --depth 1 https://github.com/radareorg/radare2.git && \
    cd radare2 && \
    ./sys/install.sh && \
    cd .. && \
    rm -rf radare2

# ============================================
# Ghidra
# ============================================
RUN cd /tmp && \
    wget -q https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_11.2.1_build/ghidra_11.2.1_PUBLIC_20241216.zip && \
    unzip -q ghidra_*.zip && \
    mv ghidra_* $GHIDRA_HOME && \
    rm ghidra_*.zip

# ============================================
# Frida Server
# ============================================
RUN cd /opt/tools && \
    wget -q https://github.com/frida/frida/releases/download/16.5.6/frida-server-16.5.6-android-x86_64.xz && \
    wget -q https://github.com/frida/frida/releases/download/16.5.6/frida-server-16.5.6-android-arm64.xz && \
    unxz frida-server-*.xz && \
    chmod +x frida-server-*

# ============================================
# Python et outils
# ============================================
RUN python3 -m venv $VIRTUAL_ENV

RUN $VIRTUAL_ENV/bin/pip install --no-cache-dir --upgrade pip

RUN $VIRTUAL_ENV/bin/pip install --no-cache-dir \
    mobsf \
    androguard \
    apkid \
    frida-tools \
    objection \
    scapy \
    mitmproxy \
    jupyterlab \
    pandas \
    numpy \
    scipy \
    scikit-learn \
    matplotlib \
    seaborn \
    plotly \
    networkx \
    polars \
    duckdb \
    transformers \
    sentence-transformers \
    torch \
    tqdm \
    requests \
    beautifulsoup4 \
    lxml \
    flask \
    fastapi || true

# ============================================
# Node.js
# ============================================
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - && \
    apt-get install -y nodejs && \
    npm install -g npm@latest

# ============================================
# Go
# ============================================
RUN cd /tmp && \
    wget -q https://go.dev/dl/go1.23.4.linux-amd64.tar.gz && \
    tar -xzf go*.tar.gz && \
    mv go /usr/local/ && \
    rm go*.tar.gz

# ============================================
# Rust
# ============================================
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y

# ============================================
# Burp Suite Community
# ============================================
RUN cd /opt/tools && \
    wget -q https://portswigger.net/burp/releases/download?product=community&version=2024.10.2&type=Linux -O burp_community.sh && \
    chmod +x burp_community.sh

# ============================================
# Création de l'utilisateur
# ============================================
ARG USERNAME=androsec
ARG USER_UID=1000
ARG USER_GID=1000

RUN groupadd --gid $USER_GID $USERNAME && \
    useradd --uid $USER_UID --gid $USER_GID -m $USERNAME && \
    echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/$USERNAME && \
    chmod 0440 /etc/sudoers.d/$USERNAME

RUN mkdir -p /workspace /data /output && \
    chown -R $USERNAME:$USERNAME /workspace /data /output /opt/android /opt/tools /opt/ghidra /opt/venv

# ============================================
# Script d'entrée (créé directement dans le conteneur)
# ============================================
RUN cat > /entrypoint.sh << 'EOF'
#!/bin/bash
source /opt/venv/bin/activate

alias jadx='/opt/tools/jadx/bin/jadx'
alias jadx-gui='/opt/tools/jadx/bin/jadx-gui'
alias apktool='/usr/local/bin/apktool'
alias dex2jar='/opt/tools/dex2jar/d2j-dex2jar.sh'
alias smali='java -jar /usr/local/bin/smali-3.0.6.jar'
alias baksmali='java -jar /usr/local/bin/baksmali-3.0.6.jar'

decompile() {
    echo "Décompilation de $1..."
    jadx -d decompiled_output "$1"
}

analyze_apk() {
    echo "Analyse de $1 avec MobSF..."
    mobsf -s "$1"
}

dynamic_analysis() {
    echo "Lancement de Frida sur $1..."
    frida -U -f "$1"
}

echo "╔══════════════════════════════════════════════╗"
echo "║  Android Security Research Platform v2.4    ║"
echo "║  Outils disponibles:                        ║"
echo "║  - Android SDK (API 33,34)                  ║"
echo "║  - NDK + CMake                              ║"
echo "║  - JADX, apktool, dex2jar                   ║"
echo "║  - Ghidra, Radare2                          ║"
echo "║  - MobSF, Frida, Objection                  ║"
echo "║  - JupyterLab, Python                       ║"
echo "║  - Node.js, Go, Rust                        ║"
echo "╚══════════════════════════════════════════════╝"

exec "$@"
EOF

RUN chmod +x /entrypoint.sh && \
    chown $USERNAME:$USERNAME /entrypoint.sh

# ============================================
# Configuration finale
# ============================================
USER $USERNAME
WORKDIR /workspace

ENTRYPOINT ["/entrypoint.sh"]
CMD ["/bin/bash"]
