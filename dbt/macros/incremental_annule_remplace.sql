{#- Stratégie incrémentale « annule et remplace » : INSERT OVERWRITE vide la table cible puis la recharge
    en une seule opération atomique. Les tables d'Information Mart créées par DDL conservent ainsi leurs
    types, contraintes et commentaires, et un groupe disparu des sources disparaît de la table. -#}
{% macro get_incremental_annule_remplace_sql(arg_dict) -%}
    {%- set colonnes = arg_dict["dest_columns"] | map(attribute="name") | join(", ") -%}
    insert overwrite into {{ arg_dict["target_relation"] }} ({{ colonnes }})
    select {{ colonnes }} from {{ arg_dict["temp_relation"] }}
{%- endmacro %}
