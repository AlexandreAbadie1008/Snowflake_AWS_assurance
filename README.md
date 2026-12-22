# Ingestion AWS S3 vers Snowflake (Snowpipe)

Pipeline d'ingestion de fichiers CSV depuis Amazon S3 vers Snowflake, avec chargement continu via Snowpipe. Données entièrement synthétiques.

## Architecture

```mermaid
flowchart LR
    subgraph LOCAL["Poste ou CI"]
        GEN["generate_data.py<br/>données synthétiques"] --> UP["upload_to_s3.py<br/>boto3"]
    end

    subgraph AWS["AWS"]
        S3[("S3<br/>claims / une table par préfixe")]
        SQS["SQS<br/>notifications S3"]
        IAM["Rôle IAM<br/>moindre privilège"]
    end

    subgraph SNOW["Snowflake : INSURANCE_DEMO"]
        INT["Storage Integration<br/>et stage externe"]
        PIPE["Snowpipe auto-ingest<br/>ON_ERROR = SKIP_FILE"]
        RAW[("RAW<br/>MEMBERS, CONTRACTS, CLAIMS")]
        AUD["AUDIT_LOAD_HISTORY<br/>vue sur COPY_HISTORY"]

        subgraph DBT["dbt et AutomateDV"]
            STG["STAGING<br/>prep_* puis tmp_*_v"]
            RV["RAW_VAULT_*<br/>hub, lnk, sat"]
            BV["BUSINESS_VAULT_MEMBRE<br/>dernière version"]
            IM["IM<br/>im_mbr_pol, im_sin_mens"]
        end
    end

    UP --> S3
    S3 -- "événement" --> SQS --> PIPE
    INT -. "assume" .-> IAM
    IAM -. "lecture" .-> S3
    INT --> PIPE
    PIPE --> RAW
    RAW --> AUD
    RAW --> STG --> RV
    RV --> BV
    RV --> IM
```

Authentification : rôle IAM assumé par Snowflake via Storage Integration, aucune clé d'accès stockée.

## Choix techniques
- **Storage Integration + rôle IAM** plutôt que clés d'accès : pas de secret dans Snowflake ni dans le code.
- **Snowpipe auto-ingest** : chargement continu déclenché par événement, sans warehouse dédié.
- **`ON_ERROR = SKIP_FILE`** : un fichier en erreur n'est jamais chargé partiellement. Il reste visible dans l'audit pour reprise.
- **Idempotence** : Snowpipe ignore tout fichier dont le chemin et le nom figurent dans ses métadonnées de chargement, pendant 14 jours. Au-delà, un fichier re-déposé sous le même nom est rechargé et peut dupliquer les lignes. Le dépôt ne gère donc pas le rechargement : il faut renommer (suffixe de version) ou supprimer les lignes avant reprise. Source : documentation Snowflake « Manage Snowpipe ».
- **Colonnes d'audit** `_loaded_at` et `_file` sur chaque table RAW pour la traçabilité.

## Structure
- `src/generate_data.py` : génère les CSV (seed fixe, reproductible)
- `src/upload_to_s3.py` : envoie les CSV vers S3 avec la chaîne d'identifiants boto3
- `aws/` : trust policy et policy S3 à moindre privilège (modèles)
- `dbt/sql/01_setup.sql` : base, schémas, warehouse, rôles RBAC
- `dbt/sql/02_storage_integration_stage.sql` : Storage Integration et stage externe
- `dbt/sql/03_raw_tables_snowpipe.sql` : tables RAW, pipes, vue d'audit
- `dbt/sql/04_ddl_raw_vault.sql` : DDL des hubs, liens et satellites
- `dbt/sql/05_ddl_information_mart.sql` : DDL des tables de l'Information Mart
- `dbt/models/staging` : `prep_*` (typage depuis RAW) et `tmp_*_v` (staging AutomateDV)
- `dbt/models/raw_vault_membre`, `raw_vault_police`, `raw_vault_sinistre` : hubs, liens, satellites ; `business_vault_membre` : Business Vault ; `im` : Information Mart
- `tests/` : tests pytest (génération, upload mocké, cohérence générateur / tests dbt)

## Démarrage
```bash
pip install -r requirements.txt
python src/generate_data.py --members 5000 --out data/
python src/upload_to_s3.py --bucket <BUCKET> --prefix claims/ --dir data/
```
Puis exécuter `dbt/sql/01` à `05` dans Snowflake après avoir remplacé les `<PLACEHOLDERS>`. Configurer ensuite les notifications S3 vers le canal SQS affiché par `SHOW PIPES`, puis lancer `dbt build` depuis `dbt/`.

## Data Vault (prep / tmp / hub / lnk / sat)

Chaîne de modèles dbt en couches, avec le paquet [AutomateDV](https://github.com/Datavault-UK/automate_dv) 0.10.1 :

```mermaid
flowchart TD
    RAW[("RAW<br/>MEMBERS, CONTRACTS, CLAIMS")]

    subgraph STAGING["Schéma STAGING"]
        PREP["prep_mbr, prep_pol, prep_sin<br/>typage, renommage, clés nulles écartées"]
        TMP["tmp_mbr_v, tmp_pol_v, tmp_sin_v<br/>automate_dv.stage : PK_, ID_EMPREINTE, colonnes techniques"]
    end

    subgraph RVAULT["Schémas RAW_VAULT_MEMBRE, RAW_VAULT_POLICE, RAW_VAULT_SINISTRE"]
        HUB["hub_mbr, hub_pol, hub_sin<br/>automate_dv.hub"]
        LNK["lnk_mbr_pol, lnk_pol_sin<br/>automate_dv.link"]
        SAT["sat_mbr, sat_pol, sat_sin<br/>automate_dv.sat"]
    end

    BV["BUSINESS_VAULT_MEMBRE<br/>business_vault_membre"]
    IMART["Schéma IM<br/>im_mbr_pol, im_sin_mens<br/>annule et remplace"]

    RAW --> PREP --> TMP
    TMP --> HUB
    TMP --> LNK
    TMP --> SAT
    HUB --> BV
    SAT --> BV
    HUB --> IMART
    LNK --> IMART
    SAT --> IMART
```

Modèle du Raw Vault (clés `BINARY(16)`, historisation par `ID_EMPREINTE`) :

```mermaid
erDiagram
    HUB_MBR ||--o{ SAT_MBR : "PK_MBR"
    HUB_POL ||--o{ SAT_POL : "PK_POL"
    HUB_SIN ||--o{ SAT_SIN : "PK_SIN"
    HUB_MBR ||--o{ LNK_MBR_POL : "PK_MBR"
    HUB_POL ||--o{ LNK_MBR_POL : "PK_POL"
    HUB_POL ||--o{ LNK_POL_SIN : "PK_POL"
    HUB_SIN ||--o{ LNK_POL_SIN : "PK_SIN"

    HUB_MBR {
        binary PK_MBR PK
        string ID_MBR
        timestamp DT_INTEG
        string LB_ORIGINE
    }
    SAT_MBR {
        binary PK_MBR PK,FK
        timestamp DT_INTEG PK
        binary ID_EMPREINTE
        date DT_NAIS
        string CD_REGION
        string LB_EMAIL
    }
    HUB_POL {
        binary PK_POL PK
        string ID_POL
        timestamp DT_INTEG
        string LB_ORIGINE
    }
    SAT_POL {
        binary PK_POL PK,FK
        timestamp DT_INTEG PK
        binary ID_EMPREINTE
        string CD_FORMULE
        date DT_DEB_POL
        number MT_PRIME_MENS
    }
    HUB_SIN {
        binary PK_SIN PK
        string ID_SIN
        timestamp DT_INTEG
        string LB_ORIGINE
    }
    SAT_SIN {
        binary PK_SIN PK,FK
        timestamp DT_INTEG PK
        binary ID_EMPREINTE
        string CD_TYPE_ACTE
        date DT_SIN
        number MT_FACT
        number MT_REMB
        string FG_MT_INCOH
    }
    LNK_MBR_POL {
        binary PK_MBR_POL PK
        binary PK_MBR FK
        binary PK_POL FK
        timestamp DT_INTEG
    }
    LNK_POL_SIN {
        binary PK_POL_SIN PK
        binary PK_POL FK
        binary PK_SIN FK
        timestamp DT_INTEG
    }
```

Les couches `prep_*` et `tmp_*_v` remplacent l'ancienne couche `stg_*` : le Raw Vault les lit, et l'Information Mart lit le Raw Vault. Les tables RV et IM sont créées par DDL (`dbt/sql/04` et `dbt/sql/05`), puis alimentées par dbt en mode incrémental avec `full_refresh: false`, pour que `dbt build --full-refresh` ne les recrée pas.

**Préfixes de colonnes** (abréviations de type AFNOR) :

| Préfixe | Signification | Exemple |
|---|---|---|
| `PK_` | clé de hachage (hub, lien) | `PK_MBR`, `PK_MBR_POL` |
| `ID_` | identifiant métier ou empreinte | `ID_MBR`, `ID_EMPREINTE` |
| `CD_` | code | `CD_REGION`, `CD_FORMULE` |
| `LB_` | libellé | `LB_EMAIL`, `LB_ORIGINE`, `LB_FICHIER` |
| `DT_` | date | `DT_NAIS`, `DT_INTEG`, `DT_ORIG` |
| `FG_` | indicateur | `FG_RETIRE`, `FG_MT_INCOH` |
| `MT_` | montant | `MT_FACT`, `MT_REMB` |
| `NB_`, `TX_` | nombre, taux | réservés |

- Les montants incohérents sont signalés par `FG_MT_INCOH` dans `prep_sin` et jamais supprimés : le Raw Vault garde toutes les versions de RAW.
- Les satellites créent une ligne à chaque changement de `ID_EMPREINTE`. Les hubs et liens sont en insertion seule.
- Les schémas sont créés par `dbt/sql/01_setup.sql` : `STAGING`, `RAW_VAULT_MEMBRE`, `RAW_VAULT_POLICE`, `RAW_VAULT_SINISTRE`, `BUSINESS_VAULT_MEMBRE`, `IM`.
- Les clés de hachage (`PK_*`, `ID_EMPREINTE`) sont en `BINARY(16)` : AutomateDV utilise `MD5_BINARY` sous Snowflake.
- L'Information Mart est en « annule et remplace » : la stratégie incrémentale maison `annule_remplace` (macro `incremental_annule_remplace.sql`) exécute un `INSERT OVERWRITE` atomique. La table, créée par DDL, est entièrement recalculée à chaque exécution et un groupe disparu des sources disparaît aussi de la table.

## Tests

| Niveau | Outil | Ce qui est vérifié | Exécuté en CI |
|---|---|---|---|
| Python | pytest + couverture | génération reproductible, clés uniques, intégrité référentielle, montants cohérents, CSV écrits, upload S3 mocké | oui |
| Police générateur / dbt | pytest | les valeurs générées (régions, formules, types d'actes) respectent les `accepted_values` dbt | oui |
| Convention Data Vault | pytest | préfixes de colonnes autorisés dans `prep_*` et `im_*`, colonnes techniques dans `tmp_*_v`, macro AutomateDV adaptée à chaque hub/lien/satellite, le Raw Vault ne lit que `tmp_*_v`, l'Information Mart ne lit que hub/lnk/sat, tests de relation vers les hubs | oui |
| Cohérence DDL / modèles | pytest | chaque table RV et IM a un DDL, avec toutes les colonnes produites par le modèle dbt correspondant | oui |
| Syntaxe dbt | `dbt parse` | projet, YAML, Jinja et références valides, sans connexion Snowflake | oui |
| Tests unitaires dbt | `dbt test --select "test_type:unit"` | renommage et typage des `prep_*`, signalement (sans suppression) des montants incohérents, clés nulles écartées | non, requiert un compte Snowflake |
| Tests de données dbt | `dbt test --select "test_type:data"` | unicité, non-nullité, relations hub / lien / satellite, valeurs acceptées, taux de sinistres incohérents < 5 % | non, requiert un compte Snowflake |
| Fraîcheur | `dbt source freshness` | dernier chargement RAW de moins de 1 jour (alerte) / 3 jours (erreur) | non |

```bash
pip install -r requirements.txt && pytest --cov=src
pip install -r requirements-dbt.txt
cp dbt/profiles.yml.example dbt/profiles.yml   # puis définir SNOWFLAKE_ACCOUNT et SNOWFLAKE_USER
cd dbt && dbt build
```

## Données
Toutes les données sont fictives, générées avec `random` et une seed. Aucun identifiant, secret ou nom d'objet réel n'est inclus.
