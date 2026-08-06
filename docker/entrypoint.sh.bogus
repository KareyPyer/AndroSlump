#!/bin/bash
# entrypoint.sh - Android Security Research Platform v2.4
# Configuration de l'environnement

# ============================================
# Activation de l'environnement virtuel Python
# ============================================
source /opt/venv/bin/activate

# ============================================
# Alias pour les outils
# ============================================
# Reverse Engineering
alias jadx='/opt/tools/jadx/bin/jadx'
alias jadx-gui='/opt/tools/jadx/bin/jadx-gui'
alias apktool='/usr/local/bin/apktool'
alias dex2jar='/opt/tools/dex2jar/d2j-dex2jar.sh'
alias d2j-dex2jar='/opt/tools/dex2jar/d2j-dex2jar.sh'
alias d2j-jar2dex='/opt/tools/dex2jar/d2j-jar2dex.sh'
alias d2j-asm-verify='/opt/tools/dex2jar/d2j-asm-verify.sh'
alias smali='java -jar /usr/local/bin/smali-3.0.6.jar'
alias baksmali='java -jar /usr/local/bin/baksmali-3.0.6.jar'

# Android
alias adb='$ANDROID_HOME/platform-tools/adb'
alias fastboot='$ANDROID_HOME/platform-tools/fastboot'
alias emulator='$ANDROID_HOME/emulator/emulator'

# Gradle
alias gradle='$GRADLE_HOME/bin/gradle'
alias gradlew='./gradlew'

# Ghidra
alias ghidra='$GHIDRA_HOME/ghidraRun'
alias ghidra-headless='$GHIDRA_HOME/support/analyzeHeadless'

# Frida
alias frida-ps='frida-ps'
alias frida-trace='frida-trace'
alias frida-discover='frida-discover'
alias frida-kill='frida-kill'

# Python
alias python='python3'
alias pip='pip3'
alias jupyter='jupyter-lab'

# Utilitaires
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias grep='grep --color=auto'

# ============================================
# Variables d'environnement supplémentaires
# ============================================
export PATH=$PATH:/opt/tools:/usr/local/go/bin:/root/.cargo/bin
export ANDROID_HOME=/opt/android
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
export GRADLE_HOME=/opt/gradle
export GHIDRA_HOME=/opt/ghidra
export VIRTUAL_ENV=/opt/venv

# ============================================
# Fonctions utiles
# ============================================

# Décompiler un APK avec JADX
decompile() {
    if [ -z "$1" ]; then
        echo "Usage: decompile <apk_file>"
        return 1
    fi
    echo "🔍 Décompilation de $1..."
    mkdir -p decompiled_output
    jadx -d decompiled_output "$1"
    echo "✅ Décompilation terminée dans decompiled_output/"
}

# Analyser un APK avec MobSF
analyze_apk() {
    if [ -z "$1" ]; then
        echo "Usage: analyze_apk <apk_file>"
        return 1
    fi
    echo "🔬 Analyse de $1 avec MobSF..."
    mobsf -s "$1"
}

# Analyse dynamique avec Frida
dynamic_analysis() {
    if [ -z "$1" ]; then
        echo "Usage: dynamic_analysis <package_name>"
        return 1
    fi
    echo "🎯 Lancement de Frida sur $1..."
    frida -U -f "$1"
}

# Extraire les chaînes d'un APK
strings_apk() {
    if [ -z "$1" ]; then
        echo "Usage: strings_apk <apk_file>"
        return 1
    fi
    echo "📝 Extraction des chaînes de $1..."
    strings "$1" | grep -i -E '(password|key|token|secret|auth|api|url|http)'
}

# Vérifier les permissions d'un APK
check_permissions() {
    if [ -z "$1" ]; then
        echo "Usage: check_permissions <apk_file>"
        return 1
    fi
    echo "🔐 Vérification des permissions de $1..."
    apktool d -f "$1" -o temp_apk && \
    cat temp_apk/AndroidManifest.xml | grep -i permission && \
    rm -rf temp_apk
}

# Installer un APK sur un appareil/émulateur
install_apk() {
    if [ -z "$1" ]; then
        echo "Usage: install_apk <apk_file>"
        return 1
    fi
    echo "📲 Installation de $1..."
    adb install "$1"
}

# Démarrer l'émulateur Android
start_emulator() {
    local avd_name="${1:-Pixel_6_API_34}"
    echo "🚀 Démarrage de l'émulateur $avd_name..."
    emulator -avd "$avd_name" -no-audio -no-window &
    echo "⏳ Attente du démarrage de l'émulateur..."
    adb wait-for-device
    echo "✅ Émulateur prêt !"
}

# Lancer MobSF en mode serveur
mobsf_server() {
    echo "🌐 Démarrage de MobSF sur http://localhost:8000..."
    mobsf -p 8000
}

# Lancer JupyterLab
jupyter_start() {
    echo "📓 Démarrage de JupyterLab sur http://localhost:8888..."
    jupyter-lab --ip=0.0.0.0 --port=8888 --no-browser --NotebookApp.token=''
}

# Lancer mitmproxy
mitmproxy_start() {
    echo "🔀 Démarrage de mitmproxy sur http://localhost:8081..."
    mitmproxy --listen-port 8081
}

# Lancer Burp Suite (si installé)
burp_start() {
    if [ -f "/opt/tools/burp_community.sh" ]; then
        echo "🛡️ Démarrage de Burp Suite Community..."
        /opt/tools/burp_community.sh
    else
        echo "❌ Burp Suite n'est pas installé."
    fi
}

# Aide
help() {
    cat << "HELP"
╔══════════════════════════════════════════════════════════════╗
║  📚 Commandes disponibles                                   ║
╠══════════════════════════════════════════════════════════════╣
║                                                             ║
║  🔧 REVERSE ENGINEERING                                     ║
║  decompile <apk>         - Décompiler un APK avec JADX      ║
║  analyze_apk <apk>       - Analyser avec MobSF              ║
║  strings_apk <apk>       - Extraire les chaînes sensibles   ║
║  check_permissions <apk> - Vérifier les permissions         ║
║                                                             ║
║  🎯 DYNAMIC ANALYSIS                                        ║
║  dynamic_analysis <pkg>  - Lancer Frida sur une app         ║
║  install_apk <apk>       - Installer un APK sur l'appareil  ║
║  start_emulator [name]   - Démarrer l'émulateur             ║
║                                                             ║
║  🌐 SERVEURS                                                ║
║  mobsf_server            - Lancer MobSF                     ║
║  jupyter_start           - Lancer JupyterLab                ║
║  mitmproxy_start         - Lancer mitmproxy                 ║
║  burp_start              - Lancer Burp Suite                ║
║                                                             ║
║  📖 AIDE                                                   ║
║  help                    - Afficher ce message              ║
║                                                             ║
╚══════════════════════════════════════════════════════════════╝
HELP
}

# ============================================
# Message de bienvenue
# ============================================
clear
cat << "WELCOME"
╔══════════════════════════════════════════════════════════════╗
║                                                             ║
║   🤖 Android Security Research Platform v2.4               ║
║                                                             ║
║   📦 Outils disponibles :                                   ║
║   ├── Android SDK (API 33, 34) + NDK                       ║
║   ├── JADX, apktool, dex2jar, smali/baksmali               ║
║   ├── Ghidra, Radare2                                      ║
║   ├── MobSF, Frida, Objection                              ║
║   ├── mitmproxy, Burp Suite Community                      ║
║   ├── JupyterLab + Python (Data Science)                   ║
║   ├── Node.js, Go, Rust                                    ║
║   └── adb, fastboot, emulator                              ║
║                                                             ║
║   💡 Tapez 'help' pour voir les commandes disponibles       ║
║                                                             ║
╚══════════════════════════════════════════════════════════════╝
WELCOME

# ============================================
# Exécution de la commande passée ou bash
# ============================================
if [ -z "$1" ]; then
    exec /bin/bash
else
    exec "$@"
fi
