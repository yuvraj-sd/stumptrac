# StumpTrac - Complete System Specification & Architecture Blueprint

You are an expert Flutter, Dart, and Firebase developer. Your task is to build a complete, production-ready cricket tracking application named "StumpTrac" (Package Name: `com.stumptrac.app`). 

The application must use Cloud Firestore for persistent storage, with all reads/writes completely open (`allow read, write: if true;`). The application is structured around a 3-Tab navigation engine: [Matches], [Stats], and [Players].

Follow the exact functional specifications, schemas, and logic criteria below. Do not omit any features.

---

## 1. SYSTEM CONFIGURATION & ARCHITECTURE
- **State Management:** Implement a robust, unified state management solution (such as Provider, Riverpod, or Bloc) to synchronize real-time updates across screens.
- **Global UI Rule:** No profile pictures or external image hosting are used. Wherever a player's avatar is required, render a uniform material-design icon or an asset vector silhouette representing a default user profile placeholder (similar to a default WhatsApp profile picture).
- **App Styling & Theme Rules:** The application must follow a uniform, premium sports-dark aesthetic. 
  - Background color must utilize a rich deep charcoal/black (`#121212`), and content containers must use raised dark-slate cards (`#1E1E1E`).
  - Active interactive accents, highlights, and primary submission actions must use a high-contrast, sharp Neon/Electric Green accent (`#CCFF00`).
- **Non-Standard Highlight Font Colors:** Key cricket actions and statistics across scorecards, stats tables, and log screens must completely bypass standard text hierarchies and strictly use the following distinct color system:
  - **Wickets / Dismissals:** High-visibility Crimson Red (`#FF4D4D`).
  - **Boundaries (Fours & Sixes):** High-contrast Electric Cyan/Teal (`#00E5FF`).
  - **Match Extras (Wides & No-Balls):** Warning Amber Orange (`#FFB300`).
  - *Standard UI Labels:* Pure stark white for headings/metrics, and muted cool grey for structural metadata.
- **Native Splash Screen & Launcher Icons Configuration (Vector Built):**
  - The application must include automated asset generation using `flutter_native_splash` and `flutter_launcher_icons` configured via `pubspec.yaml`.
  - **No external image file dependencies (PNG/JPG) are required.** The agent must generate these configurations natively using code vectors:
    - The native launcher icon must be configured as an Android Adaptive Icon using an XML vector drawable layout sheet featuring a deep charcoal (`#121212`) background layer and a minimalist cricket stump foreground path outline.
    - The native splash screen must utilize a solid dark background (`#121212`) featuring a centralized, minimalist cricket stump brand logo compiled from a clean inline SVG vector string source.
  - In-app navigation icons (e.g., back arrows, close keys, add toggles) must exclusively utilize native Material Design `Icons` font vectors (such as `Icons.arrow_back_ios_new` or `Icons.close`) to eliminate image asset overhead entirely, colored in stark white or active neon green.

---

## 2. DATABASE SCHEMA (CLOUD FIRESTORE)
Implement two root collections with the exact mapping defined below:

### Collection A: `players`
Each document represents a unique player profile.
- `player_id`: String (Firestore Auto-ID)
- `name`: String
- `squad_group`: String ("Varsity" | "Class 12" | "Class 11" | "Casual Friends" - defaults to "General")
- `primary_role`: String ("Batter" | "Bowler" | "All-Rounder" | "Wicket-Keeper")
- `batting_style`: String ("Right-Hand Bat" | "Left-Hand Bat")
- `bowling_style`: String ("None / Does not bowl" | "Right-Arm Fast" | "Right-Arm Spin" | "Left-Arm Fast" | "Left-Arm Spin")

### Collection B: `matches`
Each document represents an entire match lifecycle.
- `match_id`: String (Firestore Auto-ID)
- `creator_device_id`: String (Stores local device UUID to manage write privileges without formal auth accounts)
- `date_timestamp`: DateTime/Timestamp
- `match_status`: String ("live" | "completed")
- `team_a_name`: String
- `team_b_name`: String
- `team_a_captain`: String (Holds player_id string)
- `team_b_captain`: String (Holds player_id string)
- `toss`: Map -> `{ won_by: String (Team Name), decision: String ("bat" | "bowl") }`
- `config_rules`: Map -> `{ total_overs: int, max_overs_per_bowler: int, wide_value: int, noball_value: int }`
- `squads`: Map -> `{ team_a_players: Array[player_id], team_b_players: Array[player_id] }`
- `innings_1` & `innings_2`: Identical nested Maps holding scorecard structures:
  - `total_runs`: int
  - `total_wickets`: int
  - `total_balls_bowled`: int
  - `target`: int (Only required in innings_2)
  - `batting_scorecard`: Array of Maps -> `[{ player_id: String, runs: int, balls: int, fours: int, sixes: int, dismissal_status: String }]`
  - `bowling_scorecard`: Array of Maps -> `[{ player_id: String, overs: double, maidens: int, runs_conceded: int, wickets: int, dot_balls: int }]`
  - `fall_of_wickets`: Array of Strings -> `["Score-Wicket (Dismissed Player Name, Over Context)"]`
  - `extras`: Map -> `{ wides: int, noballs: int, byes: int, legbyes: int }`
- `super_over`: Map (Optional nested structure matching innings schemas, instantiated only on tie games)

---

## 3. TAB 1: MATCHES (REAL-TIME ENGINE & PAGINATION)
The core dashboard of the app. It must be divided into three clear operational structural areas:

### Zone 1: Live Matches Stream Container
- Subscribes via stream to all documents in the `matches` collection where `match_status == "live"`.
- Uses a pulsing neon green dot next to a prominent "LIVE" label.
- **Ownership/Write Filtering:** When clicked, compare the match document's `creator_device_id` field against the local device UUID stored in `SharedPreferences`. 
  - If they match, route the user to the **Live Scorer Console (Write Mode)**.
  - If they do not match, route the user to the **Viewer Scorecard Screen (Read-Only Mode)**.

### Zone 2: Past Matches Sub-Container (Cursor Pagination)
- Displays all documents where `match_status == "completed"` ordered by `date_timestamp` descending.
- **Strict Requirement:** On initial app startup, load ONLY 3 matches at a time.
- Append a "Load More" button at the bottom of the list. When tapped, it uses a Firestore Query Cursor (`startAfterDocument`) to fetch the next 3 oldest matches and seamlessly appends them to the visible list.
- When no older matches remain in the database, the button must hide automatically and be replaced by static text: "No more matches left".
- Clicking any past match card opens the **Viewer Scorecard Screen (Read-Only Mode)**.

### Zone 3: Match Setup Pipeline
- A persistent action button labeled "Start a Match" opens a single-scroll form page.
- Collected Input Payload: Team Names, Custom Rule configurations (sliders/inputs for Overs, Max Overs/Bowler, Wide Value, No-Ball Value), and a checkbox listing from the `players` master collection down to select squads. Squad lists can be filtered via horizontal `squad_group` chips.
- **Captain Option Rule:** Right after selecting the squads, provide two dynamic dropdown selection lists (one for Team A, one for Team B) populated *only* with the checked players for those respective teams. The user must select exactly one Captain for each team.
- Clicking "Finalize & Start" writes the current local device UUID as `creator_device_id` into the Firestore payload, saves the document, and triggers routing directly into the Live Scorer Console.

---

## 4. THE INTERFACE SCREENS FOR CLICKED MATCHES

### VIEW A: Viewer Scorecard Screen (Read-Only Viewer/Spectator Mode)
- Consists of a pinned Top Summary Header showing live match state status, quick total score, and toss decision context.
- Below the header, implement a 2-Tab sub-toggle layout for `[ Innings 1 ]` and `[ Innings 2 ]`. (If a Super Over is active or has occurred, append a 3rd sub-tab toggle layout labeled `[ Super Over ]`).
- Selecting a tab renders 4 clean data blocks populated from the corresponding innings document maps:
  1. **Batting Table:** Columns for `Batsman Name | Dismissal Status | R | B | 4s | 6s | SR`. (Append a clear "(c)" text label next to the player's name if their ID matches the team's captain identifier). *Fours and Sixes figures must use the Electric Cyan highlight color.*
  2. **Extras & Totals Block:** Renders explicit string breakdown of extras and highlights the large total overs/runs count. *Wides and No-Balls values must use the Amber Orange color text.*
  3. **Bowling Table:** Columns for `Bowler Name | O | M | R | W | Econ`. *Wickets count must use Crimson Red.*
  4. **Fall of Wickets Timeline:** Horizontal or vertical text trace logging when wickets went down.
- **Dynamic Stream Rule:** If `match_status == "live"`, this screen listens continuously via a live stream connection, causing the scorecard data to refresh instantly across all spectator devices without requiring pull-to-refresh. If `match_status == "completed"`, it fetches the data once statically.

### VIEW B: Live Scorer Console (Controller Write-Access Mode)
This screen is a functional data entry terminal. It consists of:
- **Read-Only Status Header:** Monitors real-time state variables (`total_runs`, `total_wickets`, current overs count display). *The wicket digit text here must render in Crimson Red.*
- **Active Entity Trackers:** Pointers tracking the current `Striker`, `Non-Striker`, and `Bowler` IDs alongside their immediate active-over statistics.
- **Numeric Keypad Grid (Event Triggers):**
  - *Runs (0, 1, 2, 3, 4, 6):* Increments corresponding values for team score, current batsman, and current bowler. If an odd run is scored, instantly swap the active Striker and Non-Striker pointer objects. *The '4' and '6' keypad buttons and active batsman boundary trackers must apply Electric Cyan styling.*
  - *Extras (Wide, No Ball):* Increments team scores and bowler runs conceded based on the custom `config_rules` values without advancing the legal ball count or the batsman balls faced values. *The Wide and No Ball key interface buttons must apply Amber Orange text coloring.*
  - *Wicket Button:* Increments wicket count, pauses state tracking, displays a raw quick-overlay sheet of the remaining squad roster names, and maps the selected player ID as the new active Striker pointer. *The Wicket keypad button must apply Crimson Red text coloring.*
- **Automation Guardrails:**
  - *Over-End Trigger:* When legal balls in the over reach the limit, swap the batter positions automatically, freeze the active bowler pointer, and prompt a selection dialog to assign the next bowler ID.
  - *Innings-End Trigger:* Automatically shuts down, locks, and flips structural data roles when overs run out or all wickets fall.
  - *Super Over Tie-Breaker Logic:* If Innings 2 concludes and the cumulative runs of both teams are perfectly equal, the console must intercept the standard lock-out sequence and display an immediate "Tie Match: Initiate Super Over?" action dialog.
    - Confirming the Super Over must programmatically initialize a nested, independent micro-innings lifecycle with rules hardcoded to a 1-over limit (6 legal balls) and a 2-wicket dismissal cap per team.
    - The console must instantly clear active trackers and present quick-selection rosters to assign the Super Over opening bowler and top 2 batsmen.
    - Super Over statistics (runs, balls, wickets) must be stored inside a dedicated `super_over` data object within the match document to preserve historical results without artificially inflating standard lifetime career averages on the Stats Tab.
  - *Hard Undo:* A button that reverts the application state to the previous ball delivered to correct scoring errors on the field instantly.

---

## 5. TAB 2: STATS (REAL-TIME AGGREGATION ENGINE)
The Stats Tab acts entirely as a real-time computation engine. Every time this tab is loaded, it iterates dynamically through the global `matches` collection and ranks the player entries across 3 views (**Note:** Super Over maps inside documents must be excluded from these standard metrics to preserve authentic averages):

### View 1: Orange Cap Standings (Batting Leaderboard)
Ranks all player profiles in descending order of cumulative runs. Fields to display:
- Matches Played, Innings Batted, Total Runs.
- Highest Score (Append an asterisk `*` if the player's dismissal status for that score row was "Not Out").
- Batting Average: `Total Runs / Total Dismissals`.
- Batting Strike Rate: `(Total Runs / Total Balls Faced) * 100`.
- **Boundaries:** Display **Fours (4s) Count** and **Sixes (6s) Count** as completely separate, independent columns. *All figures in these two custom boundary columns must use Electric Cyan text.*

### View 2: Purple Cap Standings (Bowling Leaderboard)
Ranks all player profiles in descending order of cumulative wickets. Fields to display:
- Total Wickets, Total Runs Conceded. *All values inside the Wickets column must use Crimson Red text.*
- Total Overs Bowled (Calculated accurately by summing total raw legal balls bowled and converting them to standard over notation string formats).
- Bowling Economy: `Total Runs Conceded / (Total Balls Bowled / 6)`.
- Bowling Average: `Total Runs Conceded / Total Wickets`.
- Best Bowling Figures (BBI): Evaluated by finding the match with the highest individual wickets value, tie-broken by the fewest runs conceded.

### View 3: Record Kings View (Milestone Badges)
Scans the computed datasets to highlight individual top achievers for the following awards (The #1 ranked player in each sub-view gets a tiny golden crown or highlight element next to their name):
- **Sixes King:** Player ID with the highest global sum of sixes. *(Metric text colored in Electric Cyan)*
- **Fours King:** Player ID with the highest global sum of fours. *(Metric text colored in Electric Cyan)*
- **The Wall:** Player ID with the most cumulative balls faced.
- **Mr. Expensive:** Player ID with the single highest runs conceded in a single match instance. *(Metric text colored in Amber Orange)*
- **Dot Ball King:** Player ID with the highest global cumulative sum of **dot balls** bowled across all games.

---

## 6. TAB 3: PLAYERS (SQUAD DIRECTORY & DYNAMIC PROFILES)
Manages player creation and individual historical profiles with structural filtering.

### Zone 1: Master Roster List & Addition
- **Horizontal Filter Bar:** Pinned to the very top of the tab, display a scrollable row of dynamic Filter Chips matching all unique `squad_group` values present in the database (plus an "All" toggle). Tapping a chip instantly filters the visible roster view below.
- Features an "+ Add New Player" action button opening a streamlined layout entry form modal.
- Form Inputs: Text Input for Player Name, Dropdown/Segmented choice for `squad_group`, and Selectable Choice Options for Playing Role, Batting Style, and Bowling Style.
- **Strict Rule:** No profile picture input field or image uploading logic exists. 
- Validation: Enforce a compulsory validation rule requiring a Player Name and selected attributes. On submit, write a new document to the `players` collection and auto-refresh the roster view.

### Zone 2: Profile Routing Click Action (Zone 3 Activation)
- Tapping any player item from the filtered scrollable master list opens their **Detailed Player Profile Card (Zone 3)**.
- Features a prominent top-left back-arrow navigation link to drop the view and return directly to the scroll index.
- Layout blocks for the profile display include:
  1. **Identity Header:** Large Name header, displaying their `squad_group` tag prominently as a sub-label, generic placeholder icon avatar graphic, and text list mapping of their core attribute choices.
  2. **Lifetime Batting Matrix:** Grid display containing all career-accumulated statistics matching the Orange Cap aggregator parameters for this specific player ID. *(4s and 6s career counts explicitly highlighted in Electric Cyan)*
  3. **Lifetime Bowling Matrix:** Grid display detailing their career-accumulated bowling parameters, explicitly highlighting their career **Total Dot Balls** metric count, along with career Wickets highlighted in *Crimson Red*.
  4. **Zero-State Safety:** Initialize all numerical parameters and averages to `0` or `—` if the player ID contains no historical match interactions.

---

Generate clean, robust, and compilation-ready Flutter code blocks incorporating strict safety checks, database integrations, responsive layout elements, and clean state handling rules following this comprehensive blueprint.