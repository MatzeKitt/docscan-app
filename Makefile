PROJECT  := DocScan.xcodeproj
SCHEME   := DocScan
IOS_DEST := platform=iOS Simulator,name=iPhone 17 Pro

.DEFAULT_GOAL := help

.PHONY: help
help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

.PHONY: generate
generate: ## Regenerate the Xcode project from project.yml
	xcodegen generate

$(PROJECT): project.yml
	xcodegen generate

.PHONY: build
build: $(PROJECT) ## Build for the iOS Simulator
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination '$(IOS_DEST)' -derivedDataPath build -configuration Debug build

.PHONY: icon
icon: ## Render the app icon variants into the asset catalog
	swift Tools/generate_icon.swift

.PHONY: clean
clean: ## Remove build products and the generated project
	rm -rf build $(PROJECT)
