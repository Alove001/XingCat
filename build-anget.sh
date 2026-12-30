#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base=$PWD
mode=${1:-check}
case "$mode" in check|test|build) ;; *) exit 2;; esac
work=$(mktemp -d "$base/.anget-build-XXXXXXXX")
echo "Work: $work"
(cat deliver/xingxian-pro-v9-final/source/XingXian-Pro-v9-final-source.tar.gz.a{a,b,c,d}) > "$work/base.tar.gz"
(cd "$work"; echo 'c7ef79b9e558f65678eb13db110ed31cd1cb8ca4f4977e29c25388999a48bd8d  base.tar.gz' | shasum -a 256 -c -)
(cd anget; shasum -a 256 -c SHA256SUMS)
tar -xzf "$work/base.tar.gz" -C "$work"
cd "$work/XingXian-Pro-v9-final"
unzip -oq "$base/anget/Anget-V10-B101-delta.zip"
unzip -oq "$base/anget/Anget-Elyra-B102.zip"
patch -f -F 0 -p1 < "$base/anget/BotStudio-103.patch"
patch -f -F 0 -p1 < "$base/anget/Omni104.patch"
patch -f -F 0 -p1 < "$base/anget/Routes105.patch"
patch -f -F 0 -p1 < "$base/anget/Fixes105.patch"
patch -f -F 0 -p1 < "$base/anget/Audio106.patch"
patch -f -F 0 -p1 < "$base/anget/Calls107.patch"
patch -f -F 0 -p1 < "$base/anget/Video108.patch"
patch -f -F 0 -p1 < "$base/anget/Glow109.patch"
patch -f -F 0 -p1 < "$base/anget/Weather110.patch"
patch -f -F 0 -p1 < "$base/anget/Chat111.patch"
patch -f -F 0 -p1 < "$base/anget/Online112.patch"
swiftc -frontend -parse app/DshIOS/Call/CallScreen.swift app/DshIOS/DshIOSApp.swift app/Shared/CallActivity.swift
swiftc -frontend -parse app/DshIOS/Views/{BotViews,Theme,Personal110}.swift app/Shared/DshActivity.swift
swiftc -frontend -parse app/DshIOS/Views/Weather110.swift app/DshIOS/Models/{BotModel,ComposerModel}.swift app/DshIOS/Call/VoiceCall.swift app/LiveActivity/CallLiveActivity.swift
swiftc -frontend -parse app/DshIOS/Views/{CloudMusic105,Media105,Routes105,ModelSettingsView,Anget,ExploreTabView,MarkdownView,VoiceSettings}.swift app/DshIOS/{Call/VoiceCallSettings,MiniApps/MiniAppScreen,Models/VoiceInput,Models/DeepSeekSpeech}.swift
swiftc -frontend -parse app/DshIOS/Views/{Omni104,OmniWire,MainView,StarCompanion,StarMedia}.swift app/DshIOS/PhoneControl/AngetActions.swift app/LiveActivity/DshLiveActivity.swift app/DshIOS/LiveActivityController.swift
swiftc -frontend -parse app/DshIOS/Views/{BotChatView,BotRoomView,ComposerView,ConversationView,TurnTail}.swift
grep -q 'CURRENT_PROJECT_VERSION: "112"' app/project.yml
bash -n build-xingxian.sh
test -s app/DshIOS/MiniApps/MiniAppExamples/anget-list/App.jsx
echo "Source: $PWD"
if [ "$mode" = check ]; then exit 0; fi
swiftc app/DshIOS/Views/Routes105.swift verification/Route105.swift -o "$work/routes"
"$work/routes"
swiftc app/DshIOS/Views/Festival110.swift app/DshIOS/Views/Weather110.swift app/DshIOS/Views/OmniWire.swift verification/Omni.swift -o "$work/omni"
"$work/omni"
swiftc app/DshIOS/MiniApps/AngetTemplateCopy.swift verification/templates.swift -o "$work/templates"
"$work/templates"
swiftc app/DshIOS/Views/StarLibrary.swift verification/LibraryTests.swift -o "$work/media"
TMPDIR=$(mktemp -d) "$work/media"
swiftc app/DshIOS/PhoneControl/AngetCommand.swift verification/commands.swift -o "$work/commands"
"$work/commands"
swiftc app/DshIOS/Views/ElyraPacket.swift verification/ElyraLink.swift -o "$work/link"
"$work/link" check
node --check app/Companion/v7.js
if [ "$mode" = test ]; then
    if ! node -e "require.resolve('playwright-core')" 2>/dev/null; then
    npm install --ignore-scripts --prefix "$work/tests" playwright-core@1.55.0
    export NODE_PATH="$work/tests/node_modules"
    fi
    for suite in life companion companion-regress cache layout cover105 admin; do node "verification/$suite.cjs"; done
    TMPDIR=$(mktemp -d) "$work/media" "$work/anget-test.m3u"
    exit 0
fi
bash build-xingxian.sh
ipa=XingXian-Pro-v10-unsigned.ipa
out="$base/artifacts/$(basename "$work")"
mkdir -p "$out"
cp "$ipa" "$out/"
cd "$out"
shasum -a 256 "$ipa" > SHA256SUMS
wc -c "$ipa"
split -b 18000000 "$ipa" "$ipa."
cat "$ipa".[a-z][a-z] | cmp - "$ipa"
echo "Output: $out"
