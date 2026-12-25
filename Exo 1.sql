-- ============================================================
-- Exercice SQL : analyse des ventes par client
-- Outil  : DuckDB
-- Tables : clients   (id, nom, zone, email)
--          commandes (id, client_id, produit, categorie, montant, semaine)
-- ============================================================


-- ------------------------------------------------------------
-- 0. Création des tables et insertion des données
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE clients (
    id    INTEGER,
    nom   VARCHAR,
    zone  VARCHAR,
    email VARCHAR
);

INSERT INTO clients VALUES
    (1, 'Inès',  'Nord',   'ines@example.com'),
    (2, 'Malik', 'Sud',    NULL),
    (3, 'Sara',  'Centre', 'sara@example.com'),
    (4, 'Noé',   'Nord',   NULL),
    (5, 'Lina',  'Sud',    'lina@example.com');   -- aucune commande

CREATE OR REPLACE TABLE commandes (
    id        INTEGER,
    client_id INTEGER,      
    produit   VARCHAR,
    categorie VARCHAR,
    montant   INTEGER,
    semaine   INTEGER
);

INSERT INTO commandes VALUES
    (1,  1, 'riz',     'épicerie', 3600, 1),
    (2,  1, 'savon',   'hygiène',   800, 1),
    (3,  2, 'huile',   'épicerie', 5000, 1),
    (4,  3, 'lait',    'frais',    1500, 2),
    (5,  2, 'riz',     'épicerie', 6000, 2),
    (6,  4, 'tomates', 'frais',    2400, 2),
    (7,  1, 'huile',   'épicerie', 2500, 3),
    (8,  3, 'savon',   'hygiène',  1600, 3),
    (9,  4, 'sucre',   'épicerie', 5400, 3),
    (10, 2, 'lait',    'frais',    3000, 4),
    (11, 3, 'riz',     'épicerie', 7200, 4),
    (12, 1, 'tomates', 'frais',    1200, 4);


-- ------------------------------------------------------------
-- 1. SELECT filtré avec WHERE + ORDER BY
-- Question : quels sont les clients de la zone Nord ?
-- ------------------------------------------------------------
SELECT id, nom, zone, email
FROM clients
WHERE zone = 'Nord'        
ORDER BY id;

-- Résultat :
--   id | nom  | zone | email
--   ---+------+------+-----------------
--    1 | Inès | Nord | ines@example.com
--    4 | Noé  | Nord | NULL


-- ------------------------------------------------------------
-- 2. JOIN entre deux tables
-- Question : quelles commandes dépassent 1000, et qui les a passées ?
-- ------------------------------------------------------------
SELECT c.nom, c.zone, co.produit, co.categorie, co.montant
FROM commandes AS co
JOIN clients AS c ON c.id = co.client_id 
WHERE co.montant > 1000
ORDER BY co.montant DESC;

-- Résultat :
--   nom   | zone   | produit | categorie | montant
--   ------+--------+---------+-----------+--------
--   Sara  | Centre | riz     | épicerie  |    7200
--   Malik | Sud    | riz     | épicerie  |    6000
--   Noé   | Nord   | sucre   | épicerie  |    5400
--   Malik | Sud    | huile   | épicerie  |    5000
--   Inès  | Nord   | riz     | épicerie  |    3600
--   Malik | Sud    | lait    | frais     |    3000
--   Inès  | Nord   | huile   | épicerie  |    2500
--   Noé   | Nord   | tomates | frais     |    2400
--   Sara  | Centre | savon   | hygiène   |    1600
--   Sara  | Centre | lait    | frais     |    1500
--   Inès  | Nord   | tomates | frais     |    1200
--   (11 lignes)


-- ------------------------------------------------------------
-- 3. GROUP BY avec agrégations (SUM, AVG) et HAVING
-- Question : quels clients ont payé plus de 8000 au total ?
-- ------------------------------------------------------------
SELECT c.nom,
       COUNT(*)                  AS nb_commandes,
       SUM(co.montant)           AS total_paye,
       ROUND(AVG(co.montant), 2) AS moyenne
FROM commandes AS co
JOIN clients AS c ON c.id = co.client_id
GROUP BY c.id, c.nom             
HAVING SUM(co.montant) > 8000    

-- Résultat :
--   nom   | nb_commandes | total_paye | moyenne
--   ------+--------------+------------+--------
--   Malik |            3 |      14000 | 4666.67
--   Sara  |            3 |      10300 | 3433.33
--   Inès  |            4 |       8100 | 2025.0


-- ------------------------------------------------------------
-- 4. CTE en 2 étapes
-- Question : quels clients ont dépensé plus que la moyenne
--            des clients ayant passé au moins une commande ?
-- ------------------------------------------------------------
WITH totaux AS (
    -- Étape 1 : total payé par chaque client
    SELECT c.nom, SUM(co.montant) AS total_paye
    FROM commandes AS co
    JOIN clients AS c ON c.id = co.client_id
    GROUP BY c.id, c.nom
),
moyenne AS (
    -- Étape 2 : moyenne de ces totaux (une seule ligne)
    SELECT AVG(total_paye) AS moyenne_totaux
    FROM totaux
)
SELECT t.nom, t.total_paye, m.moyenne_totaux
FROM totaux AS t
CROSS JOIN moyenne AS m         
WHERE t.total_paye > m.moyenne_totaux
ORDER BY t.total_paye DESC;

-- Résultat :
--   nom   | total_paye | moyenne_totaux
--   ------+------------+---------------
--   Malik |      14000 |        10050.0
--   Sara  |      10300 |        10050.0


-- ------------------------------------------------------------
-- 5. Fonctions de fenêtre : RANK() et LAG()
-- Question : quel est le classement des clients, et quel est
--            l'écart avec le client classé juste devant ?
-- ------------------------------------------------------------
WITH totaux AS (
    SELECT c.nom, SUM(co.montant) AS total_paye
    FROM commandes AS co
    JOIN clients AS c ON c.id = co.client_id
    GROUP BY c.id, c.nom
)
SELECT nom,
       total_paye,
       RANK() OVER (ORDER BY total_paye DESC)                       AS rang,
       LAG(total_paye) OVER (ORDER BY total_paye DESC) - total_paye AS ecart
FROM totaux
ORDER BY rang;                   -- ecart vaut NULL pour le premier

-- Résultat :
--   nom   | total_paye | rang | ecart
--   ------+------------+------+------
--   Malik |      14000 |    1 |  NULL
--   Sara  |      10300 |    2 |  3700
--   Inès  |       8100 |    3 |  2200
--   Noé   |       7800 |    4 |   300