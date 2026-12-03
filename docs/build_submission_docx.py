"""Build the editable Word documentation for the IT 107 final submission.

Run from the repository root with a Python that has python-docx:
    python docs/build_submission_docx.py
"""

from __future__ import annotations

import os
import re
from datetime import date

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOGO = os.path.join(ROOT, "frontend", "assets", "images", "cabago_logo.png")
OUT = os.path.join(ROOT, "docs", "CabaGo_Final_Project_Documentation.docx")

DOCS = [
    ("Appendix A - System Proposal", "SYSTEM_PROPOSAL.md"),
    ("Appendix B - Threat Model", "THREAT_MODEL.md"),
    ("Design Decisions", "DESIGN_DECISIONS.md"),
    ("Privacy Note", "PRIVACY_NOTE.md"),
    ("Error Message Mapping", "ERROR_MESSAGE_MAPPING.md"),
    ("Appendix C - Development Journal", "DEVELOPMENT_JOURNAL.md"),
    ("Motion System (supporting note)", "MOTION_SYSTEM.md"),
]

GREEN = RGBColor(0x1F, 0x5B, 0x1B)
INK = RGBColor(0x2B, 0x2B, 0x2B)
MUTED = RGBColor(0x6B, 0x6B, 0x6B)


def shade(cell, fill: str) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:fill"), fill)
    tc_pr.append(shd)


def repeat_header(row) -> None:
    tr_pr = row._tr.get_or_add_trPr()
    header = OxmlElement("w:tblHeader")
    header.set(qn("w:val"), "true")
    tr_pr.append(header)


def add_page_number(paragraph) -> None:
    run = paragraph.add_run()
    fld_begin = OxmlElement("w:fldChar")
    fld_begin.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText")
    instr.set(qn("xml:space"), "preserve")
    instr.text = "PAGE"
    fld_end = OxmlElement("w:fldChar")
    fld_end.set(qn("w:fldCharType"), "end")
    run._r.append(fld_begin)
    run._r.append(instr)
    run._r.append(fld_end)


def add_inline(paragraph, text: str, size: float | None = None) -> None:
    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r"\1 (\2)", text)
    tokens = re.split(r"(\*\*.+?\*\*|`[^`]+`|\*[^*]+\*)", text)
    for token in tokens:
        if not token:
            continue
        if token.startswith("**") and token.endswith("**"):
            run = paragraph.add_run(token[2:-2])
            run.bold = True
        elif token.startswith("`") and token.endswith("`"):
            run = paragraph.add_run(token[1:-1])
            run.font.name = "Consolas"
            run.font.size = Pt(size or 8.5)
        elif token.startswith("*") and token.endswith("*") and len(token) > 2:
            run = paragraph.add_run(token[1:-1])
            run.italic = True
        else:
            run = paragraph.add_run(token)
        if size:
            run.font.size = Pt(size)


def add_markdown_table(doc: Document, rows: list[list[str]]) -> None:
    if not rows:
        return
    widths = max(len(r) for r in rows)
    table = doc.add_table(rows=len(rows), cols=widths)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = True
    for r_idx, row in enumerate(rows):
        for c_idx in range(widths):
            cell = table.cell(r_idx, c_idx)
            cell.text = ""
            paragraph = cell.paragraphs[0]
            add_inline(paragraph, row[c_idx] if c_idx < len(row) else "", size=8.5)
            if r_idx == 0:
                for run in paragraph.runs:
                    run.bold = True
                shade(cell, "E8F0E4")
    repeat_header(table.rows[0])


def add_code_block(doc: Document, lines: list[str]) -> None:
    paragraph = doc.add_paragraph(style="No Spacing")
    paragraph.paragraph_format.left_indent = Inches(0.15)
    paragraph.paragraph_format.space_before = Pt(2)
    paragraph.paragraph_format.space_after = Pt(6)
    for i, line in enumerate(lines):
        run = paragraph.add_run(line)
        run.font.name = "Consolas"
        run.font.size = Pt(8.5)
        if i < len(lines) - 1:
            run.add_break()
    p_pr = paragraph._p.get_or_add_pPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:fill"), "F3F3F1")
    p_pr.append(shd)


def parse_markdown(doc: Document, path: str) -> None:
    with open(path, encoding="utf-8") as handle:
        lines = handle.read().splitlines()

    i = 0
    paragraph_lines: list[str] = []

    def flush_paragraph() -> None:
        nonlocal paragraph_lines
        if not paragraph_lines:
            return
        text = " ".join(line.strip() for line in paragraph_lines).strip()
        paragraph_lines = []
        if not text:
            return
        p = doc.add_paragraph()
        p.paragraph_format.space_after = Pt(4)
        add_inline(p, text)

    while i < len(lines):
        raw = lines[i]
        line = raw.strip()
        if not line:
            flush_paragraph()
            i += 1
            continue

        if line.startswith("```"):
            flush_paragraph()
            code: list[str] = []
            i += 1
            while i < len(lines) and not lines[i].strip().startswith("```"):
                code.append(lines[i])
                i += 1
            add_code_block(doc, code)
            i += 1
            continue

        if line.startswith("|"):
            flush_paragraph()
            table_lines: list[str] = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                table_lines.append(lines[i].strip())
                i += 1
            rows: list[list[str]] = []
            for t_line in table_lines:
                if re.match(r"^\|[\s:|-]+\|$", t_line):
                    continue
                cells = [c.strip() for c in t_line.strip("|").split("|")]
                rows.append(cells)
            add_markdown_table(doc, rows)
            doc.add_paragraph().paragraph_format.space_after = Pt(2)
            continue

        if line.startswith("#"):
            flush_paragraph()
            level = min(len(line) - len(line.lstrip("#")), 3)
            text = line[level:].strip()
            heading = doc.add_heading(text, level=level)
            for run in heading.runs:
                run.font.color.rgb = GREEN if level == 1 else INK
                run.font.name = "Calibri"
            i += 1
            continue

        if line.startswith("- ") or line.startswith("* "):
            flush_paragraph()
            p = doc.add_paragraph(style="List Bullet")
            p.paragraph_format.space_after = Pt(2)
            add_inline(p, line[2:].strip())
            i += 1
            continue

        numbered = re.match(r"^(\d+)\.\s+(.*)$", line)
        if numbered:
            flush_paragraph()
            p = doc.add_paragraph(style="List Number")
            p.paragraph_format.space_after = Pt(2)
            add_inline(p, numbered.group(2))
            i += 1
            continue

        if line.startswith(">"):
            flush_paragraph()
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Inches(0.25)
            p.paragraph_format.space_after = Pt(4)
            p.paragraph_format.space_before = Pt(2)
            add_inline(p, line.lstrip("> ").strip())
            for run in p.runs:
                run.italic = True
                run.font.color.rgb = MUTED
            i += 1
            continue

        if line in ("---", "***", "___"):
            flush_paragraph()
            i += 1
            continue

        paragraph_lines.append(raw)
        i += 1

    flush_paragraph()


def style_document(doc: Document) -> None:
    section = doc.sections[0]
    section.top_margin = Inches(0.8)
    section.bottom_margin = Inches(0.8)
    section.left_margin = Inches(0.85)
    section.right_margin = Inches(0.85)

    normal = doc.styles["Normal"]
    normal.font.name = "Calibri"
    normal.font.size = Pt(10.5)
    normal.font.color.rgb = INK
    normal.paragraph_format.space_after = Pt(4)

    for name, size in (("Heading 1", 18), ("Heading 2", 13.5), ("Heading 3", 11.5)):
        style = doc.styles[name]
        style.font.name = "Calibri"
        style.font.size = Pt(size)
        style.font.bold = True
        style.font.color.rgb = GREEN if name == "Heading 1" else INK
        style.paragraph_format.space_before = Pt(10)
        style.paragraph_format.space_after = Pt(5)

    header = section.header.paragraphs[0]
    header.text = "CabaGo  ·  IT 107 Final Project  ·  Israel Panamogan"
    header.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    for run in header.runs:
        run.font.size = Pt(8)
        run.font.color.rgb = MUTED

    footer = section.footer.paragraphs[0]
    footer.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = footer.add_run("Page ")
    run.font.size = Pt(8)
    run.font.color.rgb = MUTED
    add_page_number(footer)
    for r in footer.runs:
        r.font.size = Pt(8)
        r.font.color.rgb = MUTED


def add_cover(doc: Document) -> None:
    doc.add_paragraph().paragraph_format.space_after = Pt(30)
    logo_p = doc.add_paragraph()
    logo_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    logo_p.add_run().add_picture(LOGO, width=Inches(1.55))

    title = doc.add_paragraph()
    title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = title.add_run("CabaGo")
    run.bold = True
    run.font.size = Pt(38)
    run.font.color.rgb = GREEN
    run.font.name = "Calibri"

    subtitle = doc.add_paragraph()
    subtitle.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = subtitle.add_run("Secure Registration, Authentication and Monitoring System")
    run.font.size = Pt(15)
    run.font.color.rgb = INK

    tag = doc.add_paragraph()
    tag.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = tag.add_run("IT 107 · Information Assurance and Security 1 · Final Laboratory Project")
    run.font.size = Pt(10)
    run.font.color.rgb = MUTED

    doc.add_paragraph().paragraph_format.space_after = Pt(24)

    details = [
        ("Name", "Israel Panamogan"),
        ("Student number", "241-00864"),
        ("D1 / D2", "6 / 4"),
        ("System", "CabaGo - food delivery with secure accounts"),
        ("Submission date", "4 December 2026"),
    ]
    table = doc.add_table(rows=len(details), cols=2)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for idx, (label, value) in enumerate(details):
        table.cell(idx, 0).text = label
        table.cell(idx, 1).text = value
        for run in table.cell(idx, 0).paragraphs[0].runs:
            run.bold = True
        shade(table.cell(idx, 0), "E8F0E4")

    doc.add_page_break()


def add_contents(doc: Document) -> None:
    doc.add_heading("Contents", level=1)
    for idx, (title, _) in enumerate(DOCS, start=1):
        p = doc.add_paragraph()
        p.paragraph_format.space_after = Pt(4)
        p.add_run(f"{idx}.  ").bold = True
        p.add_run(title)
    p = doc.add_paragraph()
    p.add_run("Appendix  ·  ").bold = True
    p.add_run("Test accounts, database dump and submission checklist")

    doc.add_heading("Test accounts for demo day", level=2)
    rows = [
        ["Role", "Username", "Password", "Email inbox"],
        ["Admin", "admin01", "Admin12345", "admin@cabago.ph (no OTP)"],
        ["Customer 1", "customer01", "Customer12345!", "hibikitsukigima+customer1@gmail.com"],
        ["Customer 2", "customer02", "Customer23456!", "hibikitsukigima+customer2@gmail.com"],
        ["Owner", "owner01", "Owner12345", "hibikitsukigima+owner@gmail.com"],
        ["Rider", "rider01", "Rider12345", "hibikitsukigima@gmail.com"],
    ]
    add_markdown_table(doc, rows)
    p = doc.add_paragraph()
    add_inline(
        p,
        "Security answers for the recovery flow: **Rizal Street** (Q5), "
        "**Sinigang** (Q8), **Maria Santos** (Q2). Customer OTP codes arrive "
        "in the Gmail inbox; if SMTP is offline the same code is written to "
        "`backend/outbox/` and returned as `dev_code` in development only.",
    )
    doc.add_page_break()


def add_checklist(doc: Document) -> None:
    doc.add_page_break()
    doc.add_heading("Appendix - Submission checklist", level=1)
    rows = [
        ["Requirement", "Where it is"],
        ["Git repository", "62+ commits from 1 November to 4 December 2026; meaningful messages"],
        ["SQL dump", "`backend/db/cabago_v2_dump.sql` - schema + data, 5+ records in every table named by the guide"],
        ["System Proposal", "Appendix A in this document, with signature block"],
        ["Threat Model", "Appendix B in this document - 20 rows, each mapped to C / I / A"],
        ["Design Decisions", "Every 'Your call' item answered with reasoning"],
        ["Privacy Note", "Personal and sensitive personal information under RA 10173, with purpose"],
        ["Error Message Mapping", "Every core and system field, with the exact message"],
        ["Development Journal", "Five weekly entries, November 1 to December 4"],
        ["Test accounts", "One admin and two customer accounts, listed on the Contents page"],
    ]
    add_markdown_table(doc, rows)
    p = doc.add_paragraph()
    add_inline(
        p,
        "Reminder: `.env` is gitignored; only `.env.example` with fake values is "
        "committed. No real password, SMTP password or JWT secret is in the repository.",
    )


def main() -> None:
    doc = Document()
    style_document(doc)
    doc.core_properties.title = "CabaGo - IT 107 Final Project Documentation"
    doc.core_properties.author = "Israel Panamogan"
    doc.core_properties.subject = "Secure Registration, Authentication and Monitoring System"
    doc.core_properties.keywords = "IT 107, CabaGo, RA 10173, OWASP, security"

    add_cover(doc)
    add_contents(doc)

    for idx, (title, filename) in enumerate(DOCS):
        if idx > 0:
            doc.add_page_break()
        doc.add_heading(title, level=1)
        parse_markdown(doc, os.path.join(ROOT, "docs", filename))

    add_checklist(doc)
    doc.save(OUT)
    print("wrote", OUT, os.path.getsize(OUT), "bytes")


if __name__ == "__main__":
    main()
