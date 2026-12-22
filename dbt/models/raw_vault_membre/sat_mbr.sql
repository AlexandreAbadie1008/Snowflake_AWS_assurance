{{ config(tags=["mbr"]) }}

{%- set yaml_metadata -%}
source_model: "tmp_mbr_v"
src_pk: "PK_MBR"
src_hashdiff:
  source_column: "ID_EMPREINTE_MBR"
  alias: "ID_EMPREINTE"
src_payload:
  - "DT_NAIS"
  - "CD_REGION"
  - "LB_EMAIL"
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
