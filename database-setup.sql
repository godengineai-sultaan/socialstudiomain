-- =============================================
-- SocialFlow AI - Complete Production Database
-- Run this in Supabase SQL Editor
-- =============================================
-- FIXED: All tables created FIRST, then RLS policies
-- and cross-table triggers added AFTER so no
-- "relation does not exist" errors occur.
-- =============================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =============================================
-- STEP 1: HELPER FUNCTIONS
-- =============================================
CREATE OR REPLACE FUNCTION public.update_updated_at()
RETURNS TRIGGER AS $$ BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$ LANGUAGE plpgsql SET search_path = public;

-- =============================================
-- STEP 2: CREATE ALL TABLES (no RLS policies yet)
-- =============================================

-- 1. PROFILES
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT, avatar_url TEXT, timezone TEXT DEFAULT 'Asia/Kolkata',
  language TEXT DEFAULT 'en', default_tone TEXT DEFAULT 'professional',
  email_notifications BOOLEAN DEFAULT true, push_notifications BOOLEAN DEFAULT true,
  weekly_report BOOLEAN DEFAULT true, post_reminders BOOLEAN DEFAULT true,
  comment_alerts BOOLEAN DEFAULT true, dark_mode BOOLEAN DEFAULT false,
  compact_view BOOLEAN DEFAULT false, auto_hashtags BOOLEAN DEFAULT true,
  link_shortening BOOLEAN DEFAULT true, utm_tracking BOOLEAN DEFAULT false,
  utm_source TEXT DEFAULT 'socialflow', utm_medium TEXT DEFAULT 'social',
  utm_campaign TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. ORGANIZATIONS
CREATE TABLE IF NOT EXISTS public.organizations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL, slug TEXT UNIQUE, logo_url TEXT,
  owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  plan TEXT DEFAULT 'free' CHECK (plan IN ('free','essentials','team','enterprise')),
  stripe_customer_id TEXT, stripe_subscription_id TEXT,
  channel_limit INT DEFAULT 3, post_limit_per_channel INT DEFAULT 10,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 3. TEAM MEMBERS
CREATE TABLE IF NOT EXISTS public.team_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT, role TEXT NOT NULL DEFAULT 'viewer' CHECK (role IN ('owner','admin','editor','viewer')),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','active','deactivated')),
  invited_by UUID REFERENCES auth.users(id), invite_token TEXT,
  channel_permissions JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 4. SOCIAL ACCOUNTS
CREATE TABLE IF NOT EXISTS public.social_accounts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  platform TEXT NOT NULL CHECK (platform IN ('facebook','instagram','twitter','linkedin','tiktok','pinterest','youtube','threads','bluesky','mastodon','google_business')),
  platform_user_id TEXT, platform_username TEXT, display_name TEXT, avatar_url TEXT,
  access_token_encrypted TEXT, refresh_token_encrypted TEXT, token_expires_at TIMESTAMPTZ,
  scopes TEXT[], platform_metadata JSONB DEFAULT '{}', followers_count INT DEFAULT 0,
  is_active BOOLEAN DEFAULT true, last_synced_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(organization_id, platform, platform_user_id)
);

-- 5. POSTS
CREATE TABLE IF NOT EXISTS public.posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  created_by UUID NOT NULL REFERENCES auth.users(id),
  content TEXT NOT NULL DEFAULT '', media_urls TEXT[] DEFAULT '{}', media_types TEXT[] DEFAULT '{}',
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','pending_approval','approved','scheduled','publishing','published','failed','cancelled')),
  scheduled_at TIMESTAMPTZ, published_at TIMESTAMPTZ, first_comment TEXT,
  hashtags TEXT[] DEFAULT '{}', link_url TEXT, short_link TEXT,
  utm_source TEXT, utm_medium TEXT, utm_campaign TEXT,
  ai_generated BOOLEAN DEFAULT false, tone TEXT,
  approved_by UUID REFERENCES auth.users(id), approved_at TIMESTAMPTZ, rejection_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 6. POST PLATFORMS
CREATE TABLE IF NOT EXISTS public.post_platforms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  social_account_id UUID NOT NULL REFERENCES public.social_accounts(id) ON DELETE CASCADE,
  platform TEXT NOT NULL, platform_post_id TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','publishing','published','failed')),
  error_message TEXT, published_at TIMESTAMPTZ, platform_url TEXT,
  likes_count INT DEFAULT 0, comments_count INT DEFAULT 0, shares_count INT DEFAULT 0,
  reach INT DEFAULT 0, impressions INT DEFAULT 0,
  metrics JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 7. QUEUE SLOTS
CREATE TABLE IF NOT EXISTS public.queue_slots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  social_account_id UUID NOT NULL REFERENCES public.social_accounts(id) ON DELETE CASCADE,
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
  time_slot TIME NOT NULL, is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 8. ANALYTICS SNAPSHOTS
CREATE TABLE IF NOT EXISTS public.analytics_snapshots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  social_account_id UUID NOT NULL REFERENCES public.social_accounts(id) ON DELETE CASCADE,
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  snapshot_date DATE NOT NULL DEFAULT CURRENT_DATE,
  followers_count INT DEFAULT 0, following_count INT DEFAULT 0, posts_count INT DEFAULT 0,
  total_reach INT DEFAULT 0, total_impressions INT DEFAULT 0, total_engagement INT DEFAULT 0,
  engagement_rate DECIMAL(5,2) DEFAULT 0, platform_data JSONB DEFAULT '{}',
  demographics JSONB DEFAULT '{}',
  reach BIGINT DEFAULT 0, engagement BIGINT DEFAULT 0, impressions BIGINT DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(social_account_id, snapshot_date)
);

-- 9. COMMENTS
CREATE TABLE IF NOT EXISTS public.comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  social_account_id UUID NOT NULL REFERENCES public.social_accounts(id) ON DELETE CASCADE,
  post_platform_id UUID REFERENCES public.post_platforms(id),
  platform TEXT NOT NULL, platform_comment_id TEXT,
  author_name TEXT NOT NULL, author_username TEXT, author_avatar TEXT,
  content TEXT NOT NULL, parent_post_content TEXT,
  sentiment TEXT DEFAULT 'neutral' CHECK (sentiment IN ('positive','neutral','negative')),
  is_replied BOOLEAN DEFAULT false, is_starred BOOLEAN DEFAULT false, is_hidden BOOLEAN DEFAULT false,
  reply_content TEXT, replied_at TIMESTAMPTZ, replied_by UUID REFERENCES auth.users(id),
  platform_timestamp TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 10. CONTENT IDEAS
CREATE TABLE IF NOT EXISTS public.content_ideas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  created_by UUID NOT NULL REFERENCES auth.users(id),
  title TEXT NOT NULL, description TEXT DEFAULT '',
  status TEXT DEFAULT 'backlog' CHECK (status IN ('backlog','planned','in_progress','ready','published')),
  platforms TEXT[] DEFAULT '{}', tags TEXT[] DEFAULT '{}',
  priority TEXT DEFAULT 'medium' CHECK (priority IN ('low','medium','high')),
  ai_generated BOOLEAN DEFAULT false, converted_post_id UUID REFERENCES public.posts(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 11. HASHTAG GROUPS
CREATE TABLE IF NOT EXISTS public.hashtag_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  created_by UUID NOT NULL REFERENCES auth.users(id),
  name TEXT NOT NULL, hashtags TEXT[] DEFAULT '{}', platform TEXT DEFAULT 'all',
  usage_count INT DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 12. CONTENT TEMPLATES
CREATE TABLE IF NOT EXISTS public.content_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  created_by UUID NOT NULL REFERENCES auth.users(id),
  name TEXT NOT NULL, category TEXT DEFAULT 'general', content TEXT NOT NULL DEFAULT '',
  platforms TEXT[] DEFAULT '{}', hashtags TEXT[] DEFAULT '{}', tone TEXT DEFAULT 'professional',
  usage_count INT DEFAULT 0, is_public BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 13. MEDIA
CREATE TABLE IF NOT EXISTS public.media (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id),
  file_url TEXT NOT NULL, file_type TEXT NOT NULL CHECK (file_type IN ('image','video','gif')),
  file_name TEXT NOT NULL, file_size BIGINT DEFAULT 0,
  width INT, height INT, duration_seconds INT, thumbnail_url TEXT,
  alt_text TEXT, tags TEXT[] DEFAULT '{}', folder TEXT DEFAULT 'default',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 14. START PAGES
CREATE TABLE IF NOT EXISTS public.start_pages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  slug TEXT UNIQUE NOT NULL, title TEXT DEFAULT 'My Page', bio TEXT DEFAULT '',
  avatar_url TEXT, theme TEXT DEFAULT 'default',
  bg_color TEXT DEFAULT '#ffffff', text_color TEXT DEFAULT '#000000',
  button_color TEXT DEFAULT '#3b82f6', button_text_color TEXT DEFAULT '#ffffff',
  button_style TEXT DEFAULT 'rounded', font TEXT DEFAULT 'Inter',
  custom_css TEXT DEFAULT '', is_published BOOLEAN DEFAULT false,
  view_count INT DEFAULT 0, click_count INT DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 15. START PAGE LINKS
CREATE TABLE IF NOT EXISTS public.start_page_links (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  start_page_id UUID NOT NULL REFERENCES public.start_pages(id) ON DELETE CASCADE,
  title TEXT NOT NULL, url TEXT NOT NULL, icon TEXT, thumbnail_url TEXT,
  sort_order INT DEFAULT 0, is_active BOOLEAN DEFAULT true, click_count INT DEFAULT 0,
  link_type TEXT DEFAULT 'link' CHECK (link_type IN ('link','social','header','email')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 16. SHORT LINKS
CREATE TABLE IF NOT EXISTS public.short_links (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  original_url TEXT NOT NULL, short_code TEXT UNIQUE NOT NULL, click_count INT DEFAULT 0,
  post_id UUID REFERENCES public.posts(id), created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 17. NOTIFICATIONS
CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  organization_id UUID REFERENCES public.organizations(id) ON DELETE CASCADE,
  type TEXT NOT NULL, title TEXT NOT NULL, message TEXT, link TEXT,
  is_read BOOLEAN DEFAULT false, created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 18. ACTIVITY LOG
CREATE TABLE IF NOT EXISTS public.activity_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id), action TEXT NOT NULL,
  entity_type TEXT, entity_id UUID, details JSONB DEFAULT '{}', metadata JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 19. LINK CLICKS
CREATE TABLE IF NOT EXISTS public.link_clicks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  short_link_id UUID NOT NULL REFERENCES public.short_links(id) ON DELETE CASCADE,
  ip_address INET, user_agent TEXT, referer TEXT,
  country TEXT, device_type TEXT,
  clicked_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =============================================
-- STEP 3: ENABLE RLS ON ALL TABLES
-- =============================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.social_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_platforms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.queue_slots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.analytics_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.content_ideas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hashtag_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.content_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.media ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.start_pages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.start_page_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.short_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.link_clicks ENABLE ROW LEVEL SECURITY;

-- =============================================
-- STEP 4: RLS POLICIES (all tables now exist)
-- =============================================

-- profiles
CREATE POLICY "profiles_select" ON public.profiles FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "profiles_insert" ON public.profiles FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "profiles_update" ON public.profiles FOR UPDATE USING (auth.uid() = user_id);

-- organizations
CREATE POLICY "org_select" ON public.organizations FOR SELECT USING (
  id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()) OR owner_id = auth.uid());
CREATE POLICY "org_owner" ON public.organizations FOR UPDATE USING (owner_id = auth.uid());

-- team_members
CREATE POLICY "tm_select" ON public.team_members FOR SELECT USING (
  organization_id IN (SELECT organization_id FROM public.team_members t WHERE t.user_id = auth.uid()));
CREATE POLICY "tm_admin" ON public.team_members FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members t WHERE t.user_id = auth.uid() AND t.role IN ('owner','admin')));

-- social_accounts
CREATE POLICY "sa_select" ON public.social_accounts FOR SELECT USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "sa_manage" ON public.social_accounts FOR ALL USING (user_id = auth.uid());

-- posts
CREATE POLICY "posts_select" ON public.posts FOR SELECT USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "posts_manage" ON public.posts FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid() AND role IN ('owner','admin','editor')));

-- post_platforms
CREATE POLICY "pp_select" ON public.post_platforms FOR ALL USING (
  post_id IN (SELECT id FROM public.posts WHERE organization_id IN (
    SELECT organization_id FROM public.team_members WHERE user_id = auth.uid())));

-- queue_slots
CREATE POLICY "qs_org" ON public.queue_slots FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- analytics_snapshots
CREATE POLICY "as_select" ON public.analytics_snapshots FOR SELECT USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- comments
CREATE POLICY "comments_org" ON public.comments FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- content_ideas
CREATE POLICY "ideas_org" ON public.content_ideas FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- hashtag_groups
CREATE POLICY "hg_org" ON public.hashtag_groups FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- content_templates
CREATE POLICY "ct_org" ON public.content_templates FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()) OR is_public = true);

-- media
CREATE POLICY "media_org" ON public.media FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- start_pages
CREATE POLICY "sp_org" ON public.start_pages FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "sp_public" ON public.start_pages FOR SELECT USING (is_published = true);

-- start_page_links
CREATE POLICY "spl_manage" ON public.start_page_links FOR ALL USING (
  start_page_id IN (SELECT id FROM public.start_pages WHERE organization_id IN (
    SELECT organization_id FROM public.team_members WHERE user_id = auth.uid())));
CREATE POLICY "spl_public" ON public.start_page_links FOR SELECT USING (
  start_page_id IN (SELECT id FROM public.start_pages WHERE is_published = true));

-- short_links
CREATE POLICY "sl_org" ON public.short_links FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- notifications
CREATE POLICY "notif_own" ON public.notifications FOR ALL USING (user_id = auth.uid());

-- activity_log
CREATE POLICY "al_org" ON public.activity_log FOR SELECT USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- link_clicks
CREATE POLICY "lc_org" ON public.link_clicks FOR SELECT USING (
  short_link_id IN (SELECT id FROM public.short_links WHERE organization_id IN (
    SELECT organization_id FROM public.team_members WHERE user_id = auth.uid())));

-- =============================================
-- STEP 5: TRIGGERS (updated_at auto-update)
-- =============================================
CREATE TRIGGER trg_profiles BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_org BEFORE UPDATE ON public.organizations FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_tm BEFORE UPDATE ON public.team_members FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_sa BEFORE UPDATE ON public.social_accounts FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_posts BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_pp BEFORE UPDATE ON public.post_platforms FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_comments BEFORE UPDATE ON public.comments FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_ideas BEFORE UPDATE ON public.content_ideas FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_hg BEFORE UPDATE ON public.hashtag_groups FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_ct BEFORE UPDATE ON public.content_templates FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_sp BEFORE UPDATE ON public.start_pages FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- =============================================
-- STEP 6: INDEXES
-- =============================================
CREATE INDEX IF NOT EXISTS idx_sa_org ON public.social_accounts(organization_id);
CREATE INDEX IF NOT EXISTS idx_posts_org ON public.posts(organization_id);
CREATE INDEX IF NOT EXISTS idx_posts_scheduled ON public.posts(scheduled_at) WHERE status = 'scheduled';
CREATE INDEX IF NOT EXISTS idx_tm_user ON public.team_members(user_id);
CREATE INDEX IF NOT EXISTS idx_tm_org ON public.team_members(organization_id);
CREATE INDEX IF NOT EXISTS idx_comments_org ON public.comments(organization_id);
CREATE INDEX IF NOT EXISTS idx_short_links_code ON public.short_links(short_code);

-- =============================================
-- STEP 7: AUTO-CREATE USER WORKSPACE ON SIGNUP
-- (runs LAST because it references profiles,
--  organizations, AND team_members)
-- =============================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE org_id UUID;
BEGIN
  -- Create profile
  INSERT INTO public.profiles (user_id, full_name)
  VALUES (NEW.id, NEW.raw_user_meta_data ->> 'full_name');

  -- Create organization (workspace)
  INSERT INTO public.organizations (name, owner_id, slug)
  VALUES (
    COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email,'@',1)) || '''s Workspace',
    NEW.id,
    lower(replace(COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email,'@',1)),' ','-'))
      || '-' || substr(gen_random_uuid()::text,1,8)
  ) RETURNING id INTO org_id;

  -- Add user as owner of the org
  INSERT INTO public.team_members (organization_id, user_id, role, status)
  VALUES (org_id, NEW.id, 'owner', 'active');

  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- =============================================
-- STEP 8: STORAGE BUCKETS
-- =============================================
INSERT INTO storage.buckets (id, name, public) VALUES ('media', 'media', true) ON CONFLICT DO NOTHING;
INSERT INTO storage.buckets (id, name, public) VALUES ('avatars', 'avatars', true) ON CONFLICT DO NOTHING;

-- =============================================
-- STEP 9: ORG STATS VIEW
-- =============================================
CREATE OR REPLACE VIEW public.org_stats AS
SELECT
  o.id AS organization_id,
  o.name,
  o.plan,
  (SELECT COUNT(*) FROM public.social_accounts sa WHERE sa.organization_id = o.id AND sa.is_active = true) AS active_channels,
  (SELECT COUNT(*) FROM public.posts p WHERE p.organization_id = o.id AND p.status = 'published') AS published_posts,
  (SELECT COUNT(*) FROM public.posts p WHERE p.organization_id = o.id AND p.status = 'scheduled') AS scheduled_posts,
  (SELECT COUNT(*) FROM public.team_members tm WHERE tm.organization_id = o.id AND tm.status = 'active') AS team_size
FROM public.organizations o;

-- =============================================
-- DONE! All 19 tables + link_clicks created.
-- =============================================

-- =============================================
-- NEW FEATURES: SMM Marketplace + Recycling + RSS + Affiliates
-- =============================================

-- 20. SMM PROVIDERS (third-party panel API connections)
CREATE TABLE IF NOT EXISTS public.smm_providers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL, api_url TEXT NOT NULL, api_key_encrypted TEXT NOT NULL,
  is_active BOOLEAN DEFAULT true, balance DECIMAL(12,4) DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 21. SMM SERVICES (available services with markup pricing)
CREATE TABLE IF NOT EXISTS public.smm_services (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_id UUID REFERENCES public.smm_providers(id) ON DELETE CASCADE,
  external_service_id TEXT, -- ID from the provider's API
  platform TEXT NOT NULL, -- instagram, facebook, youtube, etc.
  category TEXT NOT NULL, -- followers, likes, views, comments, shares
  name TEXT NOT NULL, -- "Instagram Real Followers - HQ"
  description TEXT DEFAULT '',
  min_quantity INT DEFAULT 100, max_quantity INT DEFAULT 100000,
  cost_per_1k DECIMAL(10,4) NOT NULL, -- our cost from provider
  price_per_1k DECIMAL(10,4) NOT NULL, -- what we charge (with markup)
  markup_percent DECIMAL(5,2) DEFAULT 40, -- default 40% markup
  delivery_time TEXT DEFAULT '0-24 hours',
  quality TEXT DEFAULT 'high' CHECK (quality IN ('low','medium','high','premium')),
  is_active BOOLEAN DEFAULT true, sort_order INT DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 22. SMM ORDERS (user purchases)
CREATE TABLE IF NOT EXISTS public.smm_orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id),
  service_id UUID NOT NULL REFERENCES public.smm_services(id),
  provider_order_id TEXT, -- order ID from external provider
  platform TEXT NOT NULL, category TEXT NOT NULL,
  target_url TEXT NOT NULL, -- the post/profile URL to boost
  quantity INT NOT NULL, 
  cost_amount DECIMAL(10,4) NOT NULL, -- our cost
  charge_amount DECIMAL(10,4) NOT NULL, -- what user paid
  profit_amount DECIMAL(10,4) NOT NULL, -- our profit
  currency TEXT DEFAULT 'INR',
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','processing','in_progress','completed','partial','cancelled','refunded')),
  start_count INT, -- count before order
  current_count INT, -- current count
  remains INT, -- remaining to deliver
  payment_method TEXT DEFAULT 'wallet',
  payment_id TEXT, -- Stripe/Razorpay payment ID
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 23. USER WALLET (for SMM marketplace)
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS wallet_balance DECIMAL(10,2) DEFAULT 0;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS total_spent DECIMAL(10,2) DEFAULT 0;

-- 24. EVERGREEN POSTS (content recycling)
CREATE TABLE IF NOT EXISTS public.evergreen_posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  recycle_interval_days INT DEFAULT 30, -- reshare every N days
  max_recycles INT DEFAULT 0, -- 0 = unlimited
  times_recycled INT DEFAULT 0,
  last_recycled_at TIMESTAMPTZ,
  next_recycle_at TIMESTAMPTZ,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 25. RSS FEEDS
CREATE TABLE IF NOT EXISTS public.rss_feeds (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  feed_url TEXT NOT NULL, feed_name TEXT NOT NULL,
  platforms TEXT[] DEFAULT '{}', -- which platforms to post to
  prefix_text TEXT DEFAULT '', -- text to add before title
  suffix_text TEXT DEFAULT '', -- text to add after (e.g., hashtags)
  include_image BOOLEAN DEFAULT true,
  auto_publish BOOLEAN DEFAULT false, -- auto-publish or create as draft
  last_checked_at TIMESTAMPTZ,
  last_item_guid TEXT, -- track last processed item
  check_interval_minutes INT DEFAULT 60,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 26. REFERRALS / AFFILIATES
CREATE TABLE IF NOT EXISTS public.referrals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  referrer_user_id UUID NOT NULL REFERENCES auth.users(id),
  referred_user_id UUID REFERENCES auth.users(id),
  referral_code TEXT UNIQUE NOT NULL,
  commission_percent DECIMAL(5,2) DEFAULT 15, -- 15% commission
  total_earned DECIMAL(10,2) DEFAULT 0,
  total_paid DECIMAL(10,2) DEFAULT 0,
  status TEXT DEFAULT 'active' CHECK (status IN ('active','paused','banned')),
  referred_email TEXT, -- email of person who was referred
  converted_at TIMESTAMPTZ, -- when they signed up
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 27. AI STRATEGIES (Copilot generated strategies)
CREATE TABLE IF NOT EXISTS public.ai_strategies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  created_by UUID NOT NULL REFERENCES auth.users(id),
  niche TEXT NOT NULL, target_audience TEXT, goals TEXT,
  platforms TEXT[] DEFAULT '{}', posting_frequency TEXT DEFAULT 'daily',
  strategy_data JSONB NOT NULL DEFAULT '{}', -- the full generated strategy
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Enable RLS on new tables
ALTER TABLE public.smm_providers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.smm_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.smm_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evergreen_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rss_feeds ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.referrals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_strategies ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "smm_svc_public" ON public.smm_services FOR SELECT USING (is_active = true);
CREATE POLICY "smm_orders_org" ON public.smm_orders FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "evergreen_org" ON public.evergreen_posts FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "rss_org" ON public.rss_feeds FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "referrals_own" ON public.referrals FOR ALL USING (referrer_user_id = auth.uid());
CREATE POLICY "strategy_org" ON public.ai_strategies FOR ALL USING (
  organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

-- Triggers
CREATE TRIGGER trg_smm_orders BEFORE UPDATE ON public.smm_orders FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- =============================================
-- SEED: Default SMM Services (with markup pricing)
-- =============================================
-- These are example services. In production, connect to real SMM panel API.
INSERT INTO public.smm_providers (id, name, api_url, api_key_encrypted, is_active) VALUES 
  ('00000000-0000-0000-0000-000000000001', 'Default Provider', 'https://api.provider.com/v2', 'configure_in_admin', true)
ON CONFLICT DO NOTHING;

INSERT INTO public.smm_services (provider_id, platform, category, name, description, min_quantity, max_quantity, cost_per_1k, price_per_1k, markup_percent, delivery_time, quality, sort_order) VALUES
-- Instagram
('00000000-0000-0000-0000-000000000001', 'instagram', 'followers', 'Instagram Followers - Premium', 'High quality real followers with profile pictures', 100, 100000, 5.00, 12.00, 140, '0-6 hours', 'premium', 1),
('00000000-0000-0000-0000-000000000001', 'instagram', 'followers', 'Instagram Followers - Standard', 'Mixed quality followers, fast delivery', 100, 500000, 1.50, 4.50, 200, '0-1 hour', 'medium', 2),
('00000000-0000-0000-0000-000000000001', 'instagram', 'likes', 'Instagram Likes - Real', 'Real account likes on posts/reels', 50, 50000, 2.00, 5.00, 150, 'Instant', 'high', 3),
('00000000-0000-0000-0000-000000000001', 'instagram', 'views', 'Instagram Reels Views', 'Fast reel/video views', 100, 1000000, 0.20, 0.60, 200, 'Instant', 'high', 4),
('00000000-0000-0000-0000-000000000001', 'instagram', 'comments', 'Instagram Comments - Custom', 'Custom comments from real accounts', 10, 5000, 50.00, 120.00, 140, '1-12 hours', 'premium', 5),
-- YouTube
('00000000-0000-0000-0000-000000000001', 'youtube', 'views', 'YouTube Views - Retention', 'High retention views (70%+)', 500, 1000000, 3.00, 8.00, 167, '0-12 hours', 'premium', 10),
('00000000-0000-0000-0000-000000000001', 'youtube', 'subscribers', 'YouTube Subscribers', 'Real subscribers with channels', 100, 100000, 15.00, 35.00, 133, '0-24 hours', 'high', 11),
('00000000-0000-0000-0000-000000000001', 'youtube', 'likes', 'YouTube Likes', 'Real likes on videos', 50, 50000, 5.00, 12.00, 140, '0-6 hours', 'high', 12),
('00000000-0000-0000-0000-000000000001', 'youtube', 'watch_hours', 'YouTube Watch Hours', '4000 hours for monetization', 500, 10000, 100.00, 250.00, 150, '1-7 days', 'premium', 13),
-- Facebook
('00000000-0000-0000-0000-000000000001', 'facebook', 'followers', 'Facebook Page Followers', 'Page followers with profiles', 100, 100000, 3.00, 8.00, 167, '0-12 hours', 'high', 20),
('00000000-0000-0000-0000-000000000001', 'facebook', 'likes', 'Facebook Post Likes', 'Likes on posts/photos', 50, 50000, 1.50, 4.00, 167, 'Instant', 'high', 21),
-- Twitter/X
('00000000-0000-0000-0000-000000000001', 'twitter', 'followers', 'Twitter/X Followers', 'Real followers with tweets', 100, 100000, 4.00, 10.00, 150, '0-12 hours', 'high', 30),
('00000000-0000-0000-0000-000000000001', 'twitter', 'likes', 'Twitter/X Likes', 'Post likes', 50, 50000, 2.00, 5.00, 150, 'Instant', 'high', 31),
('00000000-0000-0000-0000-000000000001', 'twitter', 'retweets', 'Twitter/X Retweets', 'Retweets from real accounts', 50, 50000, 3.00, 8.00, 167, '0-6 hours', 'high', 32),
-- TikTok
('00000000-0000-0000-0000-000000000001', 'tiktok', 'followers', 'TikTok Followers', 'Real followers', 100, 500000, 2.00, 6.00, 200, '0-12 hours', 'high', 40),
('00000000-0000-0000-0000-000000000001', 'tiktok', 'views', 'TikTok Views', 'Video views', 500, 10000000, 0.10, 0.30, 200, 'Instant', 'high', 41),
('00000000-0000-0000-0000-000000000001', 'tiktok', 'likes', 'TikTok Likes', 'Video likes', 50, 100000, 1.00, 3.00, 200, 'Instant', 'high', 42),
-- Telegram
('00000000-0000-0000-0000-000000000001', 'telegram', 'members', 'Telegram Channel Members', 'Real members', 100, 100000, 3.00, 8.00, 167, '0-24 hours', 'high', 50),
('00000000-0000-0000-0000-000000000001', 'telegram', 'views', 'Telegram Post Views', 'Post views', 100, 1000000, 0.10, 0.30, 200, 'Instant', 'medium', 51),
-- LinkedIn
('00000000-0000-0000-0000-000000000001', 'linkedin', 'followers', 'LinkedIn Followers', 'Company page followers', 100, 50000, 10.00, 25.00, 150, '1-48 hours', 'premium', 60),
('00000000-0000-0000-0000-000000000001', 'linkedin', 'likes', 'LinkedIn Post Likes', 'Post reactions', 50, 10000, 8.00, 20.00, 150, '0-12 hours', 'high', 61)
ON CONFLICT DO NOTHING;

-- =============================================
-- PHASE 2: WhatsApp + CRM + Industry Templates
-- =============================================

-- 28. WHATSAPP AUTOMATION
CREATE TABLE IF NOT EXISTS public.whatsapp_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name TEXT NOT NULL, category TEXT DEFAULT 'marketing',
  language TEXT DEFAULT 'en', body_text TEXT NOT NULL,
  header_text TEXT, footer_text TEXT, buttons JSONB DEFAULT '[]',
  variables TEXT[] DEFAULT '{}', -- {{1}}, {{2}} placeholders
  status TEXT DEFAULT 'draft', -- draft, pending, approved, rejected
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 29. WHATSAPP SEQUENCES (nurture drips)
CREATE TABLE IF NOT EXISTS public.whatsapp_sequences (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name TEXT NOT NULL, description TEXT DEFAULT '',
  trigger_event TEXT DEFAULT 'lead_captured', -- lead_captured, form_submitted, manual
  steps JSONB NOT NULL DEFAULT '[]', -- [{delay_hours: 0, template_id: "x", message: "..."}, ...]
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 30. CRM LEADS
CREATE TABLE IF NOT EXISTS public.crm_leads (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name TEXT NOT NULL, phone TEXT, email TEXT, whatsapp TEXT,
  source TEXT DEFAULT 'manual', -- manual, facebook_ad, instagram, google, website, whatsapp, referral
  source_campaign TEXT, -- which ad campaign
  stage TEXT DEFAULT 'new' CHECK (stage IN ('new','contacted','qualified','proposal','negotiation','won','lost')),
  assigned_to UUID REFERENCES auth.users(id),
  value DECIMAL(12,2) DEFAULT 0, -- deal value
  tags TEXT[] DEFAULT '{}',
  notes TEXT DEFAULT '',
  last_contacted_at TIMESTAMPTZ,
  next_followup_at TIMESTAMPTZ,
  custom_fields JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 31. CRM ACTIVITIES (call logs, emails, meetings)
CREATE TABLE IF NOT EXISTS public.crm_activities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lead_id UUID NOT NULL REFERENCES public.crm_leads(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id),
  type TEXT NOT NULL CHECK (type IN ('call','email','whatsapp','meeting','note','followup')),
  description TEXT NOT NULL,
  outcome TEXT, -- interested, not_interested, callback, no_answer
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 32. INDUSTRY TEMPLATES (pre-built playbooks)
CREATE TABLE IF NOT EXISTS public.industry_playbooks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  industry TEXT NOT NULL, -- school, restaurant, hotel, clinic, salon, coaching, startup, real_estate
  name TEXT NOT NULL, description TEXT DEFAULT '',
  content_pillars JSONB DEFAULT '[]', -- [{name, description}]
  content_calendar JSONB DEFAULT '[]', -- [{day, platform, pillar, post_idea}]
  ad_templates JSONB DEFAULT '[]', -- [{name, headline, body, cta, audience}]
  whatsapp_scripts JSONB DEFAULT '[]', -- [{trigger, message}]
  hashtag_groups JSONB DEFAULT '[]',
  landing_page_template TEXT,
  kpis JSONB DEFAULT '[]', -- [{name, target, description}]
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 33. WORKFLOW AUTOMATIONS
CREATE TABLE IF NOT EXISTS public.workflows (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name TEXT NOT NULL, description TEXT DEFAULT '',
  trigger_type TEXT NOT NULL, -- lead_created, post_published, review_received, schedule, manual
  trigger_config JSONB DEFAULT '{}',
  actions JSONB NOT NULL DEFAULT '[]', -- [{type: "send_whatsapp", config: {...}}, {type: "create_task", config: {...}}]
  is_active BOOLEAN DEFAULT true,
  runs_count INT DEFAULT 0,
  last_run_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- RLS for new tables
ALTER TABLE public.whatsapp_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.whatsapp_sequences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crm_leads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crm_activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.industry_playbooks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workflows ENABLE ROW LEVEL SECURITY;

CREATE POLICY "wa_tpl_org" ON public.whatsapp_templates FOR ALL USING (organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "wa_seq_org" ON public.whatsapp_sequences FOR ALL USING (organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "crm_leads_org" ON public.crm_leads FOR ALL USING (organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));
CREATE POLICY "crm_act_lead" ON public.crm_activities FOR ALL USING (lead_id IN (SELECT id FROM public.crm_leads WHERE organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid())));
CREATE POLICY "playbooks_public" ON public.industry_playbooks FOR SELECT USING (is_active = true);
CREATE POLICY "workflows_org" ON public.workflows FOR ALL USING (organization_id IN (SELECT organization_id FROM public.team_members WHERE user_id = auth.uid()));

CREATE TRIGGER trg_crm_leads BEFORE UPDATE ON public.crm_leads FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- SEED: Industry Playbooks
INSERT INTO public.industry_playbooks (industry, name, description, content_pillars, ad_templates, whatsapp_scripts, kpis) VALUES
('school', 'School Admissions Playbook', 'Complete marketing playbook for K-12 schools to increase admissions', 
  '[{"name":"Campus Life","description":"Daily activities, events, sports, arts"},{"name":"Achievements","description":"Results, toppers, awards, competitions"},{"name":"Faculty & Teaching","description":"Teacher profiles, teaching methods, classrooms"},{"name":"Parent Testimonials","description":"Real parent experiences and reviews"},{"name":"Admissions Info","description":"Fees, process, deadlines, open house"}]',
  '[{"name":"Admissions Open","headline":"🎓 Admissions Open 2026-27","body":"Give your child the best education. CBSE affiliated, smart classrooms, sports facilities. Limited seats available.","cta":"Get Fee Details on WhatsApp","audience":"Parents 28-45, 10km radius"},{"name":"Campus Tour","headline":"📹 Take a Virtual Campus Tour","body":"See our world-class facilities, happy students, and dedicated teachers. Book a free campus visit today.","cta":"Book Free Visit","audience":"Parents 30-42, interested in education"}]',
  '[{"trigger":"New lead","message":"Hello {{name}}! Thank you for your interest in {{school_name}}. Which class are you looking for admission? We would love to help you."},{"trigger":"Day 2 follow-up","message":"Hi {{name}}, here are some highlights of our school: ✅ {{achievement_1}} ✅ {{achievement_2}} ✅ {{achievement_3}}. Would you like to schedule a campus visit?"},{"trigger":"Day 5 follow-up","message":"Hi {{name}}, admissions are closing soon for Class {{class}}. We have limited seats remaining. Shall I connect you with our admission counselor?"}]',
  '[{"name":"Cost per Lead","target":"₹100-300","description":"Cost to get one parent enquiry"},{"name":"Lead to Visit","target":"30-40%","description":"Percentage of leads who visit campus"},{"name":"Visit to Admission","target":"40-60%","description":"Percentage of visitors who enroll"}]'),
  
('restaurant', 'Restaurant Growth Playbook', 'Complete marketing playbook for restaurants and cafés',
  '[{"name":"Food Content","description":"Dish close-ups, chef specials, new menu items"},{"name":"Ambience & Vibe","description":"Restaurant interiors, seating, events"},{"name":"Behind the Scenes","description":"Kitchen, chef at work, prep process"},{"name":"Customer Love","description":"Reviews, reactions, UGC reposts"},{"name":"Offers & Events","description":"Happy hours, festival specials, live music"}]',
  '[{"name":"Weekend Special","headline":"🍽️ Weekend Special: 20% Off Dinner","body":"This weekend only! Enjoy 20% off on our signature dishes. Reserve your table now.","cta":"Reserve on WhatsApp","audience":"Foodies 22-45, 5km radius"},{"name":"New Menu Launch","headline":"🆕 New Menu Alert!","body":"We just launched 10 new dishes you HAVE to try. First 50 diners get a free dessert.","cta":"Order Now","audience":"Restaurant lovers, 8km radius"}]',
  '[{"trigger":"Reservation","message":"Hello {{name}}! Your table for {{guests}} is confirmed for {{date}} at {{time}}. See you soon! 🍽️"},{"trigger":"Post-visit","message":"Hi {{name}}, thank you for dining with us! We hope you loved the food. Would you mind leaving us a quick Google review? It really helps! ⭐ {{review_link}}"}]',
  '[{"name":"Monthly Footfall","target":"+15% MoM","description":"Month-over-month increase in walk-ins"},{"name":"Google Rating","target":"4.3+","description":"Maintain above 4.3 star rating"},{"name":"Cost per Reservation","target":"₹30-80","description":"Cost to get one table booking"}]'),

('hotel', 'Hotel Bookings Playbook', 'Complete marketing playbook for hotels and resorts',
  '[{"name":"Property Showcase","description":"Room tours, views, pool, spa, facilities"},{"name":"Guest Experiences","description":"Guest reviews, celebrations, events"},{"name":"Local Attractions","description":"Things to do nearby, travel guides"},{"name":"Food & Dining","description":"Restaurant, room service, chef specials"},{"name":"Packages & Offers","description":"Weekend getaways, honeymoon, corporate packages"}]',
  '[{"name":"Weekend Getaway","headline":"🏖️ Weekend Escape from ₹2,999/night","body":"Unwind this weekend! Pool, spa, breakfast included. Just 2 hours from the city.","cta":"Check Availability","audience":"Couples 25-45, 200km radius, travel interests"},{"name":"Wedding Venue","headline":"💒 Dream Wedding Destination","body":"Make your special day unforgettable. Banquet for 500+, luxury rooms, custom catering.","cta":"Get Wedding Package","audience":"Engaged couples, wedding planning interests"}]',
  '[{"trigger":"Enquiry","message":"Hello {{name}}! Thank you for your interest in {{hotel_name}}. For {{checkin}} to {{checkout}}, we have: 🏨 Deluxe Room: ₹{{price_deluxe}}/night 🏨 Suite: ₹{{price_suite}}/night. Shall I check availability?"},{"trigger":"Post-checkout","message":"Dear {{name}}, thank you for staying with us! We hope you had a wonderful experience. Would you share a review? ⭐ {{review_link}} See you again soon!"}]',
  '[{"name":"Direct Bookings","target":"40%+ of total","description":"Bookings from website/WhatsApp vs OTAs"},{"name":"Cost per Booking","target":"₹200-500","description":"Ad spend per confirmed booking"},{"name":"Review Score","target":"4.5+","description":"Google/TripAdvisor rating"}]'),

('clinic', 'Clinic/Healthcare Playbook', 'Marketing playbook for doctors, dentists, and clinics',
  '[{"name":"Health Tips","description":"Preventive care, seasonal health, myth-busting"},{"name":"Doctor Profiles","description":"Credentials, experience, specializations"},{"name":"Patient Stories","description":"Testimonials, before/after (where permitted)"},{"name":"Facility Tour","description":"Clean, modern equipment, technology"},{"name":"Services & Offers","description":"Health checkup packages, new services"}]',
  '[{"name":"Health Checkup","headline":"🩺 Complete Health Checkup at ₹999","body":"40+ tests including blood work, ECG, and doctor consultation. Valid this month only.","cta":"Book on WhatsApp","audience":"Adults 30-60, 10km radius, health interests"}]',
  '[{"trigger":"Appointment booked","message":"Hello {{name}}, your appointment with Dr. {{doctor}} is confirmed for {{date}} at {{time}}. Please arrive 10 mins early. Address: {{address}}"},{"trigger":"Post-visit","message":"Hi {{name}}, we hope your visit went well! Please don''t forget to take your prescribed medication. For any concerns, reply to this message."}]',
  '[{"name":"Appointments/Month","target":"+20% MoM","description":"Monthly appointment growth"},{"name":"Google Rating","target":"4.5+","description":"Maintain strong rating"},{"name":"Cost per Appointment","target":"₹50-150","description":"Ad cost per booked appointment"}]')
ON CONFLICT DO NOTHING;
