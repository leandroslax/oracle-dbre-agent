#!/usr/bin/env python3
import json
import sys
from pathlib import Path


SEVERITY_WEIGHT = {
    "critical": 100,
    "warning": 50,
    "info": 10,
    "ok": 0,
}


RUNBOOK_GUIDANCE = {
    "add_datafile": {
        "impact": "Risk of write failures or application errors if the tablespace reaches full capacity.",
        "approval": True,
        "next_steps": [
            "Confirm datafile location and filesystem free space.",
            "Check autoextend and maxsize for existing datafiles.",
            "Generate ALTER TABLESPACE ADD DATAFILE statement for DBA approval.",
            "Validate tablespace usage after execution.",
        ],
    },
    "diagnose_job": {
        "impact": "Scheduled business or maintenance process may be failing.",
        "approval": True,
        "next_steps": [
            "Review DBA_SCHEDULER_JOB_RUN_DETAILS for the full error stack.",
            "Inspect the referenced procedure/package line in the error.",
            "Confirm whether the job is business-critical before changing it.",
        ],
    },
    "rman_failed": {
        "impact": "Recovery point objective may be at risk if there is no recent valid backup.",
        "approval": True,
        "next_steps": [
            "Confirm whether backups are written outside the configured RMAN path.",
            "Run LIST BACKUP SUMMARY in RMAN.",
            "Review backup scheduling and logs.",
            "Do not delete archive logs before backup validity is confirmed.",
        ],
    },
    "listener_down": {
        "impact": "New database connections may fail.",
        "approval": True,
        "next_steps": [
            "Run lsnrctl status.",
            "Check listener log for recent errors.",
            "Start listener only after DBA approval in production-like environments.",
        ],
    },
    "filesystem_full": {
        "impact": "Oracle writes, archive generation, backups, or exports may fail.",
        "approval": True,
        "next_steps": [
            "Confirm mount point and free space.",
            "Identify largest directories.",
            "Do not remove Oracle-managed files without validation.",
        ],
    },
}


def load_json(path: Path, default):
    if not path.exists():
        return default
    with path.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def normalize_findings(findings):
    return sorted(
        findings,
        key=lambda item: (
            -SEVERITY_WEIGHT.get(str(item.get("severity", "")).lower(), 1),
            item.get("check", ""),
            item.get("message", ""),
        ),
    )


def build_recommendation(finding):
    runbook = finding.get("recommended_runbook", "manual_review")
    guidance = RUNBOOK_GUIDANCE.get(
        runbook,
        {
            "impact": "Manual DBA review required.",
            "approval": True,
            "next_steps": ["Review evidence and define a specific runbook."],
        },
    )

    return {
        "check": finding.get("check"),
        "sid": finding.get("sid"),
        "severity": finding.get("severity"),
        "summary": finding.get("message"),
        "probable_impact": guidance["impact"],
        "recommended_runbook": runbook,
        "requires_approval": bool(finding.get("requires_approval", guidance["approval"])),
        "auto_execute": False,
        "next_steps": guidance["next_steps"],
    }


def write_action_plan(path: Path, metrics, recommendations):
    lines = []
    lines.append("# Oracle DBRE Action Plan")
    lines.append("")
    lines.append(f"Run ID: {metrics.get('run_id', 'unknown')}")
    lines.append(f"Client: {metrics.get('client', 'unknown')}")
    lines.append(f"Environment: {metrics.get('environment', 'unknown')}")
    lines.append(f"Host: {metrics.get('hostname_actual', metrics.get('hostname_expected', 'unknown'))}")
    lines.append(f"SID: {metrics.get('oracle_sid', 'unknown')}")
    lines.append("")
    lines.append("Mode: recommendation only. No corrective action is executed automatically.")
    lines.append("")

    if not recommendations:
        lines.append("## Summary")
        lines.append("")
        lines.append("No findings were detected by the collector.")
    else:
        lines.append("## Priority Findings")
        lines.append("")
        for idx, rec in enumerate(recommendations, 1):
            lines.append(f"### {idx}. {str(rec['severity']).upper()} - {rec['check']}")
            lines.append("")
            lines.append(f"- Summary: {rec['summary']}")
            lines.append(f"- Impact: {rec['probable_impact']}")
            lines.append(f"- Runbook: {rec['recommended_runbook']}")
            lines.append(f"- Requires approval: {str(rec['requires_approval']).lower()}")
            lines.append("- Next steps:")
            for step in rec["next_steps"]:
                lines.append(f"  - {step}")
            lines.append("")

    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main(argv):
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[1]
    latest = root / "output" / "latest"
    metrics_path = latest / "metrics.json"
    findings_path = latest / "findings.json"
    recommendations_path = latest / "recommendations.json"
    action_plan_path = latest / "action_plan.md"

    metrics = load_json(metrics_path, {})
    findings = normalize_findings(load_json(findings_path, []))
    recommendations = [build_recommendation(item) for item in findings]

    payload = {
        "run_id": metrics.get("run_id", "unknown"),
        "mode": "RECOMMEND_APPROVAL",
        "auto_execute": False,
        "recommendation_count": len(recommendations),
        "recommendations": recommendations,
    }

    recommendations_path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    write_action_plan(action_plan_path, metrics, recommendations)
    print(f"Wrote {recommendations_path}")
    print(f"Wrote {action_plan_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
