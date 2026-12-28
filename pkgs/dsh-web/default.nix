{ callPackage }:
let
  mkDsh = callPackage ../dsh { };
  tools = callPackage ./tools.nix { inherit (mkDsh) nodejs; };
in
mkDsh.build {
  profile = "web";
  profileLock = ./_sources/pnpm-lock.yaml;
  profileHash = "sha256-n2OtuHZRhi6UaXcNI9V/kA5HTouNcaxVMrXtYPG1b4c=";
  inherit tools;
  prepareProfile = ''
    cp -r patches/market "$dsh/distribution-source/patches/"
    cp ${./_sources/pnpm-lock.yaml} "$dsh/distribution-source/docker/web/profile/pnpm-lock.yaml"
    cp "$runtime/pnpm-lock.yaml" "$dsh/distribution-source/docker/web/runtime/pnpm-lock.yaml"
    node patches/market/patch-market.mjs "$runtime/node_modules/dshmarket"
    cp -r docker/web/skills "$dsh/seed/skills"
    cp -r ${tools.caveman} "$dsh/seed/skills/caveman"
    ln -s ${tools.mnemon}/bin/mnemon "$out/bin/mnemon"
    ln -s ${tools.rtk}/bin/rtk "$out/bin/rtk"
  '';
}
