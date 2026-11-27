create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, handle, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1), 'Adventurer'),
    nullif(lower(trim(new.raw_user_meta_data->>'handle')), ''),
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do update
  set
    display_name = excluded.display_name,
    handle = coalesce(public.profiles.handle, excluded.handle);
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select p.is_admin from public.profiles p where p.id = auth.uid()),
    false
  );
$$;

grant execute on function public.is_admin() to authenticated, anon;

create or replace function public.protect_profile_admin_column()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(
    auth.role(),
    current_setting('request.jwt.claim.role', true),
    ''
  );
begin
  if v_jwt_role in ('authenticated', 'anon') then
    if tg_op = 'INSERT' then
      new.is_admin := false;
    elsif tg_op = 'UPDATE' then
      if new.is_admin is distinct from old.is_admin then
        raise exception 'Permission denied: is_admin cannot be modified from the client.'
          using errcode = '42501';
      end if;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile_admin on public.profiles;
create trigger trg_protect_profile_admin
  before insert or update on public.profiles
  for each row execute function public.protect_profile_admin_column();

create or replace function public.is_campaign_gm(p_campaign_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    public.is_admin()
    or exists (
      select 1
      from public.campaigns c
      where c.id = p_campaign_id
        and c.gm_id = auth.uid()
    ),
    false
  );
$$;

create or replace function public.is_campaign_participant(p_campaign_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    public.is_admin()
    or exists (
      select 1
      from public.campaigns c
      where c.id = p_campaign_id
        and c.gm_id = auth.uid()
    )
    or exists (
      select 1
      from public.campaign_members cm
      where cm.campaign_id = p_campaign_id
        and cm.user_id = auth.uid()
    ),
    false
  );
$$;

grant execute on function public.is_campaign_gm(uuid) to authenticated;
grant execute on function public.is_campaign_participant(uuid) to authenticated;

create or replace function public.is_handle_available(
  p_handle text,
  p_exclude_user_id uuid default null
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select not exists (
    select 1
    from public.profiles p
    where lower(p.handle) = lower(trim(coalesce(p_handle, '')))
      and (p_exclude_user_id is null or p.id <> p_exclude_user_id)
  );
$$;

grant execute on function public.is_handle_available(text, uuid) to authenticated, anon;

alter table public.profiles enable row level security;
alter table public.weapons enable row level security;
alter table public.compendium_armors enable row level security;
alter table public.compendium_items enable row level security;
alter table public.skill_trees enable row level security;
alter table public.perk_nodes enable row level security;
alter table public.compendium_keywords enable row level security;
alter table public.characters enable row level security;
alter table public.campaigns enable row level security;
alter table public.campaign_members enable row level security;
alter table public.vtt_folders enable row level security;
alter table public.vtt_encounters enable row level security;
alter table public.vtt_roster_actors enable row level security;
alter table public.vtt_tokens enable row level security;
alter table public.vtt_logs enable row level security;
alter table public.collection_folders enable row level security;
alter table public.collection_actors enable row level security;
alter table public.user_asset_folders enable row level security;
alter table public.user_assets enable row level security;
alter table public.user_asset_preferences enable row level security;

drop policy if exists "Profiles are viewable by authenticated users" on public.profiles;
create policy "Profiles are viewable by authenticated users"
  on public.profiles for select to authenticated using (true);

drop policy if exists "Users can insert their own profile" on public.profiles;
create policy "Users can insert their own profile"
  on public.profiles for insert to authenticated
  with check (auth.uid() = id and is_admin = false);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update to authenticated
  using (auth.uid() = id)
  with check (
    auth.uid() = id
    and is_admin = coalesce(
      (select p.is_admin from public.profiles p where p.id = auth.uid()),
      false
    )
  );

drop policy if exists "Everyone can view weapons" on public.weapons;
create policy "Everyone can view weapons"
  on public.weapons for select using (true);

drop policy if exists "Admins can insert weapons" on public.weapons;
create policy "Admins can insert weapons"
  on public.weapons for insert to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update weapons" on public.weapons;
create policy "Admins can update weapons"
  on public.weapons for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete weapons" on public.weapons;
create policy "Admins can delete weapons"
  on public.weapons for delete to authenticated
  using (public.is_admin());

drop policy if exists "Everyone can view compendium armors" on public.compendium_armors;
create policy "Everyone can view compendium armors"
  on public.compendium_armors for select using (true);

drop policy if exists "Admins can insert compendium armors" on public.compendium_armors;
create policy "Admins can insert compendium armors"
  on public.compendium_armors for insert to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update compendium armors" on public.compendium_armors;
create policy "Admins can update compendium armors"
  on public.compendium_armors for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete compendium armors" on public.compendium_armors;
create policy "Admins can delete compendium armors"
  on public.compendium_armors for delete to authenticated
  using (public.is_admin());

drop policy if exists "Everyone can view compendium items" on public.compendium_items;
create policy "Everyone can view compendium items"
  on public.compendium_items for select using (true);

drop policy if exists "Admins can insert compendium items" on public.compendium_items;
create policy "Admins can insert compendium items"
  on public.compendium_items for insert to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update compendium items" on public.compendium_items;
create policy "Admins can update compendium items"
  on public.compendium_items for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete compendium items" on public.compendium_items;
create policy "Admins can delete compendium items"
  on public.compendium_items for delete to authenticated
  using (public.is_admin());

drop policy if exists "Skill trees are viewable by everyone" on public.skill_trees;
create policy "Skill trees are viewable by everyone"
  on public.skill_trees for select using (true);

drop policy if exists "Admins can insert skill trees" on public.skill_trees;
create policy "Admins can insert skill trees"
  on public.skill_trees for insert to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update skill trees" on public.skill_trees;
create policy "Admins can update skill trees"
  on public.skill_trees for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete skill trees" on public.skill_trees;
create policy "Admins can delete skill trees"
  on public.skill_trees for delete to authenticated
  using (public.is_admin());

drop policy if exists "Perk nodes are viewable by everyone" on public.perk_nodes;
create policy "Perk nodes are viewable by everyone"
  on public.perk_nodes for select using (true);

drop policy if exists "Admins can insert perk nodes" on public.perk_nodes;
create policy "Admins can insert perk nodes"
  on public.perk_nodes for insert to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update perk nodes" on public.perk_nodes;
create policy "Admins can update perk nodes"
  on public.perk_nodes for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete perk nodes" on public.perk_nodes;
create policy "Admins can delete perk nodes"
  on public.perk_nodes for delete to authenticated
  using (public.is_admin());

drop policy if exists "Everyone can view compendium keywords" on public.compendium_keywords;
create policy "Everyone can view compendium keywords"
  on public.compendium_keywords for select using (true);

drop policy if exists "Admins can insert compendium keywords" on public.compendium_keywords;
create policy "Admins can insert compendium keywords"
  on public.compendium_keywords for insert to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update compendium keywords" on public.compendium_keywords;
create policy "Admins can update compendium keywords"
  on public.compendium_keywords for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete compendium keywords" on public.compendium_keywords;
create policy "Admins can delete compendium keywords"
  on public.compendium_keywords for delete to authenticated
  using (public.is_admin());

drop policy if exists "Characters viewable by authenticated users in VTT" on public.characters;
create policy "Characters viewable by authenticated users in VTT"
  on public.characters for select to authenticated using (true);

drop policy if exists "Owners can insert their own characters" on public.characters;
create policy "Owners can insert their own characters"
  on public.characters for insert to authenticated
  with check (auth.uid() = owner_id);

drop policy if exists "Owners, assigned VTT players, campaign GMs, and admins can update characters" on public.characters;
create policy "Owners, assigned VTT players, campaign GMs, and admins can update characters"
  on public.characters for update to authenticated
  using (
    auth.uid() = owner_id
    or public.is_admin()
    or exists (
      select 1
      from public.vtt_roster_actors ra
      where ra.character_id = public.characters.id
        and ra.owner_id = auth.uid()
    )
    or exists (
      select 1
      from public.vtt_tokens vt
      where vt.character_id = public.characters.id
        and vt.owner_id = auth.uid()
    )
    or exists (
      select 1
      from public.vtt_roster_actors ra
      join public.campaigns c on c.id = ra.campaign_id
      where ra.character_id = public.characters.id
        and c.gm_id = auth.uid()
    )
    or exists (
      select 1
      from public.vtt_tokens vt
      join public.vtt_encounters ve on ve.id = vt.encounter_id
      left join public.campaigns c on c.id = ve.campaign_id
      where vt.character_id = public.characters.id
        and (ve.gm_id = auth.uid() or c.gm_id = auth.uid())
    )
    or exists (
      select 1
      from public.campaign_members cm
      join public.campaigns c on c.id = cm.campaign_id
      where cm.user_id = public.characters.owner_id
        and c.gm_id = auth.uid()
    )
  )
  with check (
    auth.uid() = owner_id
    or public.is_admin()
    or exists (
      select 1
      from public.vtt_roster_actors ra
      where ra.character_id = public.characters.id
        and ra.owner_id = auth.uid()
    )
    or exists (
      select 1
      from public.vtt_tokens vt
      where vt.character_id = public.characters.id
        and vt.owner_id = auth.uid()
    )
    or exists (
      select 1
      from public.vtt_roster_actors ra
      join public.campaigns c on c.id = ra.campaign_id
      where ra.character_id = public.characters.id
        and c.gm_id = auth.uid()
    )
    or exists (
      select 1
      from public.vtt_tokens vt
      join public.vtt_encounters ve on ve.id = vt.encounter_id
      left join public.campaigns c on c.id = ve.campaign_id
      where vt.character_id = public.characters.id
        and (ve.gm_id = auth.uid() or c.gm_id = auth.uid())
    )
    or exists (
      select 1
      from public.campaign_members cm
      join public.campaigns c on c.id = cm.campaign_id
      where cm.user_id = public.characters.owner_id
        and c.gm_id = auth.uid()
    )
  );

drop policy if exists "Owners can delete their own characters" on public.characters;
create policy "Owners can delete their own characters"
  on public.characters for delete to authenticated
  using (auth.uid() = owner_id);

drop policy if exists "Authenticated users can view campaigns" on public.campaigns;
create policy "Authenticated users can view campaigns"
  on public.campaigns for select to authenticated using (true);

drop policy if exists "Users can create their own campaigns as GM" on public.campaigns;
create policy "Users can create their own campaigns as GM"
  on public.campaigns for insert to authenticated
  with check (auth.uid() = gm_id);

drop policy if exists "GMs can update their own campaigns" on public.campaigns;
create policy "GMs can update their own campaigns"
  on public.campaigns for update to authenticated
  using (auth.uid() = gm_id);

drop policy if exists "GMs can delete their own campaigns" on public.campaigns;
create policy "GMs can delete their own campaigns"
  on public.campaigns for delete to authenticated
  using (auth.uid() = gm_id);

drop policy if exists "Authenticated users can view campaign members" on public.campaign_members;
create policy "Authenticated users can view campaign members"
  on public.campaign_members for select to authenticated using (true);

drop policy if exists "Authenticated users can join a campaign" on public.campaign_members;
create policy "Authenticated users can join a campaign"
  on public.campaign_members for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can leave a campaign or GM can remove" on public.campaign_members;
create policy "Users can leave a campaign or GM can remove"
  on public.campaign_members for delete to authenticated
  using (
    auth.uid() = user_id
    or public.is_campaign_gm(campaign_id)
  );

drop policy if exists "Authenticated users can view vtt folders" on public.vtt_folders;
create policy "Authenticated users can view vtt folders"
  on public.vtt_folders for select to authenticated
  using (public.is_campaign_participant(campaign_id));

drop policy if exists "Campaign GM can manage vtt folders" on public.vtt_folders;
create policy "Campaign GM can manage vtt folders"
  on public.vtt_folders for all to authenticated
  using (public.is_campaign_gm(campaign_id))
  with check (public.is_campaign_gm(campaign_id));

drop policy if exists "Authenticated users can view encounters" on public.vtt_encounters;
create policy "Authenticated users can view encounters"
  on public.vtt_encounters for select to authenticated
  using (
    campaign_id is null
    or public.is_campaign_participant(campaign_id)
  );

drop policy if exists "Authenticated users can insert encounters" on public.vtt_encounters;
create policy "Authenticated users can insert encounters"
  on public.vtt_encounters for insert to authenticated
  with check (
    public.is_admin()
    or (
      auth.uid() = gm_id
      and (campaign_id is null or public.is_campaign_gm(campaign_id))
    )
  );

drop policy if exists "Authenticated users can update encounters" on public.vtt_encounters;
create policy "Authenticated users can update encounters"
  on public.vtt_encounters for update to authenticated
  using (
    (campaign_id is null and auth.uid() = gm_id)
    or (campaign_id is not null and public.is_campaign_participant(campaign_id))
  )
  with check (
    (campaign_id is null and auth.uid() = gm_id)
    or (campaign_id is not null and public.is_campaign_participant(campaign_id))
  );

drop policy if exists "Authenticated users can delete encounters" on public.vtt_encounters;
create policy "Authenticated users can delete encounters"
  on public.vtt_encounters for delete to authenticated
  using (
    auth.uid() = gm_id
    or (campaign_id is not null and public.is_campaign_gm(campaign_id))
  );

drop policy if exists "Authenticated users can view vtt roster actors" on public.vtt_roster_actors;
create policy "Authenticated users can view vtt roster actors"
  on public.vtt_roster_actors for select to authenticated
  using (public.is_campaign_participant(campaign_id));

drop policy if exists "Campaign GM or owner can insert vtt roster actors" on public.vtt_roster_actors;
create policy "Campaign GM or owner can insert vtt roster actors"
  on public.vtt_roster_actors for insert to authenticated
  with check (
    owner_id = auth.uid()
    or public.is_campaign_gm(campaign_id)
  );

drop policy if exists "Campaign GM or owner can update vtt roster actors" on public.vtt_roster_actors;
create policy "Campaign GM or owner can update vtt roster actors"
  on public.vtt_roster_actors for update to authenticated
  using (
    owner_id = auth.uid()
    or public.is_campaign_gm(campaign_id)
  )
  with check (
    owner_id = auth.uid()
    or public.is_campaign_gm(campaign_id)
  );

drop policy if exists "Campaign GM or owner can delete vtt roster actors" on public.vtt_roster_actors;
create policy "Campaign GM or owner can delete vtt roster actors"
  on public.vtt_roster_actors for delete to authenticated
  using (
    owner_id = auth.uid()
    or public.is_campaign_gm(campaign_id)
  );

drop policy if exists "Authenticated users can view tokens" on public.vtt_tokens;
create policy "Authenticated users can view tokens"
  on public.vtt_tokens for select to authenticated
  using (
    exists (
      select 1
      from public.vtt_encounters e
      where e.id = vtt_tokens.encounter_id
        and (e.campaign_id is null or public.is_campaign_participant(e.campaign_id))
    )
  );

drop policy if exists "Campaign participants can manage tokens" on public.vtt_tokens;
create policy "Campaign participants can manage tokens"
  on public.vtt_tokens for all to authenticated
  using (
    exists (
      select 1
      from public.vtt_encounters e
      where e.id = vtt_tokens.encounter_id
        and (e.campaign_id is null or public.is_campaign_participant(e.campaign_id))
    )
  )
  with check (
    exists (
      select 1
      from public.vtt_encounters e
      where e.id = vtt_tokens.encounter_id
        and (e.campaign_id is null or public.is_campaign_participant(e.campaign_id))
    )
  );

drop policy if exists "Campaign participants can view vtt logs" on public.vtt_logs;
create policy "Campaign participants can view vtt logs"
  on public.vtt_logs for select to authenticated
  using (
    public.is_campaign_participant(campaign_id)
    and (
      jsonb_typeof(payload->'recipient_ids') is distinct from 'array'
      or sender_id = auth.uid()
      or (payload->'recipient_ids') ? (auth.uid())::text
      or public.is_admin()
    )
  );

drop policy if exists "Campaign participants can insert vtt logs" on public.vtt_logs;
create policy "Campaign participants can insert vtt logs"
  on public.vtt_logs for insert to authenticated
  with check (
    auth.uid() is not null
    and public.is_campaign_participant(campaign_id)
  );

drop policy if exists "GM or sender can delete vtt logs" on public.vtt_logs;
create policy "GM or sender can delete vtt logs"
  on public.vtt_logs for delete to authenticated
  using (
    sender_id = auth.uid()
    or public.is_campaign_gm(campaign_id)
  );

drop policy if exists "Users can manage own collection folders" on public.collection_folders;
create policy "Users can manage own collection folders"
  on public.collection_folders for all to authenticated
  using (public.is_admin() or owner_id = auth.uid())
  with check (public.is_admin() or owner_id = auth.uid());

drop policy if exists "Users can manage own collection actors" on public.collection_actors;
create policy "Users can manage own collection actors"
  on public.collection_actors for all to authenticated
  using (public.is_admin() or owner_id = auth.uid())
  with check (public.is_admin() or owner_id = auth.uid());

drop policy if exists "Users can manage own asset folders" on public.user_asset_folders;
create policy "Users can manage own asset folders"
  on public.user_asset_folders for all to authenticated
  using (public.is_admin() or owner_id = auth.uid())
  with check (public.is_admin() or owner_id = auth.uid());

drop policy if exists "Users can manage own assets" on public.user_assets;
create policy "Users can manage own assets"
  on public.user_assets for all to authenticated
  using (public.is_admin() or owner_id = auth.uid())
  with check (public.is_admin() or owner_id = auth.uid());

drop policy if exists "Users can manage own asset preferences" on public.user_asset_preferences;
create policy "Users can manage own asset preferences"
  on public.user_asset_preferences for all to authenticated
  using (public.is_admin() or owner_id = auth.uid())
  with check (public.is_admin() or owner_id = auth.uid());

drop policy if exists "Public can view compendium icons" on storage.objects;
create policy "Public can view compendium icons"
  on storage.objects for select
  using (bucket_id = 'compendium-icons');

drop policy if exists "Admins can upload compendium icons" on storage.objects;
create policy "Admins can upload compendium icons"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'compendium-icons' and public.is_admin());

drop policy if exists "Admins can update compendium icons" on storage.objects;
create policy "Admins can update compendium icons"
  on storage.objects for update to authenticated
  using (bucket_id = 'compendium-icons' and public.is_admin());

drop policy if exists "Admins can delete compendium icons" on storage.objects;
create policy "Admins can delete compendium icons"
  on storage.objects for delete to authenticated
  using (bucket_id = 'compendium-icons' and public.is_admin());

drop policy if exists "Public can view vtt maps" on storage.objects;
create policy "Public can view vtt maps"
  on storage.objects for select
  using (bucket_id = 'vtt-maps');

drop policy if exists "Authenticated users can upload vtt maps" on storage.objects;
create policy "Authenticated users can upload vtt maps"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'vtt-maps');

drop policy if exists "Authenticated users can update own vtt maps" on storage.objects;
create policy "Authenticated users can update own vtt maps"
  on storage.objects for update to authenticated
  using (bucket_id = 'vtt-maps' and owner = auth.uid());

drop policy if exists "Authenticated users can delete own vtt maps" on storage.objects;
create policy "Authenticated users can delete own vtt maps"
  on storage.objects for delete to authenticated
  using (bucket_id = 'vtt-maps' and owner = auth.uid());

drop policy if exists "Public can view user assets" on storage.objects;
create policy "Public can view user assets"
  on storage.objects for select
  using (bucket_id = 'user-assets');

drop policy if exists "Users can upload to own user-assets folder" on storage.objects;
create policy "Users can upload to own user-assets folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'user-assets'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can update own user-assets folder" on storage.objects;
create policy "Users can update own user-assets folder"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'user-assets'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can delete own user-assets folder" on storage.objects;
create policy "Users can delete own user-assets folder"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'user-assets'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
