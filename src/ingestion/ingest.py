#!/usr/bin/env python3
import argparse, os, tarfile, json, re
from pathlib import Path
from tqdm import tqdm

# Super-minimal text extractor: treat each file as one "chunk".
# We'll replace with real PDF/HTML/DOCX parsing next.
def quick_extract_text(fp: Path) -> str:
    try:
        # naive read; real version uses unstructured / pypdfium2 / bs4
        return fp.read_text(errors="ignore")
    except Exception:
        return ""

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--tar", required=True, help="Path to TAR with corpus")
    p.add_argument("--out", required=True, help="Output JSONL for chunks")
    args = p.parse_args()

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    raw_dir = Path("data/raw")
    raw_dir.mkdir(parents=True, exist_ok=True)

    # If TAR exists but not extracted, extract
    if Path(args.tar).exists():
        # Only extract if raw_dir looks empty
        if not any(raw_dir.iterdir()):
            print(f"Extracting {args.tar} to {raw_dir} ...")
            with tarfile.open(args.tar) as tf:
                tf.extractall(raw_dir)
    else:
        print(f"[WARN] TAR not found: {args.tar}, proceeding with existing data/raw")

    files = [p for p in raw_dir.rglob("*") if p.is_file()]
    print(f"Found {len(files)} files in data/raw")

    with out.open("w", encoding="utf-8") as fout:
        for fp in tqdm(files, desc="Ingesting"):
            # create a dataset-style doc_id like <relative_path>
            rel = fp.relative_to(raw_dir).as_posix()
            text = quick_extract_text(fp)
            text = re.sub(r"\s+", " ", text).strip()
            if not text:
                continue
            # minimal chunk object
            rec = {
                "doc_id": rel,          # e.g., "corpus/foo/bar.pdf" or "x.html"
                "chunk_id": "0",        # single chunk (replace with real chunking later)
                "section": "body",
                "lang": "en",           # placeholder; we’ll detect later
                "text": text[:8000]     # cap for safety
            }
            fout.write(json.dumps(rec, ensure_ascii=False) + "\n")

    print(f"Wrote chunks to {out}")

if __name__ == "__main__":
    main()