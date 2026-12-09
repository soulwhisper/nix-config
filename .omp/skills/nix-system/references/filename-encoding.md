# GBK and GB18030 filenames

NixOS hosts here use UTF-8. Files from Chinese Windows or legacy archives may
have GBK/GB18030 filename bytes that are invalid UTF-8. Symptoms include escaped
or replacement characters, `illegal byte sequence`, and tools being unable to
open an apparently present path.

Filename bytes and file contents are separate. DOCX XML is normally UTF-8 even
when its filename is not.

Do not use a host-wide `zh_CN` locale, CJK fonts, or SSH `AcceptEnv`/`SendEnv` as
a fix. They do not convert filename bytes, and a GB18030 locale breaks UTF-8
terminals and JSON.

## Authorization and scope

- Detection and evaluation are read-only. Do not rename merely because an
  invalid name was observed during another task.
- When the user authorizes filename normalization, rename affected entries **in
  place** in their containing directory, not only through a temporary decoded
  path. Process all affected children before their parent directories within
  the authorized directory so mixed legacy names do not remain.
- Only names change; never re-encode the contents. Refuse occupied targets and
  stop on ambiguous decoding rather than guessing.
- Keep the tree quiescent from preview through apply. The batch is not atomic;
  save the plan and output, and reconcile a partial result instead of blindly
  retrying or reversing it.
- Afterward, use the UTF-8 paths and make the rename visible in `ls`,
  `git status`, and any requested PR diff. Do not hide a copy or maintain only
  an in-memory mapping.

## Read-only preview

Run from the explicit containing directory. This walks children before parents
without following directory symlinks and only prints a plan:

```bash
python3 - <<'PY'
import os

for dirpath, dirnames, filenames in os.walk(b'.', topdown=False):
    for name in filenames + dirnames:
        try:
            name.decode('utf-8')
            continue
        except UnicodeDecodeError:
            pass
        path = os.path.join(dirpath, name)
        try:
            target_name = name.decode('gb18030').encode('utf-8')
        except UnicodeDecodeError:
            print(f'UNDECODABLE {path!r}')
            continue
        target = os.path.join(dirpath, target_name)
        print(f'{path!r} -> {target!r}')
PY
```

Check every proposed name against trusted titles, metadata, or the user. Strict
GB18030 decoding does not prove the original encoding.

## Authorized in-place apply

After explicit approval of the directory and previewed changes, use collision
checks and bottom-up renames:

```bash
python3 - <<'PY'
import os

for dirpath, dirnames, filenames in os.walk(b'.', topdown=False):
    for name in filenames + dirnames:
        path = os.path.join(dirpath, name)
        try:
            name.decode('utf-8')
        except UnicodeDecodeError:
            target = os.path.join(dirpath, name.decode('gb18030').encode('utf-8'))
            if os.path.lexists(target):
                raise SystemExit(f'target exists, refusing to overwrite: {target!r}')
            os.rename(path, target)
            print(f'{path!r} -> {target!r}')
PY
```

The `lexists` check includes dangling symlinks but is not an atomic
no-replace operation. Stop if the tree changes or a target appears. If an error
follows earlier renames, inspect source and target bytes and rerun preview only
to reconcile the plan.

## Output and transfers

- Create output filenames from Chinese titles or metadata as UTF-8. Normalize
  legacy names before handing paths to UTF-8-only tools or committing them.
- `rsync --iconv=GB18030,UTF-8` can convert names when explicitly configured;
  `scp` and `sftp` preserve bytes. Convert only with authorization, at the
  source or after transfer, and verify names and file integrity.
- Do not emit GBK filename bytes in new files, archives, or handoffs.
