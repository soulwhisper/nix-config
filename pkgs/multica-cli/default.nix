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
pkgs.unstable.buildGoModule {
  __structuredAttrs = true;
  __darwinAllowLocalNetworking = true;

  inherit (packageData) pname src;
  inherit version;

  sourceRoot = "${packageData.src.name}/server";
  vendorHash = vendorData.multica-cli;

  subPackages = [ "cmd/multica" ];

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-X main.version=${version}"
    "-X main.commit=nixpkg"
    "-X main.date=1970-01-01T00:00:00Z"
  ];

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

  nativeInstallCheckInputs = [ pkgs.versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "CLI for the Multica managed agents platform";
    homepage = "https://multica.ai";
    changelog = "https://github.com/multica-ai/multica/releases/tag/v${version}";
    license = lib.licenses.unfree;
    mainProgram = "multica";
  };
}
