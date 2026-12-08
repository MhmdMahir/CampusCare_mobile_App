begin;

-- Preserve existing campuses and allow an administrator to publish a map per campus.
alter table public.reporter_campuses
  add column map_geojson jsonb,
  add constraint reporter_campus_map_feature_collection check (
    map_geojson is null or (
      (map_geojson ->> 'type' = 'FeatureCollection') is true and
      (jsonb_typeof(map_geojson -> 'features') = 'array') is true and
      pg_column_size(map_geojson) <= 2097152
    )
  );

create function public.my_reporter_campuses()
returns table (id uuid, name text, map_geojson jsonb)
language sql stable security definer set search_path = ''
as $$
  select campus.id, btrim(campus.name), campus.map_geojson
  from public.reporter_campuses as campus
  where exists (
    select 1
    from public.reporter_location_assignments as assignment
    join public.reporter_locations as location on location.id = assignment.location_id
    where location.campus_id = campus.id and assignment.reporter_id = (select auth.uid())
  )
  order by campus.name, campus.id;
$$;

revoke all on function public.my_reporter_campuses() from public, anon, authenticated;
grant execute on function public.my_reporter_campuses() to authenticated;

commit;
