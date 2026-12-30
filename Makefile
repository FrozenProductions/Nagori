APP := Nagori.app/Contents

.PHONY: build run test
build:
	swift build $(SWIFT_FLAGS) -c release
	mkdir -p $(APP)/MacOS $(APP)/Resources
	install -m 755 "$$(swift build $(SWIFT_FLAGS) -c release --show-bin-path)/Nagori" $(APP)/MacOS/Nagori
	strip -x $(APP)/MacOS/Nagori
	cp Resources/Info.plist $(APP)/
	xcrun actool Resources/AppIcon.icon --app-icon AppIcon --platform macosx --target-device mac --minimum-deployment-target 26.0 --compile $(APP)/Resources --output-partial-info-plist .build/icon.plist
	/usr/libexec/PlistBuddy -c "Merge .build/icon.plist" $(APP)/Info.plist
	codesign --force --sign - Nagori.app

run: build
	open Nagori.app

test:
	swift test
