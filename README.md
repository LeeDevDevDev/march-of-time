<div align="center">
  <img src="public/hilt.svg" alt="March of Time Logo" width="72" height="72" />

  # March of Time

  **A purpose-built 3-in-1 Tabletop RPG web platform combining an automated Character Sheet Manager, a rule-driven Content Forge, and a real-time Tactical Virtual Tabletop (VTT).**

  [![Angular](https://img.shields.io/badge/Angular-22-DD0031?logo=angular&logoColor=white)](https://angular.dev/)
  [![TypeScript](https://img.shields.io/badge/TypeScript-6.0-3178C6?logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
  [![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-v4-06B6D4?logo=tailwindcss&logoColor=white)](https://tailwindcss.com/)
  [![Three.js](https://img.shields.io/badge/Three.js_%2B_cannon--es-3D_Dice-000000?logo=threedotjs&logoColor=white)](https://threejs.org/)
  [![Supabase](https://img.shields.io/badge/Supabase-Postgres_%7C_Realtime_%7C_Auth-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com/)

  [**Live Demo**](https://leedevdevdev.github.io/march-of-time/) · [**Report Bug**](https://github.com/LeeDevDevDev/march-of-time/issues)
</div>

---

<!-- TODO: Drop a hero screenshot or short gameplay GIF here! Example:
![March of Time VTT & Action HUD](docs/screenshots/vtt-preview.png)
-->

## Overview

Most virtual tabletops are system-agnostic sandboxes—forcing groups to juggle external character sheet websites, manual math, and brittle third-party macros.

**March of Time** is engineered from the ground up around its tabletop combat ruleset so that **one shared TypeScript rules engine powers three synchronized surfaces**:

1. **Character Sheet & Builder** — Point-buy validation, dual-weapon loadouts, node-based skill trees, and zero-mental-math derived stats.
2. **Compendium & Rule Forge** — Live authoring tools for skill trees, Combat Arts, weapons, armor, items, and keywords backed by structured `jsonb` rule hooks.
3. **Real-Time Tactical VTT** — Multiplayer battlegrid with dynamic raycasted lighting/fog-of-war, deterministic 3D physics dice, and an interactive pre-roll clash HUD.

---

## Key Features

### Real-Time Tactical VTT
- **Square & Hex Battlegrids**: Multi-scene campaign rooms with map folders, grid alignment/padding controls, distance measurement, and reach-aware targeting.
- **Dynamic Lighting & Fog of War**: Custom 2D raycasting engine (`visibility.engine.ts`) computing real-time line-of-sight polygons against vision-blocking walls, colored light sources (bright/dim radii), and per-actor darkvision.
- **Deterministic 3D Physics Dice**: Built with **Three.js** and **cannon-es** (`dice-3d.engine.ts`), combining seeded rigid-body pre-simulation with quaternion face alignment so physical 3D polyhedral dice tumble naturally onto the authoritative roll result. Supports customizable materials and color themes.
- **Foundry-Inspired Token Action HUD**: Floating bottom dock surfacing equipped weapons, cooldown-tracked Combat Arts, `1 AP` pre-roll reactions, and standard actions—complete with live roll modifiers and flat damage previews.
- **Multiplayer Sync**: Powered by **Supabase Realtime** for synchronized token movement, initiative/combat carousel tracking, pending attack/defense clashes, 3D dice throws, and public or whispered roll logs.

### Character Sheet Manager & Tokenizer
- **Automated Derived Math**: Reactive calculation of **HP (Health)**, **SP (Stance & Posture)**, Armor DR, Stance Recovery, shield/heavy-weapon block values, movement tile penalties, and dual-governing-attribute field skills.
- **Interactive Skill Tree Canvas**: Pan-and-zoom node graph (`skill-tree-canvas`) for unlocking passive perks, active Combat Arts, and modular Combat Art upgrade slots.
- **Built-In Token Studio**: Custom avatar & token editor (`tokenizer-editor`) with image pan/zoom framing, ring colors, frame presets, and token shapes shared across sheets and VTT tokens.

### Rule-Driven Content Forge & Homebrew Collections
- **Live Rule Hooks (`PerkRuleHooks`)**: Creating or balancing a weapon trait, armor tier, or Combat Art in the Content Manager immediately updates character sheet math and VTT clash legality—no hardcoded ability scripts required.
- **Interactive Keyword System**: Rich text parser (`keyword-text`) that automatically highlights `[Keywords]` across descriptions and renders contextual rule tooltips on hover.
- **Content Collections**: Bundle custom skill trees, equipment, and standalone arts into toggleable collections for campaigns and playtesting.

---

## Designing *March of Time*

If you want to blame someone (or something) for this monstrosity I call *March of Time*, you can go ahead and blame *Dungeons & Dragons*, *Divinity: Original Sin 2*, and *Sekiro*.

Mainly *Dungeons & Dragons*.

I have played D&D for a long time. The system has plenty of flaws, but my main gripe is the d20 system. A 5% chance to roll a 1, a 5% chance to roll a 20. You throw the die and hope it helps further the narrative. Sometimes it does, sometimes it doesn't. The only mathematical "reassurance" you get is that the average roll of a d20 is 10.5, meaning you'll roll an 11 or higher half the time.

In practice, though, a single player only makes about 30 rolls per session – and that's being generous. You simply don't roll enough in one night to see that mathematical average smooth out a brutal cold streak.

So, after watching a player, a level 3 Fighter, go three straight rounds without hitting a single goblin because of bad rolls, I decided to try my hand at creating my own TTRPG.

<details>
<summary><strong>The 2d10 System</strong></summary>

There are plenty of other systems that solve the swinginess of the d20.

There's the card-deck approach. *Gloomhaven* does this, and it's smooth and deeply tactical. Maybe *too* tactical. For a TTRPG meant to be played casually with friends mostly for fun, managing a deck feels a bit too much like solving a puzzle board game.

Then there's 2d6, which powers everything from classic sci-fi RPGs to modern narrative systems. The catch is that a 2–12 range is super tight. You can't hand out big modifiers or granular progression without warping the whole probability curve.

That's why I landed on **2d10**. You get a reliable bell curve where skilled characters actually feel competent, while keeping a wide enough number range to support meaningful modifiers and dramatic moments.

</details>

<details>
<summary><strong>Resources and Contested Rolls</strong></summary>

Another one of my gripes with D&D is how the "adventuring day" is supposed to be run. Most fights aren't actually meant to threaten the party. Smaller encounters exist as speed bumps to chip away at spell slots and resources before the boss fight. Players don't sweat these encounters because they can just delete them with *Fireball*, *Hold Person*, *Channel Divinity*, and/or whatever dangerous stuff they're keeping in the pockets.

That attrition loop works for some tables, but when you want to tell a story at your own pace, the system fights you. Adjusting encounter balance on the fly is unpredictable, and nobody wants to prep multiple statblocks for the same monster just to account for whether the party is fresh or tapped out.

My solution borrows a page from *Divinity: Original Sin 2*: let players bring their full strength to **every** fight. Because players get their core powers back each encounter, I get to make every single combat genuinely dangerous. Players have to read the room and decide when to run (I swear, they never learn) and when they should/can afford to be heroic.

Speaking of decisions: **contested rolls**. Instead of tuning out once your turn ends, active contested rolls force you to pay attention to what enemies are doing, whether it's your turn or not.


</details>


## Combat Engine Highlights

The platform models *March of Time*'s tactical combat mechanics directly in pure, testable TypeScript (`clash.engine.ts`):

- **Contested `2d10` Resolution & Flat Damage**: Weapons deal flat damage rather than random damage dice. The contested roll margin determines the outcome band:
  - **Flawless Defense** (*Defender wins by `5+`*): Triggers counter-effects (e.g., SP posture counter-damage on Flawless Parry or `+1 AP` refund on Flawless Dodge).
  - **Deflected** (*Defender ties or wins by `1–4`*): Attack is turned aside (`0` damage, barring traits like *Cleaving*).
  - **Graze** (*Attacker wins by `1–4`*): Full flat damage hits **SP (Stance & Posture)**, spilling any overflow past `0 SP` into HP.
  - **Direct Hit** (*Attacker wins by `5+` or uncontested*): Full flat damage bypasses SP and strikes **HP** directly (mitigated by passive Armor DR).
- **Unified `4 AP` Round Economy**: Characters receive `4 AP` per round to split freely between turn offenses (`Strike`, `Move`, `Combat Arts`, `Weapon Switch`) and off-turn declared defenses.
- **Combat Art Defense Triangle**: Defenders declare reactions *before* the dice resolve, while the UI automatically enforces countering tags—disabling **Parry** vs. `[Crushing]`, **Dodge** vs. `[Sweeping]`, and **Block** vs. `[Piercing]`.

---

## Architecture & Tech Stack

| Layer | Technology | Highlights                                                                                                                                                                   |
| :--- | :--- |:-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **Framework** | Angular 22 + TypeScript 6 | Standalone components, Signals & `computed()` state stores, lazy-loaded routes                                                                                               |
| **Styling & Design** | Tailwind CSS v4 | Paired dual-theme token system with independent per-surface theme toggles and `tabular-nums` numeric alignment                                                               |
| **3D & Spatial Engines** | Three.js, cannon-es, HTML5 Canvas | Rigid-body 3D dice physics, 2D raycasted visibility/lighting polygons, square grid geometry                                                                                  |
| **Backend & Realtime** | Supabase | PostgreSQL (RPCs, views, `jsonb` rules), Row-Level Security (RLS), Email + Google OAuth, Storage (`user_assets`), Realtime Broadcast & Postgres Changes |
| **Testing & CI/CD** | Vitest + GitHub Actions | Unit testing via Vitest; automated production builds deployed to GitHub Pages                                                                                                |

### Project Structure

```text
march-of-time/
├── public/                        # Static brand & icon assets
├── src/
│   ├── app/
│   │   ├── core/                  # Auth, Supabase client, Compendium, Assets & Theme signal stores
│   │   ├── features/
│   │   │   ├── auth/              # Login (Email / Google OAuth) & user onboarding
│   │   │   ├── characters/        # Character list, creator, live sheet & derived stat formulas
│   │   │   ├── collections/       # Homebrew pack & campaign collection management
│   │   │   ├── content-manager/   # Admin/GM Forge (Trees, Arts, Weapons, Armors, Items, Keywords)
│   │   │   ├── dashboard/         # Campaign hub, invites & session launcher
│   │   │   └── vtt/               # Tactical VTT room, Action HUD, Floating Windows & pure TS engines:
│   │   │       └── engine/        # clash, dice-3d, dice-roller, visibility & hex-grid engines
│   │   └── shared/                # Skill tree canvas, Tokenizer, Keyword tooltips, Asset browser
│   └── environments/              # Supabase client configuration
└── supabase/
    └── migrations/                # 0001–0004 schema, RLS, views/RPCs & starter seed data
```

---

## Getting Started

### Prerequisites
- **Node.js** `v22+` and **npm** `v11+`
- A **Supabase** project (cloud or local via the [Supabase CLI](https://supabase.com/docs/guides/cli)) if hosting your own backend

### Local Setup

1. **Clone the repository and install dependencies:**
   ```bash
   git clone https://github.com/LeeDevDevDev/march-of-time.git
   cd march-of-time
   npm install
   ```

2. **Configure Supabase (Optional for custom backend):**
   - Run the 4 SQL files in `supabase/migrations/` in order (`0001_schema.sql`, `0002_rls.sql`, `0003_views_and_rpcs.sql`, and optionally `0004_seed.sql` for starter weapons, armors, items, and keywords) via the Supabase SQL Editor or `supabase db push`.
   - Update `src/environments/environment.ts` with your project's URL and publishable/anon key:
     ```ts
     export const environment = {
       production: false,
       supabase: {
         url: 'https://<your-project-ref>.supabase.co',
         publishableKey: '<your-supabase-publishable-key>',
       },
     } as const;
     ```

3. **Start the development server:**
   ```bash
   npm start
   ```
   Open `http://localhost:4200/` in your browser.

### Scripts

| Command | Description |
| :--- | :--- |
| `npm start` | Run the local Angular dev server at `http://localhost:4200` |
| `npm run build` | Build optimized production bundle to `dist/` |
| `npm test` | Execute unit tests via Vitest |

---

[//]: # (## License)

[//]: # (Distributed under the **MIT License** *&#40;edit as needed&#41;*.)

---

## Author

<!-- TODO: Add your portfolio URL, and LinkedIn/GitHub links -->
Built by **Ronn Mico Lee** — [Portfolio]() · [GitHub](https://github.com/LeeDevDevDev) · [LinkedIn]([#](https://www.linkedin.com/in/rmicolee/))
