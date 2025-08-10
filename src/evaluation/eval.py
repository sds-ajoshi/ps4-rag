#!/usr/bin/env python3
import argparse, json
from pathlib import Path
import math
from statistics import mean

def dcg(relevances):
    return sum((rel / math.log2(i+2)) for i, rel in enumerate(relevances))

def ndcg_at_k(pred_list, gold_set, k):
    rels = [1 if d in gold_set else 0 for d in pred_list[:k]]
    ideal = sorted(rels, reverse=True)
    denom = dcg(ideal) or 1.0
    return dcg(rels) / denom

def precision_at_k(pred_list, gold_set, k):
    return sum(1 for d in pred_list[:k] if d in gold_set) / max(k,1)

def recall_at_k(pred_list, gold_set, k):
    if not gold_set: return 0.0
    return sum(1 for d in pred_list[:k] if d in gold_set) / len(gold_set)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pred", required=True, help="folder of per-query JSON files")
    ap.add_argument("--gold", required=True, help="gold JSON mapping {query_id: [doc_ids...]}")
    ap.add_argument("--k", type=int, default=10)
    args = ap.parse_args()

    pred_dir = Path(args.pred)
    gold = json.loads(Path(args.gold).read_text(encoding="utf-8"))

    pks, rks, ndcgs = [], [], []
    for qid, gold_docs in gold.items():
        gold_set = set(gold_docs)
        pred_file = pred_dir / f"{qid}.json"
        if not pred_file.exists():
            # treat as empty prediction
            pred = {"response": []}
        else:
            pred = json.loads(pred_file.read_text(encoding="utf-8"))
        pred_list = pred.get("response", [])
        pks.append(precision_at_k(pred_list, gold_set, args.k))
        rks.append(recall_at_k(pred_list, gold_set, args.k))
        ndcgs.append(ndcg_at_k(pred_list, gold_set, args.k))

    P = mean(pks) if pks else 0.0
    R = mean(rks) if rks else 0.0
    N = mean(ndcgs) if ndcgs else 0.0
    score = 0.2*P + 0.5*R + 0.3*N

    print(json.dumps({
        "k": args.k,
        "precision": round(P,4),
        "recall": round(R,4),
        "ndcg": round(N,4),
        "weighted_score": round(score,4)
    }, indent=2))

if __name__ == "__main__":
    main()