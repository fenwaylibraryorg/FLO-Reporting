--metadb:function browses

DROP FUNCTION IF EXISTS browses;

CREATE FUNCTION browses(  
  start_checkin_date date DEFAULT '2000-01-01',
  end_checkin_date date DEFAULT '2050-01-01')
RETURNS TABLE(
  hrid text,
  title text,
  contributor_name text,
  material_type text,
  effective_location text,
  barcode text,
  in_house_use_count integer 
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
  )
select
	it2.hrid,
	it2.title,
	ic2.contributor_name,
	mtt."name" as material_type,
	lt2."name" as effective_location,
	it.barcode,
	count(distinct cit.id) as in_house_use_count
from
	folio_circulation.check_in__t cit
left join folio_inventory.item__t it on
	(it.id = cit.item_id)
left join folio_inventory.holdings_record__t hrt on
	(it.holdings_record_id = hrt.id)
left join folio_inventory.instance__t it2 on
	(it2.id = hrt.instance_id)
left join folio_inventory.material_type__t mtt on
	(mtt.id = it.material_type_id)
left join folio_inventory.location__t lt2 on
	(it.effective_location_id = lt2.id)
left join inst_contributors ic2 on
	(it2.id = ic2.instance_id)
where
	cit.occurred_date_time at TIME zone 'America/New_York' >= start_checkin_date
	and cit.occurred_date_time at TIME zone 'America/New_York' < end_checkin_date
	and cit.item_status_prior_to_check_in = 'Available'
	and it2.title is not null
group by
	it2.hrid,
	it2.title,
	ic2.contributor_name,
	mtt."name",
	lt2."name",
	it.barcode
order by
	count(distinct cit.id) desc,
	it2.title
$$
LANGUAGE SQL
STABLE
PARALLEL SAFE;
