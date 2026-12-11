--metadb:function overdueItemsHolds

DROP FUNCTION IF EXISTS overdueItemsHolds;

CREATE FUNCTION overdueItemsHolds()
RETURNS TABLE(
    hrid text,
    hold_count integer,
    title text,
    contributor_name text,
    barcode text,
    call_no text,
    item_effective_location text,
    item_status text,
    loan_date date, 
    due_date date,
    request_type text,
    request_date date 
  )
AS $$
with inst_contributors as (
select
	ic.instance_id,
	ic.contributor_name
from
	folio_derived.instance_contributors ic
where
	ic.contributor_is_primary = 'TRUE'
group by
	ic.instance_id,
	ic.contributor_name
  ),
  hold_count as (
  select count(rt.id) as hold_count, it2.id as instance_id
  from
  folio_inventory.instance__t it2
  left join folio_circulation.request__t rt on
    (rt.instance_id = it2.id)
  where rt.status like 'Open%'
  group by it2.id 
  ) 
select
	it2.hrid,
    hc.hold_count,
	it2.title,
    ic2.contributor_name, 
	it.barcode,
    concat(hrt.call_number_prefix, hrt.call_number) as call_no,
    loc.name as item_effective_location, 
    lt.item_status,
	(lt.loan_date at TIME zone 'America/New_York') ::date as loan_date,
	(lt.due_date  at TIME zone 'America/New_York') ::date as due_date,
    rt.request_type,
    (rt.request_date  at TIME zone 'America/New_York')::date as request_date
from
folio_circulation.loan__t lt
left join folio_circulation.loan lo on
	(lt.id = lo.id)
left join folio_inventory.item__t it on
	(lt.item_id = it.id)
left join folio_inventory.location__t loc on
    (it.effective_location_id = loc.id) 
left join folio_inventory.holdings_record__t hrt on
	(it.holdings_record_id = hrt.id)
left join folio_inventory.instance__t it2 on
	(it2.id = hrt.instance_id)
left join inst_contributors ic2 on
	(it2.id = ic2.instance_id)
left join folio_circulation.request__t rt on
    (rt.instance_id = it2.id) 
left join hold_count hc on 
    (hc.instance_id = it2.id) 
where
	rt.status like 'Open%'
	and (lt.due_date  at TIME zone 'America/New_York') < current_date
	and jsonb_extract_path_text(lo.jsonb,
	'status',
	'name') = 'Open' 
    and
    rt.request_type = 'Hold'
order by lt.due_date, rt."position"
$$
LANGUAGE SQL
STABLE
PARALLEL SAFE;
