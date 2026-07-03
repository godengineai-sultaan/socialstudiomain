#!/bin/bash

# ╔══════════════════════════════════════════════════════════╗
# ║           SocialFlow AI — One-Click Setup               ║
# ╚══════════════════════════════════════════════════════════╝

BOLD='\033[1m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║        ${BOLD}SocialFlow AI — Backend Setup Wizard${NC}${CYAN}            ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${YELLOW}Before running this script, you need to do 3 things in your browser:${NC}"
echo ""
echo -e "  ${BOLD}1.${NC} Go to ${CYAN}https://supabase.com${NC} → Sign up (free) → New Project"
echo -e "     Name it: ${GREEN}socialflow-ai${NC} | Pick a password | Region: closest to you"
echo ""
echo -e "  ${BOLD}2.${NC} Wait ~2 min for project to create, then go to:"
echo -e "     ${CYAN}Settings → API${NC} (in left sidebar)"
echo -e "     Copy the ${GREEN}Project URL${NC} and ${GREEN}anon public${NC} key"
echo ""
echo -e "  ${BOLD}3.${NC} Go to ${CYAN}Authentication → Settings${NC}"
echo -e "     Turn ${RED}OFF${NC} \"Confirm email\" toggle (for easy testing)"
echo ""
echo -e "${YELLOW}────────────────────────────────────────────────────────${NC}"
echo ""

# Get Supabase URL
read -p "$(echo -e ${BOLD})Paste your Supabase Project URL: $(echo -e ${NC})" SUPABASE_URL

if [[ -z "$SUPABASE_URL" ]]; then
  echo -e "${RED}Error: URL cannot be empty${NC}"
  exit 1
fi

# Validate URL format
if [[ ! "$SUPABASE_URL" =~ ^https://.*\.supabase\.co$ ]]; then
  echo -e "${YELLOW}Warning: URL doesn't look like a Supabase URL (expected https://xxx.supabase.co)${NC}"
  read -p "Continue anyway? (y/n): " CONT
  [[ "$CONT" != "y" ]] && exit 1
fi

echo ""

# Get Supabase Key
read -p "$(echo -e ${BOLD})Paste your Supabase anon (public) key: $(echo -e ${NC})" SUPABASE_KEY

if [[ -z "$SUPABASE_KEY" ]]; then
  echo -e "${RED}Error: Key cannot be empty${NC}"
  exit 1
fi

echo ""

# Optional: OpenAI Key
echo -e "${YELLOW}(Optional) For AI captions & image generation:${NC}"
read -p "$(echo -e ${BOLD})Paste OpenAI API key (or press Enter to skip): $(echo -e ${NC})" OPENAI_KEY

echo ""
echo -e "${CYAN}Writing .env file...${NC}"

cat > .env << ENVEOF
VITE_SUPABASE_URL="${SUPABASE_URL}"
VITE_SUPABASE_PUBLISHABLE_KEY="${SUPABASE_KEY}"
VITE_OPENAI_API_KEY="${OPENAI_KEY}"
ENVEOF

echo -e "${GREEN}✓ .env file created${NC}"

# Install dependencies
echo ""
echo -e "${CYAN}Installing dependencies...${NC}"
npm install --silent 2>/dev/null
echo -e "${GREEN}✓ Dependencies installed${NC}"

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║                    ${BOLD}IMPORTANT — READ THIS${NC}${CYAN}                 ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${YELLOW}You still need to run the database migration!${NC}"
echo ""
echo -e "  1. Open your Supabase dashboard"
echo -e "  2. Click ${CYAN}SQL Editor${NC} in the left sidebar"
echo -e "  3. Click ${CYAN}New query${NC}"
echo -e "  4. Copy-paste the ENTIRE contents of: ${GREEN}database-setup.sql${NC}"
echo -e "  5. Click ${GREEN}Run${NC}"
echo ""
echo -e "${YELLOW}────────────────────────────────────────────────────────${NC}"
echo ""
echo -e "${GREEN}${BOLD}After running the SQL, start the app:${NC}"
echo ""
echo -e "  ${CYAN}npm run dev${NC}"
echo ""
echo -e "  Then open ${CYAN}http://localhost:5173${NC}"
echo -e "  Signup and login will work! 🎉"
echo ""
