{
  fetchurl,
  lib,
  patchelf,
  pnpm_11,
  stdenv,
  stdenvNoCC,
}:
let
  # The published runtime uses Node's internal module loader via a native
  # addon. Keep the upstream ABI and Node build flags, not a system libnode.
  nodejs = stdenvNoCC.mkDerivation (final: {
    pname = "dsh-nodejs";
    version = "24.24.0";
    src = fetchurl {
      url = "https://nodejs.org/dist/v${final.version}/node-v${final.version}-linux-x64.tar.xz";
      hash = "sha256-4Y9iXFkJZ3OgjqvIieQam0SiZUeMo602RBtm+CFt3hc=";
    };
    nativeBuildInputs = [ patchelf ];
    dontStrip = true;
    installPhase = ''
      mkdir -p "$out"
      cp -r bin lib include LICENSE "$out/"
      patchelf --set-interpreter ${stdenv.cc.bintools.dynamicLinker} \
        --set-rpath ${lib.makeLibraryPath [ stdenv.cc.cc.lib ]} "$out/bin/node"
      export PATH="$out/bin:$PATH"
      patchShebangs "$out/lib/node_modules/npm/bin"
    '';
    meta = {
      mainProgram = "node";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
    };
  });
  packageManager = pnpm_11.override {
    version = "11.28.5";
    hash = "sha256-HvTkR6aHE2VgZPPxdMD0RxmWCgQ6P+IpkWnQjPHb+O4=";
  };
in
{
  inherit nodejs;
  pnpm = packageManager.override { nodejs-slim = nodejs; };
  # The fixed-output fetcher runs nixpkgs' store normalizer with its own Node.
  fetchPnpm = packageManager;
}
