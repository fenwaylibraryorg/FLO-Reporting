--metadb:function shelfList

DROP FUNCTION IF EXISTS shelfList;

CREATE FUNCTION shelfList(
  shelving_location text DEFAULT '%',
  call_no text DEFAULT ''
)
RETURNS TABLE(
  hrid text,
  holdings_location text,
  call_number_prefix text,
  call_number text,
  title text,
  contributor_name text,
  publisher text,
  date_of_publication text,
  holdings_statement text,
  vufind_url text 
  )
AS $$
with inst_contributors as (
  select ic.instance_id, ic.contributor_name
  from folio_derived.instance_contributors ic where ic.contributor_is_primary='TRUE'
  group by ic.instance_id,ic.contributor_name
  ),
  inst_publishers as (
  select ip.instance_id, ip.publisher, ip.date_of_publication
  from folio_derived.instance_publication ip where ip.publication_ordinality='1'
  group by ip.instance_id, ip.publisher, ip.date_of_publication),
  hdg_statements as (
  select hs2.holdings_id, STRING_AGG(hs2.holdings_statement, ' | '::TEXT) as holdings_statement
  from folio_derived.holdings_statements hs2
  group by hs2.holdings_id
  ) 
select distinct
  it.hrid,
  lt.name as holdings_location,
  hrt.call_number_prefix,
  hrt.call_number,
  it.title,
  ic2.contributor_name,
  ip.publisher,
  ip.date_of_publication,
  hs.holdings_statement,
  concat('https://catalog.bostonathenaeum.org/Record/', it.hrid) as vufind_url
from folio_inventory.holdings_record__t hrt 
left join folio_inventory.location__t lt on (hrt.permanent_location_id = lt.id)
left join folio_inventory.loclibrary__t lib on (lt.library_id = lib.id)
left join folio_inventory.instance__t it on (hrt.instance_id = it.id)
left join inst_contributors ic2 on (it.id = ic2.instance_id)
left join inst_publishers ip on (it.id = ip.instance_id) 
left join hdg_statements hs on (hs.holdings_id = hrt.id) 
where hrt.call_number like call_no and lt.code ilike shelving_location 
order by hrt.call_number
$$
LANGUAGE SQL
STABLE
PARALLEL SAFE;
