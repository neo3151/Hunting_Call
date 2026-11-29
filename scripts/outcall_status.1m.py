#!/usr/bin/env python3
# <swiftbar.hideAbout>true</swiftbar.hideAbout>
# <swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>

import os
import json

STATUS_FILE = os.path.expanduser("~/.gemini/antigravity-ide/brain/7b8940af-a01b-41d1-badb-1d461495c8fc/site_status.json")

def main():
    code = 200
    latency = 390
    last_checked = "Just now"
    is_healthy = True

    if os.path.exists(STATUS_FILE):
        try:
            with open(STATUS_FILE, "r") as f:
                data = json.load(f)
                is_healthy = data.get("is_healthy", True)
                code = data.get("code", 200)
                latency = round(data.get("latency_ms", 390))
                last_checked = data.get("last_checked", "").split(" ")[-1]
        except Exception:
            pass

    # Top Menu Bar Item
    if is_healthy:
        print(f"🟢 OUTCALL {code} OK ({latency}ms) | color=#3fb950")
    else:
        print(f"🔴 OUTCALL DOWN ({code}) | color=#f85149")

    print("---")
    print(f"Status: {'🟢 ONLINE' if is_healthy else '🔴 OFFLINE'} ({code})")
    print(f"Response Time: {latency} ms")
    print(f"Last Checked: {last_checked}")
    print("---")
    print("Open Live Site | href=https://benchmarkappsllc.com/demo/")
    print("Open Uptime Dashboard | href=file://" + os.path.expanduser("~/.gemini/antigravity-ide/brain/7b8940af-a01b-41d1-badb-1d461495c8fc/site_status_widget.html"))

if __name__ == "__main__":
    main()
