#!/usr/bin/env python3
import json
import os
import socket
import subprocess
import time


def command(args):
    try:
        result = subprocess.run(args, check=True, capture_output=True, text=True, timeout=20)
        return result.stdout.strip(), None
    except (OSError, subprocess.SubprocessError) as error:
        return "", f"{' '.join(args)}: {error}"


def collect():
    errors = []

    def run(args):
        output, error = command(args)
        if error:
            errors.append(error)
        return output

    try:
        uptime_seconds = float(open("/proc/uptime", encoding="utf-8").read().split()[0])
    except (OSError, ValueError, IndexError) as error:
        uptime_seconds = None
        errors.append(f"/proc/uptime: {error}")

    free_output = run(["free", "-m"])
    memory = None
    for line in free_output.splitlines():
        if line.startswith("Mem:"):
            fields = line.split()
            if len(fields) >= 7:
                memory = {"total_mb": int(fields[1]), "used_mb": int(fields[2]), "available_mb": int(fields[6])}
            break
    if memory is None:
        errors.append("Could not parse free -m output.")

    disk_output = run(["df", "-h"])
    disk_percent = None
    disk_lines = disk_output.splitlines()
    if len(disk_lines) > 1:
        for line in disk_lines[1:]:
            fields = line.split()
            if fields and fields[-1] == "/":
                try:
                    disk_percent = int(fields[-2].rstrip("%"))
                except (ValueError, IndexError):
                    errors.append("Could not parse root filesystem usage from df -h output.")
                break
        if disk_percent is None and not any("df -h" in error for error in errors):
            errors.append("Could not find root filesystem in df -h output.")

    try:
        load_1m = os.getloadavg()[0]
    except OSError as error:
        load_1m = None
        errors.append(f"Load average unavailable: {error}")

    processes = run(["ps", "-eo", "pid,comm,%cpu,%mem", "--sort=-%cpu"])
    process_lines = processes.splitlines()
    top_processes = process_lines[:6] if process_lines else []
    uptime_command = run(["uptime"])
    docker_ps, docker_error = command(["docker", "ps"])
    if docker_error:
        errors.append(docker_error)
    ports = run(["ss", "-tulpn"])

    return {
        "hostname": socket.gethostname(),
        "uptime_seconds": uptime_seconds,
        "uptime_human": time.strftime("%d days, %H:%M:%S", time.gmtime(uptime_seconds)) if uptime_seconds is not None else "unavailable",
        "uptime_command": uptime_command,
        "cpu": {"load_1m": load_1m, "cpu_count": os.cpu_count() or 1},
        "memory": memory,
        "memory_command": free_output,
        "disk": {"used_percent": disk_percent, "command": disk_output},
        "top_processes": top_processes,
        "docker_ps": docker_ps,
        "open_ports": ports,
        "errors": errors,
    }


if __name__ == "__main__":
    print(json.dumps(collect(), indent=2))
