#!/usr/bin/env bash
# ============================================================================
# test-androslump.sh
#
# Construit (optionnellement) l'image AndroSlump puis instancie un conteneur
# pour vérifier que l'ensemble des outils Dev/Reverse Android installés
# fonctionnent correctement.
#
# Usage:
#   ./test-androslump.sh [chemin_dockerfile] [tag_image]
#
#   ./test-androslump.sh                       # build depuis ./Dockerfile, tag androslump:test
#   ./test-androslump.sh Dockerfile.txt         # build depuis Dockerfile.txt
#   ./test-androslump.sh Dockerfile.txt monimg  # tag personnalisé
#   SKIP_BUILD=1 ./test-androslump.sh           # réutilise une image déjà buildée
#
# Codes de sortie:
#   0 = tous les tests ont réussi
#   1 = au moins un test a échoué
#   2 = échec du build de l'image
# ============================================================================

set -uo pipefail

DOCKERFILE="${1:-Dockerfile}"
IMAGE_TAG="${2:-androslump:test}"
CONTAINER_NAME="androslump-selftest-$$"

# ----------------------------------------------------------------------------
# Couleurs (désactivées si pas de TTY)
# ----------------------------------------------------------------------------
if [ -t 1 ]; then
    C_RED='\033[0;31m'; C_GREEN='\033[0;32m'; C_YELLOW='\033[0;33m'
    C_BLUE='\033[0;34m'; C_BOLD='\033[1m'; C_RESET='\033[0m'
else
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_BOLD=''; C_RESET=''
fi

log()  { echo -e "${C_BLUE}[*]${C_RESET} $*"; }
ok()   { echo -e "${C_GREEN}[OK]${C_RESET} $*"; }
warn() { echo -e "${C_YELLOW}[!]${C_RESET} $*"; }
err()  { echo -e "${C_RED}[FAIL]${C_RESET} $*"; }

cleanup() {
    docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

# ----------------------------------------------------------------------------
# 1. Build de l'image (sauf si SKIP_BUILD=1)
# ----------------------------------------------------------------------------
if [ "${SKIP_BUILD:-0}" != "1" ]; then
    if [ ! -f "${DOCKERFILE}" ]; then
        err "Dockerfile introuvable: ${DOCKERFILE}"
        exit 2
    fi
    log "Construction de l'image ${C_BOLD}${IMAGE_TAG}${C_RESET} depuis ${DOCKERFILE} (peut prendre 15-30 min)..."
    if ! docker build -f "${DOCKERFILE}" -t "${IMAGE_TAG}" .; then
        err "Le build de l'image a échoué."
        exit 2
    fi
    ok "Image construite."
else
    warn "SKIP_BUILD=1 -> build ignoré, utilisation de l'image existante ${IMAGE_TAG}"
fi

# ----------------------------------------------------------------------------
# 2. Script de tests exécuté À L'INTÉRIEUR du conteneur
#
# Chaque test:
#   - exécute une commande représentative de l'outil
#   - vérifie le code de retour et/ou la présence d'un motif attendu
#   - incrémente PASS/FAIL et alimente un résumé final
# ----------------------------------------------------------------------------
read -r -d '' INTERNAL_TEST_SCRIPT <<'INNER_EOF' || true
#!/usr/bin/env bash
set -uo pipefail

PASS=0
FAIL=0
declare -a FAILED_TESTS=()

C_RED='\033[0;31m'; C_GREEN='\033[0;32m'; C_YELLOW='\033[0;33m'; C_RESET='\033[0m'

# check_cmd <nom_lisible> <commande...>
# Réussit si la commande sort avec un code 0, 1 ou 2 (beaucoup d'outils CLI
# renvoient 1/2 pour --version/--help sans que ce soit une erreur réelle)
# ET que la sortie n'est pas vide.
check_cmd() {
    local name="$1"; shift
    local out
    if out="$("$@" 2>&1)"; then
        rc=0
    else
        rc=$?
    fi
    if [ -n "${out}" ] && { [ "$rc" -eq 0 ] || [ "$rc" -eq 1 ] || [ "$rc" -eq 2 ]; }; then
        echo -e "  ${C_GREEN}[OK]${C_RESET} ${name}  ($(echo "$out" | head -n1 | cut -c1-90))"
        PASS=$((PASS+1))
    else
        echo -e "  ${C_RED}[FAIL]${C_RESET} ${name}  (code=${rc:-?})"
        echo "$out" | sed 's/^/        /' | head -n5
        FAIL=$((FAIL+1))
        FAILED_TESTS+=("${name}")
    fi
}

# check_path <nom_lisible> <chemin>
check_path() {
    local name="$1" path="$2"
    if [ -e "$path" ]; then
        echo -e "  ${C_GREEN}[OK]${C_RESET} ${name} présent (${path})"
        PASS=$((PASS+1))
    else
        echo -e "  ${C_RED}[FAIL]${C_RESET} ${name} absent (${path})"
        FAIL=$((FAIL+1))
        FAILED_TESTS+=("${name}")
    fi
}

section() { echo; echo -e "${C_YELLOW}== $* ==${C_RESET}"; }

# ============================================================================
section "Environnement système"
check_cmd "whoami (utilisateur non-root)"        bash -c 'test "$(whoami)" = "andro" && whoami'
check_cmd "répertoire de travail"                bash -c 'test "$PWD" = "/workspace" && pwd'
check_cmd "Java (OpenJDK 21)"                     java -version
check_cmd "Python 3"                              python3 --version
check_cmd "Node.js"                               node --version
check_cmd "npm"                                   npm --version
check_cmd "git"                                   git --version

section "Android SDK"
check_path "ANDROID_HOME"                         "${ANDROID_HOME}"
check_cmd  "sdkmanager --list_installed"          sdkmanager --list_installed
check_cmd  "adb (platform-tools)"                 adb version
check_path "build-tools ${BUILD_TOOLS_VERSION:-}" "${ANDROID_HOME}/build-tools"
check_path "NDK"                                  "${ANDROID_NDK_HOME}"
check_cmd  "aapt2"                                bash -c 'find "${ANDROID_HOME}/build-tools" -name aapt2 -exec {} version \;'

section "Gradle"
check_cmd "gradle --version"                      gradle --version

section "Outils de reverse engineering Android"
check_cmd "jadx --version"                        jadx --version
check_cmd "apktool --version"                      apktool --version
check_path "dex2jar (d2j-dex2jar.sh)"              "/opt/dex2jar/d2j-dex2jar.sh"
check_cmd "apk-mitm --help"                        apk-mitm --help
if command -v apkeep >/dev/null 2>&1; then
    check_cmd "apkeep --help"                      apkeep --help
else
    echo -e "  ${C_YELLOW}[SKIP]${C_RESET} apkeep non installé (build conditionnel selon l'architecture)"
fi

section "Environnement Python de sécurité (venv)"
check_path "venv Python"                           "/opt/venv/bin/python"
check_cmd "frida --version"                        frida --version
check_cmd "objection version"                      objection version
check_cmd "mitmdump --version"                      mitmdump --version

section "Outils réseau / binaire"
check_cmd "radare2 -v"                              r2 -v
check_cmd "tshark -v"                                tshark -v
check_cmd "tcpdump --version"                        tcpdump --version
check_cmd "sqlite3 -version"                          sqlite3 -version

section "Test fonctionnel bout-en-bout: décompilation d'un APK minimal"
(
    set -e
    WORKDIR="$(mktemp -d)"
    cd "$WORKDIR"
    # Construit un APK factice minimal juste pour exercer jadx / apktool
    # sur un vrai fichier zip-based plutôt que sur --version uniquement.
    mkdir -p src/META-INF
    echo "test" > src/META-INF/MANIFEST.MF
    ( cd src && zip -qr ../dummy.apk . )
    echo "  -> apktool decode sur dummy.apk"
    apktool d -f -o out_apktool dummy.apk >/tmp/apktool_dummy.log 2>&1 && \
        echo -e "  ${C_GREEN}[OK]${C_RESET} apktool a traité un APK factice sans crasher" || \
        { echo -e "  ${C_RED}[FAIL]${C_RESET} apktool a échoué sur un APK factice"; cat /tmp/apktool_dummy.log | tail -n5 | sed 's/^/        /'; exit 1; }
) && PASS=$((PASS+1)) || { FAIL=$((FAIL+1)); FAILED_TESTS+=("apktool decode APK factice"); }

# ============================================================================
echo
echo -e "${C_YELLOW}================= RÉSUMÉ =================${C_RESET}"
echo -e "  Réussis : ${C_GREEN}${PASS}${C_RESET}"
echo -e "  Échoués : ${C_RED}${FAIL}${C_RESET}"
if [ "${FAIL}" -gt 0 ]; then
    echo -e "  ${C_RED}Tests en échec:${C_RESET}"
    for t in "${FAILED_TESTS[@]}"; do
        echo "    - $t"
    done
    exit 1
fi
exit 0
INNER_EOF

# ----------------------------------------------------------------------------
# 3. Instanciation du conteneur et exécution du script interne
# ----------------------------------------------------------------------------
log "Lancement du conteneur ${C_BOLD}${CONTAINER_NAME}${C_RESET} depuis ${IMAGE_TAG}..."

# On passe le script interne via stdin pour éviter tout montage de volume
# ou fichier intermédiaire sur l'hôte.
if docker run --rm -i \
    --name "${CONTAINER_NAME}" \
    --entrypoint /bin/bash \
    "${IMAGE_TAG}" \
    -s <<< "${INTERNAL_TEST_SCRIPT}"
then
    echo
    ok "Tous les tests ont réussi. ✅"
    exit 0
else
    RC=$?
    echo
    err "Au moins un test a échoué (code retour interne=${RC}). ❌"
    exit 1
fi
