# SocialFlow AI - Complete Social Media Management Platform

A production-ready Buffer.com clone built with React + Node.js + Supabase. Manage, schedule, and analyze social media content across 11 platforms with AI-powered features.

## Features

### Publishing & Scheduling
- **Multi-platform posting** — Publish to Facebook, Instagram, X (Twitter), LinkedIn, TikTok, Pinterest, YouTube, Threads, Bluesky, Mastodon, Google Business
- **Queue-based scheduling** — Schedule posts with a visual calendar, set recurring time slots
- **Publish now or schedule** — One-click publish or pick a future date/time
- **First comment support** — Add a first comment for Instagram engagement
- **Media attachments** — Images, videos, GIFs with drag-and-drop reordering

### AI-Powered
- **AI Caption Generator** — Generate 3 captions per request with tone control (Professional, Casual, Viral, Sales)
- **AI Hashtag Generator** — 10-15 relevant hashtags per topic
- **AI Content Ideas** — Generate content ideas by niche
- **AI Reply Suggestions** — Smart reply suggestions for community management
- **Content Repurposing** — Rewrite content for different platforms

### Analytics
- **Cross-platform dashboard** — Followers, reach, engagement, post performance
- **Growth trends** — Daily snapshot tracking with visual charts
- **Per-platform breakdown** — See metrics for each connected account
- **Post-level analytics** — Track individual post performance

### Community Inbox
- **Unified inbox** — All comments from all platforms in one place
- **Sentiment analysis** — AI-powered positive/neutral/negative classification
- **Quick actions** — Reply, star, hide, AI-generate replies
- **Filter & search** — By platform, sentiment, reply status

### Team Collaboration
- **Role-based access** — Owner, Admin, Editor, Viewer roles
- **Invite by email** — Send team invitations
- **Approval workflows** — Editors submit, Admins approve
- **Activity log** — Track all team actions

### Start Page (Link-in-Bio)
- **Visual builder** — Customize colors, fonts, button styles
- **Link management** — Add, reorder, track clicks
- **Live preview** — See changes in real-time
- **Public URL** — Shareable link page

### Billing (Stripe)
- **Free tier** — 3 channels, 10 posts each
- **Essentials** — $15/mo per channel, 2000 posts
- **Team** — $30/mo per channel, unlimited + team features
- **Customer portal** — Self-service subscription management

### Additional
- **Link shortener** — Auto-shorten URLs with click tracking
- **UTM tracking** — Configurable UTM parameters
- **Content templates** — Save and reuse post templates
- **Hashtag groups** — Organize hashtag collections
- **Media library** — Centralized media management
- **Notifications** — Real-time publish/fail/approval alerts
- **Dark mode** — Fully themed dark/light mode
- **Settings persistence** — All preferences saved to database

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Frontend | React 18 + TypeScript + Vite |
| Styling | Tailwind CSS + shadcn/ui + Framer Motion |
| Backend | Node.js + Express + TypeScript |
| Database | Supabase (PostgreSQL + Auth + Storage) |
| AI | OpenAI API (GPT-4o-mini) |
| Billing | Stripe Subscriptions |
| Scheduling | node-cron (BullMQ-ready for Redis) |
| Security | AES-256 token encryption + Helmet + Rate limiting |

---

## Quick Start

### Prerequisites
- Node.js 18+
- Supabase account (free tier works)
- (Optional) OpenAI API key for AI features
- (Optional) Stripe account for billing

### 1. Clone & Install

```bash
# Frontend
npm install

# Backend
cd server
npm install
cd ..
```

### 2. Setup Supabase

1. Create a new project at [supabase.com](https://supabase.com)
2. Go to **SQL Editor** and run the entire `database-setup.sql` file
3. Copy your project URL and keys from **Settings → API**

### 3. Configure Environment

**Frontend** — Create `.env` in the root:
```env
VITE_SUPABASE_URL=https://YOUR_PROJECT.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key
VITE_API_URL=http://localhost:3001
```

**Backend** — Copy and edit `server/.env.example` → `server/.env`:
```bash
cp server/.env.example server/.env
# Edit server/.env with your values
```

At minimum, set:
- `SUPABASE_URL` and `SUPABASE_SERVICE_KEY`
- `OPENAI_API_KEY` (for AI features)
- `ENCRYPTION_KEY` and `JWT_SECRET` (change from defaults!)

### 4. Start Development

```bash
# Terminal 1: Backend
cd server
npm run dev

# Terminal 2: Frontend
npm run dev
```

Frontend: http://localhost:8080
Backend: http://localhost:3001

### 5. Connect Social Platforms

For each platform you want to support, create a developer app and add the OAuth credentials to `server/.env`. See the **Platform Setup Guide** below.

---

## Platform Setup Guide

### Facebook + Instagram
1. Go to [developers.facebook.com](https://developers.facebook.com)
2. Create an app → Business type
3. Add Facebook Login product
4. Set OAuth redirect to: `http://localhost:3001/api/oauth/meta/callback`
5. Required permissions: `pages_manage_posts`, `pages_read_engagement`, `instagram_basic`, `instagram_content_publish`
6. Set `META_APP_ID` and `META_APP_SECRET` in server/.env

### X (Twitter)
1. Go to [developer.twitter.com](https://developer.twitter.com)
2. Create a project → OAuth 2.0 setup
3. Set callback URL: `http://localhost:3001/api/oauth/twitter/callback`
4. Required scopes: `tweet.read`, `tweet.write`, `users.read`, `offline.access`
5. Set `TWITTER_CLIENT_ID` and `TWITTER_CLIENT_SECRET`

### LinkedIn
1. Go to [linkedin.com/developers](https://www.linkedin.com/developers/apps)
2. Create an app → Request `w_member_social` permission
3. Set redirect URL: `http://localhost:3001/api/oauth/linkedin/callback`
4. Set `LINKEDIN_CLIENT_ID` and `LINKEDIN_CLIENT_SECRET`

### TikTok
1. Go to [developers.tiktok.com](https://developers.tiktok.com)
2. Create an app → Content Publishing API
3. Set `TIKTOK_CLIENT_KEY` and `TIKTOK_CLIENT_SECRET`

### Pinterest
1. Go to [developers.pinterest.com](https://developers.pinterest.com)
2. Create an app → Set `PINTEREST_APP_ID` and `PINTEREST_APP_SECRET`

### YouTube
1. Go to [console.cloud.google.com](https://console.cloud.google.com)
2. Enable YouTube Data API v3
3. Create OAuth 2.0 credentials
4. Set `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`

### Bluesky
- No OAuth needed — uses app passwords
- Users enter their handle + app password in the UI

### Mastodon
- Instance-specific — users enter their instance URL + credentials

### Unified API Alternative
Instead of individual OAuth setups, you can use [Ayrshare](https://ayrshare.com) or [Zernio](https://zernio.com):
1. Sign up for an account
2. Set `UNIFIED_API_KEY` in server/.env
3. This handles publishing to all platforms with a single API key

---

## Production Deployment

### Frontend (Vercel/Netlify)
```bash
npm run build
# Deploy the `dist` folder
```

Set environment variables:
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`
- `VITE_API_URL` = your backend URL

### Backend (Railway/Render/Fly.io)
```bash
cd server
npm run build
npm start
```

Set all environment variables from `server/.env.example`.

### Stripe Webhooks
1. In Stripe Dashboard → Webhooks → Add endpoint
2. URL: `https://your-backend.com/api/billing/webhook`
3. Events: `checkout.session.completed`, `customer.subscription.deleted`
4. Set `STRIPE_WEBHOOK_SECRET` from the webhook signing secret

---

## Project Structure

```
socialflow-ai/
├── database-setup.sql          # Complete DB schema (19 tables + RLS)
├── src/                        # React frontend
│   ├── components/dashboard/   # All dashboard components
│   │   ├── PostComposer.tsx    # Create & publish posts
│   │   ├── ContentCalendar.tsx # Visual calendar view
│   │   ├── AnalyticsView.tsx   # Analytics dashboard
│   │   ├── CommunityInbox.tsx  # Comment management
│   │   ├── TeamCollaboration.tsx# Team & approvals
│   │   ├── StartPageBuilder.tsx # Link-in-bio builder
│   │   ├── SettingsView.tsx    # Settings with persistence
│   │   └── ...                 # Other components
│   ├── lib/
│   │   ├── api.ts              # Complete API client
│   │   ├── ai-service.ts       # AI (calls backend)
│   │   └── platforms.ts        # Platform definitions
│   └── pages/
│       └── Dashboard.tsx       # Main dashboard
├── server/                     # Node.js backend
│   ├── src/
│   │   ├── index.ts            # Express server + all routes
│   │   ├── config/             # Environment + Supabase
│   │   ├── middleware/         # Auth + encryption
│   │   └── services/
│   │       ├── publisher.ts    # Platform publishing engine
│   │       └── ai.ts          # Server-side AI
│   └── .env.example            # Environment template
└── package.json
```

---

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | /api/health | Health check |
| GET | /api/oauth/:platform/url | Get OAuth URL |
| GET | /api/oauth/:platform/callback | OAuth callback |
| POST | /api/oauth/credentials | Bluesky/Mastodon auth |
| GET | /api/accounts | List connected accounts |
| DELETE | /api/accounts/:id | Disconnect account |
| GET/POST | /api/posts | List/Create posts |
| PUT/DELETE | /api/posts/:id | Update/Delete post |
| POST | /api/posts/:id/approve | Approve/reject post |
| POST | /api/posts/:id/publish | Publish post now |
| GET | /api/analytics/overview | Analytics dashboard |
| GET | /api/comments | Community inbox |
| POST | /api/comments/:id/reply | Reply to comment |
| GET/POST | /api/team | Team management |
| POST | /api/team/invite | Invite member |
| GET/PUT | /api/settings | User settings |
| GET/POST/PUT/DELETE | /api/ideas | Content ideas |
| GET/POST/PUT/DELETE | /api/hashtags | Hashtag groups |
| GET/POST/PUT/DELETE | /api/templates | Content templates |
| GET/POST/DELETE | /api/media | Media library |
| GET/POST/PUT | /api/startpage | Start page |
| POST/PUT/DELETE | /api/startpage/links | Start page links |
| GET | /api/notifications | Notifications |
| POST | /api/ai/captions | Generate captions |
| POST | /api/ai/hashtags | Generate hashtags |
| POST | /api/ai/ideas | Generate ideas |
| POST | /api/ai/reply | Generate reply |
| POST | /api/billing/create-checkout | Stripe checkout |
| POST | /api/billing/portal | Stripe portal |
| GET | /l/:code | Short link redirect |

---

## License

MIT — Built with SocialFlow AI
