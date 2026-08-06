# Dockerfile pour Android Security Research Platform
# Version: 2.1
# Architecture: Multi-stage pour une optimisation maximale

# ============================================
# Étape 1: Base système
# ============================================
FROM ubuntu:24.04 AS base

LABEL maintainer="androsec"
LABEL description="Android Security Research & Development Environment"

# Éviter les interactions pendant l'installation
ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Europe/Paris

# Utilisateur non-root
ARG USERNAME=androsec
ARG USER_UID=1000
ARG USER_GID=1000

# Mettre à jour le système et installer les dépendances de base
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        # Outils système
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
        # Compilation
        build-essential \
        cmake \
        ninja-build \
        pkg-config \
        # Réseau
        net-tools \
        iproute2 \
        dnsutils \
        # Utilitaires
        jq \
        tree \
        htop \
        tmux \
        # Bibliothèques graphiques (corrigé pour Ubuntu 24.04)
        libgl1-mesa-dri \
        libglib2.0-0 \
        libxext6 \
        libxrender1 \
        libxtst6 \
        libxi6 \
        libfreetype6 \
        libfontconfig1 \
        libstdc++6 \
        # Python
        python3 \
        python3-pip \
        python3-venv \
        python3-dev \
        # Cleanup
        && rm -rf /var/lib/apt/lists/* \
        && apt-get clean

# ============================================
# Étape 2: OpenJDK 21
# ============================================
FROM base AS jdk

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        openjdk-21-jdk \
        && rm -rf /var/lib/apt/lists/*

ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
ENV PATH=$JAVA_HOME/bin:$PATH

# ============================================
# Étape 3: Android SDK et outils
# ============================================
FROM jdk AS android-sdk

# Variables Android
ENV ANDROID_HOME=/opt/android
ENV ANDROID_SDK_ROOT=$ANDROID_HOME
ENV PATH=$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/tools/bin:$PATH

# Créer les répertoires
RUN mkdir -p $ANDROID_HOME/cmdline-tools $ANDROID_HOME/platforms $ANDROID_HOME/build-tools

# Télécharger et installer Android Command Line Tools
RUN cd /tmp && \
    wget -q https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip && \
    unzip -q commandlinetools-linux-*.zip && \
    mv cmdline-tools $ANDROID_HOME/cmdline-tools/latest && \
    rm commandlinetools-linux-*.zip

# Accepter les licences automatiquement
RUN yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --licenses || true

# Installer les composants SDK essentiels
RUN $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager \
    "platform-tools" \
    "platforms;android-34" \
    "platforms;android-33" \
    "platforms;android-32" \
    "build-tools;34.0.0" \
    "build-tools;33.0.2" \
    "ndk;26.3.11579264" \
    "cmake;3.22.1" \
    "system-images;android-34;google_apis;x86_64" \
    "extras;google;m2repository" \
    "extras;android;m2repository" || true

# ============================================
# Étape 4: Gradle
# ============================================
FROM android-sdk AS gradle

ENV GRADLE_VERSION=8.10.2
ENV GRADLE_HOME=/opt/gradle
ENV PATH=$GRADLE_HOME/bin:$PATH

RUN cd /tmp && \
    wget -q https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip && \
    unzip -q gradle-${GRADLE_VERSION}-bin.zip && \
    mv gradle-${GRADLE_VERSION} $GRADLE_HOME && \
    rm gradle-${GRADLE_VERSION}-bin.zip

# ============================================
# Étape 5: Outils Reverse Engineering
# ============================================
FROM gradle AS reverse-tools

ENV PATH=/opt/tools:$PATH

# Créer répertoire pour les outils
RUN mkdir -p /opt/tools

# JADX
RUN cd /opt/tools && \
    wget -q https://github.com/skylot/jadx/releases/download/v1.4.7/jadx-1.4.7.zip && \
    unzip -q jadx-*.zip && \
    rm jadx-*.zip && \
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
# Étape 6: Python et outils d'analyse
# ============================================
FROM reverse-tools AS python-tools

ENV VIRTUAL_ENV=/opt/venv
ENV PATH=$VIRTUAL_ENV/bin:$PATH

# Créer environnement virtuel Python
RUN python3 -m venv $VIRTUAL_ENV && \
    pip install --no-cache-dir --upgrade pip setuptools wheel

# Installer les paquets Python pour la sécurité Android
RUN pip install --no-cache-dir \
    # MobSF et dépendances
    mobsf \
    androguard \
    apkid \
    # Frida
    frida-tools \
    objection \
    # Analyse réseau
    scapy \
    mitmproxy \
    # Data Science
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
    # IA/ML
    transformers \
    sentence-transformers \
    torch \
    # Utilitaires
    tqdm \
    requests \
    beautifulsoup4 \
    lxml \
    flask \
    fastapi || true

# ============================================
# Étape 7: Ghidra (installation depuis source)
# ============================================
FROM python-tools AS ghidra

ENV GHIDRA_HOME=/opt/ghidra
ENV PATH=$GHIDRA_HOME/bin:$PATH

RUN cd /tmp && \
    wget -q https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_11.2.1_build/ghidra_11.2.1_PUBLIC_20241216.zip && \
    unzip -q ghidra_*.zip && \
    mv ghidra_* $GHIDRA_HOME && \
    rm ghidra_*.zip

# ============================================
# Étape 8: Frida Server
# ============================================
FROM ghidra AS frida-server

# Télécharger les versions x86_64 et ARM de Frida Server
RUN cd /opt/tools && \
    wget -q https://github.com/frida/frida/releases/download/16.5.6/frida-server-16.5.6-android-x86_64.xz && \
    wget -q https://github.com/frida/frida/releases/download/16.5.6/frida-server-16.5.6-android-arm64.xz && \
    unxz frida-server-*.xz && \
    chmod +x frida-server-*

# ============================================
# Étape 9: Node.js, Go, Rust
# ============================================
FROM frida-server AS dev-tools

# Node.js (LTS)
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - && \
    apt-get install -y nodejs && \
    npm install -g npm@latest

# Go
RUN cd /tmp && \
    wget -q https://go.dev/dl/go1.23.4.linux-amd64.tar.gz && \
    tar -xzf go*.tar.gz && \
    mv go /usr/local/ && \
    rm go*.tar.gz
ENV PATH=$PATH:/usr/local/go/bin
ENV GOPATH=/go
ENV PATH=$GOPATH/bin:$PATH
RUN mkdir -p $GOPATH

# Rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
ENV PATH=/root/.cargo/bin:$PATH

# ============================================
# Étape 10: Burp Suite Community
# ============================================
FROM dev-tools AS burp

# Note: Burp nécessite Java et une interface graphique pour l'installation
# Cette étape est optionnelle et peut être commentée si non nécessaire
RUN cd /opt/tools && \
    wget -q https://portswigger.net/burp/releases/download?product=community&version=2024.10.2&type=Linux -O burp_community.sh && \
    chmod +x burp_community.sh

# ============================================
# Étape 11: Configuration finale et nettoyage
# ============================================
FROM burp AS final

# Créer l'utilisateur non-root
RUN groupadd --gid $USER_GID $USERNAME && \
    useradd --uid $USER_UID --gid $USER_GID -m $USERNAME && \
    echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/$USERNAME && \
    chmod 0440 /etc/sudoers.d/$USERNAME

# Créer les répertoires de travail
RUN mkdir -p /workspace /data /output && \
    chown -R $USERNAME:$USERNAME /workspace /data /output /opt/android /opt/tools /opt/ghidra /opt/venv

# Définir les variables d'environnement
ENV PATH=$PATH:/opt/tools:/usr/local/go/bin:/root/.cargo/bin
ENV ANDROID_HOME=/opt/android
ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
ENV GRADLE_HOME=/opt/gradle
ENV GHIDRA_HOME=/opt/ghidra
ENV VIRTUAL_ENV=/opt/venv

# Fichier d'entrée pour les alias et utilitaires
COPY --chown=$USERNAME:$USERNAME entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Définir l'utilisateur par défaut
USER $USERNAME
WORKDIR /workspace

# Entrée par défaut
ENTRYPOINT ["/entrypoint.sh"]
CMD ["/bin/bash"]
