#!/usr/bin/env python3
"""Build .txt and .pdf alongside a Markdown doc.

Usage: python3 scripts/_build_docs.py docs/FILE.md [docs/OTHER.md ...]

  * .pdf  — markdown -> HTML (tables, fenced code) wrapped in docs/_pdf-style.css,
            rendered with wkhtmltopdf (body #111, dark #1a1d27 code, navy table heads).
  * .txt  — readable plain-text rendering (headings underlined, tables aligned,
            links shown as 'text (url)').
Run from the repo root.
"""
import re, sys, subprocess, tempfile, os
import markdown

STYLE = "docs/_pdf-style.css"


def md_to_pdf(md_path, pdf_path):
    text = open(md_path, encoding="utf-8").read()
    html_body = markdown.markdown(text, extensions=["tables", "fenced_code", "toc", "sane_lists"])
    css = open(STYLE, encoding="utf-8").read()
    html = f"<!doctype html><html><head><meta charset='utf-8'><style>{css}</style></head><body>{html_body}</body></html>"
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as fh:
        fh.write(html); tmp = fh.name
    try:
        subprocess.run(
            ["wkhtmltopdf", "--enable-local-file-access", "--quiet",
             "--encoding", "utf-8", tmp, pdf_path],
            check=True)
    finally:
        os.unlink(tmp)


def _table_to_text(rows):
    # rows: list of lists of cell strings (first row = header, second = separator dropped)
    rows = [r for r in rows if not re.match(r'^\s*:?-{2,}', r[0] or '')]
    widths = []
    for r in rows:
        for i, c in enumerate(r):
            if i >= len(widths): widths.append(0)
            widths[i] = max(widths[i], len(c))
    out = []
    for ri, r in enumerate(rows):
        cells = [c.ljust(widths[i]) for i, c in enumerate(r)]
        out.append("  " + " | ".join(cells).rstrip())
        if ri == 0:
            out.append("  " + "-+-".join("-" * w for w in widths))
    return out


def md_to_txt(md_path, txt_path):
    lines = open(md_path, encoding="utf-8").read().split("\n")
    out, table, in_code = [], [], False
    def flush_table():
        if table:
            out.extend(_table_to_text(table)); out.append(""); table.clear()
    for ln in lines:
        if ln.strip().startswith("```"):
            flush_table(); in_code = not in_code; continue
        if in_code:
            out.append("    " + ln); continue
        if "|" in ln and ln.strip().startswith("|"):
            cells = [_inline(c.strip()) for c in ln.strip().strip("|").split("|")]
            table.append(cells); continue
        flush_table()
        m = re.match(r'^(#{1,6})\s+(.*)$', ln)
        if m:
            title = _inline(m.group(2)); lvl = len(m.group(1))
            out.append(""); out.append(title)
            out.append(("=" if lvl == 1 else "-") * max(3, len(title)))
            continue
        if ln.strip() == "---":
            out.append("-" * 70); continue
        out.append(_inline(ln))
    flush_table()
    open(txt_path, "w", encoding="utf-8").write("\n".join(out).rstrip() + "\n")


def _inline(s):
    s = re.sub(r'\[([^\]]+)\]\(([^)]+)\)', r'\1 (\2)', s)   # links
    s = re.sub(r'\*\*([^*]+)\*\*', r'\1', s)                  # bold
    s = re.sub(r'(?<!\*)\*([^*]+)\*(?!\*)', r'\1', s)          # italic
    s = re.sub(r'`([^`]+)`', r'\1', s)                        # inline code
    return s


if __name__ == "__main__":
    for md in sys.argv[1:]:
        base = md[:-3] if md.endswith(".md") else md
        md_to_txt(md, base + ".txt")
        md_to_pdf(md, base + ".pdf")
        print("built", base + ".txt", "and", base + ".pdf")
