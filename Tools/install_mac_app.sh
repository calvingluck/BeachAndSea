#!/bin/bash
# Run by the Sea scheme's Build post-action. After a Release build for the Mac,
# copies the signed app to /Applications and makes that the only registered copy,
# so Spotlight, Launchpad and the widget gallery don't show the app twice.
# Other platforms and configurations are left alone.

[ "${PLATFORM_NAME}" = "macosx" ] || exit 0
[ "${CONFIGURATION}" = "Release" ] || exit 0

exec >> "${OBJROOT:-/tmp}/install_mac_app.log" 2>&1
echo "=== $(date) ==="

BUILT="${BUILT_PRODUCTS_DIR}/${FULL_PRODUCT_NAME}"
DEST="/Applications/${FULL_PRODUCT_NAME}"
LSR=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# The post-action also runs after a failed build: only install a signed, complete app.
if ! codesign --verify --deep --strict "${BUILT}"; then
  echo "Not installing: ${BUILT} is missing or not validly signed."
  exit 0
fi

# Copy beside the old one, then swap, so a failed copy never leaves no app.
rm -rf "${DEST}.new"
ditto "${BUILT}" "${DEST}.new" || { echo "Copy failed"; rm -rf "${DEST}.new"; exit 0; }
rm -rf "${DEST}"
mv "${DEST}.new" "${DEST}"

"${LSR}" -u "${BUILT}"
"${LSR}" -f "${DEST}"
pluginkit -a "${DEST}/Contents/PlugIns/SeaWidgetExtension.appex"
# Stop the old widget process so widgets reload from the new copy.
pkill -f "${DEST}/Contents/PlugIns/SeaWidgetExtension.appex" || true
echo "Installed ${DEST}"
