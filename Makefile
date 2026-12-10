.PHONY: help install project dev stop run-app dev-cert reset-permissions format check test release update-key

APP_DIR := app
APP_BUILD := $(APP_DIR)/build
SWIFT_SOURCES := $(APP_DIR)/Spokes/Sources $(APP_DIR)/Packages/SpokesKit/Sources $(APP_DIR)/Packages/SpokesKit/Tests

help:
	@echo "Targets:"
	@echo "  make install            Install the tooling (XcodeGen, git-cliff)"
	@echo "  make dev-cert           Create a local signing certificate so permissions survive rebuilds"
	@echo "  make dev                Build and open the app, follow its logs; Ctrl-C quits it"
	@echo "  make stop               Quit the app started by make dev or make run-app"
	@echo "  make run-app            Build the app and open it"
	@echo "  make project            Generate app/Spokes.xcodeproj from app/project.yml"
	@echo "  make reset-permissions  Forget Spokes' Accessibility grant (needed after rebuilding ad hoc)"
	@echo "  make format             Format the Swift sources with swift-format"
	@echo "  make check              Lint the Swift sources and build the app"
	@echo "  make test               Run the Swift package tests"
	@echo "  make release VERSION=x  Write the release notes, commit and tag vx (x.y.z or x.y.z-beta.n)"
	@echo "  make update-key         Create the update signing key, or print its public key"

install:
	@command -v xcodegen >/dev/null || brew install xcodegen
	@command -v git-cliff >/dev/null || brew install git-cliff

project:
	cd $(APP_DIR) && xcodegen generate

dev:
	@./scripts/dev.sh

# Matches only this checkout's build, never another copy of Spokes.
stop:
	@pkill -f "$(CURDIR)/$(APP_BUILD)/Build/Products/Debug/Spokes.app/Contents/MacOS/Spokes" || true
	@echo "App stopped."

run-app: project
	xcodebuild -project $(APP_DIR)/Spokes.xcodeproj -scheme Spokes -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath $(APP_BUILD) build -quiet
	open $(APP_BUILD)/Build/Products/Debug/Spokes.app

dev-cert:
	$(APP_DIR)/Scripts/create-local-signing-cert.sh

reset-permissions:
	tccutil reset Accessibility app.getspokes.mac

format:
	xcrun swift-format format --in-place --recursive $(SWIFT_SOURCES)

check: project
	xcrun swift-format lint --strict --recursive $(SWIFT_SOURCES)
	xcodebuild -project $(APP_DIR)/Spokes.xcodeproj -scheme Spokes -configuration Debug -destination 'platform=macOS,arch=arm64' CODE_SIGNING_ALLOWED=NO build -quiet

test:
	cd $(APP_DIR)/Packages/SpokesKit && swift test

release:
	@./scripts/release.sh "$(VERSION)"

# Sparkle's generate_keys keeps the private key in the login keychain and prints the public one.
update-key:
	@cd $(APP_DIR)/Packages/SpokesKit && swift package resolve >/dev/null
	@$(APP_DIR)/Packages/SpokesKit/.build/artifacts/sparkle/Sparkle/bin/generate_keys
