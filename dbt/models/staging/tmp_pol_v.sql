{{ config(tags=["pol"]) }}

{%- set yaml_metadata -%}
source_model: 'prep_pol'
derived_columns:
  LB_ORIGINE: "!DEMO"
  DT_ORIG: "NULL"
  FG_RETIRE: "!N"
hashed_columns:
  PK_POL:
    - "ID_POL"
  PK_MBR:
    - "ID_MBR"
  PK_MBR_POL:
    - "ID_MBR"
    - "ID_POL"
  ID_EMPREINTE_POL:
    is_hashdiff: true
    columns:
      - "CD_FORMULE"
      - "DT_DEB_POL"
      - "MT_PRIME_MENS"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}

{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
