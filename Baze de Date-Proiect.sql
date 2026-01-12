-- ================================
-- RESET OBIECTE EXISTENTE
-- ================================

BEGIN EXECUTE IMMEDIATE 'DROP TRIGGER trg_adauga_apa'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP PROCEDURE verifica_exceptii'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE Set_ingrediente CASCADE CONSTRAINTS'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE Reteta CASCADE CONSTRAINTS'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE Ingredient CASCADE CONSTRAINTS'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE Categorie CASCADE CONSTRAINTS'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE Exceptii CASCADE CONSTRAINTS'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- ================================
-- CREARE TABELE
-- ================================

CREATE TABLE Categorie (
    categ_id NUMBER PRIMARY KEY,
    tip VARCHAR2(50) NOT NULL
);

CREATE TABLE Ingredient (
    ingred_id NUMBER PRIMARY KEY,
    ingredient VARCHAR2(50) NOT NULL
);

CREATE TABLE Reteta (
    reteta_id NUMBER PRIMARY KEY,
    nume VARCHAR2(100) NOT NULL,
    descriere CLOB,
    categ_id NUMBER,
    vegetariana CHAR(1),
    timp_preparare NUMBER,
    portii NUMBER,
    CONSTRAINT fk_categ_id FOREIGN KEY (categ_id) REFERENCES Categorie(categ_id),
    CONSTRAINT chk_vegetariana CHECK (vegetariana IN ('D', 'N'))
);

CREATE TABLE Set_ingrediente (
    reteta_id NUMBER,
    ingred_id NUMBER,
    cantitate NUMBER,
    um VARCHAR2(20),
    comentarii CLOB,
    CONSTRAINT pk_setingred PRIMARY KEY (reteta_id, ingred_id),
    CONSTRAINT fk_reteta FOREIGN KEY (reteta_id) REFERENCES Reteta(reteta_id),
    CONSTRAINT fk_ingred FOREIGN KEY (ingred_id) REFERENCES Ingredient(ingred_id),
    CONSTRAINT chk_um CHECK (um IN ('gr', 'ml', 'buc', 'lingură', 'linguriță', 'cană'))
);

ALTER TABLE Reteta ADD CONSTRAINT chk_aripioare
CHECK (NOT (nume = 'Aripioare aromate' AND portii <> 4));

-- ================================
-- DATE DE TEST
-- ================================

INSERT INTO Categorie VALUES (1, 'ciorbă');
INSERT INTO Categorie VALUES (2, 'supă');
INSERT INTO Categorie VALUES (3, 'tocană');
INSERT INTO Categorie VALUES (4, 'FEL PRINCIPAL');

INSERT INTO Ingredient VALUES (1, 'apă');
INSERT INTO Ingredient VALUES (2, 'carne');
INSERT INTO Ingredient VALUES (3, 'usturoi');
INSERT INTO Ingredient VALUES (4, 'cuișoare');
INSERT INTO Ingredient VALUES (5, 'bacon');
INSERT INTO Ingredient VALUES (6, 'mușchi de vită');
INSERT INTO Ingredient VALUES (7, 'muștar de Dijon');
INSERT INTO Ingredient VALUES (8, 'smântână');
INSERT INTO Ingredient VALUES (9, 'măsline');
INSERT INTO Ingredient VALUES (99, 'nefolosit');

INSERT INTO Reteta VALUES (1, 'Aripioare aromate', 'Se condimentează și se coc.', 4, 'N', 60, 4);
INSERT INTO Reteta VALUES (2, 'Supă de legume', 'Se fierb legumele în apă.', 2, 'D', 45, 3);
INSERT INTO Reteta VALUES (3, 'Ciorbă de văcuță', 'Se fierbe carne și legume.', 1, 'N', 70, 5);
INSERT INTO Reteta VALUES (4, 'Tocană de cartofi', 'Cartofii se călesc cu ceapă.', 3, 'D', 55, 4);
INSERT INTO Reteta VALUES (999, 'Beef Stroganoff', 'Mușchi de vită cu smântână.', 4, 'N', 60, 2);
INSERT INTO Reteta VALUES (10, 'Ciorbă de fasole', 'Fasole fiartă cu afumătură.', 1, 'N', 90, 6);

INSERT INTO Set_ingrediente VALUES (1, 2, 500, 'gr', 'carne de pui');
INSERT INTO Set_ingrediente VALUES (1, 4, 2, 'linguriță', 'cuișoare măcinate');
INSERT INTO Set_ingrediente VALUES (2, 1, 1000, 'ml', 'apă');
INSERT INTO Set_ingrediente VALUES (2, 3, 2, 'buc', 'usturoi întreg');
INSERT INTO Set_ingrediente VALUES (3, 5, 150, 'gr', 'bacon afumat');
INSERT INTO Set_ingrediente VALUES (3, 9, 20, 'gr', 'măsline negre');
INSERT INTO Set_ingrediente VALUES (3, 3, 3, 'buc', 'usturoi');
INSERT INTO Set_ingrediente VALUES (4, 1, 500, 'ml', 'apă');
INSERT INTO Set_ingrediente VALUES (999, 6, 500, 'gr', 'mușchi de vită');
INSERT INTO Set_ingrediente VALUES (999, 7, 1, 'lingură', 'muștar de Dijon');
INSERT INTO Set_ingrediente VALUES (999, 8, 250, 'ml', 'smântână');
INSERT INTO Set_ingrediente VALUES (10, 5, 100, 'gr', 'bacon afumat');

-- ================================
-- PROCEDURA STOCATĂ
-- ================================

CREATE TABLE Exceptii AS SELECT * FROM Reteta WHERE 1=0;
ALTER TABLE Exceptii ADD (natura_exceptiei VARCHAR2(100));

CREATE OR REPLACE PROCEDURE verifica_exceptii IS
BEGIN
    -- Rețete de tip tocană fără apă
    INSERT INTO Exceptii
    SELECT R.*, 'Lipsă apă'
    FROM Reteta R
    JOIN Categorie C ON R.categ_id = C.categ_id
    WHERE C.tip = 'tocană'
    AND NOT EXISTS (
        SELECT 1 FROM Set_ingrediente SI
        JOIN Ingredient I ON SI.ingred_id = I.ingred_id
        WHERE SI.reteta_id = R.reteta_id AND I.ingredient = 'apă'
    );

    -- Rețete non-vegetariene fără carne
    INSERT INTO Exceptii
    SELECT R.*, 'Lipsă carne'
    FROM Reteta R
    WHERE R.vegetariana = 'N'
    AND NOT EXISTS (
        SELECT 1 FROM Set_ingrediente SI
        JOIN Ingredient I ON SI.ingred_id = I.ingred_id
        WHERE SI.reteta_id = R.reteta_id AND I.ingredient = 'carne'
    );
END;
/

-- ================================
-- TRIGGER ADĂUGARE AUTOMATĂ APĂ
-- ================================

CREATE OR REPLACE TRIGGER trg_adauga_apa
AFTER INSERT ON Reteta
FOR EACH ROW
DECLARE
    v_ingred_id NUMBER;
    v_tip VARCHAR2(50);
BEGIN
    SELECT tip INTO v_tip FROM Categorie WHERE categ_id = :NEW.categ_id;
    IF v_tip = 'supă' THEN
        SELECT ingred_id INTO v_ingred_id FROM Ingredient WHERE ingredient = 'apă' AND ROWNUM = 1;
        INSERT INTO Set_ingrediente (reteta_id, ingred_id, cantitate, um, comentarii)
        VALUES (:NEW.reteta_id, v_ingred_id, 500, 'ml', 'apă adăugată automat');
    END IF;
END;
/

-- ================================
-- INTEROGĂRI PENTRU PUNCTAJ MAXIM
-- ================================

-- 1) Două interogări simple (1 tabelă)
SELECT nume, descriere, timp_preparare
FROM Reteta
WHERE vegetariana = 'D'
ORDER BY timp_preparare DESC, nume ASC;

SELECT *
FROM Ingredient
WHERE ingredient LIKE '%oa%'
ORDER BY ingredient ASC;

-- 2) Două interogări JOIN
SELECT R.nume, R.descriere
FROM Reteta R
JOIN Set_ingrediente SI ON R.reteta_id = SI.reteta_id
JOIN Ingredient I ON SI.ingred_id = I.ingred_id
WHERE I.ingredient = 'usturoi' AND SI.um = 'buc' AND SI.cantitate BETWEEN 3 AND 4;

SELECT DISTINCT SI1.reteta_id AS reteta_id1, SI2.reteta_id AS reteta_id2
FROM Set_ingrediente SI1
JOIN Set_ingrediente SI2 ON SI1.ingred_id = SI2.ingred_id
    AND SI1.reteta_id < SI2.reteta_id
    AND SI1.ingred_id = 1
    AND SI1.cantitate = SI2.cantitate
    AND SI1.um = SI2.um;

-- 3) Două interogări complexe (subinterogări)
SELECT nume, descriere, timp_preparare
FROM Reteta
WHERE vegetariana = 'N'
AND timp_preparare = (
    SELECT MIN(timp_preparare)
    FROM Reteta
    WHERE vegetariana = 'N'
);

SELECT R.*
FROM Reteta R
JOIN Set_ingrediente SI ON R.reteta_id = SI.reteta_id
JOIN Ingredient I ON SI.ingred_id = I.ingred_id
WHERE I.ingredient = 'cuișoare'
AND SI.cantitate = (
    SELECT SI2.cantitate
    FROM Reteta R2
    JOIN Set_ingrediente SI2 ON R2.reteta_id = SI2.reteta_id
    JOIN Ingredient I2 ON SI2.ingred_id = I2.ingred_id
    WHERE R2.nume = 'Aripioare aromate' AND I2.ingredient = 'cuișoare'
);

-- 4) Două interogări cu funcții agregate
SELECT C.tip, MIN(R.timp_preparare) AS min_timp, AVG(R.timp_preparare) AS avg_timp, MAX(R.timp_preparare) AS max_timp
FROM Reteta R
JOIN Categorie C ON R.categ_id = C.categ_id
WHERE R.reteta_id NOT IN (
    SELECT SI.reteta_id
    FROM Set_ingrediente SI
    JOIN Ingredient I ON SI.ingred_id = I.ingred_id
    WHERE I.ingredient = 'măsline'
)
GROUP BY C.tip;

SELECT AVG(SI.cantitate) AS medie_bacon
FROM Set_ingrediente SI
JOIN Ingredient I ON SI.ingred_id = I.ingred_id
JOIN Reteta R ON SI.reteta_id = R.reteta_id
JOIN Categorie C ON R.categ_id = C.categ_id
WHERE I.ingredient = 'bacon' AND C.tip = 'ciorbă';

-- ================================
-- SELECT-URI PENTRU VERIFICARE
-- ================================

SELECT * FROM Categorie;
SELECT * FROM Ingredient;
SELECT * FROM Reteta;
SELECT * FROM Set_ingrediente;
SELECT * FROM Exceptii;
