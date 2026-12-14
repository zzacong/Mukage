# Build artifacts stay in the workspace.
derived := "./DerivedData"

# List available recipes
default:
    @just --list

# Build Debug
build:
    @xcodebuild -project Mukage.xcodeproj -scheme Mukage -configuration Debug -derivedDataPath {{derived}} build

# Build Release
build-release:
    @xcodebuild -project Mukage.xcodeproj -scheme Mukage -configuration Release -derivedDataPath {{derived}} build

# Build Debug and launch the app
run: build
    @open {{derived}}/Build/Products/Debug/Mukage.app

# Build Release and launch the app
run-release: build-release
    @open {{derived}}/Build/Products/Release/Mukage.app

# Build Release and copy it into /Applications
install: build-release
    @rm -rf /Applications/Mukage.app
    @cp -R {{derived}}/Build/Products/Release/Mukage.app /Applications/Mukage.app
    @echo "Installed /Applications/Mukage.app"

# Remove all build artifacts
clean:
    @rm -rf {{derived}}
