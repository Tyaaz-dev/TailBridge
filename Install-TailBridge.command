#!/bin/bash
# Double-click to install TailBridge
cd "$(dirname "$0")" || exit 1
./install.sh --yes
echo ""
read -r -p "Press Enter to close this window … "
