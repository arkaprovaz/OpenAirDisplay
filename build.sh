#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
if [[ -x .build/go/bin/go ]]; then export PATH="$PWD/.build/go/bin:$PATH"; fi
export GOPATH="$PWD/.build/gopath" GOCACHE="$PWD/.build/gocache" GOTOOLCHAIN=local CGO_ENABLED=1
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang"
export MACOSX_DEPLOYMENT_TARGET=15.0
export CGO_CFLAGS="-O2 -g -mmacosx-version-min=15.0"
flags=(-fobjc-arc -Wall -O2 -IHost -I.build)
frameworks=(-framework AppKit -framework AVFoundation -framework CoreGraphics -framework CoreMedia -framework CoreVideo -framework VideoToolbox -framework QuartzCore -framework Security -framework SystemConfiguration -framework CoreFoundation -lresolv)
case "${1:-app}" in
  capture)
    clang -ITests/Counter "${flags[@]}" Tests/capture.m Host/{Capture,Display,Encoder}.m \
      "${frameworks[@]}" -framework ScreenCaptureKit -o .build/test-capture
    exit ;;
  displays)
    clang "${flags[@]}" Tests/displays.m Host/Display.m "${frameworks[@]}" -o .build/test-displays
    exit ;;
  windows)
    mkdir -p .build/synthetic
    (cd Transport && go build -tags synthetic -buildmode=c-archive -o ../.build/synthetic/Transport.a .)
    swiftc -swift-version 5 -target arm64-apple-macos15.0 -O -parse-as-library \
      -I.build/synthetic -IHost -import-objc-header Host/Bridge.h Host/MenuBar.swift Tests/Windows.swift \
      .build/synthetic/Transport.a "${frameworks[@]}" -o .build/test-windows
    .build/test-windows
    exit ;;
  discovery)
    clang "${flags[@]}" -DDISCOVERY_TEST Host/Discovery.m Tests/discovery.m -framework AppKit -o .build/test-discovery
    .build/test-discovery
    exit ;;
  synthetic)
    mkdir -p .build/synthetic
    (cd Transport && go build -tags synthetic -buildmode=c-archive -o ../.build/synthetic/Transport.a .)
    clang -I.build/synthetic "${flags[@]}" -c Tests/synthetic.m -o .build/synthetic/driver.o
    clang -I.build/synthetic "${flags[@]}" -c Host/Encoder.m -o .build/synthetic/encoder.o
    swiftc -swift-version 5 -target arm64-apple-macos15.0 -DSNAPSHOTS -parse-as-library \
      -I.build/synthetic -IHost -import-objc-header Host/Bridge.h Host/MenuBar.swift Host/Disconnect.swift Tests/SyntheticPrompt.swift \
      .build/synthetic/{driver,encoder}.o .build/synthetic/Transport.a "${frameworks[@]}" -o .build/test-synthetic
    clang -I.build/synthetic "${flags[@]}" Tests/native.m Host/Receiver.m .build/synthetic/Transport.a "${frameworks[@]}" -o .build/test-native
    for unit in Receiver Discovery; do
      clang -I.build/synthetic "${flags[@]}" -c "Host/$unit.m" -o ".build/synthetic/$unit.o"
    done
    swiftc -swift-version 5 -target arm64-apple-macos15.0 -DCLIENT_FLOW_TEST -DSNAPSHOTS -parse-as-library \
      -I.build/synthetic -IHost -import-objc-header Host/Bridge.h Host/Client.swift Host/MenuBar.swift Tests/ClientFlow.swift \
      .build/synthetic/{Receiver,Discovery}.o .build/synthetic/Transport.a "${frameworks[@]}" -o .build/test-client-flow
    exit ;;
  test)
    cd Transport
    go test -race ./...
    exit ;;
  app|views) ;;
  *) echo "Usage: ./build.sh [app|displays|capture|discovery|windows|synthetic|test|views]"; exit 1 ;;
esac
(cd Transport && go build -trimpath -buildmode=c-archive -o ../.build/Transport.a .)
app=".build/OpenAirDisplay.app"
if [[ "${1:-app}" == app ]]; then
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp Host/Info.plist "$app/Contents/"
fi
for unit in Display Encoder Capture Receiver Discovery; do
  clang "${flags[@]}" -c "Host/$unit.m" -o ".build/$unit.o"
done
if [[ "${1:-app}" == views ]]; then
    swiftc -swift-version 5 -target arm64-apple-macos15.0 -DSNAPSHOTS -parse-as-library \
      -I.build -IHost -import-objc-header Host/Bridge.h Host/Host.swift Host/Disconnect.swift Host/Client.swift Host/Interface.swift Host/MenuBar.swift Tests/Views.swift \
      .build/{Display,Encoder,Capture,Receiver,Discovery}.o .build/Transport.a "${frameworks[@]}" -framework ScreenCaptureKit \
      -o .build/test-views
    .build/test-views
    exit
fi
swiftc -swift-version 5 -target arm64-apple-macos15.0 -O -parse-as-library \
  -I.build -IHost -import-objc-header Host/Bridge.h Host/Host.swift Host/Disconnect.swift Host/Client.swift Host/Interface.swift Host/MenuBar.swift Host/Application.swift \
  .build/{Display,Encoder,Capture,Receiver,Discovery}.o .build/Transport.a "${frameworks[@]}" -framework ScreenCaptureKit \
  -o "$app/Contents/MacOS/OpenAirDisplay"
swiftc Host/Icon.swift -o .build/icon
.build/icon
iconutil -c icns .build/Display.iconset -o "$app/Contents/Resources/Display.icns"
(
    echo "Go runtime $(go version)"
    cat "$(go env GOROOT)/LICENSE"
    cd Transport
    go list -deps -f '{{with .Module}}{{if not .Main}}{{.Path}} {{.Version}} {{.Dir}}{{end}}{{end}}' . | sort -u |
      while read -r module version location; do
        echo
        echo "$module $version"
        cat "$location/LICENSE"
      done
) > "$app/Contents/Resources/ThirdPartyNotices.txt"
# The linker debug map records absolute paths to the local Go archive.
strip -S "$app/Contents/MacOS/OpenAirDisplay"
codesign --force --sign - --identifier local.openairdisplay.mac "$app"
codesign --verify --strict "$app"
