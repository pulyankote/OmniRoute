# Fix: Browser Bundle Error from `os.arch` / `os.platform`

## Problem

After pulling from `origin main` and rebuilding the Docker container, the dashboard throws:

```
TypeError: (0, o.arch) is not a function
```

This happens because:

1. `open-sse/config/providerRegistry.ts` imports `{ platform, arch } from "os"` at the top level
2. These are called during `REGISTRY` object initialization (in `mapStainlessOs()` / `mapStainlessArch()`)
3. `providerRegistry.ts` is imported by `src/shared/constants/cliTools.ts` → client components like `CLIToolsPageClient.tsx`
4. Next.js webpack config (`next.config.mjs`) sets `os: false` in the browser bundle fallback
5. This makes `arch` and `platform` undefined in the browser, causing the error

## Files Modified

- `open-sse/config/providerRegistry.ts`
- `open-sse/config/providerHeaderProfiles.ts`

## Re-Applying After `git pull origin main`

### Option 1: Apply the committed patch (Recommended)

The fix is committed to the local `main` branch. After pulling from origin, if the error returns, re-apply the patch:

```bash
# Save the patch (only needed once)
git format-patch -1 d57b00ce --stdout > /tmp/omniroute-os-arch-fix.patch

# After future pulls, apply it:
git am /tmp/omniroute-os-arch-fix.patch
# OR if there are conflicts:
git apply /tmp/omniroute-os-arch-fix.patch
```

### Option 2: Manual fix

If the patch doesn't apply cleanly, make these changes manually:

**File: `open-sse/config/providerHeaderProfiles.ts`**

Export the `getRuntimePlatform` and `getRuntimeArch` functions by adding `export`:

```typescript
// Around line 49 and 55 - add 'export' keyword
export function getRuntimePlatform(): string {
  return typeof process !== "undefined" && typeof process.platform === "string"
    ? process.platform
    : "unknown";
}

export function getRuntimeArch(): string {
  return typeof process !== "undefined" && typeof process.arch === "string"
    ? process.arch
    : "unknown";
}
```

**File: `open-sse/config/providerRegistry.ts`**

1. Remove the `os` import:

   ```typescript
   // REMOVE this line:
   import { platform, arch } from "os";
   ```

2. Add imports from `providerHeaderProfiles.ts`:

   ```typescript
   import {
     CURSOR_REGISTRY_VERSION,
     getAntigravityProviderHeaders,
     getCursorRegistryHeaders,
     getGitHubCopilotChatHeaders,
     getKiroServiceHeaders,
     getQoderDefaultHeaders,
     getQwenOauthHeaders,
     getRuntimePlatform, // ADD
     getRuntimeArch, // ADD
   } from "./providerHeaderProfiles.ts";
   ```

3. Update `mapStainlessOs()` and `mapStainlessArch()`:

   ```typescript
   // Add comment near line 250:
   // ── Runtime platform/arch helpers (safe for browser bundles) ──
   // (getRuntimePlatform/getRuntimeArch are imported from providerHeaderProfiles.ts)

   function mapStainlessOs() {
     switch (
       getRuntimePlatform() // was: platform()
     ) {
       case "darwin":
         return "MacOS";
       case "win32":
         return "Windows";
       case "linux":
         return "Linux";
       default:
         return `Other::${getRuntimePlatform()}`; // was: platform()
     }
   }

   function mapStainlessArch() {
     switch (
       getRuntimeArch() // was: arch()
     ) {
       case "x64":
         return "x64";
       case "arm64":
         return "arm64";
       case "ia32":
         return "x86";
       default:
         return `other::${getRuntimeArch()}`; // was: arch()
     }
   }
   ```

## Verification

After applying the fix, rebuild and verify:

```bash
npm run build
# or for Docker:
docker build -t omniroute:latest .
```

The error `(0, o.arch) is not a function` should no longer appear in the browser console.

## Permanent Fix

This fix has been committed locally. To make it permanent upstream, this commit needs to be merged into the main repository (via PR or by the maintainer).
