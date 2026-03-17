# Odido Sense -- Complete UI/UX Design System & Page Designs

## Table of Contents
1. [Design System](#1-design-system)
2. [Layout Architecture](#2-layout-architecture)
3. [Page-by-Page Designs](#3-page-by-page-designs)
4. [Interaction Patterns](#4-interaction-patterns)
5. [Accessibility](#5-accessibility)

---

## 1. Design System

### 1.1 Color Palette

Odido is a Dutch telecom brand with a bold orange identity. The palette pairs the warm, energetic orange/coral primary with cool neutrals and semantic sentiment colors.

#### Primary Brand Colors
| Token                  | Hex       | Usage                                    |
|------------------------|-----------|------------------------------------------|
| `--primary`            | `#FF6B35` | Primary buttons, active nav, brand marks |
| `--primary-hover`      | `#E85D2C` | Primary button hover                     |
| `--primary-foreground` | `#FFFFFF` | Text on primary backgrounds              |
| `--primary-light`      | `#FFF0E8` | Primary tint backgrounds, selected rows  |
| `--primary-muted`      | `#FFAB8A` | Subtle brand accents, badges             |

#### Neutral Colors
| Token                    | Hex       | Usage                              |
|--------------------------|-----------|------------------------------------|
| `--background`           | `#FFFFFF` | Page background                    |
| `--foreground`           | `#0F1419` | Primary text                       |
| `--muted`                | `#F7F8FA` | Card backgrounds, table stripes    |
| `--muted-foreground`     | `#6B7280` | Secondary text, placeholders       |
| `--border`               | `#E5E7EB` | Dividers, card borders             |
| `--ring`                 | `#FF6B35` | Focus ring (matches primary)       |
| `--sidebar-bg`           | `#1A1D23` | Sidebar background (dark)          |
| `--sidebar-foreground`   | `#E5E7EB` | Sidebar text                       |
| `--sidebar-active`       | `#FF6B35` | Active sidebar item accent         |
| `--sidebar-hover`        | `#2A2D35` | Sidebar item hover background      |

#### Semantic -- Sentiment Colors
| Token                    | Hex       | Usage                               |
|--------------------------|-----------|--------------------------------------|
| `--sentiment-positive`   | `#22C55E` | Positive sentiment badges, charts    |
| `--sentiment-positive-bg`| `#F0FDF4` | Positive sentiment background tint   |
| `--sentiment-neutral`    | `#9CA3AF` | Neutral sentiment badges, charts     |
| `--sentiment-neutral-bg` | `#F9FAFB` | Neutral sentiment background tint    |
| `--sentiment-negative`   | `#EF4444` | Negative sentiment badges, charts    |
| `--sentiment-negative-bg`| `#FEF2F2` | Negative sentiment background tint   |

#### Semantic -- Status Colors
| Token              | Hex       | Usage                            |
|--------------------|-----------|----------------------------------|
| `--info`           | `#3B82F6` | Info badges, insight info        |
| `--info-bg`        | `#EFF6FF` | Info background tint             |
| `--warning`        | `#F59E0B` | Warning badges, insight warning  |
| `--warning-bg`     | `#FFFBEB` | Warning background tint          |
| `--critical`       | `#EF4444` | Critical badges, insight critical|
| `--critical-bg`    | `#FEF2F2` | Critical background tint         |
| `--success`        | `#22C55E` | Success toasts, confirmations    |
| `--success-bg`     | `#F0FDF4` | Success background tint          |

#### Dark Mode Colors
| Token (Dark)             | Hex       | Notes                       |
|--------------------------|-----------|-----------------------------|
| `--background`           | `#0F1419` | Dark page background        |
| `--foreground`           | `#E5E7EB` | Light text on dark bg       |
| `--muted`                | `#1A1D23` | Dark card backgrounds       |
| `--muted-foreground`     | `#9CA3AF` | Subdued text                |
| `--border`               | `#2A2D35` | Dark mode borders           |
| `--sidebar-bg`           | `#0A0C10` | Deeper sidebar              |
| `--primary`              | `#FF7F50` | Slightly lighter for dark   |
| `--primary-light`        | `#2A1A10` | Dark mode primary tint      |

### 1.2 Typography Scale

**Font Family:**
- Primary: `Inter` (loaded via `next/font/google`)
- Monospace: `JetBrains Mono` (code/metrics only)
- Fallback stack: `-apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif`

| Token    | Size   | Weight | Line Height | Usage                         |
|----------|--------|--------|-------------|-------------------------------|
| `h1`     | 30px   | 700    | 36px        | Page titles                   |
| `h2`     | 24px   | 600    | 32px        | Section headings              |
| `h3`     | 20px   | 600    | 28px        | Card titles, subsection heads |
| `h4`     | 16px   | 600    | 24px        | Widget headers                |
| `body`   | 14px   | 400    | 22px        | Default body text             |
| `body-sm`| 13px   | 400    | 20px        | Secondary text, descriptions  |
| `caption`| 12px   | 400    | 16px        | Timestamps, labels, badges    |
| `overline`| 11px  | 600    | 16px        | Section overlines, uppercase  |
| `metric` | 36px   | 700    | 40px        | KPI card large numbers        |
| `metric-sm`| 24px | 600    | 28px        | Secondary metric numbers      |

### 1.3 Spacing System

8px base unit with a consistent scale:

| Token  | Value | Usage                              |
|--------|-------|------------------------------------|
| `xs`   | 4px   | Tight padding (badge inner)        |
| `sm`   | 8px   | Compact spacing                    |
| `md`   | 12px  | Default inner padding              |
| `base` | 16px  | Standard gap, card padding         |
| `lg`   | 20px  | Section padding                    |
| `xl`   | 24px  | Card padding, section margins      |
| `2xl`  | 32px  | Page section gaps                  |
| `3xl`  | 40px  | Major section separators           |
| `4xl`  | 48px  | Page top/bottom padding            |
| `5xl`  | 64px  | Hero section spacing               |

**Border Radius:**
| Token     | Value | Usage                    |
|-----------|-------|--------------------------|
| `sm`      | 4px   | Badges, small elements   |
| `md`      | 6px   | Buttons, inputs          |
| `lg`      | 8px   | Cards                    |
| `xl`      | 12px  | Modals, dialogs          |
| `full`    | 9999px| Avatars, pills           |

### 1.4 Component Inventory

#### shadcn/ui Components Required
| Component        | Usage                                               |
|------------------|-----------------------------------------------------|
| `Button`         | All actions (primary, secondary, ghost, destructive) |
| `Card`           | KPI cards, post cards, insight cards                 |
| `Input`          | Form text inputs                                     |
| `Label`          | Form labels                                          |
| `Select`         | Dropdowns (time range, group-by, filters)            |
| `Tabs`           | Alert rules/history tabs, settings sub-navigation    |
| `Table`          | Reports list, alert rules list, competitor list      |
| `Dialog`         | Confirmation dialogs, delete confirmations           |
| `Sheet`          | Post detail drawer (slides from right)               |
| `Badge`          | Sentiment badges, report type badges, role badges    |
| `Avatar`         | User avatars, platform icons in sidebar              |
| `DropdownMenu`   | User menu, row action menus                          |
| `Switch`         | Toggle enable/disable (platforms, alert rules)       |
| `Textarea`       | Multi-line form inputs (keywords)                    |
| `Toast` / `Sonner`| Success/error notifications                         |
| `Tooltip`        | Icon buttons, truncated text hover                   |
| `Skeleton`       | Loading states for cards, charts, lists              |
| `Separator`      | Visual dividers between sections                     |
| `ScrollArea`     | Posts feed scrollable container                      |
| `Popover`        | Date picker popover                                  |
| `Calendar`       | Date range selection                                 |
| `Form`           | React Hook Form integration for all forms            |
| `Command`        | Search palette (optional future feature)             |
| `Collapsible`    | AI Insights panel collapse/expand                    |
| `Progress`       | Confidence scores, loading progress                  |
| `Checkbox`       | Multi-select filters                                 |
| `RadioGroup`     | Single-select options (report type, etc.)            |

#### Custom Components to Build
| Component                  | Description                                         |
|----------------------------|-----------------------------------------------------|
| `SentimentBadge`           | Colored pill: green/gray/red with label             |
| `SeverityBadge`            | Info(blue)/Warning(yellow)/Critical(red) pill       |
| `PlatformIcon`             | Renders correct social platform SVG icon            |
| `KpiCard`                  | Metric + label + trend indicator card               |
| `SentimentDonutChart`      | Donut chart with center label using Recharts        |
| `SentimentTrendChart`      | Multi-line time series chart using Recharts         |
| `CompetitorComparisonChart`| Grouped bar chart for competitor benchmarking       |
| `TopicBarChart`            | Horizontal bar chart with sentiment color stacking  |
| `PostCard`                 | Social post preview with platform icon & sentiment  |
| `PostDetailSheet`          | Right-side drawer with full post + response suggest |
| `InsightCard`              | AI insight with severity, category, timestamp       |
| `AlertRuleForm`            | Form for creating/editing alert rules               |
| `AlertInstanceRow`         | Alert history row with acknowledge action           |
| `TimeRangeSelector`        | Preset buttons (24h/7d/30d) + custom date range     |
| `SentimentFilter`          | Toggle-button group for all/positive/neutral/neg    |
| `EmptyState`               | Illustration + message + optional CTA               |
| `PageHeader`               | Page title + breadcrumb + actions slot               |
| `ReportRenderer`           | Renders report JSON content into readable sections  |
| `ResponseSuggestionCard`   | AI response with tone label, copy button, text      |
| `OdidoLogo`               | Odido Sense branded logo component                  |
| `RoleBadge`               | User role pill (marketing/CS/exec/admin)            |
| `DateRangePicker`          | Calendar popover with from/to selection             |
| `SearchInput`              | Input with search icon, debounced onChange          |
| `StatTrend`               | Small up/down arrow + percentage change indicator   |

### 1.5 Icon System

Using `lucide-react` (ships with shadcn/ui) for all UI icons.

**Navigation Icons:**
| Icon              | Lucide Name        | Usage            |
|-------------------|--------------------|------------------|
| Dashboard         | `LayoutDashboard`  | Sidebar nav      |
| Trends            | `TrendingUp`       | Sidebar nav      |
| Competitors       | `Swords`           | Sidebar nav      |
| Alerts            | `Bell`             | Sidebar nav      |
| Reports           | `FileText`         | Sidebar nav      |
| Settings          | `Settings`         | Sidebar nav      |
| Profile           | `User`             | User menu        |
| Logout            | `LogOut`           | User menu        |

**Platform Icons (custom SVGs):**
| Platform   | Icon File             | Color      |
|------------|-----------------------|------------|
| Twitter/X  | `twitter-x.svg`       | `#000000`  |
| Instagram  | `instagram.svg`       | `#E4405F`  |
| Facebook   | `facebook.svg`        | `#1877F2`  |
| TikTok     | `tiktok.svg`          | `#000000`  |
| Reddit     | `reddit.svg`          | `#FF4500`  |

**Status/Action Icons:**
| Icon              | Lucide Name       | Usage                        |
|-------------------|-------------------|------------------------------|
| Positive          | `ThumbsUp`        | Sentiment indicator          |
| Negative          | `ThumbsDown`      | Sentiment indicator          |
| Neutral           | `Minus`           | Sentiment indicator          |
| Copy              | `Copy`            | Copy to clipboard            |
| Refresh           | `RefreshCw`       | Regenerate suggestions       |
| External Link     | `ExternalLink`    | Open in new tab              |
| Filter            | `Filter`          | Filter controls              |
| Calendar          | `Calendar`        | Date pickers                 |
| Download          | `Download`        | Export/download              |
| Print             | `Printer`         | Print report                 |
| Plus              | `Plus`            | Add new item                 |
| Edit              | `Pencil`          | Edit action                  |
| Delete            | `Trash2`          | Delete action                |
| Check             | `Check`           | Acknowledge, confirm         |
| Alert Circle      | `AlertCircle`     | Warning/error states         |
| Info              | `Info`            | Info tooltips                |
| ChevronDown       | `ChevronDown`     | Expandable sections          |
| Sparkles          | `Sparkles`        | AI-generated content marker  |
| Search            | `Search`          | Search inputs                |
| Eye               | `Eye`             | View detail                  |

### 1.6 Dark Mode Considerations

- Use CSS custom properties (via Tailwind `dark:` variant) for all colors
- Sidebar already uses dark colors; in dark mode the main content area darkens to match
- Charts use slightly more saturated sentiment colors in dark mode for legibility
- Card shadows become subtle light glows (`0 0 0 1px rgba(255,255,255,0.05)`)
- Platform icons that are black (X, TikTok) invert to white in dark mode
- Toggle via `next-themes` provider; respect system preference by default
- Store preference in `user_profiles.notification_preferences` JSON alongside other settings
- All images/illustrations have dark mode variants or use transparency

---

## 2. Layout Architecture

### 2.1 App Shell Design

```
+------------------------------------------------------------------+
|  BROWSER VIEWPORT (min 320px, max fluid)                         |
+----------+-------------------------------------------------------+
|          |  HEADER / TOOLBAR                            [U][?]   |
|  SIDE    |-------------------------------------------------------+
|  BAR     |                                                       |
|          |  MAIN CONTENT AREA                                    |
|  240px   |  (max-width: 1400px centered)                         |
|  fixed   |                                                       |
|          |  - Page Header (title + breadcrumb + actions)          |
|          |  - Page Content (scrollable)                           |
|          |                                                       |
|  [logo]  |                                                       |
|  [nav]   |                                                       |
|  [nav]   |                                                       |
|  [nav]   |                                                       |
|  [nav]   |                                                       |
|  [nav]   |                                                       |
|  [nav]   |                                                       |
|          |                                                       |
|          |                                                       |
|  ------  |                                                       |
|  [user]  |                                                       |
+----------+-------------------------------------------------------+
```

**Sidebar:** 240px fixed width, dark background (`#1A1D23`), with Odido Sense logo at top, navigation items in the middle, and user profile section at the bottom.

**Header/Toolbar:** 56px height, contains: current page breadcrumbs (left), global actions (right) -- quick search, notification bell with unread count, user avatar dropdown.

**Main Content Area:** Fills remaining width. Content is centered with `max-width: 1400px` and horizontal padding of 24px. Scrollable vertically.

### 2.2 Sidebar Navigation Structure

```
+-----------------------------+
|  [Odido Sense Logo]         |
|  Brand Sentiment Tool       |
+-----------------------------+
|                             |
|  MAIN                       |
|  [=] Dashboard              |   <-- LayoutDashboard icon
|  [^] Trends                 |   <-- TrendingUp icon
|  [X] Competitors            |   <-- Swords icon
|  [!] Alerts          (3)    |   <-- Bell icon + unread badge
|  [D] Reports                |   <-- FileText icon
|                             |
|  ADMIN                      |
|  [*] Settings               |   <-- Settings icon
|    |- Platforms              |      Sub-nav item
|    |- Competitors            |      Sub-nav item
|    |- Profile                |      Sub-nav item
|                             |
|  -------------------------  |
|                             |
|  [Avatar] Dwayne            |
|  [Marketing]  role badge    |   <-- RoleBadge component
|  [v] dropdown               |   <-- Profile, Logout
+-----------------------------+
```

**Active state:** Left 3px orange border accent + orange text + slightly lighter background (`#2A2D35`).

**Collapsed state (mobile / user toggle):** Icons only, 64px width, tooltips on hover, logo becomes icon-only mark.

### 2.3 Responsive Breakpoints

| Breakpoint | Width     | Behavior                                         |
|------------|-----------|--------------------------------------------------|
| `sm`       | >= 640px  | Single column stacks                             |
| `md`       | >= 768px  | 2-column grids, sidebar overlay via hamburger    |
| `lg`       | >= 1024px | Sidebar visible, 2-3 column grids               |
| `xl`       | >= 1280px | Full layout, 4-column KPI cards row              |
| `2xl`      | >= 1536px | Wider content area, larger charts                |

**Mobile Behavior (< 1024px):**
- Sidebar collapses into an off-canvas drawer triggered by hamburger icon in header
- KPI cards stack 2x2 then 1-column on smallest screens
- Charts become full-width with horizontal scroll for dense data
- Post detail drawer becomes full-screen modal
- Tables become scrollable horizontally or convert to card-list view

### 2.4 Header / Toolbar Design

```
+------------------------------------------------------------------+
| [=] Hamburger (mobile only)  |  Dashboard > Overview     | [Q] [B](3) [Avatar v] |
+------------------------------------------------------------------+
  ^-- toggle sidebar               ^-- breadcrumbs              ^-- quick search, bell with badge, user menu
```

- **Breadcrumbs:** Show `Section > Page` (e.g., `Settings > Platforms`). Dashboard is root-level, no breadcrumb.
- **Quick Search (Q):** Opens a command palette overlay (`Cmd+K`) to search posts, jump to pages.
- **Notification Bell (B):** Shows count of unacknowledged alerts. Clicking opens a dropdown with recent alerts.
- **User Avatar:** Dropdown with: Profile, Preferences, Dark Mode toggle, Sign Out.

### 2.5 Breadcrumb Navigation Pattern

Format: `Page Name` or `Parent > Child`

| Current Page                | Breadcrumb Display           |
|-----------------------------|------------------------------|
| `/dashboard`                | *none (root)*                |
| `/trends`                   | Trends                       |
| `/competitors`              | Competitors                  |
| `/alerts`                   | Alerts                       |
| `/reports`                  | Reports                      |
| `/reports/[id]`             | Reports > Report Detail      |
| `/settings/platforms`       | Settings > Platforms         |
| `/settings/competitors`     | Settings > Competitors       |
| `/settings/profile`         | Settings > Profile           |

---

## 3. Page-by-Page Designs

### 3.1 Login Page

**Route:** `/login`

**Purpose:** Authenticate users via Supabase email/password auth.

**Design Philosophy:** Clean, minimal, brand-forward. Full-page layout with no sidebar.

```
+------------------------------------------------------------------+
|                                                                    |
|                                                                    |
|     +------------------------------------------+                   |
|     |                                          |                   |
|     |        [Odido Sense Logo - large]        |                   |
|     |       Social Brand Sentiment Tool        |                   |
|     |                                          |                   |
|     |  +------------------------------------+  |                   |
|     |  | Email                              |  |                   |
|     |  | user@odido.nl                       |  |                   |
|     |  +------------------------------------+  |                   |
|     |                                          |                   |
|     |  +------------------------------------+  |                   |
|     |  | Password                           |  |                   |
|     |  | ********                            |  |                   |
|     |  +------------------------------------+  |                   |
|     |                                          |                   |
|     |  [    Sign In -- primary full width    ]  |                   |
|     |                                          |                   |
|     |  Forgot your password?   (link)          |                   |
|     |                                          |                   |
|     +------------------------------------------+                   |
|                                                                    |
|     Powered by Odido  |  v1.0                                      |
+------------------------------------------------------------------+
```

**Details:**
- Centered card (max-width 400px) on a subtle gradient background (white to `--primary-light`)
- Logo at top: Odido Sense wordmark with a small signal/pulse icon in orange
- Form uses shadcn `Input` + `Label` + `Button` components
- Error state: red border on inputs + inline error message below field
- Loading state: Button shows spinner + "Signing in..." text
- On success: redirect to `/dashboard`
- No registration (admin creates accounts); only "Forgot password" link

---

### 3.2 Dashboard Page

**Route:** `/dashboard`

**User Stories:** US-016, US-017, US-018, US-028, US-035

**Purpose:** Primary landing page. At-a-glance brand health overview with role-aware section ordering.

#### Base Layout (Marketing Role -- Default)

```
+------------------------------------------------------------------+
| HEADER: [=]  Dashboard                          [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Time Range:  [24h] [7d] [30d] [Custom...]                        |
|                                                                    |
|  +-------------+ +-------------+ +-------------+ +-------------+  |
|  | Total Posts  | | Positive %  | | Avg Confid. | | Top Platform|  |
|  |    1,284     | |   62.3%     | |   0.87      | | [X] Twitter |  |
|  |  +12% ^      | |  +4.2% ^    | |  +0.02 ^    | | 487 posts   |  |
|  +-------------+ +-------------+ +-------------+ +-------------+  |
|                                                                    |
|  +---------------------------+ +-------------------------------+   |
|  | SENTIMENT BREAKDOWN       | | RECENT POSTS                  |   |
|  |                           | |                               |   |
|  |      .----.               | | Filter: [All v] [Search...]   |   |
|  |    /   42%  \  Positive   | |                               |   |
|  |   |  62.3%   | ======     | | [X] @user1 - "Odido's new    |   |
|  |   |  TOTAL   | Neutral    | |  5G coverage is amazing..."   |   |
|  |    \  1284  /  ======     | |  [+] Positive    2m ago       |   |
|  |      '----'   Negative    | | ---------------------------   |   |
|  |               ======      | | [IG] @user2 - "Waited 45min  |   |
|  |                           | |  on hold with Odido suppo..." |   |
|  | [Legend with counts]      | |  [-] Negative    15m ago      |   |
|  +---------------------------+ | ---------------------------   |   |
|                                | [FB] @user3 - "Just switched  |   |
|  +---------------------------+ |  to Odido, decent so far..."  |   |
|  | AI INSIGHTS          [v]  | |  [~] Neutral    28m ago       |   |
|  | ========================= | |                               |   |
|  | [!] Critical: Negative    | | ---------------------------   |   |
|  |  sentiment spiked 340%    | | [TT] @user4 - "This Odido    |   |
|  |  in last 2h around        | |  commercial is fire..."       |   |
|  |  "network outage" topic   | |  [+] Positive    45m ago      |   |
|  | ========================= | |                               |   |
|  | [*] Trend: "5G coverage"  | | [Load More]                   |   |
|  |  topic gaining positive   | +-------------------------------+   |
|  |  traction (+89% week)     |                                     |
|  | ========================= |                                     |
|  | [i] Info: Overall brand   |                                     |
|  |  health improved 7% vs    |                                     |
|  |  last week                |                                     |
|  |                           |                                     |
|  | [View All Insights ->]    |                                     |
|  +---------------------------+                                     |
+------------------------------------------------------------------+
```

#### Layout Grid Details

- **KPI Cards Row:** 4 cards in a responsive grid (`grid-cols-1 sm:grid-cols-2 xl:grid-cols-4`), gap 16px
- **Middle Row:** 2-column layout (`grid-cols-1 lg:grid-cols-5`), chart takes 2/5, posts feed takes 3/5
- **AI Insights Panel:** Below the chart on the left, uses `Collapsible` component, chevron toggles

#### KPI Card Anatomy

```
+--------------------------------+
| caption: "Total Posts (24h)"   |
| metric:  1,284                 |
| trend:   [^] +12% vs prior    |
|                 (green / red)  |
+--------------------------------+
```

- `KpiCard` props: `title`, `value`, `trend` (percentage + direction), `icon` (optional)
- Trend arrow: green up = good, red down = bad (context-aware: for "Negative %", down is good)

#### Sentiment Donut Chart

- Recharts `PieChart` with `innerRadius` to create donut
- Center label shows total count
- Legend on the right: colored dot + label + count + percentage
- Hover on segment: tooltip with exact count
- Responds to time range selector above

#### Recent Posts Feed

- `ScrollArea` container, max-height 600px
- Filter bar: `SentimentFilter` (toggle group for All/Positive/Neutral/Negative) + `SearchInput`
- Each `PostCard`:
  ```
  +-----------------------------------------------+
  | [Platform Icon] @author_handle       2m ago   |
  | "Content preview truncated to 2 lines max..." |
  | [SentimentBadge: Positive]  [Topic1] [Topic2] |
  +-----------------------------------------------+
  ```
- Click on post card opens `PostDetailSheet` (see section 3.8)
- External link icon on hover to open original post URL
- Load More button at bottom (paginated, 50 at a time)

#### AI Insights Panel

- `Collapsible` with header "AI Insights" + `Sparkles` icon + collapse chevron
- Shows latest 5 `InsightCard` components:
  ```
  +-----------------------------------------------+
  | [SeverityBadge] Category tag        timestamp  |
  | Insight content text here...                   |
  +-----------------------------------------------+
  ```
- "View All Insights" link navigates to `/reports` (filtered to insights)

#### Role-Based Layout Variations

**Marketing Role (default):**
1. KPI Cards row
2. Sentiment Chart (left) + Recent Posts (right)
3. AI Insights panel
4. Quick link to Trends and Competitors pages

**Customer Service Role:**
1. KPI Cards row (emphasis on Negative % card, which is highlighted/bordered in red when high)
2. Recent Posts feed (FULL WIDTH, filtered to negative by default, larger)
3. Sentiment Chart (smaller, secondary)
4. AI Insights panel (collapsed by default)

```
+------------------------------------------------------------------+
| CUSTOMER SERVICE DASHBOARD                                         |
+------------------------------------------------------------------+
| [KPI Cards -- same but Negative% card has red left border]        |
+------------------------------------------------------------------+
| NEGATIVE POSTS REQUIRING ATTENTION              Filter: [All v]   |
| +--------------------------------------------------------------+  |
| | [X] @angry_user - "Odido charged me twice this month and..." |  |
| | [-] Negative  |  Billing  |  High Priority  |  [Respond ->]  |  |
| +--------------------------------------------------------------+  |
| | [FB] @upset_parent - "No signal at my kid's school, been..." |  |
| | [-] Negative  |  Coverage  |  Medium Priority  |  [Respond]  |  |
| +--------------------------------------------------------------+  |
| [more rows...]                                                    |
+------------------------------------------------------------------+
| SENTIMENT OVERVIEW (compact)    | AI INSIGHTS (collapsed)  [v]   |
+------------------------------------------------------------------+
```

**Executive Role:**
1. KPI Cards row (larger, more prominent)
2. AI Insights panel (FULL WIDTH, expanded, top of page after KPIs)
3. Sentiment Chart + Trend Sparkline side by side
4. Quick links: Latest Report, Competitor Comparison

```
+------------------------------------------------------------------+
| EXECUTIVE DASHBOARD                                                |
+------------------------------------------------------------------+
| [KPI Cards -- larger metric font, 4 across]                       |
+------------------------------------------------------------------+
| AI INSIGHTS & RECOMMENDATIONS (expanded)                           |
| +--------------------------------------------------------------+  |
| | [!] Critical: Network outage mentions up 340%...              |  |
| | [*] Trend: Brand perception improving in 18-25 demographic..  |  |
| | [i] Recommendation: Increase social engagement on TikTok...   |  |
| +--------------------------------------------------------------+  |
+------------------------------------------------------------------+
| SENTIMENT OVERVIEW          | 7-DAY TREND SPARKLINE              |
|  [Donut Chart]              |  [Mini line chart]                  |
+-----------------------------+------------------------------------+
| QUICK ACCESS                                                       |
| [Latest Weekly Report ->]  [Competitor Comparison ->]              |
+------------------------------------------------------------------+
```

---

### 3.3 Trends Page

**Route:** `/trends`

**User Stories:** US-019, US-020

**Purpose:** Historical sentiment analysis with interactive time series and topic breakdown.

```
+------------------------------------------------------------------+
| HEADER: [=]  Trends                             [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Trends                                        [Export CSV] [v]   |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | Date Range: [Jan 10, 2026] to [Feb 10, 2026]  [Apply]        | |
|  | Group By:   (o) Day  ( ) Week  ( ) Month                     | |
|  | Platform:   [All Platforms v]                                 | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  SENTIMENT OVER TIME                                               |
|  +--------------------------------------------------------------+ |
|  | Count                                                         | |
|  | ^                                                             | |
|  | |       ..*..                                                 | |
|  | |      *     *         Positive (green line)                  | |
|  | |   *..       ..*...*                                         | |
|  | |  ----===----====-----  Neutral (gray line)                  | |
|  | | .                     .                                     | |
|  | |    ..     ..    ......   Negative (red line)                | |
|  | +----------------------------------------------------> Date  | |
|  |   Jan 10    Jan 17    Jan 24    Jan 31    Feb 7               | |
|  |                                                               | |
|  | [ ] Show as percentage  [ ] Show total volume overlay         | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  TOP TOPICS                                    [Word Cloud | Bar] |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | network coverage  [====|=======|===]  342 posts               | |
|  |                    neg   neut    pos                           | |
|  |                                                               | |
|  | 5G rollout         [==|====|========]  287 posts              | |
|  |                                                               | |
|  | billing issues     [========|===|=]    214 posts              | |
|  |                                                               | |
|  | customer service   [======|=====|==]   198 posts              | |
|  |                                                               | |
|  | new plans          [=|===|==========]  176 posts              | |
|  |                                                               | |
|  | [Show 5 more v]                                               | |
|  +--------------------------------------------------------------+ |
|                                                                    |
+------------------------------------------------------------------+
```

**Interaction Details:**

- **Date Range Picker:** Uses `DateRangePicker` component (Popover + Calendar). Presets: Last 7d, 30d, 90d, Year, Custom.
- **Group By Toggle:** `RadioGroup` with Day/Week/Month options. Changing re-aggregates the chart data.
- **Platform Filter:** `Select` dropdown with multi-select checkboxes for each platform.
- **Sentiment Line Chart:** Recharts `LineChart` with three lines (positive/neutral/negative), smooth curves, dots on hover showing exact count. Optional toggle to switch Y-axis between absolute count and percentage.
- **Topic Bar Chart:** Horizontal stacked bars. Each bar = one topic, segments colored by sentiment. Click on a topic to filter the line chart above to only posts with that topic. Active topic filter shown as a removable chip above the chart.
- **Word Cloud (alternate view):** Optional toggle switches topic display from bar chart to a word cloud where size = volume, color = dominant sentiment.
- **Export:** Downloads current view data as CSV.

---

### 3.4 Competitors Page

**Route:** `/competitors`

**User Stories:** US-021

**Purpose:** Side-by-side brand sentiment benchmarking against configured competitors.

```
+------------------------------------------------------------------+
| HEADER: [=]  Competitors                        [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Competitor Benchmarking                                           |
|                                                                    |
|  Date Range: [Last 30 Days v]     Platform: [All Platforms v]     |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | SENTIMENT COMPARISON                                          | |
|  |                                                               | |
|  |       Odido       KPN        T-Mobile    Vodafone             | |
|  |  100%|          |          |           |          |           | |
|  |      | [+++++]  | [++++]   | [++++++]  | [++++]   |           | |
|  |      | [+++++]  | [++++]   | [++++++]  | [++++]   |           | |
|  |  50% | [=====]  | [======] | [=====]   | [=====]  |           | |
|  |      | [=====]  | [======] | [=====]   | [=====]  |           | |
|  |      | [---]    | [----]   | [--]      | [-----]  |           | |
|  |   0% |          |          |           |          |           | |
|  |                                                               | |
|  | Legend:  [+] Positive  [=] Neutral  [-] Negative              | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  DETAIL COMPARISON TABLE                                           |
|  +--------------------------------------------------------------+ |
|  | Brand     | Posts | Pos %  | Neut % | Neg %  | Avg Conf.     | |
|  |-----------|-------|--------|--------|--------|---------------|  |
|  | Odido     | 1284  | 62.3%  | 24.1%  | 13.6%  | 0.87          | |
|  | KPN       |  987  | 54.8%  | 28.3%  | 16.9%  | 0.84          | |
|  | T-Mobile  |  743  | 67.1%  | 20.5%  | 12.4%  | 0.85          | |
|  | Vodafone  |  612  | 49.2%  | 27.8%  | 23.0%  | 0.82          | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  TREND COMPARISON (over time)                                      |
|  +--------------------------------------------------------------+ |
|  | Showing: [Positive % v]                                       | |
|  |                                                               | |
|  | %  ^                                                          | |
|  |    |  Odido ----                                              | |
|  |    |  KPN   ....                                              | |
|  |    |  T-Mob ====                                              | |
|  |    |  Voda  ----                                              | |
|  |    +----------------------------------------------------> t  | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  [Manage Competitors -> Settings]                                  |
+------------------------------------------------------------------+
```

**Details:**
- **Grouped Bar Chart:** Recharts `BarChart` with `grouped` layout. Each brand is a group with 3 bars (positive/neutral/negative) colored by sentiment. Can toggle between absolute counts and percentages.
- **Comparison Table:** shadcn `Table` with sortable columns. Odido row is always first and highlighted with a subtle orange left border.
- **Trend Comparison:** Multi-line chart showing one metric (selectable: positive %, negative %, total volume) for all brands over time. Uses distinct line styles (solid, dashed, dotted) in addition to colors for accessibility.
- **Empty State:** If no competitors configured, show `EmptyState` with message "No competitors configured yet" and CTA button "Add Competitors" linking to `/settings/competitors`.

---

### 3.5 Alerts Page

**Route:** `/alerts`

**User Stories:** US-023, US-026

**Purpose:** Configure alert rules and view/acknowledge triggered alerts.

```
+------------------------------------------------------------------+
| HEADER: [=]  Alerts                             [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Alerts                                                            |
|                                                                    |
|  [Tab: Rules]  [Tab: History]                                      |
|                                                                    |
|  ====================== RULES TAB ==============================  |
|                                                                    |
|  [+ Add Rule]                                      Search: [___]  |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | Rule Name          | Metric       | Condition  | Status      | |
|  |--------------------|--------------|------------|-------------|  |
|  | Neg Spike Alert    | Negative %   | > 25% in   | [ON]        | |
|  |                    |              | 60 min     | [Edit][Del] | |
|  |--------------------|--------------|------------|-------------|  |
|  | Volume Drop        | Total Volume | < 10 in    | [OFF]       | |
|  |                    |              | 120 min    | [Edit][Del] | |
|  |--------------------|--------------|------------|-------------|  |
|  | Positive Surge     | Positive %   | > 80% in   | [ON]        | |
|  |                    |              | 60 min     | [Edit][Del] | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  ====================== HISTORY TAB ============================  |
|                                                                    |
|  Filter: [All v]  [Active] [Acknowledged] [Resolved]              |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | [!] Neg Spike Alert triggered                                 | |
|  | Metric: 34.2% negative (threshold: 25%)                      | |
|  | Triggered: Feb 10, 2026 14:32    Status: ACTIVE               | |
|  | [Acknowledge]                                                  | |
|  +--------------------------------------------------------------+ |
|  | [*] Volume Drop triggered                                     | |
|  | Metric: 3 posts (threshold: 10)                               | |
|  | Triggered: Feb 9, 2026 03:15    Status: ACKNOWLEDGED          | |
|  | Acknowledged by: Dwayne - Feb 9 08:00                         | |
|  +--------------------------------------------------------------+ |
|  | [+] Positive Surge triggered                                  | |
|  | Metric: 84.1% positive (threshold: 80%)                      | |
|  | Triggered: Feb 8, 2026 11:00    Status: RESOLVED              | |
|  | Resolved: Feb 8, 2026 15:00                                   | |
|  +--------------------------------------------------------------+ |
+------------------------------------------------------------------+
```

#### Alert Rule Form (Dialog)

Triggered by "Add Rule" button or "Edit" action. Opens as a `Dialog` modal.

```
+----------------------------------------------+
| Add Alert Rule                          [X]  |
+----------------------------------------------+
|                                              |
| Rule Name                                    |
| [Negative Sentiment Spike________________]   |
|                                              |
| Metric                                       |
| [Negative Percentage        v]               |
|  Options: Negative %, Positive %, Total Vol  |
|                                              |
| Condition                                    |
| [Above v]  [25____] %                       |
|                                              |
| Time Window                                  |
| [60____] minutes                             |
|                                              |
| Notifications                                |
| [x] Email: [team@odido.nl____________]       |
| [x] Webhook: [https://hooks.slack.com/...]   |
|                                              |
| [Cancel]              [Save Rule -- primary] |
+----------------------------------------------+
```

**Details:**
- **Rules Tab:** Uses shadcn `Table` with inline `Switch` toggle for enable/disable. Edit opens the form pre-filled. Delete shows confirmation `Dialog`.
- **History Tab:** List of `AlertInstanceRow` cards with status-colored left border (red=active, yellow=acknowledged, green=resolved). "Acknowledge" is a primary action button that sets `acknowledged_by` to current user. Shows `acknowledged_by` user name once acknowledged.
- **Status Filters:** Toggle button group for filtering history by status.

---

### 3.6 Reports Page

**Route:** `/reports` and `/reports/[id]`

**User Stories:** US-030

**Purpose:** Browse and read auto-generated sentiment reports.

#### Reports List View

```
+------------------------------------------------------------------+
| HEADER: [=]  Reports                            [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Reports                                                           |
|                                                                    |
|  Filter: [All Types v]  [Daily] [Weekly] [Monthly]                |
|  Sort: [Most Recent v]                                             |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | Weekly Brand Sentiment Report                                 | |
|  | [Weekly]  Feb 3 - Feb 9, 2026        Generated: Feb 10, 09:00| |
|  | Executive summary: Overall brand sentiment improved by 7%...  | |
|  | [View Report ->]                                               | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | Daily Sentiment Summary                                       | |
|  | [Daily]  Feb 9, 2026                 Generated: Feb 10, 01:00| |
|  | Executive summary: 342 posts analyzed. Positive sentiment at..| |
|  | [View Report ->]                                               | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | Monthly Performance Report - January 2026                     | |
|  | [Monthly]  Jan 1 - Jan 31, 2026      Generated: Feb 1, 09:00 | |
|  | Executive summary: January saw a 12% increase in brand...     | |
|  | [View Report ->]                                               | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  [Pagination: < 1 2 3 ... >]                                      |
+------------------------------------------------------------------+
```

#### Report Detail View

```
+------------------------------------------------------------------+
| HEADER: [=]  Reports > Report Detail            [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  [<- Back to Reports]                          [Print] [Export]   |
|                                                                    |
|  Weekly Brand Sentiment Report                                     |
|  Feb 3 - Feb 9, 2026                     [Weekly] badge           |
|  Generated: Feb 10, 2026 at 09:00                                 |
|                                                                    |
|  ============================================================     |
|  EXECUTIVE SUMMARY                                                 |
|  ============================================================     |
|  Overall brand sentiment improved by 7% compared to the           |
|  previous week. Positive mentions were driven by the new           |
|  unlimited data plan launch. Negative sentiment concentrated       |
|  around billing issues reported on Twitter.                        |
|                                                                    |
|  ============================================================     |
|  SENTIMENT BREAKDOWN                                               |
|  ============================================================     |
|  +-------------+ +-------------+ +-------------+                  |
|  | Positive    | | Neutral     | | Negative    |                  |
|  |   62.3%     | |   24.1%     | |   13.6%     |                  |
|  | 799 posts   | | 309 posts   | | 176 posts   |                  |
|  | (+4.2%)     | | (-1.8%)     | | (-2.4%)     |                  |
|  +-------------+ +-------------+ +-------------+                  |
|                                                                    |
|  ============================================================     |
|  TOP TOPICS                                                        |
|  ============================================================     |
|  1. Network Coverage (342 mentions) -- 45% pos, 35% neut, 20% neg|
|  2. 5G Rollout (287 mentions) -- 71% pos, 18% neut, 11% neg      |
|  3. Billing Issues (214 mentions) -- 12% pos, 22% neut, 66% neg  |
|  ...                                                               |
|                                                                    |
|  ============================================================     |
|  TOP POSTS                                                         |
|  ============================================================     |
|  [PostCard] [PostCard] [PostCard]  (most engaged posts)           |
|                                                                    |
|  ============================================================     |
|  AI INSIGHTS                                                       |
|  ============================================================     |
|  - [InsightCard] [InsightCard] [InsightCard]                      |
|                                                                    |
|  ============================================================     |
|  PERIOD COMPARISON                                                 |
|  ============================================================     |
|  vs Previous Week:                                                 |
|  Total posts: 1,284 (+156, +13.8%)                                |
|  Positive %:  62.3% (+4.2pp)                                      |
|  Negative %:  13.6% (-2.4pp)                                      |
|                                                                    |
+------------------------------------------------------------------+
```

**Details:**
- **Report List:** Each report is a Card with type `Badge`, date range, generation timestamp, and a 1-line summary preview. Click navigates to detail.
- **Type Badges:** Daily=blue, Weekly=purple, Monthly=orange. Uses shadcn `Badge` with variant.
- **Report Detail:** `ReportRenderer` component parses the JSON `content` field and renders each section. Sections: Executive Summary, Sentiment Breakdown (with colored metric cards), Top Topics (numbered list), Top Posts (PostCard components), AI Insights (InsightCard components), Period Comparison (before/after metrics with delta).
- **Print/Export:** Print button triggers `window.print()` with a print-specific CSS that hides sidebar/header and renders the report clean. Export button downloads as PDF (using browser print-to-PDF or a library).

---

### 3.7 Settings Pages

**Route:** `/settings/platforms`, `/settings/competitors`, `/settings/profile`

**User Stories:** US-022, US-033, US-034

Settings uses a sub-navigation pattern: a secondary nav at the top of the settings area or as nested sidebar items.

#### 3.7.1 Platform Settings

```
+------------------------------------------------------------------+
| HEADER: [=]  Settings > Platforms               [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Platform Configuration                                            |
|  Configure which platforms to monitor and their search terms.      |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | [X icon] Twitter / X                              [ON/OFF]   | |
|  | ------------------------------------------------------------ | |
|  | Search Keywords:                                              | |
|  | [odido, @odido, #odido, odido nederland___________]           | |
|  |                                                               | |
|  | Brand Handles:                                                | |
|  | [@Odido, @OdidoSupport___________________________]            | |
|  |                                                               | |
|  | Tracked Hashtags:                                             | |
|  | [#Odido, #OdidoNL, #Odido5G_____________________]            | |
|  |                                                               | |
|  | [Save Changes]                                                | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | [IG icon] Instagram                               [ON/OFF]   | |
|  | ------------------------------------------------------------ | |
|  | Search Keywords:                                              | |
|  | [odido, odido nederland_____________________________]         | |
|  | ...                                                           | |
|  | [Save Changes]                                                | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | [FB icon] Facebook                                [ON/OFF]   | |
|  | ...                                                           | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | [TT icon] TikTok                                  [ON/OFF]   | |
|  | ...                                                           | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | [RD icon] Reddit                                  [ON/OFF]   | |
|  | ...                                                           | |
|  +--------------------------------------------------------------+ |
|                                                                    |
+------------------------------------------------------------------+
```

**Details:**
- Each platform is a collapsible card (expand/collapse on click)
- `Switch` toggle enables/disables the platform
- Keywords, handles, hashtags are comma-separated `Textarea` inputs
- Each card has independent "Save Changes" `Button`
- Success: `Toast` notification "Platform settings updated"
- Disabled platform cards are visually dimmed (opacity 0.5)

#### 3.7.2 Competitor Settings

```
+------------------------------------------------------------------+
| HEADER: [=]  Settings > Competitors             [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Competitor Management                          [+ Add Competitor] |
|  Track competitors to benchmark brand sentiment.                   |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | [KPN logo]  KPN                                               | |
|  | Keywords: kpn, @kpn, #kpn                                    | |
|  | Status: [Enabled]                          [Edit] [Delete]    | |
|  +--------------------------------------------------------------+ |
|  | [T-Mobile logo]  T-Mobile Netherlands                         | |
|  | Keywords: t-mobile, @tmikilenl, #tmobile                      | |
|  | Status: [Enabled]                          [Edit] [Delete]    | |
|  +--------------------------------------------------------------+ |
|  | [Vodafone logo]  Vodafone                                     | |
|  | Keywords: vodafone, @vodafoneNL, #vodafone                    | |
|  | Status: [Disabled]                         [Edit] [Delete]    | |
|  +--------------------------------------------------------------+ |
|                                                                    |
+------------------------------------------------------------------+
```

**Add/Edit Competitor Form (Dialog):**

```
+----------------------------------------------+
| Add Competitor                          [X]  |
+----------------------------------------------+
|                                              |
| Competitor Name                              |
| [KPN_________________________________]       |
|                                              |
| Tracking Keywords (comma-separated)          |
| [kpn, @kpn, #kpn, kpn nederland___]         |
|                                              |
| Logo                                         |
| [Upload Logo]  or  [Logo URL: https://...]   |
|   Preview: [KPN logo thumbnail]              |
|                                              |
| [Cancel]          [Save Competitor -- prim]  |
+----------------------------------------------+
```

**Details:**
- List view shows each competitor as a Card with logo, name, keywords summary, and action buttons
- Delete action shows a confirmation `Dialog`: "Are you sure? This will remove KPN and all associated tracking data."
- Empty state: "No competitors configured yet. Add your first competitor to start benchmarking."

#### 3.7.3 User Profile & Preferences

```
+------------------------------------------------------------------+
| HEADER: [=]  Settings > Profile                 [Q] [B](3) [Av]  |
+------------------------------------------------------------------+
|                                                                    |
|  Your Profile                                                      |
|                                                                    |
|  +--------------------------------------------------------------+ |
|  | PERSONAL INFORMATION                                          | |
|  |                                                               | |
|  | Display Name                                                  | |
|  | [Dwayne______________________________________]                 | |
|  |                                                               | |
|  | Email (read-only)                                             | |
|  | [dwayne@odido.nl] (managed by your admin)                     | |
|  |                                                               | |
|  | Role                                                          | |
|  | [Marketing          v]                                        | |
|  |  Options: Marketing, Customer Service, Executive, Admin       | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | NOTIFICATION PREFERENCES                                      | |
|  |                                                               | |
|  | Email Notifications                          [ON/OFF]         | |
|  |                                                               | |
|  | Notification Frequency                                        | |
|  | ( ) Real-time  (o) Hourly digest  ( ) Daily digest            | |
|  |                                                               | |
|  | Alert Types                                                   | |
|  | [x] Critical alerts                                           | |
|  | [x] Warning alerts                                            | |
|  | [ ] Info alerts                                                | |
|  +--------------------------------------------------------------+ |
|  |                                                               | |
|  | APPEARANCE                                                     | |
|  |                                                               | |
|  | Theme                                                         | |
|  | ( ) Light  ( ) Dark  (o) System                               | |
|  +--------------------------------------------------------------+ |
|                                                                    |
|  [Save Profile -- primary]                                         |
|                                                                    |
+------------------------------------------------------------------+
```

**Details:**
- Form uses `react-hook-form` with Zod validation
- Role selector is a `Select` dropdown
- Email is read-only (display only, not editable -- managed via Supabase Auth)
- Notification preferences stored in `notification_preferences` JSONB column
- Auto-creates `user_profiles` row on first visit if not exists (via server action check)
- Success: `Toast` "Profile updated successfully"

---

### 3.8 Post Detail Modal/Drawer

**User Stories:** US-032

**Trigger:** Clicking any `PostCard` in the dashboard feed, trends, or any post listing.

**Component:** `PostDetailSheet` -- uses shadcn `Sheet` (slide-in drawer from right side).

```
+------------------------------------------------------------------+
|                                   +------------------------------+|
|  (Main content dimmed overlay)    | POST DETAIL              [X] ||
|                                   +------------------------------+|
|                                   |                              ||
|                                   | [X icon] Twitter / X         ||
|                                   | @angry_user                  ||
|                                   | Feb 10, 2026 14:32           ||
|                                   |                              ||
|                                   | CONTENT                      ||
|                                   | --------------------------   ||
|                                   | "Odido charged me twice      ||
|                                   | this month and customer      ||
|                                   | service put me on hold for   ||
|                                   | 45 minutes. Absolutely       ||
|                                   | terrible experience.         ||
|                                   | Never again. #Odido"         ||
|                                   |                              ||
|                                   | [Open Original Post ->]      ||
|                                   |                              ||
|                                   | SENTIMENT ANALYSIS           ||
|                                   | --------------------------   ||
|                                   | Sentiment: [-] Negative      ||
|                                   | Confidence: 94.2%            ||
|                                   | [=========-]  (progress bar) ||
|                                   |                              ||
|                                   | Topics:                      ||
|                                   | [Billing] [Customer Service] ||
|                                   | [Wait Times]                 ||
|                                   |                              ||
|                                   | SUGGESTED RESPONSES          ||
|                                   | (for negative posts only)    ||
|                                   | [Sparkles] AI-Generated      ||
|                                   | --------------------------   ||
|                                   |                              ||
|                                   | Empathetic                   ||
|                                   | +-------------------------+  ||
|                                   | | "Hi @angry_user, we're  |  ||
|                                   | | truly sorry about the   |  ||
|                                   | | billing issue and the   |  ||
|                                   | | long wait. Please DM us |  ||
|                                   | | your account details so |  ||
|                                   | | we can fix this ASAP."  |  ||
|                                   | |             [Copy]      |  ||
|                                   | +-------------------------+  ||
|                                   |                              ||
|                                   | Informational                ||
|                                   | +-------------------------+  ||
|                                   | | "Hi @angry_user, we     |  ||
|                                   | | apologize for the       |  ||
|                                   | | inconvenience. For      |  ||
|                                   | | billing concerns, you   |  ||
|                                   | | can also reach us at    |  ||
|                                   | | billing@odido.nl or     |  ||
|                                   | | call 1200."             |  ||
|                                   | |             [Copy]      |  ||
|                                   | +-------------------------+  ||
|                                   |                              ||
|                                   | Escalation                   ||
|                                   | +-------------------------+  ||
|                                   | | "Hi @angry_user, this   |  ||
|                                   | | is unacceptable and     |  ||
|                                   | | we're escalating your   |  ||
|                                   | | case immediately. A     |  ||
|                                   | | senior agent will       |  ||
|                                   | | contact you within 1h." |  ||
|                                   | |             [Copy]      |  ||
|                                   | +-------------------------+  ||
|                                   |                              ||
|                                   | [Regenerate Suggestions]     ||
|                                   |                              ||
+------------------------------------------------------------------+
```

**Details:**
- `Sheet` opens from right, width: 480px (desktop), full-screen on mobile
- **Post Header:** Platform icon + platform name, author handle (linked), timestamp
- **Content:** Full post text displayed with preserved formatting. If media_url exists, show thumbnail.
- **External Link:** "Open Original Post" button opens `post_url` in new tab
- **Sentiment Analysis Section:** `SentimentBadge` + confidence `Progress` bar + topic `Badge` list
- **Suggested Responses (negative posts only):** Shows 3 `ResponseSuggestionCard` components, each with:
  - Tone label (Empathetic / Informational / Escalation) as a caption
  - Response text in a card
  - "Copy" button: copies text to clipboard, shows "Copied!" toast
- **Regenerate:** Button triggers a fresh AI call for new suggestions; shows loading spinner while generating
- **For non-negative posts:** Response suggestions section is hidden; instead show a note: "This post has a [positive/neutral] sentiment. Response suggestions are available for negative posts."

---

## 4. Interaction Patterns

### 4.1 Loading States

#### Skeleton Loading

Used for initial page loads and data fetches. Every major component has a skeleton variant.

**KPI Card Skeleton:**
```
+--------------------------------+
| [====== 60%]  (title shimmer) |
| [============= 80%]  (metric) |
| [==== 40%]     (trend)        |
+--------------------------------+
```

**Post Card Skeleton:**
```
+-----------------------------------------------+
| [O] [========= 70%]               [=== 30%]  |
| [============================== 95%]           |
| [================ 65%]                         |
| [=== 25%]                                      |
+-----------------------------------------------+
```

**Chart Skeleton:**
```
+----------------------------------------------+
|                                              |
|   [Pulsing rounded rectangle placeholder]    |
|   [Covers full chart area]                   |
|                                              |
+----------------------------------------------+
```

Implementation: Use shadcn `Skeleton` component with `animate-pulse` class. Compose skeletons to match the shape of each real component.

#### Spinner Loading
- Small inline spinner (16px) for button actions (Save, Acknowledge)
- Medium spinner (24px) for section refreshes
- Button text changes: "Save" -> "Saving..." with spinner

### 4.2 Empty States

Each empty state has: illustration area, headline, description, and optional CTA.

**Dashboard - No Posts Yet:**
```
+----------------------------------------------+
|         [Signal wave illustration]            |
|                                              |
|        No posts collected yet                |
|  Start by configuring your platforms and     |
|  search keywords in Settings.                |
|                                              |
|  [Go to Platform Settings -> ]               |
+----------------------------------------------+
```

**Competitors - No Competitors:**
```
+----------------------------------------------+
|         [Trophy illustration]                 |
|                                              |
|     No competitors configured                |
|  Add competitors to start benchmarking       |
|  your brand sentiment against others.        |
|                                              |
|  [+ Add Your First Competitor]               |
+----------------------------------------------+
```

**Alerts History - No Alerts:**
```
+----------------------------------------------+
|         [Bell with checkmark]                 |
|                                              |
|        All clear! No alerts triggered        |
|  Your alert rules haven't detected any       |
|  anomalies. That's good news!                |
+----------------------------------------------+
```

**Reports - No Reports:**
```
+----------------------------------------------+
|         [Document illustration]               |
|                                              |
|        No reports generated yet              |
|  Reports are generated automatically on      |
|  a daily, weekly, and monthly schedule.      |
|  Check back soon!                            |
+----------------------------------------------+
```

**Search/Filter - No Results:**
```
+----------------------------------------------+
|         [Magnifying glass]                    |
|                                              |
|        No results found                      |
|  Try adjusting your filters or search terms. |
|                                              |
|  [Clear Filters]                             |
+----------------------------------------------+
```

### 4.3 Error States

**API / Server Error:**
```
+----------------------------------------------+
|  [AlertCircle icon -- red]                   |
|                                              |
|  Something went wrong                        |
|  We couldn't load this data. Please try      |
|  again in a moment.                          |
|                                              |
|  [Retry]                                     |
+----------------------------------------------+
```

- Displayed inline where the data would have appeared (not a full page error)
- "Retry" button re-triggers the data fetch
- For full page errors (500), show a full-page error with "Go to Dashboard" fallback

**Form Validation Errors:**
- Inline below each field, red text, field border turns red
- Summary error banner at top of form for server-side errors
- Example: "Threshold must be a number between 0 and 100"

**Auth Error:**
- Login page: "Invalid email or password" below the form
- Session expired: Redirect to login with toast "Your session expired. Please sign in again."

### 4.4 Success Feedback

All success feedback uses `Sonner` toast notifications (bottom-right position).

| Action                    | Toast Message                              | Duration |
|---------------------------|--------------------------------------------|----------|
| Save settings             | "Settings saved successfully"              | 3s       |
| Create alert rule         | "Alert rule created"                       | 3s       |
| Delete competitor         | "Competitor removed"                       | 3s       |
| Acknowledge alert         | "Alert acknowledged"                       | 3s       |
| Copy response             | "Copied to clipboard"                      | 2s       |
| Update profile            | "Profile updated"                          | 3s       |
| Regenerate suggestions    | "New suggestions generated"                | 3s       |

Toasts include a small green checkmark icon and can be dismissed by clicking.

### 4.5 Filter & Search Interactions

**Sentiment Filter (Toggle Group):**
- `All | Positive | Neutral | Negative` button group
- Active button has filled background in respective sentiment color
- Selection immediately filters the data (client-side for small datasets, server-side for large)
- URL search params updated to preserve filter state on refresh (e.g., `?sentiment=negative`)

**Time Range Selector:**
- Preset buttons: `24h | 7d | 30d | 90d | Custom`
- "Custom" opens `DateRangePicker` popover with calendar
- Active selection is orange-outlined
- Changing range triggers data re-fetch with loading skeleton

**Search Input:**
- Debounced (300ms) text search
- Search icon on left, clear (X) button on right when has value
- Searches post content, author handle
- Combined with other active filters

**Platform Filter:**
- Multi-select dropdown with checkboxes for each platform
- Platform icons next to names
- "All Platforms" default; selected items shown as count badge ("3 selected")

### 4.6 Navigation Decisions: Modal vs Drawer vs Page

| Action                   | Pattern  | Rationale                                  |
|--------------------------|----------|--------------------------------------------|
| View post detail         | Drawer   | Quick peek without losing context          |
| Create/edit alert rule   | Dialog   | Short form, focused action                 |
| Delete confirmation      | Dialog   | Focused yes/no decision                    |
| Add/edit competitor      | Dialog   | Short form, focused action                 |
| View report detail       | Page     | Long content, needs full space, shareable  |
| View full insights list  | Page     | Browsable list, needs URL                  |
| Settings sub-pages       | Page     | Distinct sections, each URL-addressable    |

---

## 5. Accessibility

### 5.1 WCAG 2.1 AA Compliance

The application targets WCAG 2.1 Level AA compliance across all pages.

### 5.2 Color Contrast Requirements

All text/background combinations must meet these minimums:

| Element                  | Ratio Required | Our Implementation                       |
|--------------------------|---------------|------------------------------------------|
| Body text on white       | 4.5:1         | `#0F1419` on `#FFFFFF` = 16.2:1 (pass)  |
| Muted text on white      | 4.5:1         | `#6B7280` on `#FFFFFF` = 5.0:1 (pass)   |
| White text on primary    | 4.5:1         | `#FFFFFF` on `#FF6B35` = 3.1:1 (FAIL -- use `#0F1419` text or large text only) |
| White text on sidebar    | 4.5:1         | `#E5E7EB` on `#1A1D23` = 12.4:1 (pass) |
| Sentiment positive text  | 4.5:1         | Use `#15803D` (darker green) on white = 5.3:1 (pass) |
| Sentiment negative text  | 4.5:1         | Use `#DC2626` (darker red) on white = 4.6:1 (pass) |
| Badge text on colored bg | 4.5:1         | Use dark text on light-tinted backgrounds |

**Important:** The primary orange (`#FF6B35`) does NOT pass 4.5:1 with white text for normal-size text. Solutions:
1. Primary buttons: Use dark text (`#0F1419`) on orange, OR use orange text on white background with dark border
2. Adopted approach: Primary buttons use white text on orange (passes for large/bold text at 3:1 for WCAG AA graphical objects), plus ensure button text is >= 14px bold (meets "large text" threshold at 3:1)
3. For non-button contexts, use dark text on orange backgrounds

### 5.3 Keyboard Navigation

- **Tab order:** Logical left-to-right, top-to-bottom flow matching visual layout
- **Focus ring:** 2px orange (`--ring`) outline with 2px offset on all interactive elements
- **Skip link:** Hidden "Skip to main content" link appears on first Tab press, jumps past sidebar/header
- **Sidebar navigation:** Arrow keys move between items, Enter activates
- **Modals/Drawers:** Focus trapped inside when open, Escape closes, focus returns to trigger element
- **Dropdown menus:** Arrow keys navigate items, Enter selects, Escape closes
- **Toggle groups (sentiment filter):** Arrow keys cycle options, Enter/Space selects
- **Charts:** Chart data accessible via a visually hidden data table for screen readers
- **Post feed:** Individual posts are focusable, Enter opens the detail drawer

### 5.4 Screen Reader Considerations

- **Landmarks:** Use semantic HTML (`<main>`, `<nav>`, `<aside>`, `<header>`) with ARIA labels where landmarks repeat (e.g., `<nav aria-label="Main navigation">`, `<nav aria-label="Breadcrumb">`)
- **Headings:** Proper heading hierarchy (h1 for page title, h2 for sections, h3 for subsections). Never skip levels.
- **Live regions:**
  - `aria-live="polite"` on the posts feed for new items
  - `aria-live="assertive"` on alert count badge for new alerts
  - Toast notifications use `role="status"` or `role="alert"` based on severity
- **Charts:** Each chart has an `aria-label` describing the data and a `<table>` with `sr-only` class providing the raw data in tabular form
- **Icons:** Decorative icons use `aria-hidden="true"`. Functional icons (like the copy button) have `aria-label` describing the action ("Copy response to clipboard")
- **Badge/Status:** Sentiment badges include screen reader text, e.g., `<span aria-label="Sentiment: Positive">` not just color
- **Form errors:** Errors are associated with fields via `aria-describedby` and announced via `aria-invalid="true"`
- **Loading states:** Skeletons use `aria-busy="true"` on the container with `aria-label="Loading..."`

### 5.5 Reduced Motion

- Respect `prefers-reduced-motion` media query
- Skeleton pulse animations are disabled; replaced with static gray placeholders
- Chart transitions are instant instead of animated
- Drawer/modal open transitions are instant
- Toast slide-in animations are disabled

### 5.6 Text Scaling

- All font sizes defined in `rem` units
- Layout does not break at 200% browser zoom
- Touch targets minimum 44x44px on mobile
- Minimum 24px click/tap targets on desktop (all buttons, links, toggles meet this)

### 5.7 Additional Considerations

- **Language:** `<html lang="en">` set (English v1 per PRD)
- **Page titles:** Each route has a unique `<title>` (e.g., "Dashboard | Odido Sense", "Trends | Odido Sense")
- **Image alt text:** Platform logos have descriptive alt text; decorative images have empty alt
- **Error identification:** Form errors identified by both color AND text AND icon (triple redundancy)
- **Consistent navigation:** Sidebar order and labels are consistent across all pages
- **Focus management on route change:** Focus moves to page heading (h1) on client-side navigation

---

## Appendix: Design Tokens Summary (Tailwind config)

```js
// tailwind.config.ts (extend section)
{
  colors: {
    primary: {
      DEFAULT: '#FF6B35',
      hover: '#E85D2C',
      foreground: '#FFFFFF',
      light: '#FFF0E8',
      muted: '#FFAB8A',
    },
    sidebar: {
      bg: '#1A1D23',
      foreground: '#E5E7EB',
      active: '#FF6B35',
      hover: '#2A2D35',
    },
    sentiment: {
      positive: '#22C55E',
      'positive-bg': '#F0FDF4',
      'positive-text': '#15803D',
      neutral: '#9CA3AF',
      'neutral-bg': '#F9FAFB',
      'neutral-text': '#4B5563',
      negative: '#EF4444',
      'negative-bg': '#FEF2F2',
      'negative-text': '#DC2626',
    },
    severity: {
      info: '#3B82F6',
      'info-bg': '#EFF6FF',
      warning: '#F59E0B',
      'warning-bg': '#FFFBEB',
      critical: '#EF4444',
      'critical-bg': '#FEF2F2',
    },
  },
  fontFamily: {
    sans: ['Inter', '-apple-system', 'BlinkMacSystemFont', 'Segoe UI', 'sans-serif'],
    mono: ['JetBrains Mono', 'monospace'],
  },
  fontSize: {
    'metric': ['36px', { lineHeight: '40px', fontWeight: '700' }],
    'metric-sm': ['24px', { lineHeight: '28px', fontWeight: '600' }],
  },
}
```
