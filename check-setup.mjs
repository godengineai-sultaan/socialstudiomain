#!/usr/bin/env node

/**
 * SocialFlow AI — Setup Validator
 * Run: node check-setup.mjs
 * Checks that your .env is configured and Supabase is reachable.
 */

import { readFileSync } from 'fs';

const GREEN = '\x1b[32m';
const RED = '\x1b[31m';
const YELLOW = '\x1b[33m';
const CYAN = '\x1b[36m';
const BOLD = '\x1b[1m';
const NC = '\x1b[0m';

const ok = (msg) => console.log(`  ${GREEN}✓${NC} ${msg}`);
const fail = (msg) => console.log(`  ${RED}✗${NC} ${msg}`);
const warn = (msg) => console.log(`  ${YELLOW}⚠${NC} ${msg}`);

console.log(`\n${CYAN}${BOLD}SocialFlow AI — Setup Check${NC}\n`);

let passed = 0;
let failed = 0;

// 1. Check .env exists
try {
  const env = readFileSync('.env', 'utf-8');
  ok('.env file exists');
  passed++;

  // 2. Check SUPABASE_URL
  const urlMatch = env.match(/VITE_SUPABASE_URL="?([^"\n]+)"?/);
  const url = urlMatch?.[1];
  if (url && url.includes('supabase.co') && !url.includes('YOUR_PROJECT_ID')) {
    ok(`Supabase URL: ${url.slice(0, 30)}...`);
    passed++;
  } else {
    fail('VITE_SUPABASE_URL not set or still has placeholder');
    failed++;
  }

  // 3. Check SUPABASE_KEY
  const keyMatch = env.match(/VITE_SUPABASE_PUBLISHABLE_KEY="?([^"\n]+)"?/);
  const key = keyMatch?.[1];
  if (key && key.startsWith('eyJ') && key.length > 50) {
    ok(`Supabase key: ${key.slice(0, 20)}...`);
    passed++;
  } else {
    fail('VITE_SUPABASE_PUBLISHABLE_KEY not set or invalid');
    failed++;
  }

  // 4. Check OpenAI key (optional)
  const aiMatch = env.match(/VITE_OPENAI_API_KEY="?([^"\n]*)"?/);
  const aiKey = aiMatch?.[1];
  if (aiKey && aiKey.length > 10) {
    ok(`OpenAI key configured (AI features enabled)`);
    passed++;
  } else {
    warn('VITE_OPENAI_API_KEY not set (AI features will be disabled — this is optional)');
  }

  // 5. Try to reach Supabase
  if (url && url.includes('supabase.co')) {
    try {
      const resp = await fetch(`${url}/rest/v1/`, {
        headers: { apikey: key, Authorization: `Bearer ${key}` },
      });
      if (resp.ok || resp.status === 200) {
        ok('Supabase API is reachable');
        passed++;
      } else {
        fail(`Supabase API returned status ${resp.status} — check your URL and key`);
        failed++;
      }
    } catch (e) {
      fail(`Cannot reach Supabase: ${e.message}`);
      failed++;
    }

    // 6. Check if profiles table exists
    try {
      const resp = await fetch(`${url}/rest/v1/profiles?select=id&limit=0`, {
        headers: { apikey: key, Authorization: `Bearer ${key}` },
      });
      if (resp.ok) {
        ok('Database migration ran (profiles table exists)');
        passed++;
      } else if (resp.status === 404 || resp.status === 400) {
        fail('Profiles table not found — you need to run database-setup.sql in Supabase SQL Editor');
        failed++;
      }
    } catch (e) {
      warn(`Could not check database tables: ${e.message}`);
    }
  }

} catch (e) {
  fail('.env file not found — run: bash setup.sh');
  failed++;
}

// Summary
console.log(`\n${CYAN}─────────────────────────────${NC}`);
if (failed === 0) {
  console.log(`${GREEN}${BOLD}All checks passed! Run: npm run dev${NC}\n`);
} else {
  console.log(`${YELLOW}${BOLD}${passed} passed, ${failed} failed — fix the issues above${NC}\n`);
}
