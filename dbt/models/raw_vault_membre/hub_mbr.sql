{{ config(tags=["mbr"]) }}

{%- set source_model = 'tmp_mbr_v' -%}

{%- set src_pk = 'PK_MBR' -%}
{%- set src_nk = ['ID_MBR'] -%}
{%- set src_ldts = 'DT_INTEG' -%}
{%- set src_source = 'LB_ORIGINE' -%}
{%- set src_extra_columns = ['DT_ORIG', 'LB_FICHIER', 'FG_RETIRE'] -%}

{{ automate_dv.hub(src_pk=src_pk, src_nk=src_nk, src_ldts=src_ldts,
                   src_source=src_source, source_model=source_model,
                   src_extra_columns=src_extra_columns) }}
