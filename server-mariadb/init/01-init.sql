-- =====================================================
-- Script d'initialisation de la base de données demo_db
-- Tables d'exemple : Utilisateurs, Produits, Commandes
-- =====================================================

USE demo_db;

-- -----------------------------------------------------
-- Table: utilisateurs
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS utilisateurs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    prenom VARCHAR(100) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    date_naissance DATE,
    ville VARCHAR(100),
    date_inscription TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    actif BOOLEAN DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table: categories
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS categories (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    description TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table: produits
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS produits (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nom VARCHAR(200) NOT NULL,
    description TEXT,
    prix DECIMAL(10, 2) NOT NULL,
    stock INT DEFAULT 0,
    categorie_id INT,
    date_ajout TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (categorie_id) REFERENCES categories(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table: commandes
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS commandes (
    id INT AUTO_INCREMENT PRIMARY KEY,
    utilisateur_id INT NOT NULL,
    date_commande TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    statut ENUM('en_attente', 'payee', 'expediee', 'livree', 'annulee') DEFAULT 'en_attente',
    montant_total DECIMAL(10, 2) NOT NULL,
    FOREIGN KEY (utilisateur_id) REFERENCES utilisateurs(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table: details_commande
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS details_commande (
    id INT AUTO_INCREMENT PRIMARY KEY,
    commande_id INT NOT NULL,
    produit_id INT NOT NULL,
    quantite INT NOT NULL,
    prix_unitaire DECIMAL(10, 2) NOT NULL,
    FOREIGN KEY (commande_id) REFERENCES commandes(id) ON DELETE CASCADE,
    FOREIGN KEY (produit_id) REFERENCES produits(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- Insertion de données d'exemple
-- =====================================================

-- Insertion des catégories
INSERT INTO categories (nom, description) VALUES
('Électronique', 'Produits électroniques et gadgets'),
('Vêtements', 'Habits et accessoires de mode'),
('Maison', 'Articles pour la maison et décoration'),
('Sport', 'Équipements sportifs et accessoires'),
('Livres', 'Livres et publications');

-- Insertion des utilisateurs
INSERT INTO utilisateurs (nom, prenom, email, date_naissance, ville) VALUES
('Dupont', 'Marie', 'marie.dupont@email.com', '1985-03-15', 'Paris'),
('Martin', 'Jean', 'jean.martin@email.com', '1990-07-22', 'Lyon'),
('Bernard', 'Sophie', 'sophie.bernard@email.com', '1988-11-08', 'Marseille'),
('Petit', 'Lucas', 'lucas.petit@email.com', '1995-01-30', 'Bordeaux'),
('Robert', 'Emma', 'emma.robert@email.com', '1992-05-12', 'Nantes');

-- Insertion des produits
INSERT INTO produits (nom, description, prix, stock, categorie_id) VALUES
('Smartphone XYZ', 'Dernier smartphone avec écran OLED', 899.99, 50, 1),
('Ordinateur Portable Pro', 'PC portable puissant pour professionnels', 1299.99, 30, 1),
('Casque Bluetooth', 'Casque sans fil avec réduction de bruit', 199.99, 100, 1),
('T-shirt Coton Bio', 'T-shirt confortable en coton biologique', 29.99, 200, 2),
('Jean Slim', 'Jean moderne et tendance', 79.99, 150, 2),
('Veste Hiver', 'Veste chaude pour l\'hiver', 149.99, 80, 2),
('Lampe Design', 'Lampe moderne pour salon', 89.99, 60, 3),
('Coussin Déco', 'Coussin décoratif confortable', 24.99, 120, 3),
('Tapis Salon', 'Tapis élégant pour salon', 199.99, 40, 3),
('Ballon Football', 'Ballon de football professionnel', 34.99, 75, 4),
('Raquette Tennis', 'Raquette de tennis légère', 129.99, 45, 4),
('Roman Best-seller', 'Roman à succès de l\'année', 19.99, 300, 5),
('Guide de Voyage', 'Guide complet pour voyager', 24.99, 150, 5);

-- Insertion des commandes
INSERT INTO commandes (utilisateur_id, statut, montant_total) VALUES
(1, 'livree', 929.98),
(1, 'payee', 1379.98),
(2, 'expediee', 229.98),
(3, 'en_attente', 174.98),
(4, 'livree', 899.99),
(5, 'payee', 44.98);

-- Insertion des détails de commande
INSERT INTO details_commande (commande_id, produit_id, quantite, prix_unitaire) VALUES
(1, 1, 1, 899.99),
(1, 4, 1, 29.99),
(2, 2, 1, 1299.99),
(2, 3, 1, 79.99),
(3, 4, 2, 29.99),
(3, 12, 1, 19.99),
(3, 13, 1, 24.99),
(4, 6, 1, 149.99),
(4, 8, 1, 24.99),
(5, 1, 1, 899.99),
(6, 12, 1, 19.99),
(6, 13, 1, 24.99);

-- =====================================================
-- Création d'utilisateurs et attribution des privilèges
-- =====================================================

-- Création d'un utilisateur de lecture seule
CREATE USER IF NOT EXISTS 'lecture_user'@'%' IDENTIFIED BY 'lecture_pass';
GRANT SELECT ON demo_db.* TO 'lecture_user'@'%';

-- Application des privilèges
FLUSH PRIVILEGES;

-- =====================================================
-- Message de confirmation
-- =====================================================
SELECT 'Base de données initialisée avec succès !' AS message;
