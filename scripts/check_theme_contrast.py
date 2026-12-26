# -*- coding: utf-8 -*-
"""Tema token kontrast denetimi (WCAG 2.2 formülü)."""
import re
from pathlib import Path

css = Path(__file__).resolve().parents[1] / "frontend" / "styles.css"
text = css.read_text(encoding="utf-8")
root = text[text.index(":root {"):text.index('[data-theme="dark"]')]
dark = text[text.index('[data-theme="dark"]'):text.index("/* ---------- 2.")]

def tokens(block):
    return dict(re.findall(r"(--[a-z0-9-]+):\s*([^;]+);", block))

L, D = tokens(root), tokens(dark)

def resolve(value, table, depth=0):
    value = value.strip()
    if value.startswith("var(") and depth < 6:
        name = value[4:-1].strip()
        nxt = table.get(name) or L.get(name) or D.get(name) or "#000000"
        return resolve(nxt, table, depth + 1)
    return value if re.fullmatch(r"#[0-9A-Fa-f]{6}", value) else "#000000"

def lum(hexs):
    h = hexs.lstrip("#")
    r, g, b = (int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
    f = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)

def ratio(a, b):
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)

TEXT_PAIRS = [
    ("--color-text-primary", "--color-surface"),
    ("--color-text-primary", "--color-bg"),
    ("--color-text-secondary", "--color-surface"),
    ("--color-text-secondary", "--color-surface-2"),
    ("--color-text-muted", "--color-surface"),
    ("--color-text-muted", "--color-surface-2"),
    ("--color-text-muted", "--color-bg"),
    ("--color-on-accent", "--color-accent"),
    ("--color-on-accent", "--color-accent-hover"),
    ("--color-on-danger", "--color-danger"),
    ("--color-accent-text", "--color-surface"),
    ("--color-danger-text", "--color-surface"),
    ("--color-success", "--color-surface"),
    ("--color-info", "--color-surface"),
    ("--color-warn-text", "--color-warn-bg"),
    ("--color-crit-text", "--color-crit-bg"),
]
UI_PAIRS = [
    ("--color-focus-ring", "--color-surface", 3.0),
    ("--color-focus-ring", "--color-bg", 3.0),
    ("--color-accent", "--color-surface", 3.0),
    ("--color-switch-track", "--color-surface", 3.0),
    ("--color-control-border", "--color-surface", 3.0),
]

fails = []
for theme, table in (("Light", L), ("Dark", D)):
    for a, b in TEXT_PAIRS:
        r = ratio(resolve(table[a], table), resolve(table[b], table))
        if r < 4.5:
            fails.append(f"{theme} {a} / {b} = {r:.2f} < 4.5")
    for a, b, need in UI_PAIRS:
        r = ratio(resolve(table[a], table), resolve(table[b], table))
        if r < need:
            fails.append(f"{theme} {a} / {b} = {r:.2f} < {need}")

total = 2 * (len(TEXT_PAIRS) + len(UI_PAIRS))
print(f"{total - len(fails)}/{total} kontrast çifti geçti")
for f in fails:
    print("FAIL", f)
raise SystemExit(1 if fails else 0)
