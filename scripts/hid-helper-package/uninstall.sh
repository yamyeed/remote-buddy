#!/bin/bash
set -euo pipefail
helper="/Library/Application Support/RemoteBuddy/Remote Buddy HID Helper.app"
plist="/Library/LaunchDaemons/com.zfdang.remote-buddy.hid-helper.plist"
support_dir="/Library/Application Support/RemoteBuddy"
/bin/launchctl bootout system/com.zfdang.remote-buddy.hid-helper 2>/dev/null || true
rm -f "$plist"
rm -rf "$helper"
rmdir "$support_dir" 2>/dev/null || true
echo "Removed Remote Buddy HID Helper daemon and bundle."
