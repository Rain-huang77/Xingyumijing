# -*- coding: utf-8 -*-
"""Lead's Markdown -> DOCX -> PDF publisher for the 星屿秘境 design docs.

Usage:
    python mkdocs.py publish --input <md> --outdir <dir> [--title-main ...] [--title-sub ...] [--version ...] [--date ...]
"""
import argparse
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING, WD_TAB_ALIGNMENT, WD_TAB_LEADER
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor, Emu

# ---------------- environment ----------------
PY = sys.executable
NODE = r'D:\deepseek\resources\runtime\primary-runtime\dependencies\node\bin\node.exe'
KIT = r'D:\deepseek\resources\app.asar.unpacked\dsh\node_modules\@deepseek-ai\libreoffice-kit\lib\cli.js'

FONT = 'Microsoft YaHei'
INK = RGBColor(0x1F, 0x2A, 0x37)
NAVY = RGBColor(0x1F, 0x3A, 0x5F)
H3C = RGBColor(0x2B, 0x4C, 0x7E)
GOLD = RGBColor(0xA8, 0x83, 0x4A)
GREY = RGBColor(0x5A, 0x64, 0x72)

PAGE_W = Cm(21.0)
PAGE_H = Cm(29.7)
MARGIN_LR = Cm(2.0)
MARGIN_TB = Cm(2.2)
CONTENT_W = Cm(17.0)


# ---------------- low-level helpers ----------------
def set_run_font(run, size=None, bold=None, color=None, italic=None):
    run.font.name = FONT
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.find(qn('w:rFonts'))
    if rfonts is None:
        rfonts = OxmlElement('w:rFonts')
        rpr.append(rfonts)
    for attr in ('w:ascii', 'w:hAnsi', 'w:eastAsia', 'w:cs'):
        rfonts.set(qn(attr), FONT)
    if size is not None:
        run.font.size = Pt(size)
    if bold is not None:
        run.font.bold = bold
    if italic is not None:
        run.font.italic = italic
    if color is not None:
        run.font.color.rgb = color


def add_runs(p, text, size=None, bold=False, color=None):
    """Support **bold** inline markers."""
    for part in re.split(r'(\*\*.+?\*\*)', text):
        if not part:
            continue
        is_b = part.startswith('**') and part.endswith('**') and len(part) > 4
        run = p.add_run(part[2:-2] if is_b else part)
        set_run_font(run, size=size, bold=(True if is_b else bold), color=color)


def shade(cell, hex_color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement('w:shd')
    shd.set(qn('w:val'), 'clear')
    shd.set(qn('w:color'), 'auto')
    shd.set(qn('w:fill'), hex_color)
    tcPr.append(shd)


def cell_margins(table, top=60, bottom=60, left=90, right=90):
    tblPr = table._tbl.tblPr
    mar = OxmlElement('w:tblCellMar')
    for side, val in (('top', top), ('bottom', bottom), ('left', left), ('right', right)):
        el = OxmlElement('w:' + side)
        el.set(qn('w:w'), str(val))
        el.set(qn('w:type'), 'dxa')
        mar.append(el)
    tblPr.append(mar)


def set_table_borders(table, color='D8DEE6', sz=4):
    tblPr = table._tbl.tblPr
    borders = OxmlElement('w:tblBorders')
    for edge in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
        el = OxmlElement('w:' + edge)
        el.set(qn('w:val'), 'single')
        el.set(qn('w:sz'), str(sz))
        el.set(qn('w:space'), '0')
        el.set(qn('w:color'), color)
        borders.append(el)
    tblPr.append(borders)


def repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement('w:tblHeader')
    el.set(qn('w:val'), 'true')
    trPr.append(el)


def cant_split(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement('w:cantSplit')
    el.set(qn('w:val'), 'true')
    trPr.append(el)


def set_col_widths(table, widths_cm):
    table.autofit = False
    tblPr = table._tbl.tblPr
    layout = OxmlElement('w:tblLayout')
    layout.set(qn('w:type'), 'fixed')
    tblPr.append(layout)
    grid = table._tbl.find(qn('w:tblGrid'))
    if grid is not None:
        for gc, w in zip(grid.findall(qn('w:gridCol')), widths_cm):
            gc.set(qn('w:w'), str(int(Cm(w).twips if hasattr(Cm(w), 'twips') else Cm(w) / 635)))
    for row in table.rows:
        for cell, w in zip(row.cells, widths_cm):
            cell.width = Cm(w)


def section_header_footer(section, title, version):
    section.header.is_linked_to_previous = False
    section.footer.is_linked_to_previous = False
    hp = section.header.paragraphs[0]
    hp.paragraph_format.space_after = Pt(2)
    hp.paragraph_format.tab_stops.add_tab_stop(CONTENT_W, WD_TAB_ALIGNMENT.RIGHT)
    r = hp.add_run('%s  %s' % (title, version))
    set_run_font(r, size=8, color=GREY)
    r2 = hp.add_run('\t星屿秘境项目组')
    set_run_font(r2, size=8, color=GREY)
    # bottom border under header
    pPr = hp._p.get_or_add_pPr()
    pbdr = OxmlElement('w:pBdr')
    bottom = OxmlElement('w:bottom')
    bottom.set(qn('w:val'), 'single')
    bottom.set(qn('w:sz'), '6')
    bottom.set(qn('w:space'), '1')
    bottom.set(qn('w:color'), 'C9D2DC')
    pbdr.append(bottom)
    pPr.append(pbdr)

    fp = section.footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = fp.add_run('第 ')
    set_run_font(r, size=8, color=GREY)
    _page_field(fp)
    r = fp.add_run(' 页')
    set_run_font(r, size=8, color=GREY)


def _page_field(p):
    run = p.add_run()
    set_run_font(run, size=8, color=GREY)
    fld_begin = OxmlElement('w:fldChar')
    fld_begin.set(qn('w:fldCharType'), 'begin')
    instr = OxmlElement('w:instrText')
    instr.set(qn('xml:space'), 'preserve')
    instr.text = ' PAGE '
    fld_sep = OxmlElement('w:fldChar')
    fld_sep.set(qn('w:fldCharType'), 'separate')
    t = OxmlElement('w:t')
    t.text = '1'
    fld_end = OxmlElement('w:fldChar')
    fld_end.set(qn('w:fldCharType'), 'end')
    for el in (fld_begin, instr, fld_sep, t, fld_end):
        run._r.append(el)


def write_md_blocks(doc, blocks, first_h2_no_break):
    used_h2 = False
    for kind, val in blocks:
        if kind == 'h2':
            p = doc.add_paragraph(style='Heading 1')
            if not (first_h2_no_break and not used_h2):
                p.paragraph_format.page_break_before = True
            used_h2 = True
            add_runs(p, val, size=16, bold=True, color=NAVY)
            p.paragraph_format.space_before = Pt(0)
            p.paragraph_format.space_after = Pt(10)
        elif kind == 'h3':
            p = doc.add_paragraph(style='Heading 2')
            add_runs(p, val, size=12.5, bold=True, color=H3C)
            p.paragraph_format.space_before = Pt(12)
            p.paragraph_format.space_after = Pt(4)
        elif kind == 'p':
            p = doc.add_paragraph()
            p.paragraph_format.first_line_indent = Cm(0.74)
            add_runs(p, val, size=10.5)
        elif kind == 'item':
            p = doc.add_paragraph()
            p.paragraph_format.space_before = Pt(8)
            p.paragraph_format.space_after = Pt(3)
            add_runs(p, val, size=11, bold=True, color=NAVY)
        elif kind == 'ul':
            for it in val:
                p = doc.add_paragraph(style='List Bullet')
                p.paragraph_format.left_indent = Cm(0.6)
                p.paragraph_format.first_line_indent = Cm(-0.35)
                p.paragraph_format.space_after = Pt(2)
                add_runs(p, it, size=10.5)
        elif kind == 'ol':
            for it in val:
                p = doc.add_paragraph()
                p.paragraph_format.left_indent = Cm(0.75)
                p.paragraph_format.first_line_indent = Cm(-0.75)
                p.paragraph_format.space_after = Pt(2)
                m = re.match(r'^(\d+)\.\s*(.*)$', it)
                num, text = (m.group(1), m.group(2)) if m else ('1', it)
                r = p.add_run(num + '.  ')
                set_run_font(r, size=10.5, bold=False, color=NAVY)
                add_runs(p, text, size=10.5)
        elif kind == 'table':
            add_table(doc, val)
        elif kind == 'quote':
            add_note(doc, val)
        elif kind == 'h1':
            continue
    return doc


def add_note(doc, lines):
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_col_widths(table, [17.0])
    cell = table.cell(0, 0)
    shade(cell, 'F4F7FB')
    tcPr = cell._tc.get_or_add_tcPr()
    borders = OxmlElement('w:tcBorders')
    left = OxmlElement('w:left')
    left.set(qn('w:val'), 'single')
    left.set(qn('w:sz'), '18')
    left.set(qn('w:space'), '0')
    left.set(qn('w:color'), '1F3A5F')
    borders.append(left)
    tcPr.append(borders)
    cell_margins(table, top=90, bottom=90, left=160, right=120)
    cell.paragraphs[0]._p.getparent().remove(cell.paragraphs[0]._p)
    for line in lines:
        if not line.strip():
            continue
        p = cell.add_paragraph()
        p.paragraph_format.space_after = Pt(2)
        add_runs(p, line, size=9.5, color=GREY)


def add_table(doc, rows):
    parsed = []
    for r in rows:
        cells = [c.strip() for c in r.strip().strip('|').split('|')]
        if all(set(c) <= set('-: ') for c in cells):
            continue
        parsed.append(cells)
    if not parsed:
        return
    ncol = max(len(r) for r in parsed)
    table = doc.add_table(rows=0, cols=ncol)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_table_borders(table)
    cell_margins(table)
    # column widths by content length
    weights = []
    for ci in range(ncol):
        mx = max(len(r[ci]) if ci < len(r) else 0 for r in parsed)
        weights.append(max(6, min(30, mx)))
    total = sum(weights)
    widths = [17.0 * w / total for w in weights]
    widths = [max(1.7, w) for w in widths]
    scale = 17.0 / sum(widths)
    widths = [round(w * scale, 2) for w in widths]
    set_col_widths(table, widths)
    header = table.add_row()
    repeat_header(header)
    for ci in range(ncol):
        cell = header.cells[ci]
        shade(cell, '1F3A5F')
        p = cell.paragraphs[0]
        p.paragraph_format.space_after = Pt(1)
        txt = parsed[0][ci] if ci < len(parsed[0]) else ''
        add_runs(p, txt, size=9, bold=True, color=RGBColor(0xFF, 0xFF, 0xFF))
    for ri, r in enumerate(parsed[1:], start=1):
        row = table.add_row()
        cant_split(row)
        for ci in range(ncol):
            cell = row.cells[ci]
            if ri % 2 == 0:
                shade(cell, 'F5F7FA')
            p = cell.paragraphs[0]
            p.paragraph_format.space_after = Pt(1)
            txt = r[ci] if ci < len(r) else ''
            add_runs(p, txt, size=9)
    # small gap after table
    g = doc.add_paragraph()
    g.paragraph_format.space_after = Pt(2)
    g.paragraph_format.line_spacing = Pt(4)


def make_cover(path, title_main, title_sub, version, date_text):
    from PIL import Image, ImageDraw, ImageFont
    W, H = 1654, 2339
    img = Image.new('RGB', (W, H), (16, 27, 51))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        r = int(16 + (26 - 16) * t)
        g = int(27 + (42 - 27) * t)
        b = int(51 + (74 - 51) * t)
        d.line([(0, y), (W, y)], fill=(r, g, b))
    # star field
    import random
    random.seed(20261025)
    for _ in range(420):
        x, y = random.randint(0, W), random.randint(0, H)
        s = random.choice([1, 1, 1, 2, 2, 3])
        a = random.randint(60, 200)
        d.ellipse([x, y, x + s, y + s], fill=(a + 55, a + 55, min(255, a + 70)))
    # constellation
    pts = [(260, 420), (420, 330), (560, 470), (700, 360), (860, 520), (1020, 430), (1200, 560), (1390, 470)]
    for i in range(len(pts) - 1):
        d.line([pts[i], pts[i + 1]], fill=(198, 165, 110, 160), width=2)
    for (x, y) in pts:
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(226, 196, 140))
    bold = 'C:/Windows/Fonts/msyhbd.ttc'
    reg = 'C:/Windows/Fonts/msyh.ttc'
    f_brand = ImageFont.truetype(reg, 34)
    f_title = ImageFont.truetype(bold, 132)
    f_sub = ImageFont.truetype(bold, 64)
    f_ver = ImageFont.truetype(reg, 40)
    f_meta = ImageFont.truetype(reg, 32)

    def center(text, font, y, fill):
        bbox = d.textbbox((0, 0), text, font=font)
        d.text(((W - (bbox[2] - bbox[0])) / 2 - bbox[0], y), text, font=font, fill=fill)

    center('S T A R   I S L A N D   ·   星 屿 秘 境', f_brand, 250, (176, 190, 214))
    d.line([(330, 780), (1324, 780)], fill=(198, 165, 110), width=3)
    center('《%s》' % title_main, f_title, 860, (240, 244, 250))
    center(title_sub, f_sub, 1060, (222, 214, 196))
    center(version, f_ver, 1200, (206, 176, 120))
    d.line([(560, 1330), (1094, 1330)], fill=(120, 138, 166), width=2)
    center(date_text, f_meta, 1400, (168, 182, 204))
    # bottom
    center('星 屿 秘 境 项 目 组', f_meta, 2020, (170, 184, 206))
    img.save(path, 'PNG')


def add_cover(doc, img_path):
    p = doc.paragraphs[0]
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.line_spacing = 1
    run = p.add_run()
    run.add_picture(img_path, width=PAGE_W, height=PAGE_H)


def add_info_page(doc, title, version, meta_lines, date_text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(30)
    p.paragraph_format.space_after = Pt(16)
    add_runs(p, '文档信息', size=20, bold=True, color=NAVY)
    info = []
    for line in meta_lines:
        m = re.match(r'^([^：:]{1,12})[：:]\s*(.*)$', line)
        if m:
            info.append((m.group(1).strip(), m.group(2).strip()))
    info.append(('版本', version))
    info.append(('发布日期', date_text))
    info.append(('编制', '星屿秘境项目组'))
    table = doc.add_table(rows=0, cols=2)
    set_table_borders(table, color='DCE3EB')
    cell_margins(table)
    set_col_widths(table, [4.2, 12.8])
    for k, v in info:
        row = table.add_row()
        cant_split(row)
        c0, c1 = row.cells
        shade(c0, 'F4F7FB')
        p0 = c0.paragraphs[0]
        p0.paragraph_format.space_after = Pt(1)
        add_runs(p0, k, size=10, bold=True, color=NAVY)
        p1 = c1.paragraphs[0]
        p1.paragraph_format.space_after = Pt(1)
        add_runs(p1, v, size=10)
    # reading guide
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(24)
    p.paragraph_format.space_after = Pt(8)
    add_runs(p, '阅读说明', size=13, bold=True, color=NAVY)
    for line in [
        '本文件为《星屿秘境》v3.1 定稿修订版，落地「双时间线 + 体力共用 + 农场自动化」三条核心规则。',
        '正文叙述设计与规则，具体数值、公式与参数表见《星屿秘境》数值附录 v3.1；两份文档配合阅读。',
        '带 v3.1 标记的条目为本轮新增或修改，历史版本的定案条目保留并在修订说明中标注。',
    ]:
        p = doc.add_paragraph()
        p.paragraph_format.first_line_indent = Cm(0.74)
        add_runs(p, line, size=10)


def add_toc(doc, title, entries, page_map=None):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(18)
    p.paragraph_format.space_after = Pt(18)
    add_runs(p, '目  录', size=20, bold=True, color=NAVY)
    for idx, (num, text) in enumerate(entries):
        p = doc.add_paragraph()
        p.paragraph_format.space_after = Pt(6)
        p.paragraph_format.tab_stops.add_tab_stop(CONTENT_W, WD_TAB_ALIGNMENT.RIGHT, WD_TAB_LEADER.DOTS)
        r = p.add_run(text)
        set_run_font(r, size=11, bold=True, color=INK)
        pageno = str(page_map.get(text, '—')) if page_map else '—'
        r2 = p.add_run('\t' + pageno)
        set_run_font(r2, size=10.5, color=GREY)


def parse_md(path):
    raw = io.open(path, encoding='utf-8').read()
    lines = raw.split('\n')
    title = None
    meta = []
    blocks = []
    i = 0
    n = len(lines)
    while i < n:
        line = lines[i].rstrip()
        s = line.strip()
        if not s:
            i += 1
            continue
        if re.match(r'^-{3,}$', s):
            i += 1
            continue
        if s.startswith('# ') and title is None:
            title = s[2:].strip()
            i += 1
            continue
        if s.startswith('## '):
            blocks.append(('h2', s[3:].strip()))
            i += 1
            continue
        if s.startswith('### '):
            blocks.append(('h3', s[4:].strip()))
            i += 1
            continue
        if s.startswith('|'):
            rows = []
            while i < n and lines[i].strip().startswith('|'):
                rows.append(lines[i].strip())
                i += 1
            blocks.append(('table', rows))
            continue
        if s.startswith('>'):
            q = []
            while i < n and lines[i].strip().startswith('>'):
                q.append(lines[i].strip().lstrip('>').strip())
                i += 1
            if not blocks and not meta:
                meta = q
            else:
                blocks.append(('quote', q))
            continue
        if s.startswith('- '):
            items = []
            while i < n and lines[i].startswith('- '):
                items.append(lines[i][2:].strip())
                i += 1
            blocks.append(('ul', items))
            continue
        if re.match(r'^\d+\.\s', s):
            items = []
            while i < n and re.match(r'^\d+\.\s', lines[i].strip()):
                items.append(lines[i].strip())
                i += 1
            blocks.append(('ol', items))
            continue
        if re.match(r'^\*\*.+\*\*$', s):
            blocks.append(('item', s))
            i += 1
            continue
        para = [s]
        i += 1
        while i < n:
            nxt = lines[i].strip()
            if not nxt or nxt.startswith(('#', '|', '>')) or nxt.startswith('- ') or re.match(r'^\d+\.\s', nxt) or re.match(r'^-{3,}$', nxt):
                break
            para.append(nxt)
            i += 1
        blocks.append(('p', ' '.join(para)))
    return title or '文档', meta, blocks


def split_chapters(blocks):
    chapters = []
    cur = None
    for b in blocks:
        if b[0] == 'h2':
            cur = {'title': b[1], 'blocks': [b]}
            chapters.append(cur)
        else:
            if cur is None:
                cur = {'title': '前言', 'blocks': []}
                chapters.append(cur)
            cur['blocks'].append(b)
    return chapters


def new_doc():
    doc = Document()
    st = doc.styles['Normal']
    st.font.name = FONT
    st.font.size = Pt(10.5)
    rpr = st.element.get_or_add_rPr()
    rfonts = rpr.find(qn('w:rFonts'))
    if rfonts is None:
        rfonts = OxmlElement('w:rFonts')
        rpr.append(rfonts)
    for attr in ('w:ascii', 'w:hAnsi', 'w:eastAsia', 'w:cs'):
        rfonts.set(qn(attr), FONT)
    pf = st.paragraph_format
    pf.line_spacing = 1.6
    pf.space_after = Pt(4)
    for lvl in (1, 2):
        h = doc.styles['Heading %d' % lvl]
        h.font.name = FONT
        h.font.color.rgb = NAVY
        hr = h.element.get_or_add_rPr()
        hrfonts = hr.find(qn('w:rFonts'))
        if hrfonts is None:
            hrfonts = OxmlElement('w:rFonts')
            hr.append(hrfonts)
        for attr in ('w:ascii', 'w:hAnsi', 'w:eastAsia', 'w:cs'):
            hrfonts.set(qn(attr), FONT)
    sec = doc.sections[0]
    sec.page_width = PAGE_W
    sec.page_height = PAGE_H
    sec.left_margin = sec.right_margin = Cm(0)
    sec.top_margin = sec.bottom_margin = Cm(0)
    return doc


def body_section(doc):
    sec = doc.add_section(WD_SECTION.NEW_PAGE)
    sec.page_width = PAGE_W
    sec.page_height = PAGE_H
    sec.left_margin = sec.right_margin = MARGIN_LR
    sec.top_margin = sec.bottom_margin = MARGIN_TB
    sec.header_distance = Cm(1.0)
    sec.footer_distance = Cm(1.0)
    return sec


def run_kit(args):
    p = subprocess.run([NODE, KIT] + args, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if p.returncode != 0:
        raise RuntimeError('kit failed: %s\n%s' % (args, p.stderr[-2000:]))
    return p.stdout


def convert_pdf(docx_path, pdf_path):
    run_kit(['convert', '--input', docx_path, '--output', pdf_path])
    if not os.path.exists(pdf_path) or os.path.getsize(pdf_path) < 1000:
        raise RuntimeError('pdf not created: ' + pdf_path)
    with open(pdf_path, 'rb') as f:
        if f.read(5) != b'%PDF-':
            raise RuntimeError('bad pdf signature: ' + pdf_path)


def page_count(pdf_path, workdir):
    out = run_kit(['render', '--input', pdf_path, '--output-dir', workdir, '--pages', '1'])
    info = json.loads(out.strip().split('\n')[-1])
    return int(info['pageCount'])


def build_document(blocks, meta, title, version, date_text, toc_entries, page_map, cover_png, chapter_only=False):
    doc = new_doc()
    if not chapter_only:
        add_cover(doc, cover_png)
        sec = body_section(doc)
        section_header_footer(sec, title, version)
        add_info_page(doc, title, version, meta, date_text)
        # TOC on its own page
        p = doc.add_paragraph()
        p.paragraph_format.page_break_before = True
        add_toc(doc, title, toc_entries, page_map)
        # body starts on new page
        p = doc.add_paragraph()
        p.paragraph_format.page_break_before = True
        write_md_blocks(doc, blocks, first_h2_no_break=True)
    else:
        sec = body_section(doc)
        section_header_footer(sec, title, version)
        write_md_blocks(doc, blocks, first_h2_no_break=True)
    return doc


def derive_titles(title):
    version = ''
    m = re.search(r'(v\d+(?:\.\d+)?)\s*$', title)
    if m:
        version = m.group(1)
        title = title[:m.start()].strip()
    t = title.replace('《', '').replace('》', '').strip()
    main = t
    sub = '游戏策划案'
    for sep in ('游戏策划案', '数值附录'):
        if sep in t:
            main = t.split(sep)[0].strip()
            sub = sep
            break
    return main, sub, version or 'v1'


def publish(md_path, outdir, date_text, title_main=None, title_sub=None, version=None):
    os.makedirs(outdir, exist_ok=True)
    tmp = os.path.join(outdir, '_tmp')
    os.makedirs(tmp, exist_ok=True)
    title, meta, blocks = parse_md(md_path)
    dm, ds, dv = derive_titles(title)
    title_main = title_main or dm
    title_sub = title_sub or ds
    version = version or dv
    chapters = split_chapters(blocks)
    toc_entries = [(str(i + 1), ch['title']) for i, ch in enumerate(chapters)]
    cover_png = os.path.join(tmp, 'cover.png')
    make_cover(cover_png, title_main, title_sub, version + ' 定稿修订版', date_text)

    # ---- pass 1: front matter pages ----
    front_doc = build_document([], meta, title, version, date_text, toc_entries, None, cover_png)
    front_docx = os.path.join(tmp, 'front.docx')
    front_doc.save(front_docx)
    front_pdf = os.path.join(tmp, 'front.pdf')
    convert_pdf(front_docx, front_pdf)
    front_pages = page_count(front_pdf, os.path.join(tmp, 'r_front'))
    print('[front] pages=%d' % front_pages)

    # ---- pass 2: per chapter page counts ----
    def chapter_pages(ch):
        doc = build_document(ch['blocks'], meta, title, version, date_text, toc_entries, None, cover_png, chapter_only=True)
        p_docx = os.path.join(tmp, 'ch_%s.docx' % abs(hash(ch['title'])))
        doc.save(p_docx)
        p_pdf = os.path.join(tmp, 'ch_%s.pdf' % abs(hash(ch['title'])))
        convert_pdf(p_docx, p_pdf)
        return page_count(p_pdf, os.path.join(tmp, 'r_' + os.path.basename(p_pdf)[:-4]))

    with ThreadPoolExecutor(max_workers=4) as ex:
        counts = list(ex.map(chapter_pages, chapters))
    page_map = {}
    start = front_pages + 1
    for ch, c in zip(chapters, counts):
        page_map[ch['title']] = start
        start += c
    print('[chapters]', counts, 'total body pages=%d' % sum(counts))

    # ---- pass 3: final document ----
    final_doc = build_document(blocks, meta, title, version, date_text, toc_entries, page_map, cover_png)
    stem = os.path.splitext(os.path.basename(md_path))[0]
    final_docx = os.path.join(outdir, stem + '.docx')
    final_doc.save(final_docx)
    final_pdf = os.path.join(outdir, stem + '.pdf')
    convert_pdf(final_docx, final_pdf)
    total = page_count(final_pdf, os.path.join(tmp, 'r_final'))
    expected = front_pages + sum(counts)
    print('[final] pages=%d expected=%d valid=%s' % (total, expected, total == expected))
    print('DOCX', final_docx)
    print('PDF ', final_pdf)
    if total != expected:
        print('WARNING: pagination drift detected; TOC page numbers may be off by', total - expected)
    return final_docx, final_pdf, page_map


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd', choices=['publish'])
    ap.add_argument('--input', required=True)
    ap.add_argument('--outdir', required=True)
    ap.add_argument('--date', default='2026 年 10 月')
    ap.add_argument('--title-main')
    ap.add_argument('--title-sub')
    ap.add_argument('--version')
    a = ap.parse_args()
    publish(a.input, a.outdir, a.date, a.title_main, a.title_sub, a.version)


if __name__ == '__main__':
    main()
