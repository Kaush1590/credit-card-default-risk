import argparse
import hashlib
from pathlib import Path

def compute_hash(file_path: str | Path, algorithm: str = "md5", chunk_size: int = 8192) -> str:
    path = Path(file_path)
    if not path.is_file():
        raise FileNotFoundError(f"File not found: {path}")

    hasher = hashlib.new(algorithm)
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(chunk_size), b""):
            hasher.update(chunk)
    return hasher.hexdigest()


def generate_checksum_file(
    raw_file: str | Path = "data/raw/default of credit card clients.xls",
    output_file: str | Path = "data/raw/checksum.txt",
) -> dict[str, str]:
    raw_path = Path(raw_file)
    out_path = Path(output_file)

    md5_hex = compute_hash(raw_path, "md5")
    sha256_hex = compute_hash(raw_path, "sha256")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(f"{md5_hex}  {raw_path.name}\n", encoding="utf-8")

    return {"file": raw_path.name, "md5": md5_hex, "sha256": sha256_hex, "saved_to": str(out_path)}


def verify_checksum(
    raw_file: str | Path = "data/raw/default of credit card clients.xls",
    checksum_file: str | Path = "data/raw/checksum.txt",
) -> bool:
    expected_line = Path(checksum_file).read_text(encoding="utf-8").strip()
    expected_md5 = expected_line.split()[0]
    actual_md5 = compute_hash(raw_file, "md5")
    return actual_md5 == expected_md5


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Generate and verify dataset checksums.")
    parser.add_argument("--file", default="data/raw/default of credit card clients.xls", help="Path to raw dataset")
    parser.add_argument("--out", default="data/raw/checksum.txt", help="Path to save checksum.txt")
    args = parser.parse_args()

    result = generate_checksum_file(args.file, args.out)
    print(f"File:     {result['file']}")
    print(f"MD5:      {result['md5']}")
    print(f"SHA-256:  {result['sha256']}")
    print(f"Saved to: {result['saved_to']}")
    print(f"Verified: {verify_checksum(args.file, args.out)}")
