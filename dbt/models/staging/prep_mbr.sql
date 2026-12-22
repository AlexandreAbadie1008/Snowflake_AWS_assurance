{{ config(tags=["mbr"]) }}

select
    cast(member_id as varchar(16)) as ID_MBR,
    cast(birth_date as date) as DT_NAIS,
    cast(region as varchar(8)) as CD_REGION,
    cast(email as varchar(128)) as LB_EMAIL,
    cast(_file as varchar(512)) as LB_FICHIER,
    cast(_loaded_at as timestamp) as DT_INTEG
from {{ source('raw', 'members') }}
where member_id is not null
