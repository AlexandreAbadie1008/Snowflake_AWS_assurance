# Ingestion AWS S3 vers Snowflake (Snowpipe)

Pipeline d'ingestion de fichiers CSV depuis Amazon S3 vers Snowflake, avec chargement continu via Snowpipe. Données entièrement synthétiques.

## Architecture

```
generate_data.py -> upload_to_s3.py -> S3 (claims/<table>/)
        -> notification S3 -> SQS -> Snowpipe (auto-ingest)
        -> RAW.MEMBERS / RAW.CONTRACTS / RAW.CLAIMS
        -> AUDIT_LOAD_HISTORY (COPY_HISTORY)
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

```
RAW (Snowpipe)
  -> prep_mbr, prep_pol, prep_sin            STAGING   typage, renommage, filtre sur les clés nulles
  -> tmp_mbr_v, tmp_pol_v, tmp_sin_v         STAGING   automate_dv.stage : colonnes techniques, PK_, hashdiff
  -> hub_mbr, hub_pol, hub_sin               RAW_VAULT_*        automate_dv.hub     (lit tmp_*_v)
  -> lnk_mbr_pol, lnk_pol_sin                RAW_VAULT_*        automate_dv.link    (lit tmp_*_v)
  -> sat_mbr, sat_pol, sat_sin               RAW_VAULT_*        automate_dv.sat     (lit tmp_*_v)
  -> business_vault_membre                             BUSINESS_VAULT_MEMBRE        dernière version par membre
  -> im_mbr_pol, im_sin_mens                 IM                 Information Mart (lit uniquement hub / lnk / sat)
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

## Limites connues
- Les scripts SQL et les modèles dbt n'ont pas été exécutés sur un compte Snowflake. Seuls `dbt deps` et `dbt parse` ont été validés (dbt-core 1.13.0b1, dbt-snowflake 1.12.6, AutomateDV 0.10.1), avec des avertissements de dépréciation sur la syntaxe `arguments` des tests génériques.
- Les types des DDL RV et IM sont déduits de la sortie des macros AutomateDV et des modèles ; ils n'ont pas été comparés aux colonnes produites par un vrai `dbt build`.
- Les tests unitaires dbt ne couvrent que `prep_*` : les hachages binaires d'AutomateDV et les clés `BINARY(16)` rendent les jeux de données de test difficiles à valider sans compte Snowflake.
- Les tests unitaires dbt comparent des types numériques inférés : un écart de précision sur un compte réel est possible.
- Pas de test d'intégration Snowpipe : seuls le générateur, l'upload, le police avec dbt et la syntaxe dbt sont testés automatiquement.
- Pas de gestion de schéma évolutif : un changement de colonnes dans les CSV nécessite une mise à jour manuelle des tables RAW.

## Données
Toutes les données sont fictives, générées avec `random` et une seed. Aucun identifiant, secret ou nom d'objet réel n'est inclus.
