{{ config(tags=["sin"]) }}

{%- set source_model = ["tmp_sin_v"] -%}
{%- set src_pk = "PK_POL_SIN" -%}
{%- set src_fk = ["PK_POL", "PK_SIN"] -%}
{%- set src_ldts = "DT_INTEG" -%}
{%- set src_source = "LB_ORIGINE" -%}
{%- set src_extra_columns = ["DT_ORIG", "LB_FICHIER", "FG_RETIRE"] -%}

{{ automate_dv.link(src_pk=src_pk, src_fk=src_fk, src_ldts=src_ldts,
                    src_extra_columns=src_extra_columns,
                    src_source=src_source, source_model=source_model) }}
