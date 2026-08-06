#!/usr/bin/env bash
#
# setup-mobile-audit-toolkit.sh
#
# Post-install Ubuntu : mise en place d'une chaîne d'outils pour l'acquisition
# et l'analyse statique/dynamique d'APK Android (audit de sécurité/conformité).
#
# Testé pour Ubuntu 22.04 / 24.04 (amd64). À exécuter avec un utilisateur
# ayant les droits sudo (ne PAS lancer directement en root).
#
# Usage :
#   chmod +x setup-mobile-audit-toolkit.sh
#   ./setup-mobile-audit-toolkit.sh
#
# Les outils "lourds" (Ghidra, MobSF, bundletool, APKEditor) sont installés
# dans $TOOLS_DIR (par défaut ~/mobile-audit-tools).

set -euo pipefail

# ------------------------------------------------------------------
# Configuration
# ------------------------------------------------------------------
TOOLS_DIR="${TOOLS_DIR:-$HOME/mobile-audit-tools}"
BIN_DIR="$HOME/.local/bin"
LOG_FILE="$TOOLS_DIR/install.log"

GHIDRA_VERSION="11.3"
GHIDRA_DATE="20250124"
GHIDRA_ZIP="ghidra_${GHIDRA_VERSION}_PUBLIC_${GHIDRA_DATE}.zip"
GHIDRA_URL="https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${GHIDRA_VERSION}_build/${GHIDRA_ZIP}"

JADX_VERSION="1.5.1"
BUNDLETOOL_VERSION="1.17.2"
APKEDITOR_VERSION="1.4.3"

# ------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------
c_green="\033[0;32m"; c_yellow="\033[0;33m"; c_red="\033[0;31m"; c_reset="\033[0m"

log()  { echo -e "${c_green}[+]${c_reset} $*" | tee -a "$LOG_FILE"; }
warn() { echo -e "${c_yellow}[!]${c_reset} $*" | tee -a "$LOG_FILE"; }
err()  { echo -e "${c_red}[x]${c_reset} $*" | tee -a "$LOG_FILE" >&2; }

has() { command -v "$1" >/dev/null 2>&1; }

mkdir -p "$TOOLS_DIR" "$BIN_DIR"
touch "$LOG_FILE"

if [ "$EUID" -eq 0 ]; then
  err "Ne pas exécuter ce script en root directement (utilise un user sudo)."
  exit 1
fi

if ! has sudo; then
  err "sudo est requis."
  exit 1
fi

log "Installation dans : $TOOLS_DIR"
log "Binaires utilisateur dans : $BIN_DIR (vérifie qu'il est dans ton \$PATH)"

# ------------------------------------------------------------------
# 1. Paquets système de base
# ------------------------------------------------------------------
log "Mise à jour des dépôts et installation des paquets de base..."
sudo apt-get update -y
sudo apt-get install -y \
  curl wget git unzip zip \
  build-essential \
  python3 python3-pip python3-venv \
  openjdk-17-jdk \
  android-tools-adb android-tools-fastboot \
  libssl-dev libffi-dev \
  file \
  jq \
  ca-certificates

# fixer JAVA_HOME si absent
if ! grep -q "JAVA_HOME" "$HOME/.bashrc" 2>/dev/null; then
  JAVA_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
  echo "export JAVA_HOME=$JAVA_PATH" >> "$HOME/.bashrc"
  log "JAVA_HOME ajouté à ~/.bashrc ($JAVA_PATH)"
fi

log "adb version : $(adb version | head -n1)"

# ------------------------------------------------------------------
# 2. apksigner / Android SDK build-tools (vérification de signature)
# ------------------------------------------------------------------
log "Installation d'apksigner (Android SDK command-line tools)..."
SDK_DIR="$TOOLS_DIR/android-sdk"
if [ ! -d "$SDK_DIR/cmdline-tools" ]; then
  mkdir -p "$SDK_DIR"
  CMDLINE_ZIP="commandlinetools-linux-11076708_latest.zip"
  wget -q --show-progress -O "/tmp/$CMDLINE_ZIP" \
    "https://dl.google.com/android/repository/${CMDLINE_ZIP}"
  unzip -q "/tmp/$CMDLINE_ZIP" -d "$SDK_DIR/cmdline-tools-tmp"
  mkdir -p "$SDK_DIR/cmdline-tools/latest"
  mv "$SDK_DIR/cmdline-tools-tmp/cmdline-tools/"* "$SDK_DIR/cmdline-tools/latest/"
  rm -rf "$SDK_DIR/cmdline-tools-tmp" "/tmp/$CMDLINE_ZIP"
fi

export ANDROID_SDK_ROOT="$SDK_DIR"
if ! grep -q "ANDROID_SDK_ROOT" "$HOME/.bashrc" 2>/dev/null; then
  {
    echo "export ANDROID_SDK_ROOT=$SDK_DIR"
    echo 'export PATH="$PATH:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/build-tools/34.0.0"'
  } >> "$HOME/.bashrc"
fi

yes | "$SDK_DIR/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null 2>&1 || true
"$SDK_DIR/cmdline-tools/latest/bin/sdkmanager" "build-tools;34.0.0" "platform-tools" >/dev/null

ln -sf "$SDK_DIR/build-tools/34.0.0/apksigner" "$BIN_DIR/apksigner"
log "apksigner installé -> $BIN_DIR/apksigner"

# ------------------------------------------------------------------
# 3. JADX (décompilation Java/Kotlin)
# ------------------------------------------------------------------
if ! has jadx; then
  log "Installation de JADX $JADX_VERSION..."
  JADX_ZIP="jadx-${JADX_VERSION}.zip"
  wget -q --show-progress -O "/tmp/$JADX_ZIP" \
    "https://github.com/skylot/jadx/releases/download/v${JADX_VERSION}/${JADX_ZIP}"
  unzip -q -o "/tmp/$JADX_ZIP" -d "$TOOLS_DIR/jadx"
  ln -sf "$TOOLS_DIR/jadx/bin/jadx" "$BIN_DIR/jadx"
  ln -sf "$TOOLS_DIR/jadx/bin/jadx-gui" "$BIN_DIR/jadx-gui"
  rm -f "/tmp/$JADX_ZIP"
else
  log "jadx déjà présent, on passe."
fi

# ------------------------------------------------------------------
# 4. apktool (ressources / manifeste / smali)
# ------------------------------------------------------------------
if ! has apktool; then
  log "Installation d'apktool..."
  wget -q -O "$BIN_DIR/apktool" \
    "https://raw.githubusercontent.com/iBotPeaches/Apktool/master/scripts/linux/apktool"
  APKTOOL_JAR_URL=$(curl -s https://api.github.com/repos/iBotPeaches/Apktool/releases/latest \
    | jq -r '.assets[] | select(.name | endswith(".jar")) | .browser_download_url')
  wget -q -O "$BIN_DIR/apktool.jar" "$APKTOOL_JAR_URL"
  chmod +x "$BIN_DIR/apktool"
else
  log "apktool déjà présent, on passe."
fi

# ------------------------------------------------------------------
# 5. Environnement Python dédié (androguard, quark-engine, apkleaks,
#    frida-tools, objection, apkeep n'est pas python -> voir plus bas)
# ------------------------------------------------------------------
VENV_DIR="$TOOLS_DIR/venv"
if [ ! -d "$VENV_DIR" ]; then
  log "Création d'un virtualenv Python dédié dans $VENV_DIR..."
  python3 -m venv "$VENV_DIR"
fi

log "Installation des outils Python (androguard, quark-engine, apkleaks, frida-tools, objection, mobsfscan)..."
"$VENV_DIR/bin/pip" install --upgrade pip wheel >/dev/null
"$VENV_DIR/bin/pip" install --upgrade \
  androguard \
  quark-engine \
  apkleaks \
  frida-tools \
  objection \
  mobsfscan \
  gplaycli

# petits wrappers dans $BIN_DIR pour utiliser les outils du venv sans l'activer
for tool in androguard quark apkleaks frida frida-ps objection mobsfscan gplaycli; do
  cat > "$BIN_DIR/$tool" <<EOF
#!/usr/bin/env bash
exec "$VENV_DIR/bin/$tool" "\$@"
EOF
  chmod +x "$BIN_DIR/$tool"
done

# ------------------------------------------------------------------
# 6. apkeep (récupération APK — Rust, binaire statique)
# ------------------------------------------------------------------
if ! has apkeep; then
  log "Installation d'apkeep..."
  APKEEP_URL=$(curl -s https://api.github.com/repos/EFForg/apkeep/releases/latest \
    | jq -r '.assets[] | select(.name | test("x86_64-unknown-linux-gnu$")) | .browser_download_url')
  wget -q -O "$BIN_DIR/apkeep" "$APKEEP_URL"
  chmod +x "$BIN_DIR/apkeep"
else
  log "apkeep déjà présent, on passe."
fi

# ------------------------------------------------------------------
# 7. bundletool (AAB -> APK)
# ------------------------------------------------------------------
if [ ! -f "$TOOLS_DIR/bundletool.jar" ]; then
  log "Installation de bundletool $BUNDLETOOL_VERSION..."
  wget -q -O "$TOOLS_DIR/bundletool.jar" \
    "https://github.com/google/bundletool/releases/download/${BUNDLETOOL_VERSION}/bundletool-all-${BUNDLETOOL_VERSION}.jar"
  cat > "$BIN_DIR/bundletool" <<EOF
#!/usr/bin/env bash
exec java -jar "$TOOLS_DIR/bundletool.jar" "\$@"
EOF
  chmod +x "$BIN_DIR/bundletool"
else
  log "bundletool déjà présent, on passe."
fi

# ------------------------------------------------------------------
# 8. APKEditor (fusion/manipulation de Split APK)
# ------------------------------------------------------------------
if [ ! -f "$TOOLS_DIR/APKEditor.jar" ]; then
  log "Installation d'APKEditor $APKEDITOR_VERSION..."
  wget -q -O "$TOOLS_DIR/APKEditor.jar" \
    "https://github.com/REAndroid/APKEditor/releases/download/V${APKEDITOR_VERSION}/APKEditor-${APKEDITOR_VERSION}.jar"
  cat > "$BIN_DIR/apkeditor" <<EOF
#!/usr/bin/env bash
exec java -jar "$TOOLS_DIR/APKEditor.jar" "\$@"
EOF
  chmod +x "$BIN_DIR/apkeditor"
else
  log "APKEditor déjà présent, on passe."
fi

# ------------------------------------------------------------------
# 9. Ghidra (analyse des bibliothèques natives .so)
# ------------------------------------------------------------------
if [ ! -d "$TOOLS_DIR/ghidra" ]; then
  log "Installation de Ghidra $GHIDRA_VERSION (fichier volumineux, patience)..."
  wget -q --show-progress -O "/tmp/$GHIDRA_ZIP" "$GHIDRA_URL"
  unzip -q "/tmp/$GHIDRA_ZIP" -d "$TOOLS_DIR/ghidra-tmp"
  mv "$TOOLS_DIR"/ghidra-tmp/ghidra_* "$TOOLS_DIR/ghidra"
  rmdir "$TOOLS_DIR/ghidra-tmp"
  rm -f "/tmp/$GHIDRA_ZIP"
  ln -sf "$TOOLS_DIR/ghidra/ghidraRun" "$BIN_DIR/ghidra"
else
  log "Ghidra déjà présent, on passe."
fi

# ------------------------------------------------------------------
# 10. MobSF (analyse statique/dynamique automatisée, via Docker)
# ------------------------------------------------------------------
if ! has docker; then
  log "Installation de Docker (requis pour MobSF)..."
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
    sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
  sudo apt-get update -y
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
  sudo usermod -aG docker "$USER"
  warn "Utilisateur ajouté au groupe docker : déconnecte-toi / reconnecte-toi (ou 'newgrp docker') avant d'utiliser MobSF."
fi

log "Récupération de l'image MobSF (opencodeco/mobsf ou opensecurity/mobile-security-framework-mobsf)..."
cat > "$BIN_DIR/mobsf-start" <<'EOF'
#!/usr/bin/env bash
# Lance MobSF sur http://localhost:8000
docker run --rm -it -p 8000:8000 \
  -v "$HOME/mobile-audit-tools/mobsf-data:/root/.MobSF" \
  opensecurity/mobile-security-framework-mobsf:latest
EOF
chmod +x "$BIN_DIR/mobsf-start"
mkdir -p "$TOOLS_DIR/mobsf-data"
log "MobSF configuré. Démarrage avec : mobsf-start (puis http://localhost:8000)"

# ------------------------------------------------------------------
# 11. Résumé
# ------------------------------------------------------------------
log "----------------------------------------------------------------"
log "Installation terminée. Résumé :"
{
  echo "  adb          : $(adb version 2>/dev/null | head -n1 || echo 'absent')"
  echo "  apksigner    : $BIN_DIR/apksigner"
  echo "  jadx         : $BIN_DIR/jadx"
  echo "  apktool      : $BIN_DIR/apktool"
  echo "  apkeep       : $BIN_DIR/apkeep"
  echo "  bundletool   : $BIN_DIR/bundletool"
  echo "  apkeditor    : $BIN_DIR/apkeditor"
  echo "  ghidra       : $BIN_DIR/ghidra"
  echo "  androguard   : $BIN_DIR/androguard"
  echo "  quark-engine : $BIN_DIR/quark"
  echo "  apkleaks     : $BIN_DIR/apkleaks"
  echo "  frida-tools  : $BIN_DIR/frida"
  echo "  objection    : $BIN_DIR/objection"
  echo "  mobsfscan    : $BIN_DIR/mobsfscan"
  echo "  gplaycli     : $BIN_DIR/gplaycli"
  echo "  MobSF (Docker) : mobsf-start"
} | tee -a "$LOG_FILE"

log "----------------------------------------------------------------"
warn "Pense à lancer : source ~/.bashrc  (ou ouvrir un nouveau terminal)"
warn "pour que \$PATH, \$JAVA_HOME et \$ANDROID_SDK_ROOT soient pris en compte."
log "Log complet disponible dans : $LOG_FILE"
