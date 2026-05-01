#!/bin/bash
# reapply-os-arch-fix.sh
# Re-applies the fix for the browser bundle error caused by
# importing { platform, arch } from 'os' in providerRegistry.ts
#
# Usage: ./scripts/reapply-os-arch-fix.sh
# Or after a git pull: bash scripts/reapply-os-arch-fix.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo "=== Re-applying os.arch/platform browser bundle fix ==="
echo "Project root: $PROJECT_ROOT"

cd "$PROJECT_ROOT"

# Check if we're in the right directory
if [ ! -f "open-sse/config/providerRegistry.ts" ]; then
  echo "ERROR: Run this script from the OmniRoute project root, or ensure the path is correct."
  exit 1
fi

echo ""
echo "Step 1: Checking if fix is needed in providerRegistry.ts..."

if grep -q 'import { platform, arch } from "os"' open-sse/config/providerRegistry.ts; then
  echo "  -> Found problematic import. Applying fix..."
  
  # Use node to do the replacement (more portable than sed)
  node -e "
    const fs = require('fs');
    const filePath = 'open-sse/config/providerRegistry.ts';
    let content = fs.readFileSync(filePath, 'utf8');
    
    // Remove the os import
    content = content.replace(/import \{ platform, arch \} from \"os\";\n/, '');
    
    // Add getRuntimePlatform and getRuntimeArch to the providerHeaderProfiles import
    content = content.replace(
      /(getQwenOauthHeaders,\n)/,
      '\$1  getRuntimePlatform,\n  getRuntimeArch,\n'
    );
    
    // Replace platform() with getRuntimePlatform()
    content = content.replace(/switch \(platform\(\)\)/g, 'switch (getRuntimePlatform())');
    content = content.replace(/\$\{platform\(\)\}/g, '\${getRuntimePlatform()}');
    
    // Replace arch() with getRuntimeArch()
    content = content.replace(/switch \(arch\(\)\)/g, 'switch (getRuntimeArch())');
    content = content.replace(/\$\{arch\(\)\}/g, '\${getRuntimeArch()}');
    
    fs.writeFileSync(filePath, content, 'utf8');
    console.log('  -> providerRegistry.ts updated.');
  "
else
  echo "  -> No problematic import found (fix may already be applied)."
fi

echo ""
echo "Step 2: Checking providerHeaderProfiles.ts exports..."

if ! grep -q "^export function getRuntimePlatform" open-sse/config/providerHeaderProfiles.ts; then
  echo "  -> Adding exports to providerHeaderProfiles.ts..."
  
  node -e "
    const fs = require('fs');
    const filePath = 'open-sse/config/providerHeaderProfiles.ts';
    let content = fs.readFileSync(filePath, 'utf8');
    
    // Add export to getRuntimePlatform and getRuntimeArch
    content = content.replace(/^function getRuntimePlatform/gm, 'export function getRuntimePlatform');
    content = content.replace(/^function getRuntimeArch/gm, 'export function getRuntimeArch');
    
    fs.writeFileSync(filePath, content, 'utf8');
    console.log('  -> providerHeaderProfiles.ts updated.');
  "
else
  echo "  -> Exports already present."
fi

echo ""
echo "=== Fix applied successfully ==="
echo ""
echo "Next steps:"
echo "  1. Review changes: git diff"
echo "  2. Rebuild: npm run build"
echo "     or for Docker: docker build -t omniroute:latest ."
echo ""
echo "To make this permanent upstream, commit and push these changes."
