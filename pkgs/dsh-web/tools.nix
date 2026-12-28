{
  lib,
  fetchurl,
  makeWrapper,
  nodejs,
  runCommand,
}:
{
  caveman =
    let
      version = "5.1.0";
      release = "https://github.com/JuliusBrussee/caveman/releases/tag/v${version}";
      file =
        path: hash:
        fetchurl {
          url = "https://raw.githubusercontent.com/JuliusBrussee/caveman/v${version}/${path}";
          inherit hash;
        };
    in
    runCommand "caveman-${version}"
      {
        inherit version;
        skill = file "skills/caveman/SKILL.md" "sha256-QV1DUY8rGpSYwVpEXUZXEXsSnuXoGxlFTONIQ5zGZys=";
        licenseFile = file "LICENSE" "sha256-z8d0m5b2O9McPEK1xHG/dWgUBT6EfBDz6wA0F7xSPTA=";
        notice = file "NOTICE" "sha256-FKb3ukQGqHbJBN0qFnzU8F00jLPlOvKjxRZLckunwSk=";
        meta = {
          homepage = release;
          license = lib.licenses.asl20;
        };
      }
      ''
        grep -qx 'name: caveman' "$skill"
        install -Dm644 "$skill" "$out/SKILL.md"
        install -m644 "$licenseFile" "$out/LICENSE"
        install -m644 "$notice" "$out/NOTICE"
        cat > "$out/SOURCE" <<EOF
        Release: ${release}
        Path: skills/caveman/SKILL.md
        EOF
      '';

  rtk =
    let
      version = "1.4.0";
      homepage = "https://github.com/rtk-ai/rtk";
      url = "${homepage}/releases/download/v${version}/rtk-oss-x86_64-unknown-linux-musl.tar.gz";
    in
    runCommand "rtk-oss-${version}"
      {
        inherit version;
        src = fetchurl {
          inherit url;
          hash = "sha256-c6QLpsehxNLckvWZdt+wQyA+UtcU0g78kGKXolSnqDg=";
        };
        meta = {
          inherit homepage;
          license = lib.licenses.asl20;
          mainProgram = "rtk";
          platforms = [ "x86_64-linux" ];
        };
      }
      ''
        tar -xzf "$src" rtk LICENSE
        install -Dm755 rtk "$out/bin/rtk"
        install -Dm644 LICENSE "$out/share/rtk/LICENSE"
        cat > "$out/share/rtk/SOURCE" <<EOF
        Release asset: ${url}
        Edition: rtk-oss (Apache-2.0; no BUSL-1.1 compression engine)
        EOF
      '';

  mnemon =
    let
      version = "1.0.0";
      registry = "https://registry.npmjs.org/@mnemon-dev/mnemon/-";
    in
    runCommand "mnemon-${version}"
      {
        inherit version;
        nativeBuildInputs = [ makeWrapper ];
        src = fetchurl {
          url = "${registry}/mnemon-${version}.tgz";
          hash = "sha256-RKc3wp2vU1jzXwrRJ6qc6K8w+6u5dLdt3dPhHg2XU6g=";
        };
        nativePackage = fetchurl {
          url = "${registry}/mnemon-${version}-linux-x64.tgz";
          hash = "sha256-ogfG8CVYkQapo4V5UtubqEiBLKSS6usu8zlc4wsC8Xw=";
        };
        meta = {
          homepage = "https://github.com/mnemon-dev/mnemon";
          license = lib.licenses.asl20;
          mainProgram = "mnemon";
          platforms = [ "x86_64-linux" ];
        };
      }
      ''
        # The npm launcher resolves its static executable via this optional dependency alias.
        root="$out/lib/node_modules/@mnemon-dev/mnemon"
        native="$root/node_modules/@mnemon-dev/mnemon-linux-x64"
        mkdir -p "$native" "$out/bin"
        tar -xzf "$src" --strip-components=1 -C "$root"
        tar -xzf "$nativePackage" --strip-components=1 -C "$native"
        makeWrapper ${nodejs}/bin/node "$out/bin/mnemon" --add-flags "$root/bin/mnemon.js"
      '';
}
