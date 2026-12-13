#!/usr/bin/env bash
# Publishes a new version of Zaiqa to Expo Go (EAS Update, branch "main").
# Usage: scripts/publish.sh "what changed"
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a          # EXPO_PUBLIC_SUPABASE_* must be in the bundle
npx -y eas-cli@latest update --branch main --environment preview \
  --message "${1:-update}" --platform all --non-interactive
# safety check: the Supabase URL must be inside the Android bundle
grep -aq "${EXPO_PUBLIC_SUPABASE_URL#https://}" dist/_expo/static/js/android/*.hbc \
  && echo "OK: Supabase URL is in the bundle" || { echo "ERROR: Supabase URL missing from bundle"; exit 1; }
