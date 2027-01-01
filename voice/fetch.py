"""Download the voice model while the image is built, and refuse a file that isn't the one we tested."""

import hashlib
import pathlib
import urllib.request

BASE = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/"
FILES = {"kokoro-v1.0.onnx": ("kokoro.onnx", "7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5"),
         "voices-v1.0.bin": ("voices.bin", "bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d")}
folder = pathlib.Path("/models")
folder.mkdir(exist_ok=True)
for remote, (name, expected) in FILES.items():
    digest = hashlib.sha256()
    with urllib.request.urlopen(BASE + remote, timeout=60) as source, (folder / name).open("wb") as target:  # noqa: S310  a fixed https address
        while block := source.read(1 << 20):
            digest.update(block)
            target.write(block)
    if digest.hexdigest() != expected:
        raise SystemExit(f"{remote} is not the file we expect.")
