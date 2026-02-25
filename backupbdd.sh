#!/bin/bash

# =============================================================================
# Script de sauvegarde des bases de données MySQL/MariaDB Docker
# avec upload vers 1fichier.com
# =============================================================================

# -----------------------------------------------------------------------------
# CONFIGURATION - À MODIFIER SELON VOTRE ENVIRONNEMENT
# -----------------------------------------------------------------------------

# === Configuration 1fichier.com ===
ONEFICHIER_USER="votre_email@exemple.com"
ONEFICHIER_PASS="votre_mot_de_passe"

# === Configuration MySQL/MariaDB ===
MYSQL_CONTAINER="mariadb-demo"  # Nom du conteneur Docker MySQL/MariaDB
MYSQL_ROOT_PASSWORD="rootpassword"  # Mot de passe root MySQL
MYSQL_USER="root"  # Utilisateur MySQL (root recommandé pour sauvegarder toutes les bases)

# === Configuration des chemins ===
OUTPUT_DIR="./backups"  # Répertoire de sortie pour les sauvegardes

# === Configuration du chiffrement ===
ENCRYPTION_KEY="votre_cle_de_chiffrement_securisee"  # Clé pour chiffrer les sauvegardes

# -----------------------------------------------------------------------------
# VARIABLES SYSTÈME
# -----------------------------------------------------------------------------
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
FQDN=$(hostname -f 2>/dev/null || hostname)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="${OUTPUT_DIR:-$SCRIPT_DIR/backups}"

# Création des répertoires nécessaires
mkdir -p "$OUTPUT_DIR"

# =============================================================================
# FONCTIONS 1FICHIER.COM
# =============================================================================

# Fonction de gestion des erreurs
error_exit() {
    echo "[ERREUR] $1" >&2
    exit 1
}

# Fonction de login 1fichier.com
1fichier_login() {
    local COOKIE_FILE="$1"
    local LOGIN_DATA LOGIN_RESULT SID

    # Vérifier les credentials
    if [ -z "$ONEFICHIER_USER" ] || [ "$ONEFICHIER_USER" = "votre_email@exemple.com" ]; then
        echo "[AVERTISSEMENT] Credentials 1fichier non configurés" >&2
        return 1
    fi

    # Créer le fichier cookie temporaire
    touch "$COOKIE_FILE" || return 1

    # Données de login avec session longue
    LOGIN_DATA="mail=$(printf '%s' "$ONEFICHIER_USER" | jq -sRr @uri)&pass=$(printf '%s' "$ONEFICHIER_PASS" | jq -sRr @uri)&lt=on&secure=on&Login=Login"

    # Effectuer le login
    LOGIN_RESULT=$(curl -s -c "$COOKIE_FILE" -d "$LOGIN_DATA" \
        "https://1fichier.com/login.pl") || return 1

    # Vérifier si le login a réussi
    if echo "$LOGIN_RESULT" | grep -q "error\|Invalid\|incorrect"; then
        echo "[ERREUR] Login 1fichier échoué - vérifiez vos credentials" >&2
        return 1
    fi

    # Extraire le SID du cookie
    SID=$(grep 'SID' "$COOKIE_FILE" 2>/dev/null | tail -1 | awk '{print $NF}')
    
    if [ -z "$SID" ]; then
        echo "[ERREUR] Impossible d'extraire le SID" >&2
        return 1
    fi

    echo "[INFO] Login 1fichier réussi (SID: ${SID:0:10}...)"
    return 0
}

# Fonction d'upload 1fichier.com
1fichier_upload() {
    local FILE="$1"
    local COOKIE_FILE="/tmp/1fichier_cookie_${TIMESTAMP}.txt"
    local JSON UPLOADURL S_ID RESPONSE DOWNLOAD_ID REMOVE_ID DOMAIN_ID

    # Vérifier que le fichier existe
    if [ ! -f "$FILE" ]; then
        echo "[ERREUR] Fichier à uploader introuvable: $FILE" >&2
        return 1
    fi

    # Vérifier que le fichier n'est pas vide
    if [ ! -s "$FILE" ]; then
        echo "[ERREUR] Le fichier de sauvegarde est vide" >&2
        return 1
    fi

    # Login
    if ! 1fichier_login "$COOKIE_FILE"; then
        echo "[AVERTISSEMENT] Upload 1fichier ignoré (login échoué)" >&2
        rm -f "$COOKIE_FILE"
        return 1
    fi

    # Obtenir le serveur d'upload via l'API
    echo "[INFO] Récupération du serveur d'upload..."
    JSON=$(curl -s -X POST \
        -H "Content-Type: application/json" \
        'https://api.1fichier.com/v1/upload/get_upload_server.cgi')

    UPLOADURL=$(echo "$JSON" | grep -o '"url":"[^"]*"' | cut -d'"' -f4)
    S_ID=$(echo "$JSON" | grep -o '"id":"[^"]*"' | cut -d'"' -f4)

    if [ -z "$UPLOADURL" ]; then
        echo "[AVERTISSEMENT] Serveur d'upload non obtenu, utilisation du serveur par défaut" >&2
        UPLOADURL='up2.1fichier.com'
    fi

    if [ -z "$S_ID" ]; then
        S_ID=$(openssl rand -hex 8)
        echo "[INFO] ID de session généré: $S_ID"
    fi

    UPLOADURL="https://${UPLOADURL}/upload.cgi?id=${S_ID}"
    echo "[INFO] Upload vers: $UPLOADURL"

    # Upload du fichier
    echo "[INFO] Upload en cours (cela peut prendre du temps)..."
    RESPONSE=$(curl -s -b "$COOKIE_FILE" \
        -F "file[]=@$FILE" \
        -F "domain=0" \
        -F "did=0" \
        -F "ssl_on=on" \
        "$UPLOADURL") || {
        echo "[ERREUR] Échec de l'upload" >&2
        rm -f "$COOKIE_FILE"
        return 1
    }

    # Finaliser l'upload
    echo "[INFO] Finalisation de l'upload..."
    RESPONSE=$(curl -s --header 'EXPORT:1' -b "$COOKIE_FILE" \
        "https://${UPLOADURL%%/*}/end.pl?xid=$S_ID") || {
        echo "[ERREUR] Échec de la finalisation" >&2
        rm -f "$COOKIE_FILE"
        return 1
    }

    # Parser la réponse: filename;filesize;dlid;rmid,domain;??
    IFS=";" read -r _ _ DOWNLOAD_ID REMOVE_ID DOMAIN_ID _ <<< "$RESPONSE"

    # Tableau des domaines 1fichier
    local -a DOMAIN_STR=('1fichier.com' 'alterupload.com' 'cjoint.net' 'desfichiers.com' \
        'dfichiers.com' 'megadl.fr' 'mesfichiers.net' 'piecejointe.net' 'pjointe.com' \
        'tenvoi.com' 'dl4free.com')

    if [[ $DOMAIN_ID -gt 10 || $DOMAIN_ID -lt 0 ]]; then
        DOMAIN_ID=0
    fi

    local DOMAIN=${DOMAIN_STR[$DOMAIN_ID]}
    
    # Afficher les URLs
    echo ""
    echo "=== UPLOAD RÉUSSI ==="
    echo "Téléchargement: https://${DOMAIN}/${DOWNLOAD_ID}"
    echo "Suppression: https://${DOMAIN}/remove/${DOWNLOAD_ID}/${REMOVE_ID}"
    echo "===================="
    echo ""

    # Nettoyer le cookie
    rm -f "$COOKIE_FILE"

    # Retourner les URLs
    echo "https://${DOMAIN}/${DOWNLOAD_ID}"
    echo "https://${DOMAIN}/remove/${DOWNLOAD_ID}/${REMOVE_ID}"
    
    return 0
}

# =============================================================================
# FONCTIONS DE SAUVEGARDE MYSQL/MARIADB
# =============================================================================

# Fonction pour sauvegarder une base de données spécifique
backup_single_database() {
    local DB_NAME="$1"
    local BACKUP_FILE="$2"
    
    echo "[INFO] Sauvegarde de la base '$DB_NAME'..."
    
    # Utiliser docker exec pour exécuter mysqldump dans le conteneur
    if docker exec "$MYSQL_CONTAINER" mysqldump \
        -u "$MYSQL_USER" \
        -p"$MYSQL_ROOT_PASSWORD" \
        --single-transaction \
        --routines \
        --triggers \
        --databases "$DB_NAME" > "$BACKUP_FILE" 2>/dev/null; then
        
        # Vérifier que le fichier n'est pas vide
        if [ -s "$BACKUP_FILE" ]; then
            local SIZE=$(du -sh "$BACKUP_FILE" | cut -f1)
            echo "[OK] Base '$DB_NAME' sauvegardée ($SIZE)"
            return 0
        else
            echo "[ERREUR] Fichier de sauvegarde vide pour '$DB_NAME'" >&2
            rm -f "$BACKUP_FILE"
            return 1
        fi
    else
        echo "[ERREUR] Échec de mysqldump pour '$DB_NAME'" >&2
        rm -f "$BACKUP_FILE"
        return 1
    fi
}

# Fonction pour sauvegarder toutes les bases de données
backup_all_databases() {
    local ALL_BACKUP_FILE="$1"
    
    echo "[INFO] Sauvegarde de toutes les bases de données..."
    
    # Utiliser docker exec pour exécuter mysqldump avec --all-databases
    if docker exec "$MYSQL_CONTAINER" mysqldump \
        -u "$MYSQL_USER" \
        -p"$MYSQL_ROOT_PASSWORD" \
        --all-databases \
        --single-transaction \
        --routines \
        --triggers \
        --events \
        --add-drop-database > "$ALL_BACKUP_FILE" 2>/dev/null; then
        
        # Vérifier que le fichier n'est pas vide
        if [ -s "$ALL_BACKUP_FILE" ]; then
            local SIZE=$(du -sh "$ALL_BACKUP_FILE" | cut -f1)
            echo "[OK] Toutes les bases sauvegardées ($SIZE)"
            return 0
        else
            echo "[ERREUR] Fichier de sauvegarde complet vide" >&2
            rm -f "$ALL_BACKUP_FILE"
            return 1
        fi
    else
        echo "[ERREUR] Échec de mysqldump --all-databases" >&2
        rm -f "$ALL_BACKUP_FILE"
        return 1
    fi
}

# Fonction pour lister toutes les bases de données
list_databases() {
    docker exec "$MYSQL_CONTAINER" mysql \
        -u "$MYSQL_USER" \
        -p"$MYSQL_ROOT_PASSWORD" \
        -e "SHOW DATABASES WHERE \`Database\` NOT IN ('information_schema', 'performance_schema', 'mysql', 'sys');" \
        2>/dev/null | tail -n +2
}

# Fonction pour compresser et chiffrer une sauvegarde
compress_and_encrypt() {
    local INPUT_FILE="$1"
    local OUTPUT_FILE="$2"
    
    # Compresser avec gzip
    echo "[INFO] Compression..."
    if ! gzip -c "$INPUT_FILE" > "${INPUT_FILE}.gz"; then
        echo "[ERREUR] Échec de la compression" >&2
        return 1
    fi
    
    # Chiffrer avec OpenSSL
    echo "[INFO] Chiffrement..."
    if openssl enc -aes-256-cbc -salt -in "${INPUT_FILE}.gz" -out "$OUTPUT_FILE" -k "$ENCRYPTION_KEY" -pbkdf2; then
        rm -f "${INPUT_FILE}.gz"
        local SIZE=$(du -sh "$OUTPUT_FILE" | cut -f1)
        echo "[OK] Fichier chiffré créé ($SIZE)"
        return 0
    else
        echo "[ERREUR] Échec du chiffrement" >&2
        return 1
    fi
}

# =============================================================================
# VÉRIFICATIONS PRÉLIMINAIRES
# =============================================================================

echo "======================================================================"
echo "  SAUVEGARDE MYSQL/MARIADB - $TIMESTAMP"
echo "  Serveur: $FQDN"
echo "======================================================================"
echo ""

# Vérifier que Docker est installé
if ! command -v docker &> /dev/null; then
    error_exit "Docker n'est pas installé sur ce système"
fi

# Vérifier que Docker est en cours d'exécution
if ! docker info &> /dev/null; then
    error_exit "Docker n'est pas en cours d'exécution ou vous n'avez pas les permissions"
fi

# Vérifier que le conteneur MySQL existe et est en cours d'exécution
if ! docker ps --format "{{.Names}}" | grep -q "^${MYSQL_CONTAINER}$"; then
    echo "[ERREUR] Conteneur '$MYSQL_CONTAINER' non trouvé ou non démarré"
    echo "[INFO] Conteneurs disponibles:"
    docker ps --format "  - {{.Names}} ({{.Image}})"
    exit 1
fi

echo "[OK] Conteneur MySQL trouvé: $MYSQL_CONTAINER"
echo "[OK] Répertoire de sauvegarde: $OUTPUT_DIR"
echo ""

# =============================================================================
# SAUVEGARDE DES BASES DE DONNÉES
# =============================================================================

# Initialiser le tableau JSON pour les résultats
declare -a BACKUP_RESULTS

# Option 1: Sauvegarder toutes les bases dans un seul fichier (recommandé)
echo "----------------------------------------------------------------------"
echo "SAUVEGARDE COMPLÈTE DE TOUTES LES BASES"
echo "----------------------------------------------------------------------"

ALL_DB_FILE="$OUTPUT_DIR/all_databases_${FQDN}_${TIMESTAMP}.sql"
ALL_DB_ENCRYPTED="$OUTPUT_DIR/all_databases_${FQDN}_${TIMESTAMP}.sql.gz.enc"

if backup_all_databases "$ALL_DB_FILE"; then
    if compress_and_encrypt "$ALL_DB_FILE" "$ALL_DB_ENCRYPTED"; then
        rm -f "$ALL_DB_FILE"
        
        # Upload vers 1fichier
        echo "[INFO] Upload vers 1fichier.com..."
        if UPLOAD_OUTPUT=$(1fichier_upload "$ALL_DB_ENCRYPTED" 2>&1); then
            DOWNLOAD_URL=$(echo "$UPLOAD_OUTPUT" | grep "^https://" | head -1)
            REMOVE_URL=$(echo "$UPLOAD_OUTPUT" | grep "^https://" | tail -1)
            
            BACKUP_RESULTS+=("{\"type\":\"all_databases\",\"file\":\"$(basename "$ALL_DB_ENCRYPTED")\",\"download_url\":\"$DOWNLOAD_URL\",\"remove_url\":\"$REMOVE_URL\",\"status\":\"success\"}")
            
            # Nettoyer le fichier local après upload réussi
            rm -f "$ALL_DB_ENCRYPTED"
            echo "[OK] Sauvegarde complète uploadée et nettoyée"
        else
            echo "[AVERTISSEMENT] Upload échoué, fichier conservé localement"
            BACKUP_RESULTS+=("{\"type\":\"all_databases\",\"file\":\"$(basename "$ALL_DB_ENCRYPTED")\",\"status\":\"local_only\",\"path\":\"$ALL_DB_ENCRYPTED\"}")
        fi
    else
        echo "[ERREUR] Compression/chiffrement échouée"
        BACKUP_RESULTS+=("{\"type\":\"all_databases\",\"status\":\"failed\",\"error\":\"compression_failed\"}")
    fi
else
    echo "[ERREUR] Sauvegarde complète échouée"
    BACKUP_RESULTS+=("{\"type\":\"all_databases\",\"status\":\"failed\",\"error\":\"backup_failed\"}")
fi

echo ""

# Option 2: Sauvegarder chaque base individuellement
echo "----------------------------------------------------------------------"
echo "SAUVEGARDE INDIVIDUELLE DES BASES"
echo "----------------------------------------------------------------------"

DB_LIST=$(list_databases)
if [ -z "$DB_LIST" ]; then
    echo "[AVERTISSEMENT] Aucune base de données utilisateur trouvée"
else
    for DB_NAME in $DB_LIST; do
        echo ""
        echo "→ Traitement de la base: $DB_NAME"
        
        DB_FILE="$OUTPUT_DIR/${DB_NAME}_${FQDN}_${TIMESTAMP}.sql"
        DB_ENCRYPTED="$OUTPUT_DIR/${DB_NAME}_${FQDN}_${TIMESTAMP}.sql.gz.enc"
        
        if backup_single_database "$DB_NAME" "$DB_FILE"; then
            if compress_and_encrypt "$DB_FILE" "$DB_ENCRYPTED"; then
                rm -f "$DB_FILE"
                
                # Upload vers 1fichier
                echo "[INFO] Upload vers 1fichier.com..."
                if UPLOAD_OUTPUT=$(1fichier_upload "$DB_ENCRYPTED" 2>&1); then
                    DOWNLOAD_URL=$(echo "$UPLOAD_OUTPUT" | grep "^https://" | head -1)
                    REMOVE_URL=$(echo "$UPLOAD_OUTPUT" | grep "^https://" | tail -1)
                    
                    BACKUP_RESULTS+=("{\"type\":\"single_database\",\"database\":\"$DB_NAME\",\"download_url\":\"$DOWNLOAD_URL\",\"remove_url\":\"$REMOVE_URL\",\"status\":\"success\"}")
                    
                    rm -f "$DB_ENCRYPTED"
                    echo "[OK] Base '$DB_NAME' uploadée et nettoyée"
                else
                    echo "[AVERTISSEMENT] Upload échoué pour '$DB_NAME', fichier conservé"
                    BACKUP_RESULTS+=("{\"type\":\"single_database\",\"database\":\"$DB_NAME\",\"file\":\"$(basename "$DB_ENCRYPTED")\",\"status\":\"local_only\"}")
                fi
            else
                echo "[ERREUR] Compression échouée pour '$DB_NAME'"
                BACKUP_RESULTS+=("{\"type\":\"single_database\",\"database\":\"$DB_NAME\",\"status\":\"failed\",\"error\":\"compression_failed\"}")
            fi
        else
            echo "[ERREUR] Sauvegarde échouée pour '$DB_NAME'"
            BACKUP_RESULTS+=("{\"type\":\"single_database\",\"database\":\"$DB_NAME\",\"status\":\"failed\",\"error\":\"backup_failed\"}")
        fi
    done
fi

# =============================================================================
# RÉSULTATS
# =============================================================================

echo ""
echo "======================================================================"
echo "  RÉSULTATS DE LA SAUVEGARDE"
echo "======================================================================"
echo ""

# Construire le JSON final
echo "{"
echo "  \"timestamp\": \"$TIMESTAMP\","
echo "  \"server\": \"$FQDN\","
echo "  \"mysql_container\": \"$MYSQL_CONTAINER\","
echo "  \"backups\": ["

# Afficher les résultats
for i in "${!BACKUP_RESULTS[@]}"; do
    if [ $i -lt $((${#BACKUP_RESULTS[@]} - 1)) ]; then
        echo "    ${BACKUP_RESULTS[$i]},"
    else
        echo "    ${BACKUP_RESULTS[$i]}"
    fi
done

echo "  ]"
echo "}"

echo ""
echo "======================================================================"
echo "  SAUVEGARDE TERMINÉE"
echo "======================================================================"

# Nettoyage des fichiers temporaires
rm -f /tmp/1fichier_cookie_*.txt

exit 0
