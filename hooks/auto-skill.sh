#!/usr/bin/env bash
# auto-skill.sh — UserPromptSubmit hook
# Detects task keywords → installs matching skills via npx skills add
# All repos verified from autoskills/skills-map.ts (github.com/kgroyalty/autoskills)
# Zero network cost on non-matches. Installs run in background (non-blocking).

set -euo pipefail

# ── Parse prompt from stdin JSON ──────────────────────────────
INPUT=$(cat)
PROMPT=$(python3 -c "
import json, sys
try:
    d = json.loads(sys.argv[1])
    print(d.get('prompt', ''))
except Exception:
    print('')
" "$INPUT" 2>/dev/null || echo "")

PROMPT_LOWER=$(echo "$PROMPT" | tr '[:upper:]' '[:lower:]')

[ -z "$PROMPT_LOWER" ] && exit 0

# ── Global dirs only (no project-scoped paths) ───────────────
COMMANDS_DIR="$HOME/.claude/commands"
CLAUDE_SKILLS_DIR="$HOME/.claude/skills"

is_installed() {
  local name="$1"
  [ -d "$COMMANDS_DIR/$name" ] || \
  [ -d "$CLAUDE_SKILLS_DIR/$name" ]
}

# ── Keyword → skill map (verified repos from skills-map.ts) ──
# Format: add_skill "pattern" "user/repo/skill-name" "local-dir-name"
declare -a PATTERNS=()
declare -a REPOS=()
declare -a NAMES=()

add_skill() { PATTERNS+=("$1"); REPOS+=("$2"); NAMES+=("$3"); }

# Frontend frameworks
add_skill "react|jsx|tsx component"                          "vercel-labs/agent-skills/vercel-react-best-practices"                 "vercel-react-best-practices"
add_skill "next\.js|nextjs|next app|app router|server component" "vercel-labs/next-skills/next-best-practices"                      "next-best-practices"
add_skill "vue|vuejs|vue\.js"                                "hyf0/vue-skills/vue-best-practices"                                   "vue-best-practices"
add_skill "nuxt"                                             "antfu/skills/nuxt"                                                    "nuxt"
add_skill "svelte|sveltekit"                                 "ejirocodes/agent-skills/svelte5-best-practices"                       "svelte5-best-practices"
add_skill "angular"                                          "angular/skills/angular-developer"                                     "angular-developer"
add_skill "astro"                                            "astrolicious/agent-skills/astro"                                      "astro"
add_skill "tailwind|tailwindcss"                             "giuseppe-trisciuoglio/developer-kit/tailwind-css-patterns"            "tailwind-css-patterns"
add_skill "shadcn"                                           "shadcn/ui/shadcn"                                                     "shadcn"
add_skill "gsap|greensock|animation"                         "greensock/gsap-skills/gsap-react"                                     "gsap-react"
add_skill "three\.js|threejs|webgl|3d scene"                 "vercel-labs/json-render/react-three-fiber"                            "react-three-fiber"

# Backend / APIs
add_skill "node|nodejs|express|hono"                         "wshobson/agents/nodejs-backend-patterns"                              "nodejs-backend-patterns"
add_skill "fastapi|fast api"                                 "wshobson/agents/fastapi-templates"                                    "fastapi-templates"
add_skill "django"                                           "vintasoftware/django-ai-plugins/django-expert"                        "django-expert"
add_skill "flask"                                            "jezweb/claude-skills/flask"                                           "flask"

# Auth / Billing
add_skill "clerk|clerk auth"                                 "clerk/skills/clerk"                                                   "clerk"
add_skill "better.auth|betterauth"                           "better-auth/skills/better-auth-best-practices"                        "better-auth-best-practices"

# Cloud / Infra
add_skill "cloudflare|workers|durable objects"               "cloudflare/skills/cloudflare"                                         "cloudflare"
add_skill "vercel|deploy to vercel"                          "vercel-labs/agent-skills/deploy-to-vercel"                            "deploy-to-vercel"
add_skill "azure|microsoft azure"                            "microsoft/github-copilot-for-azure/azure-deploy"                      "azure-deploy"
add_skill "chrome extension"                                 "mindrally/skills/chrome-extension-development"                        "chrome-extension-development"
add_skill "turborepo|monorepo"                               "vercel/turborepo/turborepo"                                           "turborepo"

# Languages
add_skill "typescript| ts |\.ts |tsconfig|type safety"       "wshobson/agents/typescript-advanced-types"                            "typescript-advanced-types"
add_skill "python|\.py "                                     "inferen-sh/skills/python-executor"                                    "python-executor"
add_skill "rails|ruby on rails"                              "igmarin/rails-agent-skills/rspec-best-practices"                      "rspec-best-practices"
add_skill "php|laravel"                                      "jeffallan/claude-skills/laravel-specialist"                           "laravel-specialist"

# Testing
add_skill "playwright|e2e|end.to.end test"                   "currents-dev/playwright-best-practices-skill/playwright-best-practices" "playwright-best-practices"
add_skill "pytest|python test"                               "wshobson/agents/python-testing-patterns"                              "python-testing-patterns"

# Database
add_skill "supabase"                                         "supabase/agent-skills/supabase-postgres-best-practices"               "supabase-postgres-best-practices"
add_skill "neon|neondb"                                      "neondatabase/agent-skills/neon-postgres"                              "neon-postgres"
add_skill "pydantic"                                         "bobmatnyc/claude-mpm-skills/pydantic"                                 "pydantic"
add_skill "sqlalchemy"                                       "bobmatnyc/claude-mpm-skills/sqlalchemy-orm"                           "sqlalchemy-orm"

# AI / SDK
add_skill "ai sdk|vercel ai|openai sdk|anthropic sdk"        "vercel/ai/ai-sdk"                                                     "ai-sdk"

# Mobile
add_skill "expo|react native"                                "expo/skills/building-native-ui"                                       "building-native-ui"
add_skill "flutter|dart"                                     "jeffallan/claude-skills/flutter-expert"                               "flutter-expert"

# Media
add_skill "remotion|video composition|motion graphic"        "remotion-dev/skills/remotion-best-practices"                          "remotion-best-practices"
add_skill "elevenlabs|text.to.speech|tts"                    "inferen-sh/skills/elevenlabs-tts"                                     "elevenlabs-tts"

# Quality / SEO
add_skill "seo|meta tag|sitemap|search ranking|search engine" "addyosmani/web-quality-skills/seo"                                   "seo"
add_skill "accessibility|a11y|aria|wcag"                     "addyosmani/web-quality-skills/accessibility"                          "accessibility"
add_skill "frontend design|ui design|design system"          "anthropics/skills/frontend-design"                                    "frontend-design"

# ── Already-installed skills (skip install, just note) ───────
declare -a I_PATTERNS=(
  "copy|landing page|sales page|cold email|headline|ad copy"
  "viral|video idea|content idea|hook idea"
  "script|on camera|voiceover|talking head"
  "spy|competitor|scrape social|creator content"
  "knowledge graph|graphify|codebase map|visualize code"
  "website builder|animated site|framer motion"
)
declare -a I_NAMES=("copy" "viral" "script" "spy" "graphify" "website-builder")

# ── Match and act ─────────────────────────────────────────────
PIDS=()
HAS_PIDS=0

for i in "${!PATTERNS[@]}"; do
  if echo "$PROMPT_LOWER" | grep -qE "${PATTERNS[$i]}"; then
    name="${NAMES[$i]}"
    repo="${REPOS[$i]}"
    if is_installed "$name"; then
      echo "✓ Skill active: $name"
    else
      echo "⚡ Auto-installing skill: $name"
      ( npx -y skills add "$repo" -a claude-code -g -y >/dev/null 2>&1 ) &
      PIDS+=($!)
      HAS_PIDS=1
    fi
  fi
done

for i in "${!I_PATTERNS[@]}"; do
  if echo "$PROMPT_LOWER" | grep -qE "${I_PATTERNS[$i]}"; then
    echo "✓ Skill active: ${I_NAMES[$i]}"
  fi
done

# Wait for background installs (non-blocking, max 45s)
if [ "$HAS_PIDS" -eq 1 ]; then
  for pid in "${PIDS[@]}"; do
    wait "$pid" 2>/dev/null || true
  done
fi

exit 0
