# SOPS-nix secrets

This repository uses sops-nix with age keys. `.sops.yaml` owns creation rules;
host and home modules declare whether a secret belongs to the NixOS or
home-manager activation context. Runtime locations differ between those
contexts, so always consume `config.sops.secrets.<name>.path` instead of assuming
one directory.

Secret values may be bare scalars or multiline env/config fragments. Follow the
consumer's expected shape and `docs/secrets.md`; do not impose a `KEY=value`
wrapper on a consumer that expects a bare value.

## Hard rules

1. Never echo, log, paste, or `cat` decrypted values in chat, diffs, or comments.
2. Edit with `sops <file>` and leave the repository file encrypted. Do not use
   in-place decryption as an editing workflow.
3. Never move a secret out of SOPS for convenience.
4. Pass only the decrypted file's **path** to services and wrappers. Never use
   `builtins.readFile` or string interpolation to place the value in the
   world-readable Nix store.
5. Encrypted diffs and committed history may contain ciphertext only. Never
   bypass the repository's Gitleaks/prek checks; investigate findings and use a
   narrowly scoped allowlist only for demonstrated false positives.

## Add and consume a secret

1. Edit the relevant encrypted file:

   ```bash
   sops <path>/secrets.sops.yaml
   ```

2. Declare the secret in the owning system or home module:

   ```nix
   sops.secrets."<name>" = {
     sopsFile = ./secrets.sops.yaml;
   };
   ```

3. Pass the path to the consumer. The existing Hermes pattern is:

   ```nix
   modules.services.hermes-agent.authFile =
     config.sops.secrets."apps/default/auth".path;
   ```

   Use `EnvironmentFile`, a wrapper argument, or another runtime file consumer
   as appropriate. Do not read the value while evaluating Nix.
4. Build and review the closure. After explicit activation approval, run the
   relevant `just nixos switch {HOST}` or `just darwin switch {HOST}` recipe.
5. Verify the generated path exists and has the expected owner/mode with
   `ls -l <path>`; do not read its contents. Verify the service without printing
   its environment or secret-bearing configuration.

## Rotate

1. Rotate a suspected compromised value at its source first.
2. Update the encrypted file with `sops <file>`.
3. Build, then activate every consuming host through its system `just` recipe;
   home-manager is integrated into that activation.
4. Restart consumers that cache the value, using declared `restartUnits` where
   present. Confirm the original service behavior afterward.
5. Check the staged encrypted diff without exposing plaintext:

   ```bash
   git diff --cached -- '*.sops.*' '*.age'
   ```

Do not rewrite Git history to hide a leak; assume exposed values are harvested.
Rotation and containment take priority.
