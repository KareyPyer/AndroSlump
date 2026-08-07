# syntax=docker/dockerfile:1.7

FROM ubuntu:24.04

LABEL org.opencontainers.image.title="AndroSlump"
LABEL org.opencontainers.image.description="Android development and reverse engineering CLI environment"

ARG DEBIAN_FRONTEND=noninteractive

# Versions principales
ARG GRADLE_VERSION=8.10.2
ARG CMDLINE_TOOLS_VERSION=11076708
ARG NDK_VERSION=26.3.11579264
ARG BUILD_TOOLS_VERSION=34.0.0
ARG TARGET_ANDROID_API=34

# Outils reverse
ARG JADX_VERSION=1.5.0
ARG APKTOOL_VERSION=2.10.0
ARG DEX2JAR_VERSION=2.4

# Permet d'ajouter des paquets Android supplémentaires au build.
# Exemple :
# --build-arg EXTRA_ANDROID_PACKAGES="emulator system-images;android-34;google_apis;x86_64"
ARG EXTRA_ANDROID_PACKAGES=""

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64

ENV ANDROID_HOME=/opt/android-sdk
ENV ANDROID_SDK_ROOT=${ANDROID_HOME}
ENV ANDROID_NDK_HOME=${ANDROID_HOME}/ndk/${NDK_VERSION}
ENV ANDROID_NDK_ROOT=${ANDROID_NDK_HOME}

ENV GRADLE_HOME=/opt/gradle
ENV GRADLE_USER_HOME=/home/andro/.gradle

ENV PATH="${GRADLE_HOME}/bin:/opt/venv/bin:/opt/jadx/bin:/opt/apktool:/opt/dex2jar:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${ANDROID_HOME}/build-tools/${BUILD_TOOLS_VERSION}:${ANDROID_HOME}/emulator:${PATH}"

# -----------------------------------------------------------------------------
# Paquets système de base
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    wget \
    git \
    git-lfs \
    unzip \
    zip \
    xz-utils \
    bzip2 \
    file \
    less \
    nano \
    vim \
    procps \
    build-essential \
    cmake \
    ninja-build \
    pkg-config \
    zlib1g-dev \
    libssl-dev \
    libffi-dev \
    openjdk-21-jdk \
    python3 \
    python3-pip \
    python3-venv \
    python3-dev \
    nodejs \
    npm \
    radare2 \
    tshark \
    tcpdump \
    sqlite3 \
    fontconfig \
    fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# Gradle
# -----------------------------------------------------------------------------
RUN curl -fsSL https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip -o /tmp/gradle.zip \
    && unzip -q /tmp/gradle.zip -d /opt \
    && mv /opt/gradle-${GRADLE_VERSION} /opt/gradle \
    && rm -f /tmp/gradle.zip

# -----------------------------------------------------------------------------
# Android command line tools
# -----------------------------------------------------------------------------
RUN mkdir -p ${ANDROID_HOME}/cmdline-tools \
    && curl -fsSL https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip -o /tmp/cmdtools.zip \
    && unzip -q /tmp/cmdtools.zip -d /tmp/cmdtools \
    && mv /tmp/cmdtools/cmdline-tools ${ANDROID_HOME}/cmdline-tools/latest \
    && rm -rf /tmp/cmdtools /tmp/cmdtools.zip

# -----------------------------------------------------------------------------
# Paquets Android SDK
# -----------------------------------------------------------------------------
RUN yes | sdkmanager --licenses > /dev/null || true \
    && sdkmanager --install \
        "platform-tools" \
        "platforms;android-${TARGET_ANDROID_API}" \
        "build-tools;${BUILD_TOOLS_VERSION}" \
        "ndk;${NDK_VERSION}" \
        "sources;android-${TARGET_ANDROID_API}" \
        ${EXTRA_ANDROID_PACKAGES}

# -----------------------------------------------------------------------------
# Environnement Python isolé pour outils de sécurité
# -----------------------------------------------------------------------------
RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir --upgrade pip setuptools wheel \
    && /opt/venv/bin/pip install --no-cache-dir \
        frida-tools \
        objection \
        mitmproxy \
        requests \
        rich

# -----------------------------------------------------------------------------
# Outils Node
# -----------------------------------------------------------------------------
RUN npm install -g apk-mitm \
    && npm cache clean --force

# -----------------------------------------------------------------------------
# JADX
# -----------------------------------------------------------------------------
RUN curl -fsSL https://github.com/skylot/jadx/releases/download/v${JADX_VERSION}/jadx-${JADX_VERSION}.zip -o /tmp/jadx.zip \
    && unzip -q /tmp/jadx.zip -d /opt/jadx \
    && chmod +x /opt/jadx/bin/* \
    && rm -f /tmp/jadx.zip

# -----------------------------------------------------------------------------
# apktool
# -----------------------------------------------------------------------------
RUN mkdir -p /opt/apktool \
    && curl -fsSL https://github.com/iBotPeaches/Apktool/releases/download/v${APKTOOL_VERSION}/apktool_${APKTOOL_VERSION}.jar -o /opt/apktool/apktool.jar \
    && printf '#!/usr/bin/env bash\nexec java -jar /opt/apktool/apktool.jar "$@"\n' > /usr/local/bin/apktool \
    && chmod +x /usr/local/bin/apktool


# -----------------------------------------------------------------------------
# dex2jar (Kim'ed)
# -----------------------------------------------------------------------------
RUN curl -fsSL https://github.com/pxb1988/dex2jar/releases/download/v${DEX2JAR_VERSION}/dex-tools-v${DEX2JAR_VERSION}.zip -o /tmp/dex2jar.zip \
    && unzip -q /tmp/dex2jar.zip -d /opt \
    && mv /opt/dex-tools-v${DEX2JAR_VERSION} /opt/dex2jar \
    && chmod +x /opt/dex2jar/*.sh \
    && rm -f /tmp/dex2jar.zip

# -----------------------------------------------------------------------------
# apkeep - téléchargement d'APK
# Binaire x86_64 uniquement ici. Si absent ou architecture différente, on continue.
# -----------------------------------------------------------------------------
RUN set -eux; \
    curl -fsSL https://github.com/EFForg/apkeep/releases/latest/download/apkeep-x86_64-unknown-linux-gnu -o /usr/local/bin/apkeep \
    && chmod +x /usr/local/bin/apkeep \
    || echo "apkeep non installé (release indisponible ou architecture différente)"

# -----------------------------------------------------------------------------
# Permissions lisibles pour utilisateur non-root
# -----------------------------------------------------------------------------
RUN chmod -R a+rX \
    /opt/android-sdk \
    /opt/gradle \
    /opt/jadx \
    /opt/apktool \
    /opt/dex2jar \
    /opt/venv \
    || true

# -----------------------------------------------------------------------------
# Utilisateur non-root
# -----------------------------------------------------------------------------
RUN useradd -m -s /bin/bash andro \
    && mkdir -p /workspace /home/andro/.gradle /home/andro/.android \
    && chown -R andro:andro /workspace /home/andro

USER andro
WORKDIR /workspace

CMD ["/bin/bash"]
