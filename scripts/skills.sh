#!/usr/bin/env sh
set -e

# npx -y --prefer-online skl-x -v
npx -y --prefer-online skl-x update
# npx -y skills -v
npx -y --prefer-online skl-x rm . -y -m sm

# A "\ name" line disables that skill on purpose: skl-x gets " name" and skips it

# SENTIMONY CROSS-AGENT https://github.com/sentimony/cross-agent
npx -y --prefer-online skl-x add sentimony/cross-agent -s \
  cross-agent \
  -a codex claude-code opencode pi -y -m sm

# SENTIMONY AGENTIC WORKFLOW https://github.com/sentimony/agentic-workflow
npx -y --prefer-online skl-x add sentimony/agentic-workflow -s \
  agentic-workflow \
  resolve-issue \
  specify \
  plan-craft \
  implement \
  verify \
  cr-request \
  cr-received \
  cross-cr \
  reverse-cross-cr \
  resolve-pr \
  resolve-ci \
  resume-task \
  finalize \
  -a codex claude-code opencode pi -y -m sm

# SENTIMONY SKILLS https://github.com/sentimony/skills
npx -y --prefer-online skl-x add sentimony/skills -s \
  \ skills-workflow \
  \ scope-triage \
  \ doc-preview \
  \ plan-crafting \
  \ inline-plan-dev \
  \ subagents-implement \
  \ worktree-isolation \
  parallel-agents \
  \ tdd \
  \ request-review \
  \ received-review \
  \ cross-review \
  \ reverse-cross-review \
  debug \
  playwright-debug \
  agent-browser-debug \
  \ verify-gate \
  \ branch-finish \
  frontend-craft \
  typescript \
  vitest \
  echarts \
  prose-craft \
  dashfix \
  negafix \
  maintain-agents-md \
  session-learnings \
  commit-all \
  gh-switch \
  secret-hygiene \
  transfer-context \
  \ skill-crafting \
  -a codex claude-code opencode pi -y -m sm

# SHADCN UI https://github.com/shadcn/ui
npx -y --prefer-online skl-x add shadcn/ui -s \
  \ migrate-radix-to-base \
  shadcn \
  -a codex claude-code opencode pi -y -m sm

# SUPABASE AGENT-SKILLS https://github.com/supabase/agent-skills
npx -y --prefer-online skl-x add supabase/agent-skills -s \
  supabase \
  supabase-postgres-best-practices \
  -a codex claude-code opencode pi -y -m sm

# # NETLIFY CONTEXT-AND-TOOLS https://github.com/netlify/context-and-tools
# npx -y --prefer-online skl-x add netlify/context-and-tools -s \
#   netlify-config \
#   netlify-functions \
#   netlify-deploy \
#   -a codex claude-code opencode pi -y -m sm

# # VERCEL-LABS AGENT-BROWSER https://github.com/vercel-labs/agent-browser
# npx -y --prefer-online skl-x add vercel-labs/agent-browser -s \
#   agent-browser \
#   -a codex claude-code opencode pi -y -m sm

# # VERCEL-LABS AGENT-DESKTOP https://github.com/vercel-labs/agent-desktop
# npx -y --prefer-online skl-x add vercel-labs/agent-desktop -s \
#   agent-desktop \
#   -a codex claude-code opencode pi -y -m sm

# LOCAL SKILLS
skills_local="$(dirname "$0")/skills.local.sh"
if [ -f "$skills_local" ]; then
  sh "$skills_local"
fi

# npx -y --prefer-online skl-x -v
npx -y --prefer-online skl-x ls -g -m sm
npx -y --prefer-online skl-x ls -m sm
# npx -y --prefer-online skl-x cst
# npx -y --prefer-online skl-x usg -p 2d
