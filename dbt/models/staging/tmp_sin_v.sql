{{ config(tags=["sin"]) }}

{%- set yaml_metadata -%}
source_model: 'prep_sin'
derived_columns:
  LB_ORIGINE: "!DEMO"
  DT_ORIG: "NULL"
  FG_RETIRE: "!N"
hashed_columns:
  PK_SIN:
    - "ID_SIN"
  PK_POL:
    - "ID_POL"
  PK_POL_SIN:
    - "ID_POL"
    - "ID_SIN"
  ID_EMPREINTE_SIN:
    is_hashdiff: true
    columns:
      - "CD_TYPE_ACTE"
      - "DT_SIN"
      - "MT_FACT"
      - "MT_REMB"
      - "FG_MT_INCOH"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}

{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
