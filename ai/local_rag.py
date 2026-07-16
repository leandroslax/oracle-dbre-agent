#!/usr/bin/env python3
# -*- coding: utf-8 -*-
from __future__ import print_function

import argparse
import io
import json
import os
import re
import time

try:
    unicode
except NameError:
    unicode = str


def read_text(path, limit=400000):
    try:
        with io.open(path, "r", encoding="utf-8", errors="ignore") as handle:
            return handle.read(limit)
    except OSError:
        return u""
    except IOError:
        return u""


def write_text(path, text):
    if not isinstance(text, unicode):
        text = text.decode("utf-8", "ignore")
    with io.open(path, "w", encoding="utf-8") as handle:
        handle.write(text)


def extract_section(text, title):
    pattern = r"(?ims)^##\s+" + re.escape(title) + r"\s*(.*?)(?=^##\s+|\Z)"
    match = re.search(pattern, text)
    if not match:
        return ""
    return re.sub(r"\s+", " ", match.group(1)).strip()


def first_line(text, fallback):
    for line in text.splitlines():
        line = line.strip()
        if line and not line.startswith("#") and not line.startswith("```"):
            return line
    return fallback


def compact(text, max_len=420):
    text = re.sub(r"\s+", " ", text or "").strip()
    if len(text) <= max_len:
        return text
    return text[: max_len - 3].rstrip() + "..."


def count_pattern(text, pattern):
    return len(re.findall(pattern, text, flags=re.IGNORECASE | re.MULTILINE))


def collect_corpus(latest_dir, evidence_files):
    chunks = []
    for name in evidence_files:
        path = os.path.join(latest_dir, name)
        content = read_text(path)
        if content:
            chunks.append(u"### FILE: %s\n%s" % (name, content))
    return u"\n".join(chunks)


def keyword_score(corpus, keywords):
    score = 0
    evidence_terms = []
    upper_corpus = corpus.upper()
    for keyword in keywords:
        if keyword.upper() in upper_corpus:
            score += 1
            evidence_terms.append(keyword)
    return score, evidence_terms


def topic_signal(topic_id, corpus):
    if topic_id == "invalid_objects":
        detail_count = count_pattern(corpus, r"^INVALID_OBJECT_DETAIL\|")
        count_match = re.search(r"^INVALID_OBJECTS\|([0-9]+)", corpus, re.MULTILINE)
        invalid_count = int(count_match.group(1)) if count_match else detail_count
        if invalid_count > 0:
            return "Foram encontrados %s objeto(s) invalido(s) fora de SYS/SYSTEM." % invalid_count
        return ""
    if topic_id == "rman_validation":
        bad_match = re.search(r"RMAN_RECENT_BAD_STATUS_COUNT\|([0-9]+)", corpus)
        bad_count = int(bad_match.group(1)) if bad_match else 0
        if bad_count > 0:
            return "RMAN possui %s status ruim recente para revisao." % bad_count
        if re.search(r"rman_(backup_age|path|bad_status)", corpus, re.IGNORECASE):
            return "Finding de RMAN detectado na coleta."
        return ""
    if topic_id == "datapump_validation":
        status_match = re.search(r'"datapump_log_status"\s*:\s*"([^"]+)"', corpus)
        status = status_match.group(1) if status_match else ""
        if status and status.upper() not in ("COMPLETED", "N/A"):
            return "Data Pump com status de log %s." % status
        if re.search(r"datapump_(age|failed_status|unknown_status|log_missing)", corpus, re.IGNORECASE):
            return "Finding de Data Pump detectado na coleta."
        return ""
    if topic_id == "index_review":
        rec_count = count_pattern(corpus, r"^INDEX_RECOMMENDATION\|")
        query_count = count_pattern(corpus, r"^QUERY_REC\|")
        candidate_count = count_pattern(corpus, r"^INDEX_CANDIDATE\|")
        if rec_count or query_count or candidate_count:
            return "%s CREATE INDEX sugerido(s), %s melhoria(s) de query e %s candidato(s) de indice encontrados." % (rec_count, query_count, candidate_count)
        return ""
    if topic_id == "tablespace_capacity":
        if re.search(r"tablespace_usage|filesystem_free", corpus, re.IGNORECASE):
            return "Finding de capacidade em tablespace/filesystem detectado."
        high = 0
        for line in corpus.splitlines():
            if line.startswith("TABLESPACE|"):
                parts = line.split("|")
                if len(parts) > 8:
                    try:
                        if float(parts[8]) >= 85:
                            high += 1
                    except ValueError:
                        pass
        if high:
            return "%s tablespace(s) com uso efetivo acima do limite de atencao." % high
        return ""
    if topic_id == "alert_log_server_errors":
        ora_count = count_pattern(corpus, r"ORA-[0-9]{5}")
        if ora_count:
            return "%s ocorrencia(s) ORA relevante(s) encontradas no alert log/finding." % ora_count
        return ""
    if topic_id == "profile_security":
        risk_count = count_pattern(corpus, r"^PROFILE_RISK\|")
        if risk_count:
            return "%s risco(s) de profile encontrados." % risk_count
        if re.search(r"profile_security", corpus, re.IGNORECASE):
            return "Finding de seguranca de profile detectado."
        return ""
    if topic_id == "jobs_locks":
        if re.search(r"oracle_job_failed", corpus, re.IGNORECASE):
            return "Job Oracle com falha recente detectado."
        if re.search(r"blocking_session", corpus, re.IGNORECASE):
            return "Sessao bloqueante acima do limite detectada."
        return ""
    if topic_id == "production_policy":
        if re.search(r"critical|warning|CREATE INDEX|ALTER TABLESPACE|ALTER PROFILE|INVALID_OBJECT", corpus, re.IGNORECASE):
            return "Politica de producao aplicada para orientar aprovacao e validacao previa."
        return ""
    return ""


def build_context(root_dir, latest_dir):
    index_path = os.path.join(root_dir, "knowledge", "index.json")
    index = json.loads(read_text(index_path) or '{"topics":[]}')
    contexts = []
    for topic in index.get("topics", []):
        corpus = collect_corpus(latest_dir, topic.get("evidence_files", []))
        if not corpus:
            continue
        score, evidence_terms = keyword_score(corpus, topic.get("keywords", []))
        signal = topic_signal(topic.get("id", ""), corpus)
        if not signal and score == 0:
            continue
        source_rel = topic.get("source", "")
        source_path = os.path.join(root_dir, source_rel)
        doc = read_text(source_path)
        guidance = extract_section(doc, "Acao recomendada") or first_line(doc, "Consultar base de conhecimento.")
        validation = extract_section(doc, "Validacao") or "Validar evidencias antes de qualquer acao."
        cause = extract_section(doc, "Causa provavel")
        contexts.append(
            {
                "id": topic.get("id"),
                "title": topic.get("title"),
                "severity": topic.get("severity", "info"),
                "evidence": signal or ("Termos encontrados: " + ", ".join(evidence_terms[:5])),
                "probable_cause": compact(cause, 300),
                "guidance": compact(guidance, 420),
                "validation": compact(validation, 420),
                "source": source_rel,
                "score": score + (3 if signal else 0),
            }
        )
    contexts.sort(key=lambda item: (-item["score"], item["title"] or ""))
    return contexts


def main():
    parser = argparse.ArgumentParser(description="Local deterministic RAG for Oracle DBRE Agent.")
    parser.add_argument("--root", required=True)
    parser.add_argument("--latest", required=True)
    parser.add_argument("--max-items", type=int, default=8)
    args = parser.parse_args()

    root_dir = os.path.abspath(args.root)
    latest_dir = os.path.abspath(args.latest)
    contexts = build_context(root_dir, latest_dir)[: args.max_items]

    out_json = os.path.join(latest_dir, "rag_context.json")
    out_md = os.path.join(latest_dir, "rag_context.md")
    out_pipe = os.path.join(latest_dir, "rag_context.out")

    payload = {
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "mode": "LOCAL_RAG_NO_AI",
        "context_count": len(contexts),
        "contexts": contexts,
    }
    write_text(out_json, json.dumps(payload, ensure_ascii=False, indent=2))

    md_lines = [u"# Base de Conhecimento DBRE", u"", u"Modo: RAG local sem IA externa.", u""]
    pipe_lines = []
    for item in contexts:
        md_lines.extend(
            [
                "## %s" % item["title"],
                "",
                "- Severidade de referencia: %s" % item["severity"],
                "- Evidencia: %s" % item["evidence"],
                "- Causa provavel: %s" % (item["probable_cause"] or "Validar com evidencias coletadas."),
                "- Orientacao: %s" % item["guidance"],
                "- Validacao: %s" % item["validation"],
                "- Fonte: %s" % item["source"],
                "",
            ]
        )
        pipe_lines.append(
            "RAG_CONTEXT|{severity}|{title}|{evidence}|{guidance}|{validation}|{source}".format(
                severity=item["severity"],
                title=(item["title"] or "").replace("|", "/"),
                evidence=(item["evidence"] or "").replace("|", "/"),
                guidance=(item["guidance"] or "").replace("|", "/"),
                validation=(item["validation"] or "").replace("|", "/"),
                source=(item["source"] or "").replace("|", "/"),
            )
        )
    if not contexts:
        md_lines.extend(["Nenhum contexto relevante encontrado nesta coleta.", ""])
    write_text(out_md, "\n".join(md_lines))
    write_text(out_pipe, "\n".join(pipe_lines) + ("\n" if pipe_lines else ""))
    print("Wrote %s" % out_json)
    print("Wrote %s" % out_md)
    print("Wrote %s" % out_pipe)


if __name__ == "__main__":
    main()
