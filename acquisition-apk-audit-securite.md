# Acquisition d'APK Android pour audit de sécurité — Guide enrichi

Ce document reprend et développe une synthèse existante sur les méthodes de récupération de paquets Android (APK/AAB) en vue d'un audit de sécurité ou de conformité. L'objectif est de fournir, pour chaque méthode, le *pourquoi*, le *comment*, et les pièges à éviter — plus quelques sections absentes du document d'origine (cadre légal, vérification d'intégrité, gestion des Split APK, environnement d'analyse, checklist de conformité).

---

## 0. Principe général : pourquoi ne pas extraire depuis son propre téléphone ?

Le document d'origine mentionne cette pratique en passant, mais elle mérite d'être justifiée :

- **Reproductibilité** : un APK extrait d'un téléphone physique dépend de l'état de ce téléphone (version OS, patchs, modifications éventuelles). Un pipeline d'audit doit pouvoir être rejoué à l'identique par un autre analyste.
- **Intégrité** : sur un device rooté ou avec un bootloader déverrouillé, rien ne garantit que l'APK en mémoire n'a pas été altéré (repackaging silencieux, injection de Frida gadget oubliée, etc.).
- **Traçabilité légale** : dans un audit de conformité, il faut pouvoir documenter *la provenance exacte* du binaire testé (source, date, hash, version). Un émulateur + ADB avec le Play Store officiel offre cette traçabilité nativement.

C'est pour ces raisons que les méthodes 1, 2 et 4 (émulateur+ADB, APKMirror, Aurora Store) sont considérées comme les plus fiables.

---

## 1. Google Play via émulateur Android + ADB ⭐⭐⭐⭐⭐

### Détail technique
Un émulateur AVD (Android Virtual Device) avec les Google APIs/Play Store installées se comporte comme un vrai device auprès des serveurs Google. L'app est donc livrée avec :
- sa signature originale,
- ses ressources complètes,
- son découpage en Split APK si l'éditeur l'a publié en AAB (Android App Bundle).

### Procédure complète

```bash
# Lister les paquets installés
adb shell pm list packages

# Localiser le ou les chemins d'installation
adb shell pm path com.example.app
```

Si l'app est un Split APK, la commande renvoie plusieurs lignes :
```
package:/data/app/~~xxxx/base.apk
package:/data/app/~~xxxx/split_config.arm64_v8a.apk
package:/data/app/~~xxxx/split_config.fr.apk
package:/data/app/~~xxxx/split_config.xxhdpi.apk
```

Il faut alors **tout récupérer** :
```bash
adb pull /data/app/~~xxxx/base.apk
adb pull /data/app/~~xxxx/split_config.arm64_v8a.apk
adb pull /data/app/~~xxxx/split_config.fr.apk
adb pull /data/app/~~xxxx/split_config.xxhdpi.apk
```

Ou plus simplement, en une commande qui automatise la récupération de tous les splits :
```bash
adb shell pm path com.example.app | sed 's/package://' | tr -d '\r' | \
  while read -r path; do adb pull "$path"; done
```

### Points d'attention
- Certains émulateurs (Genymotion, images AOSP sans Play Services) n'ont pas accès au Play Store réel — préférer un AVD avec image *Google Play* (icône avec le logo Play dans le gestionnaire d'AVD).
- Le compte Google utilisé sur l'émulateur doit être un compte dédié à l'audit, pas un compte personnel (traçabilité, cloisonnement).
- Certaines applications bancaires/sensibles détectent l'environnement émulé (SafetyNet/Play Integrity) et refusent de s'installer ou de démarrer — dans ce cas il faut basculer vers un device physique de test.

---

## 2. APKMirror ⭐⭐⭐⭐⭐

Dépôt tenu par l'équipe d'APKMirror (liée à Android Police), avec une réputation de fiabilité dans la communauté sécurité.

Points forts à détailler :
- **Historique complet des versions** : essentiel pour l'analyse différentielle (comparer la version *n* et *n-1* pour identifier un correctif de vulnérabilité).
- **Vérification de signature affichée** : APKMirror publie le hash SHA-256 du certificat de signature, ce qui permet de vérifier que l'APK téléchargé correspond bien au développeur officiel (voir section 13 ci-dessous).
- **Support des Split APK / APK Bundles** packagés en `.apkm` (nécessite APKMirror Installer ou un outil comme APKEditor pour les recombiner).

---

## 3. APKPure

Similaire à APKMirror dans la philosophie, avec un format propriétaire `.xapk` (une archive zip contenant le base APK + les splits + parfois des données OBB).

⚠️ Point de vigilance à ajouter : APKPure a par le passé été impliqué dans des incidents de distribution d'APK modifiés/infectés (cas documenté en 2021 où le client APKPure lui-même contenait un trojan dans une version). Pour un audit de sécurité sérieux, il est recommandé de systématiquement vérifier le hash de signature après téléchargement, quelle que soit la source, y compris APKMirror et APKPure.

---

## 4. Aurora Store ⭐⭐⭐⭐⭐

### Fonctionnement
Aurora Store est un client FOSS (F-Droid) qui réimplémente le protocole du Play Store côté client, en utilisant soit un compte Google anonyme fourni par le service, soit un compte personnel (login classique, déconseillé pour l'anonymat).

### Avantages pour l'audit
- Peut tourner directement sur l'émulateur ou sur un device de test, ce qui simplifie le pipeline (pas besoin de connecter un vrai compte Google).
- Permet le téléchargement direct du `.apk` sans passer par l'installation, via le bouton "Télécharger" plutôt que "Installer" — pratique pour scripter la récupération sans polluer l'environnement de test.
- Supporte le téléchargement de versions spécifiques dans certains cas (selon la disponibilité côté Play Store).

---

## 5. Outils CLI — gplaycli et alternatives

À enrichir avec plus de contexte sur l'écosystème :

| Outil | Langage | Particularité |
|---|---|---|
| `gplaycli` | Python | Le plus mature, gère l'auth via token AAS (`aas_token`), supporte le split APK |
| `googleplay-api` (python-gplayapi) | Python | Bibliothèque bas niveau utilisée par gplaycli et Aurora |
| `apkeep` | Rust | Alternative moderne, supporte aussi F-Droid et APKPure comme sources, très rapide, un seul binaire statique |

Exemple avec `apkeep` (souvent plus simple à mettre en place dans un pipeline CI) :
```bash
apkeep -a com.whatsapp -d google-play -e ton_email@gmail.com -t AAS_TOKEN ./output/
```

L'obtention du token AAS (`aas_token`) se fait via une authentification OAuth Google unique, réutilisable ensuite sans re-saisir de mot de passe — utile pour l'automatisation, mais à traiter comme un secret (à ne jamais committer dans un dépôt).

---

## 6. Raccoon (et Raccoon4)

Point à corriger/mettre à jour : le projet original **Raccoon** est peu maintenu depuis plusieurs années. Il existe un fork actif, **Raccoon4**, qui corrige des problèmes de compatibilité avec les évolutions récentes du protocole Play Store. Pour un usage en 2026, privilégier Raccoon4 ou basculer sur Aurora Store/apkeep qui sont plus activement maintenus.

---

## 7. Extraction depuis un device Android (physique)

À utiliser en dernier recours, typiquement pour :
- des applications retirées du Play Store,
- des applications de pré-installation constructeur (OEM apps) non disponibles ailleurs,
- des applications privées (sideload only, distribution interne entreprise).

```bash
adb shell pm path com.example.app
adb pull /data/app/~~xxxx/base.apk
```

Sur un device non-rooté, cette méthode fonctionne car `/data/app` reste accessible en lecture via `adb pull` pour les paquets installés par l'utilisateur (contrairement à `/data/data` qui nécessite root). Sur Android 11+, il peut être nécessaire d'utiliser `adb backup` ou de passer par un gestionnaire de fichiers avec droits root si l'app a des protections spécifiques.

---

## 8. Extraction locale via applications tierces (ML Manager, APK Extractor…)

À noter : ces apps (ML Manager, APK Extractor, Total Commander avec plugin APK) réalisent en interne la même opération que `adb pull`, mais depuis le device lui-même sans passer par un poste de travail. Utile pour un audit de terrain rapide sans setup ADB, mais moins traçable — l'APK extrait doit ensuite être transféré et son hash documenté manuellement.

---

## 9. AAB (Android App Bundle) et reconstruction

Section à détailler significativement, car c'est un point technique dense.

### Pourquoi les éditeurs publient en AAB
Depuis août 2021, Google impose l'AAB comme format de publication par défaut pour les nouvelles apps sur le Play Store. L'AAB n'est **jamais installé tel quel** sur un device — Google le transforme côté serveur en un ensemble de Split APK optimisés pour la configuration exacte du device demandeur (architecture CPU, densité d'écran, langue).

### Structure d'un déploiement Split APK
```
base.apk                    → code + ressources communes
split_config.arm64_v8a.apk  → bibliothèques natives pour cette architecture
split_config.xxhdpi.apk     → ressources graphiques pour cette densité d'écran
split_config.fr.apk         → ressources de langue française
```

### Outils de reconstruction
- **bundletool** (outil officiel Google) : permet de générer un `.apks` universel à partir d'un `.aab`, utile si on possède déjà le bundle (ex. build interne à auditer avant publication).
  ```bash
  bundletool build-apks --bundle=app.aab --output=app.apks --mode=universal
  bundletool install-apks --apks=app.apks
  ```
- **APKEditor** : plus orienté vers la manipulation d'APK/Split APK déjà téléchargés (fusion de splits en un seul APK "monolithique" pour faciliter la décompilation avec un seul fichier).
  ```bash
  java -jar APKEditor.jar m -i ./splits_folder -o merged.apk
  ```
- **SAI (Split APK Installer)** : utile côté device Android pour installer directement un ensemble de splits sans passer par un PC.

### Implication pour l'audit
Un audit sérieux doit décider tôt s'il travaille sur les splits séparément (fidèle à ce qui tourne réellement) ou sur un APK fusionné (plus simple à décompiler en un bloc, mais introduit une étape de transformation qu'il faut documenter dans le rapport de conformité).

---

## 10. Accès direct aux serveurs Google (API Play Store bas niveau)

Cette méthode correspond à ce qu'implémentent en interne gplaycli/Aurora/apkeep : usage du protocole protobuf propriétaire de Google Play (`googleapis.market` endpoints), avec un jeton d'authentification `aas_token` obtenu via un flux OAuth *device*.

Cas d'usage réel : construire un pipeline d'audit automatisé qui surveille en continu les nouvelles versions publiées d'un panel d'applications tierces autorisées en entreprise (BYOD, MDM) et déclenche une ré-analyse à chaque mise à jour. C'est plus complexe à maintenir (le protocole n'est pas documenté officiellement et change de temps en temps), mais c'est la brique de base de tous les outils listés en section 5.

---

## 11. Corpus de recherche (VirusTotal, AndroZoo, Malware Zoo)

À enrichir avec les conditions d'accès réelles :

- **AndroZoo** (Université du Luxembourg) : accès sur demande via un formulaire académique/recherche, nécessite de justifier l'usage (nom, affiliation, projet). Fournit un CSV de métadonnées (SHA256, taille, date, dex_date, marchés d'origine) permettant de sélectionner un sous-ensemble précis avant téléchargement en masse via API clé.
- **VirusTotal** : utile en complément, pas comme source primaire de téléchargement d'APK "propres" — plutôt pour vérifier si un hash d'APK déjà obtenu est connu comme malveillant par les moteurs AV partenaires, et pour retrouver des échantillons déjà soumis par la communauté (nécessite un compte Premium pour le download en masse).
- **Koodous** : plateforme collaborative orientée spécifiquement Android, avec analyse communautaire et YARA rules, moins connue mais pertinente pour du threat hunting mobile.

---

## 12. Récupération d'une version précise (audit différentiel)

Ce point mérite d'être relié à une méthodologie concrète :

1. Récupérer la version *n* (actuelle) et la version *n-1* (précédente) depuis APKMirror.
2. Décompiler les deux avec `apktool` (mode ressources) et `jadx` (mode code) dans deux dossiers séparés.
3. Utiliser un `diff` récursif (`diff -rq dossier_n-1 dossier_n`) pour lister les fichiers modifiés.
4. Concentrer l'analyse manuelle sur les fichiers touchés — particulièrement utile pour repérer un correctif silencieux de vulnérabilité (l'éditeur corrige sans changelog explicite) ou une régression de sécurité introduite par une nouvelle fonctionnalité.

---

## 13. Vérification d'intégrité et de signature *(section ajoutée)*

Étape indispensable et pourtant absente du document d'origine : avant toute décompilation, vérifier que l'APK n'a pas été altéré par rapport à la publication officielle.

```bash
# Hash du fichier téléchargé
sha256sum app.apk

# Extraction et vérification du certificat de signature
apksigner verify --print-certs app.apk

# Alternative avec keytool sur le certificat extrait
unzip -p app.apk META-INF/*.RSA | keytool -printcert
```

Comparer ensuite le hash du certificat (empreinte SHA-256 du certificat, **pas** le hash du fichier APK lui-même, qui change à chaque version) avec celui publié par la source de confiance (APKMirror l'affiche systématiquement, tout comme le site officiel de l'éditeur pour certaines apps).

Un certificat de signature qui diffère entre deux sources différentes pour la même application est un signal fort de repackaging malveillant.

---

## 14. Environnement d'analyse et cloisonnement *(section ajoutée)*

Pour un audit de conformité rigoureux, l'environnement d'exécution mérite d'être spécifié :

- **Émulateur dédié isolé du réseau de production** : VLAN ou réseau d'analyse séparé, sans accès aux ressources internes sensibles, pour limiter l'impact si l'app s'avère malveillante ou tente une exfiltration.
- **Proxy d'interception** (Burp Suite / mitmproxy) configuré en amont pour capturer le trafic réseau pendant l'analyse dynamique — utile pour vérifier le pinning TLS et les endpoints contactés.
- **Snapshot de l'émulateur avant/après** installation, pour permettre un rollback rapide et une comparaison d'état du filesystem si besoin (détection de fichiers déposés en dehors du sandbox applicatif).
- Device physique de test dédié (factory reset entre deux audits) si l'application détecte et bloque les émulateurs — à isoler du même réseau que la production.

---

## 15. Cadre légal et éthique *(section ajoutée)*

Point important à ne pas négliger dans un contexte DSI :

- Le téléchargement d'un APK depuis le Play Store via un compte détourné de son usage normal (gplaycli, Aurora avec compte personnel) est généralement toléré pour un usage d'analyse individuelle, mais reste soumis aux conditions d'utilisation de Google Play — à ne pas industrialiser à grande échelle sans accord.
- La décompilation à des fins d'audit de sécurité (recherche de vulnérabilités, vérification de conformité) est en général couverte par les exceptions d'interopérabilité et de sécurité dans plusieurs juridictions (dont la France, via l'article L122-6-1 du Code de la propriété intellectuelle pour l'interopérabilité — à faire valider par le service juridique selon le contexte exact et la finalité).
- Pour un **audit de conformité interne** (avant déploiement d'une app tierce sur le parc), documenter systématiquement : source du binaire, date de récupération, hash, finalité de l'analyse, durée de conservation de l'échantillon. Cela sécurise la démarche vis-à-vis de l'éditeur en cas de contestation.
- Ne jamais republier ou redistribuer les APK récupérés — l'usage doit rester strictement interne à l'audit.

---

## 16. Outils complémentaires à considérer *(section ajoutée)*

En plus de MobSF/Frida/Objection déjà cités dans le document d'origine :

| Outil | Rôle |
|---|---|
| **Quark-Engine** | Moteur de scoring de comportements suspects basé sur des règles, utile pour un premier tri automatisé avant analyse manuelle |
| **APKLeaks** | Recherche automatisée de secrets/clés API/endpoints codés en dur dans le code décompilé |
| **Androguard** | Bibliothèque Python bas niveau pour scripter l'analyse statique (permissions, structure DEX, graphe d'appels) — sous-jacente à beaucoup d'outils listés ici |
| **Exodus Privacy** | Détection de trackers publicitaires/analytics embarqués, pertinent pour un volet RGPD de l'audit |
| **nuclei + templates mobile** | Utile pour la partie test des endpoints backend découverts pendant l'analyse dynamique |

---

## 17. Grille de conformité suggérée (mapping OWASP MASVS) *(section ajoutée)*

Pour structurer le livrable final en cohérence avec un référentiel reconnu plutôt qu'une liste ad hoc :

- **MASVS-STORAGE** : données sensibles stockées en clair (SharedPreferences, SQLite, fichiers externes) ?
- **MASVS-CRYPTO** : usage d'algorithmes obsolètes, clés codées en dur, mauvaise gestion du keystore Android ?
- **MASVS-AUTH** : gestion des sessions, biométrie, stockage des tokens ?
- **MASVS-NETWORK** : pinning TLS, validation de certificat, endpoints en clair ?
- **MASVS-PLATFORM** : composants exportés (activities/services/broadcast receivers), permissions excessives, WebView mal configurée (JS bridge exposé) ?
- **MASVS-CODE** : obfuscation/anti-tampering, détection root/émulateur, intégrité du code ?
- **MASVS-RESILIENCE** : capacité de l'app à résister à l'instrumentation dynamique (Frida detection, SSL re-pinning bypass) ?

Faire correspondre chaque finding de l'analyse MobSF/Ghidra/Frida à une catégorie MASVS donne un rapport de conformité directement exploitable et comparable d'une application à l'autre — pertinent si l'objectif est d'auditer plusieurs apps du parc de façon homogène.

---

## Pipeline global mis à jour

```
Sélection de la source (émulateur+ADB / APKMirror / Aurora / apkeep)
        │
        ▼
Téléchargement (base.apk + splits si applicable)
        │
        ▼
Vérification d'intégrité (hash + certificat de signature)
        │
        ▼
   ┌────┴────┐
   ▼         ▼
apktool     jadx
(ressources) (code Java/Kotlin)
   │         │
   ▼         ▼
Analyse statique automatisée (MobSF, Quark-Engine, APKLeaks, Androguard)
        │
        ▼
Analyse des bibliothèques natives (.so) — Ghidra / Binary Ninja / IDA
        │
        ▼
Analyse dynamique en environnement cloisonné — Frida / Objection / proxy d'interception
        │
        ▼
Mapping des findings sur grille MASVS
        │
        ▼
Rapport de conformité sécurité (source, hash, versions, findings, criticité)
```

---

