{{ config(tags=["sin"]) }}

{%- set yaml_metadata -%}
source_model: "tmp_sin_v"
src_pk: "PK_SIN"
src_hashdiff:
  source_column: "ID_EMPREINTE_SIN"
  alias: "ID_EMPREINTE"
src_payload:
  - "CD_TYPE_ACTE"
  - "DT_SIN"
  - "MT_FACT"
  - "MT_REMB"
  - "FG_MT_INCOH"
  - "LB_FICHIER"
  - "DT_ORIG"
  - "FG_RETIRE"
src_ldts: "DT_INTEG"
src_source: "LB_ORIGINE"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}

{{ automate_dv.sat(src_pk=metadata_dict["src_pk"],
                   src_hashdiff=metadata_dict["src_hashdiff"],
                   src_payload=metadata_dict["src_payload"],
                   src_ldts=metadata_dict["src_ldts"],
                   src_source=metadata_dict["src_source"],
                   source_model=metadata_dict["source_model"]) }}
