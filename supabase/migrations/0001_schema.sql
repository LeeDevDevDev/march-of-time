create extension if not exists "pgcrypto";

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Adventurer',
  handle text unique,
  avatar_url text,
  is_admin boolean not null default false,
  sheet_theme text not null default 'light' check (sheet_theme in ('light', 'dark')),
  vtt_theme text not null default 'dark' check (vtt_theme in ('light', 'dark')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_handle_format_check check (handle is null or handle ~ '^[a-z0-9_]{3,24}$')
);

create table if not exists public.weapons (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  category text not null default 'Martial',
  ap_cost int not null default 1 check (ap_cost between 1 and 4),
  requires_aim boolean not null default false,
  gov_attribute text not null check (gov_attribute in ('Brawn', 'Agility', 'Technique', 'Iron', 'Cunning')),
  gov_skill text not null default 'Strike' check (gov_skill in ('Strike', 'Shoot')),
  base_damage int not null default 4,
  reach_tiles int not null default 1,
  thrown_range_tiles int,
  trait_name text not null,
  trait_description text not null,
  rule_hooks jsonb not null default '{}'::jsonb,
  is_official boolean not null default false,
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_weapons_is_active
  on public.weapons (is_active);

create table if not exists public.compendium_armors (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  weight_class text not null default 'Light' check (weight_class in ('Light', 'Medium', 'Heavy')),
  armor_sp int not null default 2 check (armor_sp >= 0),
  armor_dr int not null default 1 check (armor_dr >= 0),
  allows_dodge boolean not null default true,
  speed_penalty_tiles int not null default 0,
  description text not null default '',
  rule_hooks jsonb not null default '{}'::jsonb,
  is_official boolean not null default true,
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_compendium_armors_is_active
  on public.compendium_armors (is_active);

create table if not exists public.compendium_items (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  subcategory text not null default 'Adventuring Gear',
  default_quantity int not null default 1 check (default_quantity >= 1),
  stackable boolean not null default true,
  description text not null default '',
  rule_hooks jsonb not null default '{}'::jsonb,
  is_official boolean not null default true,
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_compendium_items_is_active
  on public.compendium_items (is_active);

create table if not exists public.skill_trees (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  description text not null,
  icon text,
  icon_color text,
  icon_tint_custom boolean not null default true,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create index if not exists idx_skill_trees_is_active
  on public.skill_trees (is_active);

create table if not exists public.perk_nodes (
  id uuid primary key default gen_random_uuid(),
  tree_id uuid references public.skill_trees(id) on delete cascade,
  slug text unique not null,
  name text not null,
  node_type text not null check (node_type in ('combat_art', 'passive_upgrade')),
  tier int not null default 1,
  perk_cost int not null default 1,
  ap_cost int,
  cooldown_rounds int,
  combat_tag text check (combat_tag in ('Crushing', 'Sweeping', 'Piercing', 'None')),
  description text not null,
  rule_hooks jsonb not null default '{}'::jsonb,
  parent_node_id uuid references public.perk_nodes(id) on delete set null,
  icon text,
  icon_color text,
  icon_tint_custom boolean not null default true,
  is_official boolean not null default true,
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  constraint perk_nodes_tier_check check (tier >= 1)
);

create index if not exists idx_perk_nodes_is_active
  on public.perk_nodes (is_active);

create index if not exists idx_perk_nodes_standalone
  on public.perk_nodes (node_type, name)
  where tree_id is null;

create table if not exists public.compendium_keywords (
  id uuid primary key default gen_random_uuid(),
  term text unique not null,
  category text not null default 'Core Mechanic',
  summary text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.characters (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null default 'Adventurer''s Character',
  level int not null default 1 check (level >= 1),
  attributes jsonb not null default '{"Brawn": 0, "Agility": 0, "Technique": 0, "Iron": 0, "Cunning": 0}'::jsonb,
  combat_skills jsonb not null default '{"Strike": 0, "Shoot": 0, "Parry": 0, "Dodge": 0, "Block": 0}'::jsonb,
  field_skills jsonb not null default '{"Athletics": 0, "Menace": 0, "Stealth": 0, "Tinkering": 0, "Medicine": 0, "Survival": 0, "Resolve": 0, "Perception": 0, "Sway": 0, "Lore": 0}'::jsonb,
  equipped_armor text not null default 'None' check (equipped_armor in ('None', 'Light', 'Medium', 'Heavy')),
  equipped_shield text not null default 'None' check (equipped_shield in ('None', 'Buckler', 'Heater', 'Tower')),
  weapon_slot_1_id uuid references public.weapons(id) on delete set null,
  weapon_slot_2_id uuid references public.weapons(id) on delete set null,
  active_weapon_slot int not null default 1 check (active_weapon_slot in (1, 2)),
  unlocked_perk_ids uuid[] not null default '{}',
  current_hp int not null default 5,
  current_sp int not null default 5,
  current_ap int not null default 4 check (current_ap between 0 and 6),
  active_cooldowns jsonb not null default '{}'::jsonb,
  inventory jsonb not null default '[]'::jsonb,
  notes text not null default '',
  portrait_url text,
  token_image_url text,
  token_appearance jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.campaigns (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  cover_image_url text,
  gm_id uuid not null references public.profiles(id) on delete cascade,
  invite_code text unique not null default upper(substr(md5(random()::text), 1, 6)),
  last_played_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.campaign_members (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  unique (campaign_id, user_id)
);

create table if not exists public.vtt_folders (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  scope text not null default 'maps' check (scope in ('maps', 'characters', 'npcs', 'items')),
  parent_folder_id uuid references public.vtt_folders(id) on delete cascade,
  name text not null,
  color text,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create index if not exists idx_vtt_folders_campaign_scope
  on public.vtt_folders (campaign_id, scope, sort_order);

create table if not exists public.vtt_encounters (
  id uuid primary key default gen_random_uuid(),
  gm_id uuid not null references public.profiles(id) on delete cascade,
  campaign_id uuid references public.campaigns(id) on delete cascade,
  folder_id uuid references public.vtt_folders(id) on delete set null,
  name text not null default 'Tactical Skirmish',
  is_active_scene boolean not null default true,
  map_image_url text,
  background_color text not null default '#0E1917',
  grid_mode text not null default 'square',
  grid_width int not null default 12,
  grid_height int not null default 8,
  scene_width int,
  scene_height int,
  grid_size_px int not null default 100,
  grid_offset_x int not null default 0,
  grid_offset_y int not null default 0,
  grid_opacity numeric(3,2) not null default 0.20,
  padding numeric(4,2) not null default 0.20,
  fog_enabled boolean not null default true,
  token_vision boolean not null default true,
  global_illumination boolean not null default false,
  darkness_level numeric(3,2) not null default 0.85,
  walls jsonb not null default '[]'::jsonb,
  lights jsonb not null default '[]'::jsonb,
  explored_fog jsonb not null default '{}'::jsonb,
  combat_active boolean not null default false,
  round_number int not null default 1,
  active_turn_token_id uuid,
  initiative_order jsonb not null default '[]'::jsonb,
  pending_clash jsonb,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint vtt_encounters_grid_mode_check check (grid_mode in ('square', 'hex', 'gridless'))
);

create index if not exists idx_vtt_encounters_campaign_id
  on public.vtt_encounters (campaign_id);

create table if not exists public.vtt_roster_actors (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  folder_id uuid references public.vtt_folders(id) on delete set null,
  character_id uuid references public.characters(id) on delete set null,
  collection_actor_id uuid,
  owner_id uuid references public.profiles(id) on delete set null,
  actor_kind text not null default 'character' check (actor_kind in ('character', 'npc')),
  is_unique boolean not null default true,
  name text not null,
  faction text not null default 'ally' check (faction in ('ally', 'enemy', 'neutral')),
  size int not null default 1,
  icon text,
  color text,
  portrait_url text,
  token_image_url text,
  token_appearance jsonb not null default '{}'::jsonb,
  max_hp int not null default 10,
  max_sp int not null default 5,
  max_ap int not null default 4,
  armor_dr int not null default 0,
  shield_block int not null default 0,
  move_feet int not null default 20,
  vision_feet int not null default 60,
  darkvision_feet int not null default 10,
  light_bright_feet int not null default 0,
  light_dim_feet int not null default 0,
  light_color text not null default '#F59E0B',
  npc_stats jsonb not null default '{}'::jsonb,
  notes text not null default '',
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_vtt_roster_actors_campaign_folder
  on public.vtt_roster_actors (campaign_id, folder_id, sort_order);

create table if not exists public.vtt_tokens (
  id uuid primary key default gen_random_uuid(),
  encounter_id uuid not null references public.vtt_encounters(id) on delete cascade,
  character_id uuid references public.characters(id) on delete set null,
  owner_id uuid references public.profiles(id) on delete set null,
  name text not null,
  faction text not null default 'ally' check (faction in ('ally', 'enemy', 'neutral')),
  x int not null default 1,
  y int not null default 1,
  q int not null default 0,
  r int not null default 0,
  world_x numeric(10,2),
  world_y numeric(10,2),
  size int not null default 1,
  icon text,
  color text,
  portrait_url text,
  token_image_url text,
  token_appearance jsonb not null default '{}'::jsonb,
  current_hp int not null default 5,
  max_hp int not null default 5,
  current_sp int not null default 5,
  max_sp int not null default 5,
  current_ap int not null default 4,
  max_ap int not null default 4,
  armor_dr int not null default 0,
  shield_block int not null default 0,
  shield_raised boolean not null default false,
  move_feet int not null default 20,
  vision_feet int not null default 60,
  darkvision_feet int not null default 10,
  light_bright_feet int not null default 0,
  light_dim_feet int not null default 0,
  light_color text not null default '#FF9B42',
  is_hidden boolean not null default false,
  statuses jsonb not null default '[]'::jsonb,
  npc_stats jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_vtt_tokens_encounter_id
  on public.vtt_tokens (encounter_id);

create table if not exists public.vtt_logs (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  encounter_id uuid references public.vtt_encounters(id) on delete cascade,
  sender_id uuid references public.profiles(id) on delete set null,
  sender_name text not null default 'System',
  kind text not null default 'roll' check (kind in ('roll', 'clash', 'damage', 'round', 'chat', 'system')),
  title text not null,
  detail text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_vtt_logs_campaign_created
  on public.vtt_logs (campaign_id, created_at desc);

create table if not exists public.collection_folders (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  parent_folder_id uuid references public.collection_folders(id) on delete cascade,
  name text not null,
  color text,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create index if not exists idx_collection_folders_owner
  on public.collection_folders (owner_id, sort_order);

create table if not exists public.collection_actors (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  folder_id uuid references public.collection_folders(id) on delete set null,
  source_character_id uuid references public.characters(id) on delete set null,
  actor_kind text not null default 'character' check (actor_kind in ('character', 'npc')),
  is_unique boolean not null default true,
  name text not null,
  faction text not null default 'ally' check (faction in ('ally', 'enemy', 'neutral')),
  size int not null default 1,
  icon text,
  color text,
  portrait_url text,
  token_image_url text,
  token_appearance jsonb not null default '{}'::jsonb,
  max_hp int not null default 10,
  max_sp int not null default 5,
  max_ap int not null default 4,
  armor_dr int not null default 0,
  shield_block int not null default 0,
  move_feet int not null default 20,
  vision_feet int not null default 60,
  darkvision_feet int not null default 10,
  light_bright_feet int not null default 0,
  light_dim_feet int not null default 0,
  light_color text not null default '#F59E0B',
  npc_stats jsonb not null default '{}'::jsonb,
  notes text not null default '',
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_collection_actors_owner_folder
  on public.collection_actors (owner_id, folder_id, sort_order);

create table if not exists public.user_asset_folders (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  parent_folder_id uuid references public.user_asset_folders(id) on delete cascade,
  name text not null,
  slug text not null,
  color text,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create index if not exists idx_user_asset_folders_owner
  on public.user_asset_folders (owner_id, sort_order);

create table if not exists public.user_assets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  folder_id uuid references public.user_asset_folders(id) on delete set null,
  name text not null,
  storage_bucket text not null default 'user-assets',
  storage_path text not null,
  public_url text not null,
  mime_type text,
  size_bytes bigint not null default 0,
  width int,
  height int,
  created_at timestamptz not null default now()
);

create index if not exists idx_user_assets_owner_folder
  on public.user_assets (owner_id, folder_id, created_at desc);

create table if not exists public.user_asset_preferences (
  owner_id uuid primary key references public.profiles(id) on delete cascade,
  maps_folder_id uuid references public.user_asset_folders(id) on delete set null,
  characters_folder_id uuid references public.user_asset_folders(id) on delete set null,
  updated_at timestamptz not null default now()
);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  (
    'compendium-icons',
    'compendium-icons',
    true,
    2097152,
    array['image/svg+xml', 'image/png', 'image/webp', 'image/jpeg']
  ),
  (
    'vtt-maps',
    'vtt-maps',
    true,
    10485760,
    array['image/png', 'image/jpeg', 'image/webp', 'image/svg+xml']
  ),
  (
    'user-assets',
    'user-assets',
    true,
    15728640,
    array['image/png', 'image/jpeg', 'image/webp', 'image/svg+xml', 'image/gif']
  )
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

alter table public.characters replica identity full;
alter table public.vtt_encounters replica identity full;
alter table public.vtt_tokens replica identity full;
alter table public.vtt_logs replica identity full;
alter table public.vtt_folders replica identity full;
alter table public.vtt_roster_actors replica identity full;

do $$
declare
  v_tbl text;
begin
  foreach v_tbl in array array[
    'characters',
    'vtt_encounters',
    'vtt_tokens',
    'vtt_logs',
    'vtt_folders',
    'vtt_roster_actors'
  ]
  loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', v_tbl);
    exception
      when duplicate_object or undefined_object then null;
    end;
  end loop;
end $$;
