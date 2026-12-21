-- DDL de l'Information Mart
-- À exécuter une fois, avant le premier `dbt build`. Les modèles dbt sont incrémentaux avec la stratégie
-- annule et remplace (INSERT OVERWRITE, atomique) et full_refresh: false : la table n'est jamais recréée.
USE ROLE R_TRANSFORM;
USE WAREHOUSE WH_DEMO;
USE DATABASE INSURANCE_DEMO;

CREATE TABLE IF NOT EXISTS IM.IM_MBR_POL (
    PK_MBR_POL    BINARY(16)    NOT NULL COMMENT 'Clé de hachage du lien membre / police',
    ID_MBR        VARCHAR(16)   NOT NULL COMMENT 'Identifiant membre',
    ID_POL        VARCHAR(16)   NOT NULL COMMENT 'Identifiant police',
    CD_REGION     VARCHAR(8)             COMMENT 'Code région (dernière version)',
    CD_FORMULE    VARCHAR(16)            COMMENT 'Code formule (dernière version)',
    MT_PRIME_MENS NUMBER(10, 2)          COMMENT 'Prime mensuelle',
    NB_SIN        NUMBER(10, 0) NOT NULL COMMENT 'Nombre de sinistres cohérents',
    MT_REMB       NUMBER(14, 2) NOT NULL COMMENT 'Montant remboursé cumulé',
    CONSTRAINT PK_IM_MBR_POL PRIMARY KEY (PK_MBR_POL)
) COMMENT = 'Information Mart : membre / police, construit depuis le Raw Vault';

CREATE TABLE IF NOT EXISTS IM.IM_SIN_MENS (
    DT_MOIS_SIN  DATE          NOT NULL COMMENT 'Premier jour du mois du sinistre',
    CD_REGION    VARCHAR(8)    COMMENT 'Code région',
    CD_FORMULE   VARCHAR(16)   COMMENT 'Code formule',
    CD_TYPE_ACTE VARCHAR(32)   COMMENT 'Type d''acte',
    NB_SIN       NUMBER(10, 0) NOT NULL COMMENT 'Nombre de sinistres',
    MT_FACT      NUMBER(14, 2) COMMENT 'Montant facturé',
    MT_REMB      NUMBER(14, 2) COMMENT 'Montant remboursé',
    TX_REMB      NUMBER(8, 4)  COMMENT 'Taux de remboursement (MT_REMB / MT_FACT)'
) COMMENT = 'Information Mart : sinistralité mensuelle, construite depuis le Raw Vault';
