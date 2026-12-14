# Build artifacts stay in the workspace.
derived := "./build"

# List available recipes
default:
    @just --list

# Build Debug
build:
    @xcodebuild -project Mukage.xcodeproj -scheme Mukage -configuration Debug -derivedDataPath {{derived}} build

# Build Release
build-release:
    @xcodebuild -project Mukage.xcodeproj -scheme Mukage -configuration Release -derivedDataPath {{derived}} build

# Build Debug and copy it into /Applications as MukageDev.app
install-dev: build
    @pkill -x MukageDev || true
    @rm -rf /Applications/MukageDev.app
    @cp -R {{derived}}/Build/Products/Debug/MukageDev.app /Applications/MukageDev.app
    @/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/MukageDev.app
    @echo "Installed /Applications/MukageDev.app"

# Build Debug, install it to /Applications, and launch it
run: install-dev
    @open /Applications/MukageDev.app

# Build Release and copy it into /Applications as Mukage.app
install: build-release
    @pkill -x Mukage || true
    @rm -rf /Applications/Mukage.app
    @cp -R {{derived}}/Build/Products/Release/Mukage.app /Applications/Mukage.app
    @/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Mukage.app
    @echo "Installed /Applications/Mukage.app"

# Build Release, install it, and launch the installed copy
run-release: install
    @open /Applications/Mukage.app

# Remove all build artifacts
clean:
    @rm -rf {{derived}}
