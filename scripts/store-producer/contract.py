"""Generic producer contract. No application source, authentication, or signing."""
import argparse
import hashlib
import json
from pathlib import Path
import re

FILES = {
    "Inner": {"StillDock.exe", "StillDockVideo.exe", "StillDockCheckout.dll",
              "skiko-windows-x64.dll", "jnidispatch-x86.dll", "jnidispatch-x64.dll",
              "jnidispatch-arm64.dll"},
    "CheckoutHost": {"StillDockCheckout.exe"},
    "Outer": {"StillDock-Setup.exe"},
    "Verify": set(),
}
PREDECESSORS = {
    "Inner": set(),
    "CheckoutHost": {"Inner"},
    "Outer": {"Inner", "CheckoutHost", "Image"},
    "Verify": {"Outer"},
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(value, length):
    return isinstance(value, str) and re.fullmatch(f"[0-9a-f]{{{length}}}", value) is not None


def load(path):
    def unique(pairs):
        obj = {}
        for key, value in pairs:
            require(key not in obj, "Duplicate JSON field")
            obj[key] = value
        return obj
    return json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique)


def plan(stage, data, require_approved=True):
    require(set(data) == {"stage", "approved", "source", "producerCommit", "sourceRef", "upstream"}, "Wrong plan fields")
    require(data["stage"] == stage and isinstance(data["approved"], bool), "Unexpected stage or approval setting")
    require(not require_approved or data["approved"], "Producer stage has no reviewed approval")
    require(sha(data["source"], 40) and sha(data["producerCommit"], 40), "Missing exact revision pins")
    ref = data["sourceRef"]
    require(isinstance(ref, str) and re.fullmatch(r"[A-Za-z][A-Za-z0-9_./-]{1,120}", ref)
            and not any(x in ref for x in ("..", "//", "@{")), "Invalid reviewed source ref")
    upstream = data["upstream"]
    require(isinstance(upstream, dict) and set(upstream) == PREDECESSORS[stage], "Wrong predecessor inventory")
    for key, item in upstream.items():
        require(isinstance(item, dict) and set(item) == {"run", "workflow", "commit", "ciphertext"}, "Wrong predecessor fields")
        require(type(item["run"]) is int and item["run"] > 0
                and type(item["workflow"]) is int and item["workflow"] > 0
                and sha(item["commit"], 40), "Invalid predecessor run/workflow/commit pin")
        expected = {"StillDock-Store-Image.zip"} if key == "Image" else FILES[key]
        require(set(item["ciphertext"]) == {p + ".gpg" for p in expected}
                and all(sha(h, 64) for h in item["ciphertext"].values()), "Wrong predecessor ciphertext inventory or digest")
    return data


def exact_files(folder, expected_names):
    children = list(folder.iterdir())
    require(len(children) == len(expected_names) and {x.name for x in children} == expected_names, "Unexpected or missing stage file")
    for path in children:
        require(path.is_file() and not path.is_symlink(), "Stage item must be a regular file")
    return children


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def check_ciphertext(folder, pins):
    for path in exact_files(folder, set(pins)):
        require(digest(path) == pins[path.name], "Encrypted predecessor digest mismatch")


def executable_pins(stage, folder, source):
    require(sha(source, 40), "Wrong source pin")
    files = {}
    for path in exact_files(folder, FILES[stage]):
        with path.open("rb") as stream:
            header = stream.read(64)
            require(len(header) == 64 and header[:2] == b"MZ", "Expected a Windows PE file")
            stream.seek(int.from_bytes(header[60:64], "little"))
            require(stream.read(4) == b"PE\0\0", "Expected PE signature")
        files[path.name] = digest(path)
    return {"stage": stage, "source": source, "files": files, "approved": False}


def main():
    parser = argparse.ArgumentParser()
    modes = parser.add_subparsers(dest="mode", required=True)
    valid = modes.add_parser("plan")
    valid.add_argument("stage", choices=FILES)
    valid.add_argument("file", type=Path)
    cipher = modes.add_parser("predecessor")
    cipher.add_argument("stage", choices=FILES)
    cipher.add_argument("key")
    cipher.add_argument("file", type=Path)
    cipher.add_argument("folder", type=Path)
    pending = modes.add_parser("outputs")
    pending.add_argument("stage", choices=FILES)
    pending.add_argument("source")
    pending.add_argument("folder", type=Path)
    args = parser.parse_args()
    if args.mode == "outputs":
        print(json.dumps(executable_pins(args.stage, args.folder, args.source), sort_keys=True))
    else:
        data = plan(args.stage, load(args.file))
        if args.mode == "predecessor":
            check_ciphertext(args.folder, data["upstream"][args.key]["ciphertext"])


if __name__ == "__main__":
    main()
