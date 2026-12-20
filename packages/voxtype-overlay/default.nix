{ runCommandLocal }:

# This build is impure. It compiles with the Xcode Command Line Tools' swiftc,
# which works only because this host's Nix runs with sandbox = false. nixpkgs'
# Swift is not in the binary cache for Darwin, so using it would mean building
# the whole toolchain.
runCommandLocal "voxtype-overlay" { src = ./main.swift; } ''
  unset SDKROOT DEVELOPER_DIR MACOSX_DEPLOYMENT_TARGET NIX_CFLAGS_COMPILE NIX_LDFLAGS
  export HOME=$TMPDIR
  mkdir -p $out/bin
  /usr/bin/swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -module-cache-path $TMPDIR/mc -o $out/bin/voxtype-overlay $src
''
