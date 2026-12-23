#!/usr/bin/env python3
"""Patch the flutter-create-generated ios/ project for CyShineMusic."""
import plistlib
import re
import sys
from pathlib import Path

root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
info_path = root / "ios/Runner/Info.plist"
info = plistlib.loads(info_path.read_bytes())
info["CFBundleDisplayName"] = "栖弦"
info["CFBundleName"] = "栖弦"
info["UIBackgroundModes"] = ["audio", "fetch"]
info["NSPhotoLibraryUsageDescription"] = "用于选择封面图片"
info["NSAppleMusicUsageDescription"] = "用于访问音乐资料库"
info["NSMicrophoneUsageDescription"] = "用于录音相关功能"
# Music sources are plain HTTP on some endpoints.
info["NSAppTransportSecurity"] = {"NSAllowsArbitraryLoads": True}
info_path.write_bytes(plistlib.dumps(info))

pbx = root / "ios/Runner.xcodeproj/project.pbxproj"
text = pbx.read_text()
text = text.replace("com.cyshine.cyShineMusic", "com.cyshine.music")
text = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;",
              "IPHONEOS_DEPLOYMENT_TARGET = 13.0;", text)
pbx.write_text(text)

podfile = root / "ios/Podfile"
if podfile.exists():
    t = podfile.read_text()
    t = re.sub(r"platform :ios, '[0-9.]+'", "platform :ios, '13.0'", t)
    # permission_handler: enable only needed permissions
    if "PERMISSION_" not in t:
        t += """
post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '13.0'
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= [
        '$(inherited)',
        'PERMISSION_PHOTOS=1',
        'PERMISSION_MEDIA_LIBRARY=1',
        'PERMISSION_MICROPHONE=1',
      ]
    end
  end
end
"""
    podfile.write_text(t)
print("patched")
