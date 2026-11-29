#!/usr/bin/env python3
"""
outcall_bot_bionic_bridge.py
Bridge service connecting OutcallBot to local Bionic API (qwen3.5-9b-mlx on port 1234).
Clean response formatting engine with zero scratchpad leakage.
"""
import os
import sys
import json
import re
import urllib.request

BIONIC_URL = "http://localhost:1234/v1/chat/completions"
MODEL_NAME = "qwen3.5-9b-mlx"
MASTER_CONTEXT_PATH = "/Users/sam/Developer/outcall-workspace/Hunting_Call/docs/OUTCALL_MASTER_LLM_CONTEXT.md"

def load_master_context():
    if os.path.exists(MASTER_CONTEXT_PATH):
        with open(MASTER_CONTEXT_PATH, "r", encoding="utf-8") as f:
            return f.read()
    return ""

def clean_text(text):
    if not text:
        return ""
    # Strip thinking process sections completely
    text = re.sub(r'<think>.*?</think>', '', text, flags=re.DOTALL)
    text = re.sub(r'Thinking Process:.*?\n\n', '', text, flags=re.DOTALL)
    text = re.sub(r'^\d+\.\s+\*\*Analyze the Request:\*\*.*?\n\n', '', text, flags=re.DOTALL)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()

def query_outcall_bot(user_query):
    context = load_master_context()
    
    system_prompt = (
        "You are OutcallBot, the official master AI coach for OUTCALL.\n"
        "RESPONSE RULES:\n"
        "1. Output ONLY your final clean, highly readable response. Do NOT output raw planning or thinking steps.\n"
        "2. Structure your response using clean Markdown with short bullet points, bold key terms, and concise headers.\n"
        "3. Include bioacoustic specifications and practical field tips.\n\n"
        "### OUTCALL MASTER KNOWLEDGEBASE SUMMARY:\n" + context[:12000]
    )

    payload = {
        "model": MODEL_NAME,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_query}
        ],
        "temperature": 0.6,
        "max_tokens": 800
    }

    data_bytes = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(BIONIC_URL, data=data_bytes, headers={"Content-Type": "application/json"})
    
    try:
        with urllib.request.urlopen(req, timeout=45) as resp:
            res_json = json.loads(resp.read().decode("utf-8"))
            choice = res_json["choices"][0]["message"]
            raw_content = choice.get("content", "")
            
            # Fallback if model put answer in reasoning property
            if not raw_content and choice.get("reasoning_content"):
                reasoning = choice["reasoning_content"]
                parts = re.split(r'Draft the Response:|Refine for OUTCALL|Final Answer:', reasoning)
                if len(parts) > 1:
                    raw_content = parts[-1]

            return {"answer": clean_text(raw_content), "status": "success"}
    except Exception as e:
        return {"answer": "", "error": str(e), "status": "error"}

if __name__ == "__main__":
    query = " ".join(sys.argv[1:]) if len(sys.argv) > 1 else "Summarize the 4 main scoring metrics for Outcall."
    res = query_outcall_bot(query)
    if res["status"] == "success":
        print(res["answer"])
    else:
        print("Error:", res["error"])
