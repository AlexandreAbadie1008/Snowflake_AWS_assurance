-- DDL du Raw Vault (hubs, liens, satellites)
-- À exécuter une fois, avant le premier `dbt build`. Les modèles dbt sont incrémentaux (insertion seule)
-- et configurés avec full_refresh: false pour ne jamais recréer ces tables.
-- Les colonnes correspondent à la sortie des macros AutomateDV :
--   PK_* / ID_EMPREINTE : MD5_BINARY -> BINARY(16)
--   DT_INTEG : date de chargement ; LB_ORIGINE : système source ; DT_ORIG, LB_FICHIER, FG_RETIRE : colonnes techniques
USE ROLE R_TRANSFORM;
USE WAREHOUSE WH_DEMO;
USE DATABASE INSURANCE_DEMO;

-- ============================ MEMBRE ============================
CREATE TABLE IF NOT EXISTS RAW_VAULT_MEMBRE.HUB_MBR (
    PK_MBR       BINARY(16)    NOT NULL COMMENT 'Clé de hachage de ID_MBR',
    ID_MBR       VARCHAR(16)   NOT NULL COMMENT 'Identifiant métier membre',
    LB_ORIGINE    VARCHAR(16)   NOT NULL COMMENT 'Système source',
    DT_ORIG    TIMESTAMP_NTZ          COMMENT 'Date d''extraction à la source',
    LB_FICHIER  VARCHAR(512)           COMMENT 'Fichier source',
    FG_RETIRE VARCHAR(1)             COMMENT 'Indicateur de suppression logique (O/N)',
    DT_INTEG    TIMESTAMP_NTZ NOT NULL COMMENT 'Date de chargement',
    CONSTRAINT PK_HUB_MBR PRIMARY KEY (PK_MBR)
) COMMENT = 'Raw Vault : hub membre';

CREATE TABLE IF NOT EXISTS RAW_VAULT_MEMBRE.SAT_MBR (
    PK_MBR       BINARY(16)    NOT NULL COMMENT 'Clé de hachage du hub membre',
    ID_EMPREINTE BINARY(16)    NOT NULL COMMENT 'Empreinte des attributs',
    DT_NAIS      DATE                   COMMENT 'Date de naissance',
    CD_REGION    VARCHAR(8)             COMMENT 'Code région',
    LB_EMAIL     VARCHAR(128)           COMMENT 'Adresse email',
    LB_FICHIER  VARCHAR(512),
    DT_ORIG    TIMESTAMP_NTZ,
    FG_RETIRE VARCHAR(1),
    DT_INTEG    TIMESTAMP_NTZ NOT NULL,
    LB_ORIGINE    VARCHAR(16)   NOT NULL,
    CONSTRAINT PK_SAT_MBR PRIMARY KEY (PK_MBR, DT_INTEG),
    CONSTRAINT FK_SAT_MBR_HUB FOREIGN KEY (PK_MBR) REFERENCES RAW_VAULT_MEMBRE.HUB_MBR (PK_MBR)
) COMMENT = 'Raw Vault : satellite membre (une ligne par changement)';

-- ============================ POLICE ============================
CREATE TABLE IF NOT EXISTS RAW_VAULT_POLICE.HUB_POL (
    PK_POL       BINARY(16)    NOT NULL COMMENT 'Clé de hachage de ID_POL',
    ID_POL       VARCHAR(16)   NOT NULL COMMENT 'Identifiant métier police',
    LB_ORIGINE    VARCHAR(16)   NOT NULL,
    DT_ORIG    TIMESTAMP_NTZ,
    LB_FICHIER  VARCHAR(512),
    FG_RETIRE VARCHAR(1),
    DT_INTEG    TIMESTAMP_NTZ NOT NULL,
    CONSTRAINT PK_HUB_POL PRIMARY KEY (PK_POL)
) COMMENT = 'Raw Vault : hub police';

CREATE TABLE IF NOT EXISTS RAW_VAULT_POLICE.SAT_POL (
    PK_POL        BINARY(16)    NOT NULL,
    ID_EMPREINTE  BINARY(16)    NOT NULL,
    CD_FORMULE    VARCHAR(16)            COMMENT 'Code formule',
    DT_DEB_POL    DATE                   COMMENT 'Date de début du police',
    MT_PRIME_MENS NUMBER(10, 2)          COMMENT 'Prime mensuelle',
    LB_FICHIER   VARCHAR(512),
    DT_ORIG     TIMESTAMP_NTZ,
    FG_RETIRE  VARCHAR(1),
    DT_INTEG     TIMESTAMP_NTZ NOT NULL,
    LB_ORIGINE     VARCHAR(16)   NOT NULL,
    CONSTRAINT PK_SAT_POL PRIMARY KEY (PK_POL, DT_INTEG),
    CONSTRAINT FK_SAT_POL_HUB FOREIGN KEY (PK_POL) REFERENCES RAW_VAULT_POLICE.HUB_POL (PK_POL)
) COMMENT = 'Raw Vault : satellite police (une ligne par changement)';

CREATE TABLE IF NOT EXISTS RAW_VAULT_POLICE.LNK_MBR_POL (
    PK_MBR_POL   BINARY(16)    NOT NULL COMMENT 'Clé de hachage de (ID_MBR, ID_POL)',
    PK_MBR       BINARY(16)    NOT NULL,
    PK_POL       BINARY(16)    NOT NULL,
    DT_ORIG    TIMESTAMP_NTZ,
    LB_FICHIER  VARCHAR(512),
    FG_RETIRE VARCHAR(1),
    DT_INTEG    TIMESTAMP_NTZ NOT NULL,
    LB_ORIGINE    VARCHAR(16)   NOT NULL,
    CONSTRAINT PK_LNK_MBR_POL PRIMARY KEY (PK_MBR_POL),
    CONSTRAINT FK_LNK_MBR_POL_MBR FOREIGN KEY (PK_MBR) REFERENCES RAW_VAULT_MEMBRE.HUB_MBR (PK_MBR),
    CONSTRAINT FK_LNK_MBR_POL_POL FOREIGN KEY (PK_POL) REFERENCES RAW_VAULT_POLICE.HUB_POL (PK_POL)
) COMMENT = 'Raw Vault : lien membre / police';

-- ============================ SINISTRE ============================
CREATE TABLE IF NOT EXISTS RAW_VAULT_SINISTRE.HUB_SIN (
    PK_SIN       BINARY(16)    NOT NULL COMMENT 'Clé de hachage de ID_SIN',
    ID_SIN       VARCHAR(16)   NOT NULL COMMENT 'Identifiant métier sinistre',
    LB_ORIGINE    VARCHAR(16)   NOT NULL,
    DT_ORIG    TIMESTAMP_NTZ,
    LB_FICHIER  VARCHAR(512),
    FG_RETIRE VARCHAR(1),
    DT_INTEG    TIMESTAMP_NTZ NOT NULL,
    CONSTRAINT PK_HUB_SIN PRIMARY KEY (PK_SIN)
) COMMENT = 'Raw Vault : hub sinistre';

CREATE TABLE IF NOT EXISTS RAW_VAULT_SINISTRE.SAT_SIN (
    PK_SIN       BINARY(16)    NOT NULL,
    ID_EMPREINTE BINARY(16)    NOT NULL,
    CD_TYPE_ACTE VARCHAR(32)            COMMENT 'Type d''acte',
    DT_SIN       DATE                   COMMENT 'Date du sinistre',
    MT_FACT      NUMBER(12, 2)          COMMENT 'Montant facturé',
    MT_REMB      NUMBER(12, 2)          COMMENT 'Montant remboursé',
    FG_MT_INCOH  VARCHAR(1)             COMMENT 'Montants incohérents (O/N)',
    LB_FICHIER  VARCHAR(512),
    DT_ORIG    TIMESTAMP_NTZ,
    FG_RETIRE VARCHAR(1),
    DT_INTEG    TIMESTAMP_NTZ NOT NULL,
    LB_ORIGINE    VARCHAR(16)   NOT NULL,
    CONSTRAINT PK_SAT_SIN PRIMARY KEY (PK_SIN, DT_INTEG),
    CONSTRAINT FK_SAT_SIN_HUB FOREIGN KEY (PK_SIN) REFERENCES RAW_VAULT_SINISTRE.HUB_SIN (PK_SIN)
) COMMENT = 'Raw Vault : satellite sinistre (une ligne par changement)';

CREATE TABLE IF NOT EXISTS RAW_VAULT_SINISTRE.LNK_POL_SIN (
    PK_POL_SIN   BINARY(16)    NOT NULL COMMENT 'Clé de hachage de (ID_POL, ID_SIN)',
    PK_POL       BINARY(16)    NOT NULL,
    PK_SIN       BINARY(16)    NOT NULL,
    DT_ORIG    TIMESTAMP_NTZ,
    LB_FICHIER  VARCHAR(512),
    FG_RETIRE VARCHAR(1),
    DT_INTEG    TIMESTAMP_NTZ NOT NULL,
    LB_ORIGINE    VARCHAR(16)   NOT NULL,
    CONSTRAINT PK_LNK_POL_SIN PRIMARY KEY (PK_POL_SIN),
    CONSTRAINT FK_LNK_POL_SIN_POL FOREIGN KEY (PK_POL) REFERENCES RAW_VAULT_POLICE.HUB_POL (PK_POL),
    CONSTRAINT FK_LNK_POL_SIN_SIN FOREIGN KEY (PK_SIN) REFERENCES RAW_VAULT_SINISTRE.HUB_SIN (PK_SIN)
) COMMENT = 'Raw Vault : lien police / sinistre';
