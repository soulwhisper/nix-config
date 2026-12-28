{
  callPackage,
  fetchFromGitHub,
  lib,
}:
let
  mkDsh = callPackage ../dsh { };
  tavern = fetchFromGitHub {
    owner = "flizzywine";
    repo = "dsh-tavern";
    rev = "98203e5019c03c1979842134d690c01fd9fdee23";
    hash = "sha256-25V4trl6xYgFcmS0/v/rddyaBY++tuhyF88ve4uHs4M=";
  };
  workspace = mkDsh.fetchDeps {
    pname = "dsh-tavern-workspace";
    src = tavern;
    hash = "sha256-a96gcP19KgSuu/IvFGqMk1qJO69OgnYscemtNJdtX9M=";
  };
in
mkDsh.build {
  profile = "tavern";
  profileHash = "sha256-mw1/poEZIeVd3CIZkp/W3jbugSFHqKjm3OtHELWLKRA=";
  profilePatches = "${tavern}/patches";
  license = lib.licenses.agpl3Only;
  prepareProfile = ''
    test "$(jq -r .tavern.commit versions.json)" = ${tavern.rev}
    app="$out/opt/apps/dsh-tavern"
    mkdir -p "$out/opt/apps" "$dsh/source"
    cp -r ${tavern} "$app"
    chmod -R u+w "$app"
    sed -i "s|/opt/|$out/opt/|g" patches/tavern/patch-tavern.mjs scripts/build/link-tavern-core.mjs
    node patches/tavern/patch-tavern.mjs
    installDeps "$app" ${workspace}
    node scripts/build/link-tavern-core.mjs

    # Include the actual recipes and changes, not the dependency store or live state.
    cp -r "$src/patches/tavern" "$dsh/distribution-source/patches/"
    recipe="$dsh/distribution-source/nix/pkgs"
    mkdir -p "$recipe"/{dsh-tavern,_sources}
    cp -r ${../dsh} "$recipe/dsh"
    cp ${./default.nix} "$recipe/dsh-tavern/default.nix"
    cp ${../_sources/generated.nix} "$recipe/_sources/generated.nix"
    tar --sort=name --mtime="@$SOURCE_DATE_EPOCH" --owner=0 --group=0 --numeric-owner \
      --exclude=.git --exclude=node_modules --transform='s,^distribution-source,distribution,' \
      -czf "$dsh/source/tavern.tar.gz" -C "$dsh" distribution-source -C "$out/opt/apps" dsh-tavern
  '';
}
