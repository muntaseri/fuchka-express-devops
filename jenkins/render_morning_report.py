#!/usr/bin/env python3
import html
import json
import os
import sys


def grade(value, thresholds):
    if value is None:
        return "F"
    for limit, letter in thresholds:
        if value < limit:
            return letter
    return "F"


def build_report(data):
    cpu = data.get("cpu", {})
    load = cpu.get("load_1m")
    count = cpu.get("cpu_count") or 1
    cpu_pct = (load / count * 100) if load is not None else None
    memory = data.get("memory")
    memory_pct = (
        (1 - memory["available_mb"] / memory["total_mb"]) * 100
        if memory and memory["total_mb"] > 0 else None
    )
    disk_pct = data.get("disk", {}).get("used_percent")
    uptime = data.get("uptime_seconds")
    process_rows = data.get("top_processes", [])
    docker = data.get("docker_ps")
    ports = data.get("open_ports")
    port_count = max(0, len(ports.splitlines()) - 1) if ports else None
    docker_count = max(0, len(docker.splitlines()) - 1) if docker else None
    errors = data.get("errors", [])

    metrics = [
        ("Hostname", html.escape(data.get("hostname") or "unavailable"), "A" if data.get("hostname") else "F"),
        ("Uptime", html.escape(data.get("uptime_human") or "unavailable"), "A" if uptime is not None and uptime >= 86400 else "B" if uptime is not None and uptime >= 3600 else "C" if uptime is not None else "F"),
        ("CPU load", f"{load:.2f} ({cpu_pct:.1f}% of {count} cores)" if load is not None else "unavailable", grade(cpu_pct, [(60, "A"), (75, "B"), (85, "C")])),
        ("Memory", f"{memory_pct:.1f}% used ({memory['used_mb']}/{memory['total_mb']} MiB)" if memory_pct is not None else "unavailable", grade(memory_pct, [(60, "A"), (75, "B"), (85, "C")])),
        ("Root disk", f"{disk_pct}% used" if disk_pct is not None else "unavailable", grade(disk_pct, [(60, "A"), (75, "B"), (85, "C")])),
        ("Top CPU processes", f"{max(0, len(process_rows) - 1)} process rows collected", "A" if len(process_rows) >= 2 else "F"),
        ("Docker containers", f"{docker_count} running", "A" if docker_count and docker_count > 0 else "B" if docker_count == 0 else "F"),
        ("Listening sockets", f"{port_count} sockets", grade(port_count, [(11, "A"), (21, "B"), (51, "C")])),
    ]
    if errors:
        metrics.append(("Collection errors", "<br>".join(html.escape(error) for error in errors), "F"))
    has_failure = any(letter == "F" for _, _, letter in metrics)

    cards = "\n".join(
        f'<tr class="{letter.lower()}"><th>{name}</th><td>{value}</td><td class="grade">{letter}</td></tr>'
        for name, value, letter in metrics
    )
    report = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Fuchka Express morning report</title>
<style>
body{{font:16px system-ui,sans-serif;background:#fff7ed;color:#431407;margin:2rem}}
main{{max-width:900px;margin:auto}}table{{border-collapse:collapse;width:100%;background:white}}
th,td{{border:1px solid #fed7aa;padding:.8rem;text-align:left}}.grade{{font-weight:800;font-size:1.3rem;text-align:center}}
.a{{background:#dcfce7}}.b{{background:#fef9c3}}.c{{background:#ffedd5}}.f{{background:#fee2e2}}
</style></head><body><main><h1>Fuchka Express — Morning Report</h1>
<p>Host: {html.escape(data.get("hostname") or "unavailable")}</p>
<p>Grades: CPU/memory A &lt;60%, B &lt;75%, C &lt;85%; disk A &lt;60%, B &lt;75%, C &lt;85%; any F marks the build unstable.</p>
<table><thead><tr><th>Metric</th><th>Result</th><th>Grade</th></tr></thead><tbody>{cards}</tbody></table>
<h2>free -m</h2><pre>{html.escape(data.get("memory_command", ""))}</pre>
<h2>uptime</h2><pre>{html.escape(data.get("uptime_command", ""))}</pre>
<h2>df -h</h2><pre>{html.escape(data.get("disk", {}).get("command", ""))}</pre>
<h2>Top 5 processes by CPU</h2><pre>{html.escape(chr(10).join(data.get("top_processes", [])[:6]))}</pre>
<h2>docker ps</h2><pre>{html.escape(data.get("docker_ps", ""))}</pre>
<h2>ss -tulpn</h2><pre>{html.escape(data.get("open_ports", ""))}</pre>
</main></body></html>"""
    return report, has_failure


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: render_morning_report.py RAW.json OUTPUT.html")
    os.makedirs(os.path.dirname(sys.argv[2]) or ".", exist_ok=True)
    with open(sys.argv[1], encoding="utf-8") as source:
        metrics = json.load(source)
    report, has_failure = build_report(metrics)
    with open(sys.argv[2], "w", encoding="utf-8") as output:
        output.write(report)
    raise SystemExit(2 if has_failure else 0)
