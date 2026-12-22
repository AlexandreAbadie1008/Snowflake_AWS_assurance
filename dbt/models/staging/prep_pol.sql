{{ config(tags=["pol"]) }}

select
    cast(contract_id as varchar(16)) as ID_POL,
    cast(member_id as varchar(16)) as ID_MBR,
    cast(plan as varchar(16)) as CD_FORMULE,
    cast(start_date as date) as DT_DEB_POL,
    cast(monthly_premium as number(10, 2)) as MT_PRIME_MENS,
    cast(_file as varchar(512)) as LB_FICHIER,
    cast(_loaded_at as timestamp) as DT_INTEG
from {{ source('raw', 'contracts') }}
where contract_id is not null
  and member_id is not null
