#!/bin/bash
# Build OpenMob Linux AppImage
# Usage: ./build-appimage.sh <version> <hub-dir> <mcp-binary> <bridge-binary> <updater-binary>

set -euo pipefail

VERSION="${1:?Usage: $0 <version> <hub-dir> <mcp-binary> <bridge-binary> <updater-binary>}"
HUB_DIR="${2:?Missing hub build directory}"
MCP_BIN="${3:?Missing MCP binary path}"
BRIDGE_BIN="${4:?Missing AiBridge binary path}"
UPDATER_BIN="${5:?Missing updater binary path}"

APPDIR="OpenMob.AppDir"
OUTPUT="OpenMob-${VERSION}-x86_64.AppImage"

echo "Building OpenMob AppImage v${VERSION}..."

# Clean previous build
rm -rf "$APPDIR" "$OUTPUT"

# Create AppDir — Flutter expects data/ and lib/ NEXT TO the executable
# So we put everything flat under usr/bin/ to preserve Flutter's bundle structure
mkdir -p "$APPDIR/usr/bin"

# Copy the ENTIRE Flutter bundle as-is (preserves relative paths)
cp -r "$HUB_DIR"/* "$APPDIR/usr/bin/"

# Bundle libstdc++ and libgcc_s for broad Linux compatibility.
# media_kit_video_plugin.so requires GLIBCXX_3.4.32 (GCC 13); older
# distros (Ubuntu 20.04 / 22.04) ship an older libstdc++, which causes:
#   libstdc++.so.6: version 'GLIBCXX_3.4.32' not found
# AppRun already exports LD_LIBRARY_PATH="${BUNDLE}/lib:...", so the
# bundled libraries take precedence over the system versions at runtime.
mkdir -p "$APPDIR/usr/bin/lib"
echo "Bundling libstdc++ for compatibility..."
LIBSTDCPP=$(ldconfig -p | awk '/libstdc\+\+\.so\.6 .* x86-64/{print $NF; exit}')
if [ -n "$LIBSTDCPP" ]; then
    cp -L "$LIBSTDCPP" "$APPDIR/usr/bin/lib/libstdc++.so.6"
    echo "  Bundled libstdc++: $LIBSTDCPP"
else
    echo "  Warning: libstdc++.so.6 not found via ldconfig — skipping"
fi
LIBGCC=$(ldconfig -p | awk '/libgcc_s\.so\.1 .* x86-64/{print $NF; exit}')
if [ -n "$LIBGCC" ]; then
    cp -L "$LIBGCC" "$APPDIR/usr/bin/lib/libgcc_s.so.1"
    echo "  Bundled libgcc_s:  $LIBGCC"
else
    echo "  Warning: libgcc_s.so.1 not found via ldconfig — skipping"
fi

# Copy companion binaries into the same directory
cp "$MCP_BIN" "$APPDIR/usr/bin/openmob-mcp"
cp "$BRIDGE_BIN" "$APPDIR/usr/bin/aibridge"
cp "$UPDATER_BIN" "$APPDIR/usr/bin/openmob-updater"
chmod +x "$APPDIR/usr/bin/"*

# Create .desktop file
cat > "$APPDIR/openmob.desktop" << 'DESKTOP'
[Desktop Entry]
Type=Application
Name=OpenMob
GenericName=Mobile Device Automation
Comment=AI-powered mobile device control and testing
Exec=openmob_hub
Icon=openmob
Categories=Development;IDE;
Keywords=mobile;android;ios;testing;automation;ai;mcp;
StartupWMClass=openmob_hub
DESKTOP

# Copy icon
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"

if [ -f "$REPO_ROOT/app-logo.png" ]; then
    cp "$REPO_ROOT/app-logo.png" "$APPDIR/openmob.png"
elif [ -f "$REPO_ROOT/openmob_hub/assets/icon.png" ]; then
    cp "$REPO_ROOT/openmob_hub/assets/icon.png" "$APPDIR/openmob.png"
else
    echo "Warning: No icon found, using placeholder"
    printf '\x89PNG\r\n\x1a\n' > "$APPDIR/openmob.png"
fi

# Create AppRun launcher — cd to usr/bin so Flutter finds data/ and lib/ next to it
cat > "$APPDIR/AppRun" << 'APPRUN'
#!/bin/bash
HERE="$(dirname "$(readlink -f "${0}")")"
BUNDLE="${HERE}/usr/bin"

# Flutter needs data/ and lib/ relative to the executable
export LD_LIBRARY_PATH="${BUNDLE}/lib:${LD_LIBRARY_PATH:-}"
export PATH="${BUNDLE}:${PATH}"

cd "${BUNDLE}"
exec "./openmob_hub" "$@"
APPRUN
chmod +x "$APPDIR/AppRun"

# Download appimagetool if not present
if [ ! -f "appimagetool-x86_64.AppImage" ]; then
    echo "Downloading appimagetool..."
    wget -q "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
    chmod +x appimagetool-x86_64.AppImage
fi

# Build AppImage
echo "Packaging AppImage..."
ARCH=x86_64 ./appimagetool-x86_64.AppImage --appimage-extract-and-run "$APPDIR" "$OUTPUT"

echo ""
echo "Built: $OUTPUT ($(du -h "$OUTPUT" | cut -f1))"
echo "Run with: chmod +x $OUTPUT && ./$OUTPUT"
