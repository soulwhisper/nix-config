{
  callPackage,
  fetchPnpmDeps,
  jq,
  lib,
  patchelf,
  pnpmConfigHook,
  python3,
  stdenv,
  yq,
  zlib,
}:
let
  sources = callPackage ../_sources/generated.nix { };
  inherit (callPackage ./toolchain.nix { }) nodejs pnpm fetchPnpm;
  fetchDeps =
    args:
    fetchPnpmDeps (
      args
      // {
        pnpm = fetchPnpm;
        fetcherVersion = 5;
        # This package targets Linux x64, including its optional native modules.
        prePnpmInstall = "export pnpm_config_force_ignores_platform=false";
      }
    );
in
{
  inherit nodejs fetchDeps;
  build =
    {
      profile,
      profileHash,
      prepareProfile,
      profileLock ? null,
      profilePatches ? null,
      tools ? { },
      license ? lib.licenses.asl20,
    }:
    let
      pname = "dsh-${profile}";
      release = sources.${pname};
      inherit (release) src;
      runtimeDeps = fetchDeps {
        inherit src;
        pname = "dsh-runtime";
        hash = "sha256-0nnnbfRfIhYRkJc+6yZ3/ybCJ/XMF1yWDwhrM9UyWio=";
        postPatch = ''
          cd docker/tavern/runtime
          sed -i '/^storeDir:/d' pnpm-workspace.yaml
        '';
      };
      profileDeps = fetchDeps {
        inherit src;
        pname = "${pname}-profile";
        hash = profileHash;
        # Only the registry dependencies need fetching. The release creates the
        # real manifests and validates the immutable links during offline install.
        postPatch = ''
          cd docker/${profile}/profile
          ${lib.optionalString (profileLock != null) "cp ${profileLock} pnpm-lock.yaml"}
          ${lib.optionalString (profilePatches != null) "cp -r ${profilePatches} ."}
          sed -i '/^storeDir:/d' pnpm-workspace.yaml
          yq -c '{dependencies: (.importers["."].dependencies | map_values(.specifier))}' pnpm-lock.yaml > package.json
          yq -y '{overrides}' pnpm-lock.yaml >> pnpm-workspace.yaml
        '';
      };
    in
    stdenv.mkDerivation {
      inherit pname src;
      version = lib.removePrefix "${profile}-" release.version;
      nativeBuildInputs = [
        nodejs
        pnpm
        pnpmConfigHook
        jq
        patchelf
        python3
        yq
      ];
      dontPnpmConfigure = true;
      dontStrip = true;
      dontPatchELF = true;
      dontPatchShebangs = true;
      dontBuild = true;
      installPhase = ''
        runHook preInstall
        export npm_config_nodedir=${nodejs} pnpm_config_nodedir=${nodejs}
        export pnpm_config_offline=true pnpm_config_side_effects_cache=false
        export NARB_DISABLE_NATIVE_CACHE=1
        export LD_LIBRARY_PATH=${
          lib.makeLibraryPath [
            stdenv.cc.cc.lib
            zlib
          ]
        }
        test "$(node -p process.versions.node)" = "$(jq -r .node.version versions.json)"
        test "$(pnpm --version)" = "$(jq -r .pnpm versions.json)"

        installDeps() (
          cd "$1"
          local pnpmDeps=$2
          shift 2
          sed -i '/^storeDir:/d' pnpm-workspace.yaml
          pnpmConfigHook
          if (( $# )); then pnpm rebuild "$@"; fi
          pnpmStripInstallState
        )

        dsh="$out/opt/dsh"
        runtime="$dsh/docker/runtime"
        seed="$dsh/seed/profiles/${profile}"
        mkdir -p "$out/bin" "$dsh"/{docker,seed,profiles,distribution-source}
        cp -r --parents docker/${profile} docker/distribution.patch.yml plugins/forward-auth \
          patches/dsh scripts/runtime scripts/build versions.json package.json pnpm-lock.yaml \
          LICENSE NOTICE README.md README.zh-CN.md docs/{source-build,regulations}.md \
          "$dsh/distribution-source/"
        cp -r plugins "$dsh/"
        cp -r docker/${profile}/runtime "$runtime"
        ln -s docker/runtime "$dsh/runtime"
        ${lib.optionalString (profile == "web") ''
          # This release ships one runtime lock. Web has the same direct
          # dependencies except Tavern's extra sharp pin; freeze the rest.
          yq -y 'del(.importers["."].dependencies.sharp)' docker/tavern/runtime/pnpm-lock.yaml > "$runtime/pnpm-lock.yaml"
        ''}
        installDeps "$runtime" ${runtimeDeps} node-pty koffi @deepseek-ai/dsh-subprocess-local
        modules="$runtime/node_modules"
        rm -rf "$modules/@soulwhisper/dsh-forward-auth"
        cp -r plugins/forward-auth "$modules/@soulwhisper/dsh-forward-auth"
        grep -q session-log-deepseek "$modules/@soulwhisper/dsh-forward-auth/cordis.patch.yml"
        node patches/dsh/patch-host.mjs "$runtime"
        patch -d "$modules/@deepseek-ai/dsh-hmr" -p1 --forward --fuzz=0 < ${./hmr-transaction.patch}
        (cd "$runtime" && node -e 'require("node-addon-require-builtin-linux-x64-gnu")')
        patchelf --set-interpreter ${stdenv.cc.bintools.dynamicLinker} \
          "$modules/@deepseek-ai/libreoffice-kit-linux-x64-glibc/bin/dsoffice"

        cp versions.json "$dsh/"
        cp -r docker/${profile}/profile "$dsh/profiles/${profile}"
        cp docker/distribution.patch.yml "$dsh/profiles/"
        cp -r scripts/runtime "$dsh/scripts"
        cp ${./copy-seed.mjs} "$dsh/scripts/copy-seed.mjs"
        substituteInPlace "$dsh/scripts/materialize-state.mjs" \
          --replace-fail 'constants, cp, mkdir' 'constants, mkdir'
        echo "import { copySeed as cp } from './copy-seed.mjs';" >> "$dsh/scripts/materialize-state.mjs"
        ${prepareProfile}

        # Run the reviewed build helpers under the sandbox prefix. Persist
        # /opt paths, not generation-specific store paths, in mutable profiles.
        for step in materialize-profiles finalize-profile; do
          sed "s|/opt/|$out/opt/|g" "scripts/build/$step.mjs" > "$dsh/scripts/$step.mjs"
        done
        DSH_BUILD_PROFILE=${profile} node "$dsh/scripts/materialize-profiles.mjs"
        sed "s|/opt/|$out/opt/|g" ${
          if profileLock == null then "docker/${profile}/profile/pnpm-lock.yaml" else profileLock
        } > "$seed/pnpm-lock.yaml"
        installDeps "$seed" ${profileDeps} ${lib.optionalString (profile == "web") "ssh2 cpu-features"}
        node "$dsh/scripts/finalize-profile.mjs" "$seed"
        sed -i "s|$out/opt/|/opt/|g" "$seed"/{package.json,pnpm-workspace.yaml,pnpm-lock.yaml}
        echo 'storeDir: /cache/pnpm/store' >> "$seed/pnpm-workspace.yaml"
        while IFS= read -r -d "" link; do
          target=$(readlink "$link")
          ln -sfn "''${target#"$out"}" "$link"
        done < <(find "$out/opt" -type l -lname "$out/opt/*" -print0)
        rm "$dsh/scripts/"{materialize-profiles,finalize-profile}.mjs
        install -Dm644 LICENSE "$out/share/doc/${pname}/LICENSE"
        cp NOTICE "$out/share/doc/${pname}/"
        ln -s "$dsh/scripts/entrypoint.sh" "$out/bin/${pname}"
        chmod +x "$dsh/scripts/entrypoint.sh"
        runHook postInstall
      '';
      doInstallCheck = true;
      installCheckPhase = ''
        runHook preInstallCheck
        (cd "$out/opt/dsh/runtime" && node --expose-internals --input-type=module < ${./check-hmr.mjs})
        runHook postInstallCheck
      '';
      passthru = { inherit nodejs pnpm tools; };
      meta = {
        inherit license;
        mainProgram = pname;
        platforms = [ "x86_64-linux" ];
        homepage = "https://github.com/soulwhisper/dsh-containers/releases/tag/${release.version}";
      };
    };
}
