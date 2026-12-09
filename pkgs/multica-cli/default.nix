{
  pkgs,
  lib,
  ...
}:
let
  sourceData = pkgs.callPackage ../_sources/generated.nix { };
  packageData = sourceData.multica-cli;
  vendorData = lib.importJSON ../vendorhash.json;
  version = lib.strings.removePrefix "v" packageData.version;
in
pkgs.buildGoModule {
  inherit (packageData) pname src;
  inherit version;

  sourceRoot = "${packageData.src.name}/server";
  vendorHash = vendorData.multica-cli;

  subPackages = [ "cmd/multica" ];

  env.CGO_ENABLED = 0;

  postPatch = ''
    substituteInPlace cmd/multica/cmd_daemon_stop_completion_unix_test.go \
      --replace-fail 'exec.Command("/bin/sleep", "30")' 'exec.Command("${pkgs.coreutils}/bin/sleep", "30")'
  '';

  nativeBuildInputs = [ pkgs.installShellFiles ];
  nativeCheckInputs = [ pkgs.procps ];

  postInstall = ''
    installShellCompletion --cmd multica \
      --bash <($out/bin/multica completion bash) \
      --zsh <($out/bin/multica completion zsh) \
      --fish <($out/bin/multica completion fish)
  '';

  meta = {
    description = "CLI for the Multica managed agents platform";
    homepage = "https://multica.ai";
    changelog = "https://github.com/multica-ai/multica/releases/tag/v${version}";
    mainProgram = "multica";
  };
}
