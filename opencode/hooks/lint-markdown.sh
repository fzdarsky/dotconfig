#!/bin/bash
# Read the JSON event info piped from OpenCode's stdin
INPUT=$(cat)
# In OpenCode, the exact shape of the tool event depends on the tool called.
# For built-in tools like write/edit, the path is often at .input.path
FILE_PATH=$(echo "$INPUT" | jq -r '.input.path // empty')

# Only inspect markdown files
if [[ "$FILE_PATH" == *.md ]]; then
  
  # 1. Run safe auto-fixes directly on disk
  npx markdownlint-cli2 --fix "$FILE_PATH" > /dev/null 2>&1
  
  # 2. Check if there are any stubborn, unfixable errors left
  if ! LINT_OUTPUT=$(npx markdownlint-cli2 "$FILE_PATH" 2>&1); then
    echo "$LINT_OUTPUT" | jq -R -s '{additionalContext: ("Markdown auto-fix ran. Remaining lint errors to fix manually:\n" + .)}'
  fi
fi
