XCODE = xcodebuild -project Pulse.xcodeproj -scheme Pulse -derivedDataPath "$(DERIVED_DATA)"
DERIVED_DATA ?= .build/DerivedData
PHONE ?= platform=iOS Simulator,name=iPhone 15 Pro,OS=17.5
PAD ?= platform=iOS Simulator,name=iPad Pro 11-inch (M4),OS=17.5
SIMULATORS = -destination '$(PHONE)' -destination '$(PAD)' -parallel-testing-enabled NO

.PHONY: build test release-check agent-check agent-audit
build:
	$(XCODE) -destination 'generic/platform=iOS Simulator' build

test:
	$(XCODE) $(SIMULATORS) test

release-check:
	$(XCODE) -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build

agent-check:
	@python3 Scripts/test_agent.py
	@Scripts/agent.py check

agent-audit:
	@python3 Scripts/test_agent.py
	@Scripts/agent.py check --portable
