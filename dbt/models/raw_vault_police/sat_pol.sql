{{ config(tags=["pol"]) }}

{%- set yaml_metadata -%}
source_model: "tmp_pol_v"
src_pk: "PK_POL"
src_hashdiff:
  source_column: "ID_EMPREINTE_POL"
  alias: "ID_EMPREINTE"
src_payload:
  - "CD_FORMULE"
  - "DT_DEB_POL"
  - "MT_PRIME_MENS"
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
