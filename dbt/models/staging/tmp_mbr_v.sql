{{ config(tags=["mbr"]) }}

{%- set yaml_metadata -%}
source_model: 'prep_mbr'
derived_columns:
  LB_ORIGINE: "!DEMO"
  DT_ORIG: "NULL"
  FG_RETIRE: "!N"
hashed_columns:
  PK_MBR:
    - "ID_MBR"
  ID_EMPREINTE_MBR:
    is_hashdiff: true
    columns:
      - "DT_NAIS"
      - "CD_REGION"
      - "LB_EMAIL"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}

{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
