#!/usr/bin/env python3
import argparse, json
from pathlib import Path
from tqdm import tqdm

from qdrant_client import QdrantClient, models as qm
from opensearchpy import OpenSearch

QDRANT_COLLECTION = "ps4_vec"
OPENSEARCH_INDEX  = "ps4_bm25"

def build_vector_index(jsonl_path: Path):
    client = QdrantClient(host="localhost", port=6333, timeout=60)
    # Create collection (cosine, dim dummy=384 for now; will be 1024 w/ bge-m3)
    try:
        client.recreate_collection(
            collection_name=QDRANT_COLLECTION,
            vectors_config=qm.VectorParams(size=384, distance=qm.Distance.COSINE),
        )
    except Exception as e:
        print("Qdrant create error:", e)

    # Insert minimal vectors (zeros) so retrieval path works; replace with real embeddings later
    import numpy as np
    points = []
    with open(jsonl_path, "r", encoding="utf-8") as f:
        for i, line in enumerate(tqdm(f, desc="Indexing vectors (stub)")):
            rec = json.loads(line)
            vec = np.zeros(384, dtype="float32")  # placeholder
            points.append(
                qm.PointStruct(
                    id=i,
                    vector=vec,
                    payload={
                        "doc_id": rec["doc_id"],
                        "chunk_id": rec["chunk_id"],
                        "section": rec.get("section"),
                        "lang": rec.get("lang"),
                        "text": rec["text"][:2000],
                    },
                )
            )
            if len(points) >= 512:
                client.upsert(QDRANT_COLLECTION, points)
                points = []
    if points:
        client.upsert(QDRANT_COLLECTION, points)
    print("Vector index ready (stub).")

def build_bm25_index(jsonl_path: Path):
    os = OpenSearch(
        hosts=[{"host": "localhost", "port": 9200}],
        http_compress=True,
        use_ssl=False, verify_certs=False,
        ssl_assert_hostname=False, ssl_show_warn=False,
    )
    # Create index
    if os.indices.exists(OPENSEARCH_INDEX):
        os.indices.delete(index=OPENSEARCH_INDEX)
    mapping = {
        "settings": {"index": {"number_of_shards": 1}},
        "mappings": {
            "properties": {
                "doc_id": {"type": "keyword"},
                "chunk_id": {"type": "keyword"},
                "section": {"type": "keyword"},
                "lang": {"type": "keyword"},
                "text": {"type": "text"},
            }
        },
    }
    os.indices.create(index=OPENSEARCH_INDEX, body=mapping)
    # Bulk index
    from itertools import islice
    def gen_actions():
        with open(jsonl_path, "r", encoding="utf-8") as f:
            for line in f:
                rec = json.loads(line)
                yield {"index": {"_index": OPENSEARCH_INDEX}}
                yield {
                    "doc_id": rec["doc_id"],
                    "chunk_id": rec["chunk_id"],
                    "section": rec.get("section"),
                    "lang": rec.get("lang"),
                    "text": rec["text"],
                }
    # naive bulk
    buf = []
    for a in gen_actions():
        buf.append(a)
        if len(buf) >= 2000:
            os.bulk(body=buf); buf=[]
    if buf: os.bulk(body=buf)
    os.indices.refresh(index=OPENSEARCH_INDEX)
    print("BM25 index ready (stub).")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", choices=["bm25","vector","both"], default="both")
    ap.add_argument("--in", dest="inp", required=True, help="chunks.jsonl path")
    args = ap.parse_args()
    p = Path(args.inp)
    if args.engine in ("vector","both"): build_vector_index(p)
    if args.engine in ("bm25","both"):   build_bm25_index(p)

if __name__ == "__main__":
    main()