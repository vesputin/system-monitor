#!/usr/bin/env bash
python3 - <<'EOF'
import psutil
import curses
import time
import platform
import os
import subprocess
from datetime import timedelta

def detect_distro():
    try:
        with open("/etc/os-release") as f:
            lines = f.readlines()
        distro_info = {line.split('=')[0]: line.strip().split('=')[1].strip('"') for line in lines if '=' in line}
        return distro_info.get("ID", "unknown").lower(), distro_info.get("PRETTY_NAME", "Unknown Linux")
    except:
        return "unknown", "Unknown Linux"

def get_gpu_info():
    try:
        result = subprocess.run(["lspci"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        for line in result.stdout.splitlines():
            if "VGA compatible controller" in line or "3D controller" in line:
                return line.split(":")[2].strip()
        return "N/A"
    except:
        return "N/A"

def get_socket_temp():
    try:
        temps = psutil.sensors_temperatures()
        for entries in temps.values():
            for entry in entries:
                if any(x in entry.label.lower() for x in ["package id", "tctl", "tdie"]):
                    return f"{entry.label}: {entry.current:.1f}°C"
        return "N/A"
    except:
        return "N/A"

def get_sys_info(pretty_name):
    uname = platform.uname()
    return {
        "Host": os.uname().nodename,
        "OS": pretty_name,
        "Kernel": uname.release,
        "Uptime": str(timedelta(seconds=int(time.time() - psutil.boot_time()))),
        "Shell": os.environ.get("SHELL", "N/A"),
        "Socket Temp": get_socket_temp(),
        "CPU Usage": f"{psutil.cpu_percent()}%",
        "RAM Used": f"{psutil.virtual_memory().percent}%",
        "GPU": get_gpu_info()
    }

def get_top_processes(limit=10):
    procs = []
    for p in psutil.process_iter(['pid', 'name', 'cpu_percent', 'memory_percent']):
        try:
            procs.append(p.info)
        except psutil.NoSuchProcess:
            continue
    return sorted(procs, key=lambda p: p['cpu_percent'], reverse=True)[:limit]

def draw(stdscr):
    _, pretty_name = detect_distro()
    curses.curs_set(0)
    curses.start_color()
    curses.use_default_colors()
    curses.init_pair(1, curses.COLOR_GREEN, -1)
    curses.init_pair(2, curses.COLOR_YELLOW, -1)
    curses.init_pair(3, curses.COLOR_RED, -1)
    curses.init_pair(4, curses.COLOR_CYAN, -1)

    stdscr.nodelay(True)

    # Prime CPU stats
    for p in psutil.process_iter():
        try:
            p.cpu_percent(None)
        except:
            pass

    last_refresh = 0
    sysinfo = {}
    top_procs = []

    try:
        while True:
            now = time.time()
            if now - last_refresh > 2:
                sysinfo = get_sys_info(pretty_name)
                top_procs = get_top_processes()
                last_refresh = now

            stdscr.erase()
            height, width = stdscr.getmaxyx()

            for idx, (k, v) in enumerate(sysinfo.items()):
                if idx + 1 < height:
                    line = f"{k:>12}: {v}"
                    stdscr.addstr(idx + 1, 2, line[:width - 2], curses.color_pair(4))

            header_row = len(sysinfo) + 3
            if header_row + 2 < height:
                stdscr.addstr(header_row, 0, "-" * min(60, width - 1))
                stdscr.addstr(header_row + 1, 0, f"{'PID':>6}  {'Name':<20} {'CPU (%)':>8}  {'MEM (%)':>8}")
                stdscr.addstr(header_row + 2, 0, "-" * min(60, width - 1))

            for i, proc in enumerate(top_procs, start=header_row + 3):
                if i >= height - 2:
                    break
                cpu = proc['cpu_percent']
                mem = proc['memory_percent']
                color = curses.color_pair(1)
                if cpu > 50:
                    color = curses.color_pair(3)
                elif cpu > 20:
                    color = curses.color_pair(2)
                line = f"{proc['pid']:>6}  {proc['name'][:20]:<20} {cpu:>8.1f}  {mem:>8.1f}"
                stdscr.addstr(i, 0, line[:width - 1], color)

            if i + 2 < height:
                stdscr.addstr(i + 2, 0, "Press Ctrl+C to quit.", curses.A_BOLD)

            stdscr.refresh()
            time.sleep(0.1)

    except KeyboardInterrupt:
        pass

curses.wrapper(draw)
EOF

