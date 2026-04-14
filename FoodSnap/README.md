# FoodSnap 🍗📸

> Snap a photo. The app does the rest. Search the world's best food — from your friends or influencers — with AI.

---

## What Is This?

FoodSnap is an **iOS-first social food discovery app** built on three pillars:

| Pillar | What it does |
|--------|-------------|
| **Auto-Tagging** | Snap a photo → Vision AI detects food, EXIF extracts GPS, reverse geocoding finds the city, OCR reads the restaurant name — all before you type a word |
| **On-Device Storage** | Everything lives in SwiftData on your phone. No account required, no cloud until you want it |
| **LLM-Powered Search** | Type naturally — *"best spicy fried chicken in Texas"* or *"what did @alice_eats post about ramen?"* — Claude parses intent and ranks results |

---

## Requirements (PM Perspective — 10 iterations)

### Core Loop (MVP)
1. **Snap** → camera opens instantly, full-screen preview
2. **Auto-Analyse** → Vision classifies food, EXIF reads GPS, OCR finds restaurant name
3. **Review & Edit** → user sees detected tags, suggested AI caption, flavour chips — can tweak all of it
4. **Post** → saved to SwiftData, appears in feed immediately

### Social / Discovery
5. **Feed** — *For You / Following / Nearby / Trending* tabs
6. **Profile** — grid of posts, follower counts, food specialties badge
7. **Search** — LLM semantic search with scope (Everyone / Following / My Posts / Near Me)

### LLM Search Capabilities
8. *"best spicy fried chicken in Texas"* → parses food type + flavour + state, scores all posts
9. *"show me what alice_eats posted about ramen in Seattle"* → person filter + food + city
10. *"my BBQ posts"* → personal scope, no location filter needed

### Future Roadmap (not yet built)
- Cloud sync (Supabase / Firebase)
- Following notifications ("alice_eats just posted near you!")
- Restaurant auto-complete via Yelp/Google Places API
- Collections / curated lists ("Best Fried Chicken in Seattle — community voted")
- Influencer ranking by specialty + accuracy
- Map view: heatmap of food posts by location
- Trending alerts: "Spicy fried chicken is trending in Houston right now"

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| UI | SwiftUI (iOS 17+) |
| Persistence | SwiftData (on-device, no cloud) |
| Camera | AVFoundation + `AVCapturePhotoOutput` |
| Food Detection | Apple Vision — `VNClassifyImageRequest` |
| Text Detection | Apple Vision — `VNRecognizeTextRequest` (OCR for restaurant signs) |
| Location | CoreLocation + CLGeocoder (reverse geocode) |
| EXIF Parsing | ImageIO framework |
| LLM Search | Claude API (`claude-opus-4-6`) via `api.anthropic.com` |
| AI Captions | Claude API (`claude-haiku-4-5-20251001`) — fast & cheap |
| Concurrency | Swift Concurrency (`async/await`, `@MainActor`) |

---

## Project Structure

```
FoodSnap/
├── FoodSnap.xcodeproj/
│   └── project.pbxproj
└── FoodSnap/
    ├── App/
    │   └── FoodSnapApp.swift          ← @main entry, global appearance
    ├── Models/
    │   ├── Post.swift                  ← @Model (SwiftData), FoodTagDTO, FoodCategory, FlavorProfile
    │   ├── User.swift                  ← @Model (SwiftData), follower graph
    │   └── SearchQuery.swift           ← SearchQuery, ParsedSearchIntent, SearchResult
    ├── Views/
    │   ├── ContentView.swift           ← TabView (Feed / Snap / Search / Profile)
    │   ├── Camera/
    │   │   ├── CameraView.swift        ← Full-screen camera with rule-of-thirds overlay
    │   │   └── CameraPreviewView.swift ← AVCaptureVideoPreviewLayer UIViewRepresentable
    │   ├── Feed/
    │   │   ├── FeedView.swift          ← Feed with 4 filter modes
    │   │   └── PostCardView.swift      ← Photo card with tags, likes, author
    │   ├── Search/
    │   │   └── SearchView.swift        ← AI search bar, trending, scope selector, results
    │   ├── Profile/
    │   │   └── ProfileView.swift       ← Grid profile, follow/unfollow, edit
    │   └── Tagging/
    │       └── PhotoTaggingView.swift  ← Tag review, flavor chips, caption editor
    ├── ViewModels/
    │   ├── CameraViewModel.swift       ← AVFoundation session management
    │   ├── TaggingViewModel.swift      ← Orchestrates Vision + Location + LLM caption
    │   ├── SearchViewModel.swift       ← LLM intent parsing + local post scoring
    │   ├── FeedViewModel.swift         ← Feed filtering + like toggling
    │   └── ProfileViewModel.swift      ← Follow/unfollow, post loading
    ├── Services/
    │   ├── DataStore.swift             ← SwiftData container + seed data
    │   ├── LocationService.swift       ← CLLocationManager + reverse geocode
    │   ├── MetadataService.swift       ← EXIF / ImageIO extraction
    │   ├── VisionService.swift         ← Food classification + OCR
    │   ├── LLMSearchService.swift      ← Claude API for search intent parsing
    │   └── CaptionService.swift        ← Claude API for auto-caption generation
    └── Resources/
        ├── Info.plist                  ← Camera/Location permissions, API key slot
        └── Assets.xcassets/
```

---

## Setup

### 1. Open in Xcode

```bash
open FoodSnap/FoodSnap.xcodeproj
```

Requires **Xcode 15.3+** targeting **iOS 17.0+**.

### 2. Configure your Team

In Xcode → Target → Signing & Capabilities → set your **Team**.

### 3. Set Anthropic API Key (optional but recommended)

The app works without an API key using local keyword parsing. For full AI search and auto-captions, add your key:

**Option A — Xcode User-Defined Build Setting:**
1. Target → Build Settings → `+` → Add User-Defined Setting
2. Key: `ANTHROPIC_API_KEY`, Value: `sk-ant-...`
3. The `Info.plist` already reads `$(ANTHROPIC_API_KEY)`

**Option B — Environment Variable (simulator only):**
```
ANTHROPIC_API_KEY=sk-ant-... xcrun simctl ...
```

> **Security note:** Never commit the actual key. Use a `.xcconfig` file excluded from git.

### 4. Run

Select an iPhone target (device or simulator) and press `⌘R`. Demo seed data is loaded automatically on first launch.

---

## How LLM Search Works

```
User types: "best spicy fried chicken in Texas"
         ↓
LLMSearchService.parseIntent()
  → Calls claude-opus-4-6 with system prompt
  → Returns ParsedSearchIntent JSON:
     { foodType: "fried chicken", flavors: ["spicy"],
       state: "TX", qualityDescriptor: "best" }
         ↓
SearchViewModel scores every local Post:
  • food type match   → +3.0 × confidence
  • flavor match      → +1.0 per flavor
  • state match       → +1.5
  • likes (for "best")→ +likes/10000
         ↓
Results sorted by score, shown with "% match" badge
```

**No post data is sent to Claude** — only the search query string.

---

## Demo Seed Data

On first launch the app seeds:

| User | Specialty | Location |
|------|-----------|----------|
| `alice_eats` (48K followers) | Fried Chicken, Ramen | Seattle, WA |
| `texas_bbq_bob` (92K followers) | BBQ, Fried Chicken | Austin, TX |
| `mia_spice` (61K followers) | Spicy Food, Fried Chicken | Houston, TX |
| `jay_burgers` (34K followers) | Burgers | Los Angeles, CA |

Try these searches to see LLM scoring in action:
- `best spicy fried chicken in Texas`
- `ramen Seattle`
- `alice_eats`
- `my posts`
- `BBQ Austin`

---

## Privacy

- Camera, Location, and Photo Library usage descriptions are in `Info.plist`
- Location is only used to geocode the photo at capture time
- No data leaves the device except the search query string to Anthropic (if API key configured)
- All posts, users, and tags are stored locally in SwiftData

---

## License

MIT — build on it, ship it, make it yours.
