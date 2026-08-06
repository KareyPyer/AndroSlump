#!/bin/bash
# entrypoint.sh - Configuration de l'environnement

# Activer l'environnement virtuel Python
source /opt/venv/bin/activate

# Alias utiles
alias jadx='/opt/tools/jadx/bin/jadx'
alias jadx-gui='/opt/tools/jadx/bin/jadx-gui'
alias apktool='/usr/local/bin/apktool'
alias dex2jar='/opt/tools/dex2jar/d2j-dex2jar.sh'
alias smali='java -jar /usr/local/bin/smali-3.0.6.jar'
alias baksmali='java -jar /usr/local/bin/baksmali-3.0.6.jar'

# Ajouter des fonctions utiles
function decompile() {
    echo "Décompilation de $1..."
    jadx -d decompiled_output "$1"
}

function analyze_apk() {
    echo "Analyse de $1 avec MobSF..."
    mobsf -s "$1"
}

function dynamic_analysis() {
    echo "Lancement de Frida sur $1..."
    frida -U -f "$1"
}

# Message de bienvenue
cat << "EOF"
╔══════════════════════════════════════════════╗
║  Android Security Research Platform v2.0    ║
║  Outils disponibles:                        ║
║  - Android SDK (API 33,34)                  ║
║  - NDK + CMake                              ║
║  - JADX, apktool, dex2jar                   ║
║  - Ghidra, Radare2                          ║
║  - MobSF, Frida, Objection                  ║
║  - JupyterLab, Python                       ║
║  - Node.js, Go, Rust                        ║
╚══════════════════════════════════════════════╝
EOF

# Exécuter la commande passée ou bash par défaut
exec "$@"