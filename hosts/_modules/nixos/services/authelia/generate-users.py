import json
import os
from pathlib import Path

from argon2 import PasswordHasher, Type

credentials = Path(os.environ["CREDENTIALS_DIRECTORY"])
lines = (credentials / "password").read_bytes().splitlines()
if len(lines) != 1 or not lines[0] or b"\0" in lines[0]:
    raise SystemExit("Authelia requires a single nonempty password line")

admin = {
    "displayname": "Admin",
    "password": PasswordHasher(type=Type.ID).hash(lines[0]),
}
with (Path(os.environ["RUNTIME_DIRECTORY"]) / "users.yml").open("w") as users:
    json.dump({"users": {"admin": admin}}, users)
