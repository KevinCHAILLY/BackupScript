# 🐳 Docker MariaDB - Base de données d'exemple

Ce projet configure un environnement Docker avec MariaDB et une base de données d'exemple contenant des tables pour un système de e-commerce.

## 📁 Structure du projet

```
.
├── docker-compose.yml      # Configuration Docker
├── init/
│   └── 01-init.sql        # Script d'initialisation SQL
└── README_DOCKER_MARIADB.md  # Ce fichier
```

## 🚀 Démarrage rapide

### 1. Démarrer le conteneur

```bash
docker-compose up -d
```

Le conteneur va :
- Télécharger l'image MariaDB
- Créer la base de données `demo_db`
- Exécuter le script SQL d'initialisation
- Créer les tables et insérer les données d'exemple

### 2. Vérifier que tout fonctionne

```bash
# Voir les logs
docker-compose logs -f mariadb

# Vérifier l'état du conteneur
docker-compose ps
```

### 3. Se connecter à la base de données

#### Via Docker :
```bash
# Connexion en root
docker exec -it mariadb-demo mariadb -u root -p
# Mot de passe : rootpassword

# Connexion avec l'utilisateur demo
docker exec -it mariadb-demo mariadb -u demo_user -p demo_db
# Mot de passe : demo_password
```

#### Via un client externe (DBeaver, MySQL Workbench, etc.) :
- **Hôte** : `localhost`
- **Port** : `3306`
- **Base de données** : `demo_db`
- **Utilisateur** : `demo_user`
- **Mot de passe** : `demo_password`

## 📊 Schéma de la base de données

### Tables créées :

| Table | Description |
|-------|-------------|
| `utilisateurs` | Clients avec leurs informations personnelles |
| `categories` | Catégories de produits |
| `produits` | Produits avec prix et stock |
| `commandes` | Commandes des clients |
| `details_commande` | Lignes de détail pour chaque commande |

### Relations :
- `produits` → `categories` (clé étrangère)
- `commandes` → `utilisateurs` (clé étrangère)
- `details_commande` → `commandes` & `produits` (clés étrangères)

## 👥 Utilisateurs créés

| Utilisateur | Mot de passe | Privilèges |
|-------------|--------------|------------|
| `root` | `rootpassword` | Tous les privilèges |
| `demo_user` | `demo_password` | Tous les privilèges sur `demo_db` |
| `lecture_user` | `lecture_pass` | Lecture seule sur `demo_db` |

## 📝 Exemples de requêtes

```sql
-- Liste des utilisateurs
SELECT * FROM utilisateurs;

-- Produits avec leur catégorie
SELECT p.nom, p.prix, c.nom AS categorie
FROM produits p
JOIN categories c ON p.categorie_id = c.id;

-- Commandes d'un utilisateur avec détails
SELECT 
    u.nom, u.prenom,
    cmd.id AS commande_id,
    cmd.statut,
    cmd.montant_total
FROM commandes cmd
JOIN utilisateurs u ON cmd.utilisateur_id = u.id
WHERE u.email = 'marie.dupont@email.com';

-- Top 5 des produits les plus commandés
SELECT 
    p.nom,
    SUM(dc.quantite) AS total_vendu
FROM details_commande dc
JOIN produits p ON dc.produit_id = p.id
GROUP BY p.id
ORDER BY total_vendu DESC
LIMIT 5;
```

## 🔧 Commandes utiles

```bash
# Arrêter le conteneur
docker-compose down

# Arrêter et supprimer les volumes (données)
docker-compose down -v

# Redémarrer le conteneur
docker-compose restart

# Accéder au shell du conteneur
docker exec -it mariadb-demo bash

# Sauvegarder la base de données
docker exec mariadb-demo mysqldump -u root -prootpassword demo_db > backup.sql

# Restaurer la base de données
docker exec -i mariadb-demo mysql -u root -prootpassword demo_db < backup.sql
```

## 🌐 Ports exposés

- `3306` : Port MySQL/MariaDB standard

## 💾 Persistance des données

Les données sont persistantes grâce au volume Docker `mariadb_data`. Même si vous supprimez le conteneur, les données seront conservées.

Pour réinitialiser complètement (données comprises) :
```bash
docker-compose down -v
docker-compose up -d
```

## ⚠️ Notes

- Les scripts dans le dossier `init/` sont exécutés uniquement lors du premier démarrage (quand le volume est vide)
- L'encodage utilisé est `utf8mb4` pour supporter tous les caractères Unicode
- Le moteur de stockage est `InnoDB` pour supporter les transactions et les clés étrangères
