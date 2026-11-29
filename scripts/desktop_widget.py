#!/usr/bin/env python3
import os
import json
import subprocess
import tkinter as tk
from tkinter import font

STATUS_FILE = os.path.expanduser("~/.gemini/antigravity-ide/brain/7b8940af-a01b-41d1-badb-1d461495c8fc/site_status.json")

class DesktopWidget:
    def __init__(self):
        self.root = tk.Tk()
        self.root.title("OUTCALL Site Uptime Monitor")
        self.root.configure(bg="#1c2128")
        
        # Explicit Font instances (prevents macOS Tcl font resolution failure)
        self.f_head = font.Font(family="Courier", size=13, weight="bold")
        self.f_status = font.Font(family="Courier", size=20, weight="bold")
        self.f_info = font.Font(family="Courier", size=11, weight="bold")
        
        width = 400
        height = 190
        screen_w = self.root.winfo_screenwidth()
        x = int((screen_w - width) / 2)
        y = 80
        self.root.geometry(f"{width}x{height}+{x}+{y}")
        self.root.resizable(False, False)
        
        # Outer container frame
        self.frame = tk.Frame(self.root, bg="#1c2128", bd=3, relief="ridge")
        self.frame.pack(fill=tk.BOTH, expand=True, padx=6, pady=6)
        
        # 1. Header Label
        self.lbl_head = tk.Label(
            self.frame, 
            text="[OUTCALL LIVE MONITOR]", 
            font=self.f_head, 
            fg="#58a6ff", 
            bg="#1c2128"
        )
        self.lbl_head.pack(anchor="w", padx=14, pady=(12, 4))
        
        # 2. Main Status Label
        self.lbl_status = tk.Label(
            self.frame, 
            text="ONLINE (200 OK)", 
            font=self.f_status, 
            fg="#3fb950", 
            bg="#1c2128"
        )
        self.lbl_status.pack(anchor="w", padx=14, pady=4)
        
        # 3. Latency & Time Label
        self.lbl_info = tk.Label(
            self.frame, 
            text="Latency: 390 ms | 19:49:14", 
            font=self.f_info, 
            fg="#c9d1d9", 
            bg="#1c2128"
        )
        self.lbl_info.pack(anchor="w", padx=14, pady=(0, 10))
        
        # 4. Action Bar (Open Site Button + URL)
        self.action_bar = tk.Frame(self.frame, bg="#1c2128")
        self.action_bar.pack(fill=tk.X, padx=14, pady=(0, 10))
        
        self.btn_open = tk.Button(
            self.action_bar,
            text=" OPEN SITE ",
            font=self.f_info,
            fg="#ffffff",
            bg="#238636",
            highlightbackground="#238636",
            activebackground="#2ea043",
            activeforeground="#ffffff",
            bd=1,
            command=self.open_site
        )
        self.btn_open.pack(side=tk.LEFT)
        
        self.lbl_url = tk.Label(
            self.action_bar,
            text="benchmarkappsllc.com/demo/",
            font=self.f_info,
            fg="#58a6ff",
            bg="#1c2128"
        )
        self.lbl_url.pack(side=tk.RIGHT, pady=2)
        
        # Bring window to front
        self.root.lift()
        self.root.attributes("-topmost", True)
        self.root.focus_force()
        
        self.update_status()

    def open_site(self):
        try:
            subprocess.run(["open", "https://benchmarkappsllc.com/demo/"], check=False)
        except Exception as e:
            print(f"Error opening site: {e}")

    def update_status(self):
        try:
            if os.path.exists(STATUS_FILE):
                with open(STATUS_FILE, "r") as f:
                    data = json.load(f)
                    
                is_healthy = data.get("is_healthy", True)
                code = data.get("code", 200)
                latency = data.get("latency_ms", 0)
                last = data.get("last_checked", "").split(" ")[-1]
                
                if is_healthy:
                    self.lbl_status.config(text=f"ONLINE ({code} OK)", fg="#3fb950")
                else:
                    self.lbl_status.config(text=f"OFFLINE ({code})", fg="#f85149")
                    
                self.lbl_info.config(text=f"Latency: {latency} ms | {last}")
        except Exception as e:
            print(f"Error updating widget status: {e}")
            
        self.root.after(3000, self.update_status)

    def run(self):
        self.root.mainloop()

if __name__ == "__main__":
    widget = DesktopWidget()
    widget.run()
