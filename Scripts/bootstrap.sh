#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest=Packages/Platform/Vendor/CerberSDK.xcframework
src=${CERBER_SDK_PATH:-../sprine-core-ios/Frameworks/APPS/CerberSDK.xcframework}
verify() {
    (cd "$1" && shasum -a 256 -c <<'HASHES'
4e068fac3c4e9c9bea65ae66dc46e142a7ed34d0853457b8e6889b10499f57a1  ios-arm64/CerberSDK.framework/CerberSDK
bf0aecfcd16e582db1563b8c3257fcfeccc2ff3afdacffceb9e209849c76654e  ios-arm64_x86_64-simulator/CerberSDK.framework/CerberSDK
HASHES
    )
}
if [[ ! -d "$dest" ]]; then
    [[ -d "$src" ]] || { echo "Укажите CERBER_SDK_PATH до CerberSDK.xcframework 3.3.3" >&2; exit 1; }
    verify "$src"
    mkdir -p "$(dirname "$dest")"
    ditto "$src" "$dest"
fi
verify "$dest"
