XCODE = xcodebuild -project Pulse.xcodeproj -scheme Pulse -derivedDataPath "$(DERIVED_DATA)"
DERIVED_DATA ?= .build/DerivedData
PHONE ?= platform=iOS Simulator,name=iPhone 15 Pro,OS=17.5
PAD ?= platform=iOS Simulator,name=iPad Pro 11-inch (M4),OS=17.5
SIMULATORS = -destination '$(PHONE)' -destination '$(PAD)' -parallel-testing-enabled NO

.PHONY: build bootstrap test release-check cerber-smoke
build: bootstrap
	$(XCODE) -destination 'generic/platform=iOS Simulator' build

bootstrap:
	./Scripts/bootstrap.sh

test: bootstrap
	$(XCODE) $(SIMULATORS) test

release-check: bootstrap
	$(XCODE) -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build

cerber-smoke: bootstrap
	$(XCODE) $(SIMULATORS) SWIFT_ACTIVE_COMPILATION_CONDITIONS="DEBUG PULSE_SDK_SMOKE" -only-testing:PulseUITests/CerberSmoke test
