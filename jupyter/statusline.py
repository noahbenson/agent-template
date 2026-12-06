#!/usr/bin/env python3
# AI ASSISTANCE NOTICE
# This file was written using an LLM and has not yet been carefully reviewed by a human.
"""Render the Claude Code status line: model name and estimated session spend."""

import json
import os
import sys


def main() -> int:
    try:
        data = json.load(sys.stdin)
    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        print("[unknown] spend n/a")
        return 0
    if not isinstance(data, dict):
        print("[unknown] spend n/a")
        return 0

    model_data = data.get("model")
    if not isinstance(model_data, dict):
        model_data = {}
    model_id = model_data.get("id")
    display_name = model_data.get("display_name")
    model = display_name if display_name and display_name != model_id else None
    model = (
        model
        or os.environ.get("ANTHROPIC_CUSTOM_MODEL_OPTION_NAME")
        or display_name
        or model_id
        or "unknown"
    )

    cost_data = data.get("cost")
    cost_value = cost_data.get("total_cost_usd") if isinstance(cost_data, dict) else None
    if not isinstance(cost_value, (int, float, str)):
        spend = "spend n/a"
    else:
        try:
            cost = float(cost_value)
        except ValueError:
            spend = "spend n/a"
        else:
            if cost == 0:
                spend = "spend $0.00"
            elif cost < 1:
                spend = f"spend ${cost:.4f}"
            else:
                spend = f"spend ${cost:.2f}"

    print(f"[{model}] {spend}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
