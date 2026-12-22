{{ config(tags=["mbr"]) }}

-- Business Vault : dernière version connue de chaque membre (hub + satellite)
select
    h.PK_MBR,
    h.ID_MBR,
    s.DT_NAIS,
    s.CD_REGION,
    s.LB_EMAIL,
    s.DT_INTEG as DT_VALID_DEB
from {{ ref('hub_mbr') }} h
join {{ ref('sat_mbr') }} s on h.PK_MBR = s.PK_MBR
qualify row_number() over (partition by s.PK_MBR order by s.DT_INTEG desc) = 1
