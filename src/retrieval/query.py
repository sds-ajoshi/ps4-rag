#!/usr/bin/env python3
import argparse, csv, json, os
from pathlib import Path
from opensearchpy import OpenSearch

OPENSEARCH_INDEX = "ps4_bm25"

def search_bm25(query: str, k: int = 10):
    oscli = OpenSearch(
        hosts=[{"host": "localhost", "port": 9200}],
        http_compress=True,
        use_ssl=False, verify_certs=False,
        ssl_assert_hostname=False, ssl_show_warn=False,
    )
    body = {"size": k, "query": {"match": {"text": query}}}
    resp = oscli.search(index=OPENSEARCH_INDEX, body=body)
    hits = resp.get("hits", {}).get("hits", [])
    # return distinct doc_ids in rank order
    seen, out = set(), []
    for h in hits:
        doc_id = h["_source"]["doc_id"]
        if doc_id not in seen:
            out.append(doc_id)
            seen.add(doc_id)
            if len(out) >= k: break
    return out

def run_single(query: str, k: int):
    docs = search_bm25(query, k=k)
    print(json.dumps({"query": query, "response": docs}, ensure_ascii=False))

def run_submit(queries_csv: Path, out_dir: Path, k: int):
    out_dir.mkdir(parents=True, exist_ok=True)
    with open(queries_csv, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            qid = row.get("id") or row.get("query_id") or row.get("number") or row.get("idx") or row.get("qno")
            q   = row.get("query") or row.get("question") or row.get("text") or ""
            if not qid: 
                # fall back to line number if no id
                qid = str(reader.line_num - 1)
            resp = search_bm25(q, k=k)
            obj = {"query": q, "response": resp}
            (out_dir / f"{qid}.json").write_text(json.dumps(obj, ensure_ascii=False), encoding="utf-8")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--query", help="single query string")
    ap.add_argument("--queries", help="CSV with header including 'query' and optional 'id'")
    ap.add_argument("--out", help="output dir for submission JSONs")
    ap.add_argument("--k", type=int, default=10)
    ap.add_argument("--submit", action="store_true")
    args = ap.parse_args()

    if args.submit:
        assert args.queries and args.out, "--queries and --out required with --submit"
        run_submit(Path(args.queries), Path(args.out), args.k)
    elif args.query:
        run_single(args.query, args.k)
    else:
        print("Usage: --query 'text' OR --submit --queries data/queries.csv --out out/submission --k 10")

if __name__ == "__main__":
    main()