create or replace view public.v_active_weapons
with (security_invoker = true) as
select *
from public.weapons
where is_active = true
order by name asc;

create or replace view public.v_active_armors
with (security_invoker = true) as
select *
from public.compendium_armors
where is_active = true
  and coalesce((rule_hooks->>'__is_active')::boolean, true) = true;

create or replace view public.v_active_items
with (security_invoker = true) as
select *
from public.compendium_items
where is_active = true
  and coalesce((rule_hooks->>'__is_active')::boolean, true) = true;

create or replace view public.v_active_skill_trees
with (security_invoker = true) as
select
  st.*,
  count(pn.id) filter (where pn.is_active = true)::int as active_node_count,
  count(pn.id) filter (where pn.is_active = true and pn.node_type = 'combat_art')::int as combat_art_count,
  count(pn.id) filter (where pn.is_active = true and pn.node_type = 'passive_upgrade')::int as passive_count
from public.skill_trees st
left join public.perk_nodes pn on pn.tree_id = st.id
where st.is_active = true
group by st.id
order by st.name asc;

create or replace view public.v_active_perk_nodes
with (security_invoker = true) as
select *
from public.perk_nodes
where is_active = true
order by tier asc, name asc;

create or replace view public.v_active_standalone_arts
with (security_invoker = true) as
select *
from public.perk_nodes
where is_active = true
  and tree_id is null
order by name asc;

create or replace view public.v_active_keywords
with (security_invoker = true) as
select *
from public.compendium_keywords
where is_active = true
order by term asc;

grant select on public.v_active_weapons to authenticated, anon;
grant select on public.v_active_armors to authenticated, anon;
grant select on public.v_active_items to authenticated, anon;
grant select on public.v_active_skill_trees to authenticated, anon;
grant select on public.v_active_perk_nodes to authenticated, anon;
grant select on public.v_active_standalone_arts to authenticated, anon;
grant select on public.v_active_keywords to authenticated, anon;

create or replace view public.v_user_campaigns
with (security_invoker = true) as
select
  c.*,
  case
    when c.gm_id = auth.uid() then 'gm'
    else 'player'
  end as membership_role,
  (
    select count(*)::int
    from public.campaign_members cm
    where cm.campaign_id = c.id
  ) as member_count,
  (
    select count(*)::int
    from public.vtt_encounters e
    where e.campaign_id = c.id
  ) as scene_count
from public.campaigns c
where c.gm_id = auth.uid()
   or exists (
     select 1
     from public.campaign_members cm
     where cm.campaign_id = c.id
       and cm.user_id = auth.uid()
   );

create or replace view public.v_vtt_campaign_scenes
with (security_invoker = true) as
select
  e.*,
  (
    select count(*)::int
    from public.vtt_tokens t
    where t.encounter_id = e.id
  ) as token_count
from public.vtt_encounters e;

create or replace view public.v_visible_vtt_tokens
with (security_invoker = true) as
select t.*
from public.vtt_tokens t
join public.vtt_encounters e on e.id = t.encounter_id
where not coalesce(t.is_hidden, false)
   or t.owner_id = auth.uid()
   or e.gm_id = auth.uid()
   or (e.campaign_id is not null and public.is_campaign_gm(e.campaign_id));

create or replace view public.v_user_assets_with_folders
with (security_invoker = true) as
select
  ua.*,
  uaf.name as folder_name,
  uaf.slug as folder_slug,
  uaf.color as folder_color
from public.user_assets ua
left join public.user_asset_folders uaf on uaf.id = ua.folder_id
where ua.owner_id = auth.uid();

grant select on public.v_user_campaigns to authenticated;
grant select on public.v_vtt_campaign_scenes to authenticated;
grant select on public.v_visible_vtt_tokens to authenticated;
grant select on public.v_user_assets_with_folders to authenticated;

create or replace function public.soft_delete_skill_tree(p_tree_id uuid)
returns void
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_suffix text := '-archived-' || extract(epoch from now())::bigint::text;
begin
  if not public.is_admin() then
    raise exception 'Permission denied: Admin privileges required.'
      using errcode = '42501';
  end if;

  update public.skill_trees
  set
    is_active = false,
    slug = regexp_replace(slug, '-archived-[0-9a-z]+$', '', 'i') || v_suffix
  where id = p_tree_id;

  update public.perk_nodes
  set
    is_active = false,
    rule_hooks = coalesce(rule_hooks, '{}'::jsonb) || '{"__is_active": false}'::jsonb
  where tree_id = p_tree_id;
end;
$$;

create or replace function public.soft_delete_perk_node(p_node_id uuid)
returns void
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_suffix text := '-archived-' || extract(epoch from now())::bigint::text;
begin
  if not public.is_admin() then
    raise exception 'Permission denied: Admin privileges required.'
      using errcode = '42501';
  end if;

  update public.perk_nodes
  set
    is_active = false,
    slug = regexp_replace(slug, '-archived-[0-9a-z]+$', '', 'i') || v_suffix,
    rule_hooks = coalesce(rule_hooks, '{}'::jsonb) || '{"__is_active": false}'::jsonb
  where id = p_node_id;
end;
$$;

create or replace function public.soft_delete_weapon(p_weapon_id uuid)
returns void
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_suffix text := '-archived-' || extract(epoch from now())::bigint::text;
begin
  if not public.is_admin() then
    raise exception 'Permission denied: Admin privileges required.'
      using errcode = '42501';
  end if;

  update public.weapons
  set
    is_active = false,
    slug = regexp_replace(slug, '-archived-[0-9a-z]+$', '', 'i') || v_suffix,
    rule_hooks = coalesce(rule_hooks, '{}'::jsonb) || '{"__is_active": false}'::jsonb
  where id = p_weapon_id;
end;
$$;

create or replace function public.soft_delete_armor(p_armor_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Permission denied: Admin privileges required.'
      using errcode = '42501';
  end if;

  update public.compendium_armors
  set
    is_active = false,
    slug = regexp_replace(slug, '-archived-[a-z0-9]+$', '', 'i') || '-archived-' || substr(md5(random()::text), 1, 6),
    rule_hooks = coalesce(rule_hooks, '{}'::jsonb) || '{"__is_active": false}'::jsonb
  where id = p_armor_id;
end;
$$;

create or replace function public.soft_delete_item(p_item_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Permission denied: Admin privileges required.'
      using errcode = '42501';
  end if;

  update public.compendium_items
  set
    is_active = false,
    slug = regexp_replace(slug, '-archived-[a-z0-9]+$', '', 'i') || '-archived-' || substr(md5(random()::text), 1, 6),
    rule_hooks = coalesce(rule_hooks, '{}'::jsonb) || '{"__is_active": false}'::jsonb
  where id = p_item_id;
end;
$$;

grant execute on function public.soft_delete_skill_tree(uuid) to authenticated;
grant execute on function public.soft_delete_perk_node(uuid) to authenticated;
grant execute on function public.soft_delete_weapon(uuid) to authenticated;
grant execute on function public.soft_delete_armor(uuid) to authenticated;
grant execute on function public.soft_delete_item(uuid) to authenticated;

create or replace function public.get_compendium_bundle()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select case
    when public.is_admin() then jsonb_build_object(
      'weapons', coalesce(
        (select jsonb_agg(w order by w.name asc) from public.weapons w),
        '[]'::jsonb
      ),
      'armors', coalesce(
        (select jsonb_agg(a order by a.name asc) from public.compendium_armors a),
        '[]'::jsonb
      ),
      'items', coalesce(
        (select jsonb_agg(i order by i.name asc) from public.compendium_items i),
        '[]'::jsonb
      ),
      'skillTrees', coalesce(
        (select jsonb_agg(t order by t.name asc) from public.skill_trees t),
        '[]'::jsonb
      ),
      'perkNodes', coalesce(
        (select jsonb_agg(p order by p.tier asc, p.name asc) from public.perk_nodes p),
        '[]'::jsonb
      ),
      'keywords', coalesce(
        (select jsonb_agg(k order by k.term asc) from public.compendium_keywords k),
        '[]'::jsonb
      )
    )
    else jsonb_build_object(
      'weapons', coalesce(
        (select jsonb_agg(vw order by vw.name asc) from public.v_active_weapons vw),
        '[]'::jsonb
      ),
      'armors', coalesce(
        (select jsonb_agg(va order by va.name asc) from public.v_active_armors va),
        '[]'::jsonb
      ),
      'items', coalesce(
        (select jsonb_agg(vi order by vi.name asc) from public.v_active_items vi),
        '[]'::jsonb
      ),
      'skillTrees', coalesce(
        (select jsonb_agg(vt order by vt.name asc) from public.v_active_skill_trees vt),
        '[]'::jsonb
      ),
      'perkNodes', coalesce(
        (select jsonb_agg(vp order by vp.tier asc, vp.name asc) from public.v_active_perk_nodes vp),
        '[]'::jsonb
      ),
      'keywords', coalesce(
        (select jsonb_agg(vk order by vk.term asc) from public.v_active_keywords vk),
        '[]'::jsonb
      )
    )
  end;
$$;

grant execute on function public.get_compendium_bundle() to authenticated, anon;

create or replace function public.get_user_campaigns_bundle()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'yourGames', coalesce(
      (
        select jsonb_agg(vc order by vc.created_at desc)
        from public.v_user_campaigns vc
        where vc.membership_role = 'gm'
      ),
      '[]'::jsonb
    ),
    'joinedGames', coalesce(
      (
        select jsonb_agg(vc order by vc.created_at desc)
        from public.v_user_campaigns vc
        where vc.membership_role = 'player'
      ),
      '[]'::jsonb
    )
  );
$$;

grant execute on function public.get_user_campaigns_bundle() to authenticated;

create or replace function public.join_campaign_by_invite(p_invite_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_clean_code text := upper(trim(coalesce(p_invite_code, '')));
  v_campaign public.campaigns%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.'
      using errcode = '42501';
  end if;

  if v_clean_code = '' then
    raise exception 'Invite code is required.'
      using errcode = '22023';
  end if;

  select *
  into v_campaign
  from public.campaigns c
  where upper(c.invite_code) = v_clean_code
  limit 1;

  if not found then
    raise exception 'No game found with invite code "%".', v_clean_code
      using errcode = 'P0002';
  end if;

  if v_campaign.gm_id = v_uid then
    raise exception 'You are the Game Master of this game (it is already in Your Games).'
      using errcode = 'P0001';
  end if;

  if exists (
    select 1
    from public.campaign_members cm
    where cm.campaign_id = v_campaign.id
      and cm.user_id = v_uid
  ) then
    raise exception 'You have already joined this game.'
      using errcode = '23505';
  end if;

  insert into public.campaign_members (campaign_id, user_id)
  values (v_campaign.id, v_uid);

  return to_jsonb(v_campaign);
end;
$$;

grant execute on function public.join_campaign_by_invite(text) to authenticated;

create or replace function public.get_vtt_room_bundle(p_campaign_id uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = public
as $$
declare
  v_campaign public.campaigns%rowtype;
  v_active_scene_id uuid;
begin
  if not public.is_campaign_participant(p_campaign_id) then
    raise exception 'Permission denied: Not a member of this campaign.'
      using errcode = '42501';
  end if;

  select *
  into v_campaign
  from public.campaigns c
  where c.id = p_campaign_id;

  if not found then
    raise exception 'Campaign not found.'
      using errcode = 'P0002';
  end if;

  select s.id
  into v_active_scene_id
  from public.v_vtt_campaign_scenes s
  where s.campaign_id = p_campaign_id
  order by s.is_active_scene desc, s.sort_order asc, s.created_at asc
  limit 1;

  return jsonb_build_object(
    'campaign', to_jsonb(v_campaign),
    'activeSceneId', v_active_scene_id,
    'participants', coalesce(
      (
        select jsonb_agg(
          jsonb_build_object(
            'user_id', part.user_id,
            'display_name', part.display_name,
            'handle', part.handle,
            'role', part.role
          )
          order by part.role_sort asc, part.display_name asc
        )
        from (
          select distinct on (u.user_id)
            u.user_id,
            coalesce(p.display_name, 'Adventurer') as display_name,
            p.handle,
            u.role,
            case when u.role = 'gm' then 0 else 1 end as role_sort
          from (
            select v_campaign.gm_id as user_id, 'gm'::text as role
            union all
            select cm.user_id, 'player'::text as role
            from public.campaign_members cm
            where cm.campaign_id = p_campaign_id
              and cm.user_id <> v_campaign.gm_id
          ) u
          left join public.profiles p on p.id = u.user_id
          order by u.user_id, case when u.role = 'gm' then 0 else 1 end asc
        ) part
      ),
      '[]'::jsonb
    ),
    'scenes', coalesce(
      (
        select jsonb_agg(s order by s.sort_order asc, s.created_at asc)
        from public.v_vtt_campaign_scenes s
        where s.campaign_id = p_campaign_id
      ),
      '[]'::jsonb
    ),
    'folders', coalesce(
      (
        select jsonb_agg(f order by f.sort_order asc, f.created_at asc)
        from public.vtt_folders f
        where f.campaign_id = p_campaign_id
      ),
      '[]'::jsonb
    ),
    'rosterActors', coalesce(
      (
        select jsonb_agg(ra order by ra.sort_order asc, ra.created_at asc)
        from public.vtt_roster_actors ra
        where ra.campaign_id = p_campaign_id
      ),
      '[]'::jsonb
    ),
    'tokens', case
      when v_active_scene_id is null then '[]'::jsonb
      else coalesce(
        (
          select jsonb_agg(vt order by vt.created_at asc)
          from public.v_visible_vtt_tokens vt
          where vt.encounter_id = v_active_scene_id
        ),
        '[]'::jsonb
      )
    end,
    'logs', coalesce(
      (
        select jsonb_agg(recent_logs order by recent_logs.created_at asc)
        from (
          select l.*
          from public.vtt_logs l
          where l.campaign_id = p_campaign_id
          order by l.created_at desc
          limit 80
        ) recent_logs
      ),
      '[]'::jsonb
    ),
    'characters', coalesce(
      (
        select jsonb_agg(ch order by ch.name asc)
        from public.characters ch
        where ch.owner_id = auth.uid()
           or ch.owner_id = v_campaign.gm_id
           or public.is_campaign_gm(p_campaign_id)
           or exists (
             select 1
             from public.campaign_members cm
             where cm.campaign_id = p_campaign_id
               and cm.user_id = ch.owner_id
           )
      ),
      '[]'::jsonb
    )
  );
end;
$$;

grant execute on function public.get_vtt_room_bundle(uuid) to authenticated;

create or replace function public.activate_vtt_scene(
  p_campaign_id uuid,
  p_scene_id uuid
)
returns void
language plpgsql
security invoker
set search_path = public
as $$
begin
  if not public.is_campaign_gm(p_campaign_id) then
    raise exception 'Permission denied: Game Master privileges required.'
      using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.vtt_encounters e
    where e.id = p_scene_id
      and e.campaign_id = p_campaign_id
  ) then
    raise exception 'Scene does not belong to this campaign.'
      using errcode = 'P0002';
  end if;

  update public.vtt_encounters
  set
    is_active_scene = (id = p_scene_id),
    updated_at = now()
  where campaign_id = p_campaign_id
    and is_active_scene is distinct from (id = p_scene_id);
end;
$$;

grant execute on function public.activate_vtt_scene(uuid, uuid) to authenticated;

create or replace function public.get_collections_bundle()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'folders', coalesce(
      (
        select jsonb_agg(cf order by cf.sort_order asc, cf.created_at asc)
        from public.collection_folders cf
        where cf.owner_id = auth.uid()
      ),
      '[]'::jsonb
    ),
    'actors', coalesce(
      (
        select jsonb_agg(ca order by ca.sort_order asc, ca.created_at asc)
        from public.collection_actors ca
        where ca.owner_id = auth.uid()
      ),
      '[]'::jsonb
    )
  );
$$;

grant execute on function public.get_collections_bundle() to authenticated;

create or replace function public.get_user_assets_bundle()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_maps_id uuid;
  v_chars_id uuid;
  v_prefs public.user_asset_preferences%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.'
      using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.user_asset_folders f
    where f.owner_id = v_uid
  ) then
    insert into public.user_asset_folders (owner_id, parent_folder_id, name, slug, color, sort_order)
    values (v_uid, null, 'Maps', 'maps', '#C4491A', 0)
    returning id into v_maps_id;

    insert into public.user_asset_folders (owner_id, parent_folder_id, name, slug, color, sort_order)
    values (v_uid, null, 'Characters', 'characters', '#38B29A', 1)
    returning id into v_chars_id;

    insert into public.user_asset_preferences (owner_id, maps_folder_id, characters_folder_id, updated_at)
    values (v_uid, v_maps_id, v_chars_id, now())
    on conflict (owner_id) do update
    set
      maps_folder_id = coalesce(public.user_asset_preferences.maps_folder_id, excluded.maps_folder_id),
      characters_folder_id = coalesce(public.user_asset_preferences.characters_folder_id, excluded.characters_folder_id),
      updated_at = now();
  end if;

  select *
  into v_prefs
  from public.user_asset_preferences p
  where p.owner_id = v_uid;

  return jsonb_build_object(
    'folders', coalesce(
      (
        select jsonb_agg(f order by f.sort_order asc, f.created_at asc)
        from public.user_asset_folders f
        where f.owner_id = v_uid
      ),
      '[]'::jsonb
    ),
    'assets', coalesce(
      (
        select jsonb_agg(va order by va.created_at desc)
        from public.v_user_assets_with_folders va
      ),
      '[]'::jsonb
    ),
    'preferences', case
      when v_prefs.owner_id is not null then to_jsonb(v_prefs)
      else jsonb_build_object(
        'owner_id', v_uid,
        'maps_folder_id', null,
        'characters_folder_id', null
      )
    end
  );
end;
$$;

grant execute on function public.get_user_assets_bundle() to authenticated;
