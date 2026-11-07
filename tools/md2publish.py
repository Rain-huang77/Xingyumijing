#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""md2publish.py — Markdown → Word → PDF 出版流水线（A4 正式文档版式）。

默认版式（无需每次手工调整）：
  * A4，页边距上下 2.2cm / 左右 2.0cm；正文微软雅黑 10.5pt、行距 1.6、段后 4pt
  * 封面：整页深海军蓝 #14213D + 顶部小字 + 主标题 + 副标题 + 金色星线 + 底部项目组/日期
  * 文档信息页：Markdown 头部 `>` 引用块 → 两列表格，下方“本次修订摘要”
  * 目录：H2 一级条目 + H3 二级条目，右对齐点线引导 + 真实页码
  * 页眉（左：文档名 + 版本 / 右：项目组）+ 细横线；页脚居中“第 X 页”（PAGE 域）
  * H2 章前分页；表格深蓝表头白字、斑马纹、细边框、表头跨页重复、行内不断页
  * 整行粗体 → 条目标题；引用块 → 浅灰蓝提示框；列表悬挂缩进

CLI:
  python md2publish.py publish --input <md> --outdir <dir> [--title ...] [--subtitle ...]
                               [--version ...] [--date ...] [--org ...] [--cover-kicker ...]
                               [--verify-chapters]
  python md2publish.py build   --input <md> --output <docx> [...同上]
  python md2publish.py pdf     --input <docx> --output <pdf>

目录页码采用两遍法：先按“带占位目录”的成品导出 PDF，用 LibreOffice 导出的
PDF 大纲（书签）反查每个 H2/H3 的真实绝对页，换算为正文页码后重建第二遍，
再导出一次 PDF 校验页码未漂移；校验不通过会重试，最终仍不稳定则退化为无页码目录
（不保留任何占位符）。另提供 `--verify-chapters`：把每章单独生成 docx 导出 PDF，
用页数累加独立复核 H2 页码。
"""

from __future__ import annotations

import argparse
import copy
import datetime as _dt
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT, WD_TAB_LEADER
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor, Twips

# ---------------------------------------------------------------------------
# 环境（LibreOffice Kit）
# ---------------------------------------------------------------------------
DEFAULT_NODE = r"D:\deepseek\resources\runtime\primary-runtime\dependencies\node\bin\node.exe"
DEFAULT_CLI = (
    r"D:\deepseek\resources\app.asar.unpacked\dsh\node_modules"
    r"\@deepseek-ai\libreoffice-kit\lib\cli.js"
)
NODE = os.environ.get("MD2PUBLISH_NODE", DEFAULT_NODE)
CLI = os.environ.get("MD2PUBLISH_CLI", DEFAULT_CLI)

# ---------------------------------------------------------------------------
# 版式常量
# ---------------------------------------------------------------------------
PAGE_W_CM = 21.0
PAGE_H_CM = 29.7
MARGIN_TOP_CM = 2.2
MARGIN_BOTTOM_CM = 2.2
MARGIN_SIDE_CM = 2.0
TEXT_W_CM = PAGE_W_CM - 2 * MARGIN_SIDE_CM  # 17.0cm

NAVY = "14213D"
NAVY_2 = "1F3A5F"
BLUE_3 = "2B4C7E"
GOLD = "C9A227"
WHITE = "FFFFFF"
LIGHT_BLUE = "A8B8D8"
GRAY_TEXT = "6B7A90"
TIP_BG = "EEF3F9"
TIP_TEXT = "33475B"
ZEBRA = "F5F7FA"
BORDER_GRAY = "D8DEE6"
TABLE_HEAD_BG = NAVY

FONT = "微软雅黑"
FONT_SYMBOL = "Segoe UI Symbol"

CM_TO_TW = 1440.0 / 2.54

# OOXML 子元素顺序（保证 Word/LO 都能正常解析）
PPR_ORDER = [
    "w:pStyle", "w:keepNext", "w:keepLines", "w:pageBreakBefore", "w:framePr",
    "w:widowControl", "w:numPr", "w:suppressLineNumbers", "w:pBdr", "w:shd",
    "w:tabs", "w:suppressAutoHyphens", "w:kinsoku", "w:wordWrap", "w:overflowPunct",
    "w:topLinePunct", "w:autoSpaceDE", "w:autoSpaceDN", "w:bidi", "w:adjustRightInd",
    "w:snapToGrid", "w:spacing", "w:ind", "w:contextualSpacing", "w:mirrorIndents",
    "w:suppressOverlap", "w:jc", "w:textDirection", "w:textAlignment",
    "w:textboxTightWrap", "w:outlineLvl", "w:divId", "w:cnfStyle", "w:rPr",
    "w:sectPr", "w:pPrChange",
]
TBLPR_ORDER = [
    "w:tblStyle", "w:tblpPr", "w:tblOverlap", "w:bidiVisual",
    "w:tblStyleRowBandSize", "w:tblStyleColBandSize", "w:tblW", "w:jc",
    "w:tblCellSpacing", "w:tblInd", "w:tblBorders", "w:shd", "w:tblLayout",
    "w:tblCellMar", "w:tblLook", "w:tblCaption", "w:tblDescription", "w:tblPrChange",
]
TRPR_ORDER = [
    "w:cnfStyle", "w:divId", "w:gridBefore", "w:gridAfter", "w:wBefore",
    "w:wAfter", "w:cantSplit", "w:trHeight", "w:tblHeader", "w:tblCellSpacing",
    "w:jc", "w:hidden", "w:ins", "w:del", "w:trPrChange",
]
TCPR_ORDER = [
    "w:cnfStyle", "w:tcW", "w:gridSpan", "w:hMerge", "w:vMerge", "w:tcBorders",
    "w:shd", "w:noWrap", "w:tcMar", "w:textDirection", "w:tcFitText", "w:vAlign",
    "w:hideMark", "w:headers", "w:cellIns", "w:cellDel", "w:cellMerge",
    "w:tcPrChange",
]
RPR_ORDER = [
    "w:rStyle", "w:rFonts", "w:b", "w:bCs", "w:i", "w:iCs", "w:caps",
    "w:smallCaps", "w:strike", "w:dstrike", "w:outline", "w:shadow", "w:emboss",
    "w:imprint", "w:noProof", "w:snapToGrid", "w:vanish", "w:webHidden",
    "w:color", "w:spacing", "w:w", "w:kern", "w:position", "w:sz", "w:szCs",
    "w:highlight", "w:u", "w:effect", "w:bdr", "w:shd", "w:fitText",
    "w:vertAlign", "w:rtl", "w:cs", "w:em", "w:lang", "w:eastAsianLayout",
    "w:specVanish", "w:oMath",
]
SECTPR_ORDER = [
    "w:headerReference", "w:footerReference", "w:footnotePr", "w:endnotePr",
    "w:type", "w:pgSz", "w:pgMar", "w:paperSrc", "w:pgBorders", "w:lnNumType",
    "w:pgNumType", "w:cols", "w:formProt", "w:vAlign", "w:noEndnote",
    "w:titlePg", "w:textDirection", "w:bidi", "w:rtlGutter", "w:docGrid",
    "w:printerSettings", "w:sectPrChange",
]


# ---------------------------------------------------------------------------
# XML 小工具
# ---------------------------------------------------------------------------
def _insert(parent, el, order):
    """按 OOXML schema 顺序插入子元素。"""
    name = el.tag.split("}")[-1]
    tag = "w:" + name
    if tag not in order:
        parent.append(el)
        return el
    idx = order.index(tag)
    parent.insert_element_before(el, *order[idx + 1:])
    return el


def _set_shading(ppr, fill):
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), fill)
    _insert(ppr, shd, PPR_ORDER)


def _set_para_borders(ppr, sides):
    """sides: {'left': (sz_eighths, color, space_pt), ...}"""
    pbrd = OxmlElement("w:pBdr")
    for side in ("top", "left", "bottom", "right"):
        if side not in sides:
            continue
        sz, color, space = sides[side]
        el = OxmlElement("w:" + side)
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), str(sz))
        el.set(qn("w:space"), str(space))
        el.set(qn("w:color"), color)
        pbrd.append(el)
    if len(pbrd):
        _insert(ppr, pbrd, PPR_ORDER)


def _set_exact_line(ppr, twips):
    sp = OxmlElement("w:spacing")
    sp.set(qn("w:before"), "0")
    sp.set(qn("w:after"), "0")
    sp.set(qn("w:line"), str(int(twips)))
    sp.set(qn("w:lineRule"), "exact")
    _insert(ppr, sp, PPR_ORDER)


def _force_fonts(rfonts, name):
    for attr in ("asciiTheme", "hAnsiTheme", "eastAsiaTheme", "cstheme"):
        key = qn("w:" + attr)
        if key in rfonts.attrib:
            del rfonts.attrib[key]
    rfonts.set(qn("w:ascii"), name)
    rfonts.set(qn("w:hAnsi"), name)
    rfonts.set(qn("w:eastAsia"), FONT)
    rfonts.set(qn("w:cs"), name)


def style_run(run, size=10.5, bold=False, color=None, font=FONT, spacing=None):
    """设置 run 字体：显式写入 w:eastAsia，标题不继承 Word 默认蓝。"""
    run.font.size = Pt(size)
    run.font.bold = bold
    if color:
        run.font.color.rgb = RGBColor.from_string(color)
    else:
        run.font.color.rgb = RGBColor(0, 0, 0)
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        _insert(rpr, rfonts, RPR_ORDER)
    _force_fonts(rfonts, font)
    if spacing is not None:
        sp = OxmlElement("w:spacing")
        sp.set(qn("w:val"), str(int(spacing)))
        _insert(rpr, sp, RPR_ORDER)


def style_paragraph(p, size=10.5, bold=False, color=None, font=FONT):
    """整段默认字符格式（为段落标记/空段落提供字体信息）。"""
    ppr = p._p.get_or_add_pPr()
    rpr = ppr.find(qn("w:rPr"))
    if rpr is None:
        rpr = OxmlElement("w:rPr")
        _insert(ppr, rpr, PPR_ORDER)
    sz = OxmlElement("w:sz")
    sz.set(qn("w:val"), str(int(size * 2)))
    _insert(rpr, sz, RPR_ORDER)
    if bold:
        b = OxmlElement("w:b")
        _insert(rpr, b, RPR_ORDER)
    if color:
        c = OxmlElement("w:color")
        c.set(qn("w:val"), color)
        _insert(rpr, c, RPR_ORDER)
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        _insert(rpr, rfonts, RPR_ORDER)
    _force_fonts(rfonts, font)


# ---------------------------------------------------------------------------
# Markdown 解析
# ---------------------------------------------------------------------------
WIDE_RE = re.compile(r"[\u1100-\u115F\u2E80-\uA4CF\uAC00-\uD7A3\uF900-\uFAFF"
                     r"\uFE30-\uFE4F\uFF00-\uFF60\uFFE0-\uFFE6]")


def display_width(text):
    """东亚宽字符按 2 计、半角按 1 计的显示宽度。"""
    return sum(2 if WIDE_RE.match(ch) else 1 for ch in text)


def parse_inline(text):
    """解析 **粗体**，返回 [(text, bold), ...]。"""
    runs = []
    pos = 0
    for m in re.finditer(r"\*\*(.+?)\*\*", text):
        if m.start() > pos:
            runs.append((text[pos:m.start()], False))
        runs.append((m.group(1), True))
        pos = m.end()
    if pos < len(text):
        runs.append((text[pos:], False))
    if not runs:
        runs = [(text, False)]
    return runs


def plain_text(runs):
    return "".join(t for t, _ in runs)


def _is_table_delimiter(line):
    s = line.strip()
    if "-" not in s:
        return False
    return re.fullmatch(r"\|?[\s:|-]*\|?", s) is not None


def _parse_table_row(line):
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|"):
        s = s[:-1]
    return [cell.strip() for cell in s.split("|")]


class Model:
    def __init__(self):
        self.source = ""
        self.h1 = ""
        self.title = ""
        self.version = ""
        self.nature = ""
        self.info = []          # [(key, value)]
        self.blocks = []        # block dict 列表
        self.headings = []      # [{'block_index', 'kind', 'text'}]
        self.chapters = []      # [(h2_block_index, end_block_index)]
        self.date = ""
        self.org = ""
        self.kicker = ""
        self.subtitle = ""

    # ---- 便捷属性 -------------------------------------------------------
    @property
    def project(self):
        m = re.search(r"《(.+?)》", self.h1 or self.title)
        return m.group(1) if m else ""

    @property
    def doc_name(self):
        if self.version and self.version not in self.h1:
            return f"{self.h1} {self.version}"
        return self.h1 or self.title


def parse_md(path):
    model = Model()
    model.source = os.path.abspath(path)
    with open(path, "r", encoding="utf-8-sig") as fh:
        lines = fh.read().replace("\r\n", "\n").replace("\r", "\n").split("\n")

    i = 0
    while i < len(lines) and not lines[i].strip():
        i += 1
    if i < len(lines) and lines[i].startswith("# "):
        model.h1 = lines[i][2:].strip()
        i += 1

    # 头部 `>` 引用块 → 文档信息；跳过空行与紧随的 ---
    info_lines = []
    while i < len(lines):
        s = lines[i].strip()
        if s.startswith(">"):
            info_lines.append(re.sub(r"^>\s?", "", s))
            i += 1
        elif not s:
            i += 1
        else:
            break
    while i < len(lines) and lines[i].strip() == "---":
        i += 1
    for ln in info_lines:
        m = re.match(r"^([^：:]{1,20})[：:]\s*(.*)$", ln)
        if m:
            model.info.append((m.group(1).strip(), m.group(2).strip()))
        else:
            model.info.append(("说明", ln.strip()))

    blocks = model.blocks

    def add(kind, **kw):
        kw["type"] = kind
        blocks.append(kw)

    while i < len(lines):
        s = lines[i].strip()
        if not s:
            i += 1
            continue
        if s == "---":
            i += 1
            continue
        if s.startswith("### "):
            add("h3", text=s[4:].strip())
            i += 1
            continue
        if s.startswith("## "):
            add("h2", text=s[3:].strip())
            i += 1
            continue
        if s.startswith("# "):
            add("h2", text=s[2:].strip())
            i += 1
            continue
        if s.startswith("|") and i + 1 < len(lines) and _is_table_delimiter(lines[i + 1]):
            rows = []
            j = i
            while j < len(lines) and lines[j].strip().startswith("|"):
                cells = _parse_table_row(lines[j])
                if j == i + 1 and _is_table_delimiter(lines[j]):
                    j += 1
                    continue
                rows.append([parse_inline(c) for c in cells])
                j += 1
            if rows:
                width = max(len(r) for r in rows)
                rows = [r + [(("", False),)] * (width - len(r)) for r in rows]
                add("table", rows=rows, header=True)
            i = j
            continue
        if s.startswith(">"):
            qlines = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                qlines.append(parse_inline(re.sub(r"^>\s?", "", lines[i].strip())))
                i += 1
            add("quote", lines=qlines)
            continue
        if re.match(r"^[-*+]\s+", lines[i]) or re.match(r"^\s*\d+\.\s+", lines[i]):
            items = []
            while i < len(lines):
                raw = lines[i]
                st = raw.strip()
                if not st:
                    break
                mb = re.match(r"^(\s*)[-*+]\s+(.*)$", raw)
                mo = re.match(r"^(\s*)(\d+)\.\s+(.*)$", raw)
                if mb:
                    indent = len(mb.group(1))
                    body = mb.group(2)
                    items.append({
                        "ordered": False, "number": None,
                        "level": 1 if indent >= 2 else 0,
                        "runs": parse_inline(body), "text": body,
                    })
                elif mo:
                    indent = len(mo.group(1))
                    num = int(mo.group(2))
                    body = mo.group(3)
                    items.append({
                        "ordered": True, "number": num,
                        "level": 1 if indent >= 2 else 0,
                        "runs": parse_inline(body), "text": body,
                    })
                else:
                    break
                i += 1
            if items:
                add("list", items=items)
            continue

        runs = parse_inline(s)
        if runs and all(b for _, b in runs):
            add("bold", runs=runs)
        else:
            add("p", runs=runs)
        i += 1

    # 标题拆版本号
    h1 = model.h1
    m = re.match(r"^(.*?)\s+[vV](\d+(?:\.\d+)*)\s*$", h1)
    if m:
        model.title = m.group(1).strip()
        model.version = "v" + m.group(2)
    else:
        model.title = h1 or "正式文档"

    for key, value in model.info:
        if key == "文档性质":
            model.nature = re.split(r"[（(]", value)[0].strip()

    # 标题/章节索引
    for idx, b in enumerate(blocks):
        if b["type"] == "h2":
            model.headings.append({"block_index": idx, "kind": "h2", "text": b["text"]})
        elif b["type"] == "h3":
            model.headings.append({"block_index": idx, "kind": "h3", "text": b["text"]})
    h2_idx = [h["block_index"] for h in model.headings if h["kind"] == "h2"]
    for n, start in enumerate(h2_idx):
        end = h2_idx[n + 1] if n + 1 < len(h2_idx) else len(blocks)
        model.chapters.append((start, end))

    return model


# ---------------------------------------------------------------------------
# LibreOffice Kit 调用
# ---------------------------------------------------------------------------
def _run_kit(args, timeout=300):
    cmd = [NODE, CLI] + args
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8",
                          errors="replace", timeout=timeout)
    return proc


def kit_convert(src, dst):
    proc = _run_kit(["convert", "--input", src, "--output", dst])
    if proc.returncode != 0 or not os.path.exists(dst):
        raise RuntimeError(
            f"LibreOffice 转换失败：{src} -> {dst}\n"
            f"stdout: {proc.stdout[-800:]}\nstderr: {proc.stderr[-800:]}"
        )
    return dst


def kit_page_count(pdf, tmpdir):
    """用 dsoffice render 取 pageCount（同时验证 PDF 可渲染）。"""
    outdir = os.path.join(tmpdir, "render_%d" % _dt.datetime.now().microsecond)
    proc = _run_kit(["render", "--input", pdf, "--output-dir", outdir, "--pages", "1"])
    if proc.returncode != 0:
        raise RuntimeError(f"render 失败：{proc.stderr[-800:]}")
    try:
        data = json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        raise RuntimeError(f"render 输出无法解析：{proc.stdout[:400]}") from exc
    shutil.rmtree(outdir, ignore_errors=True)
    return int(data["pageCount"])


# ---------------------------------------------------------------------------
# PDF 大纲解析（取每个标题的真实页码）
# ---------------------------------------------------------------------------
def _pdf_objects(data):
    objs = {}
    for m in re.finditer(rb"(?<![0-9])(\d+)\s+(\d+)\s+obj\b", data):
        start = m.end()
        end = data.find(b"endobj", start)
        if end < 0:
            continue
        objs.setdefault(int(m.group(1)), data[start:end])
    return objs


def _first_ref(text, pattern):
    m = re.search(pattern, text)
    if not m:
        return None
    return int(m.group(1))


def _decode_pdf_string(raw):
    raw = raw.strip()
    if raw.startswith(b"<"):
        hexstr = re.sub(rb"\s", b"", raw[1:-1])
        try:
            data = bytes.fromhex(hexstr.decode("ascii"))
        except ValueError:
            return ""
        if data[:2] == b"\xfe\xff":
            return data[2:].decode("utf-16-be", "replace")
        if data[:2] == b"\xff\xfe":
            return data[2:].decode("utf-16-le", "replace")
        return data.decode("latin-1", "replace")
    body = raw[1:-1]
    body = re.sub(rb"\\([nrtbf()\\])", lambda m: {
        b"n": b"\n", b"r": b"\r", b"t": b"\t", b"b": b"\b", b"f": b"\f",
        b"(": b"(", b")": b")", b"\\": b"\\"}[m.group(1)], body)
    return body.decode("utf-8", "replace")


def _pdf_page_refs(objs):
    cat = None
    for num, body in objs.items():
        if re.search(rb"/Type\s*/Catalog\b", body):
            cat = num
            break
    if cat is None:
        raise RuntimeError("PDF 中找不到 Catalog")
    pages_ref = _first_ref(objs[cat], rb"/Pages\s+(\d+)\s+\d+\s+R")
    if pages_ref is None:
        raise RuntimeError("PDF 中找不到 Pages")
    refs = []

    def walk(num, depth=0):
        body = objs.get(num)
        if body is None or depth > 30:
            return
        if re.search(rb"/Type\s*/Pages\b", body):
            kids = re.search(rb"/Kids\s*\[(.*?)\]", body, re.S)
            if not kids:
                return
            for km in re.finditer(rb"(\d+)\s+\d+\s+R", kids.group(1)):
                walk(int(km.group(1)), depth + 1)
        elif re.search(rb"/Type\s*/Page\b", body):
            refs.append(num)

    walk(pages_ref)
    if not refs:
        raise RuntimeError("PDF 页树为空")
    return refs


def pdf_outline(pdf_path):
    """返回 (绝对页列表, [(level, title, abs_page), ...])。"""
    with open(pdf_path, "rb") as fh:
        data = fh.read()
    if not data.startswith(b"%PDF-"):
        raise RuntimeError("不是有效 PDF")
    objs = _pdf_objects(data)
    page_refs = _pdf_page_refs(objs)
    page_index = {ref: n + 1 for n, ref in enumerate(page_refs)}
    cat = next((num for num, b in objs.items()
                if re.search(rb"/Type\s*/Catalog\b", b)), None)
    root = _first_ref(objs[cat], rb"/Outlines\s+(\d+)\s+\d+\s+R") if cat else None
    if root is None:
        raise RuntimeError("PDF 无 /Outlines（LibreOffice 未导出书签）")

    entries = []

    def page_from_dest(body):
        ref = _first_ref(body, rb"/Dest\s*\[\s*(\d+)\s+\d+\s+R")
        if ref is None:
            ref = _first_ref(body, rb"/D\s*\[\s*(\d+)\s+\d+\s+R")
        if ref is None:
            indirect = _first_ref(body, rb"/Dest\s+(\d+)\s+\d+\s+R")
            if indirect is not None and indirect in objs:
                ref = _first_ref(objs[indirect], rb"(\d+)\s+\d+\s+R")
        if ref in page_index:
            return page_index[ref]
        return None

    def walk(num, level):
        body = objs.get(num)
        if body is None:
            return
        tm = re.search(rb"/Title\s*(\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f\s]+>)", body, re.S)
        title = _decode_pdf_string(tm.group(1)) if tm else ""
        entries.append((level, title, page_from_dest(body)))
        first = _first_ref(body, rb"/First\s+(\d+)\s+\d+\s+R")
        if first is not None:
            child = first
            seen = set()
            while child is not None and child not in seen:
                seen.add(child)
                walk(child, level + 1)
                child = _first_ref(objs[child], rb"/Next\s+(\d+)\s+\d+\s+R")

    child = _first_ref(objs[root], rb"/First\s+(\d+)\s+\d+\s+R")
    if child is None:
        raise RuntimeError("PDF 大纲为空")
    seen = set()
    while child is not None and child not in seen:
        seen.add(child)
        walk(child, 0)
        child = _first_ref(objs[child], rb"/Next\s+(\d+)\s+\d+\s+R")
    return page_refs, entries


# ---------------------------------------------------------------------------
# DOCX 构建
# ---------------------------------------------------------------------------
def _new_document():
    doc = Document()
    # 文档默认字体（含 eastAsia），防止 Word 中文回落到宋体/主题字体
    styles_el = doc.styles.element
    rpr_default = styles_el.find(qn("w:docDefaults"))
    if rpr_default is not None:
        rpr_el = rpr_default.find(qn("w:rPrDefault"))
        if rpr_el is not None:
            rpr = rpr_el.find(qn("w:rPr"))
            if rpr is not None:
                rf = rpr.find(qn("w:rFonts"))
                if rf is None:
                    rf = OxmlElement("w:rFonts")
                    _insert(rpr, rf, RPR_ORDER)
                _force_fonts(rf, FONT)
    normal = doc.styles["Normal"]
    normal.font.name = FONT
    normal.font.size = Pt(10.5)
    normal.font.color.rgb = RGBColor(0, 0, 0)
    pf = normal.paragraph_format
    pf.line_spacing = 1.6
    pf.space_after = Pt(4)
    pf.space_before = Pt(0)
    nrpr = normal.element.get_or_add_rPr()
    nrf = nrpr.find(qn("w:rFonts"))
    if nrf is None:
        nrf = OxmlElement("w:rFonts")
        _insert(nrpr, nrf, RPR_ORDER)
    _force_fonts(nrf, FONT)
    return doc


def _configure_section(sec, cover=False):
    sec.page_width = Cm(PAGE_W_CM)
    sec.page_height = Cm(PAGE_H_CM)
    if cover:
        for attr in ("top_margin", "bottom_margin", "left_margin", "right_margin",
                     "header_distance", "footer_distance"):
            setattr(sec, attr, Cm(0))
    else:
        sec.top_margin = Cm(MARGIN_TOP_CM)
        sec.bottom_margin = Cm(MARGIN_BOTTOM_CM)
        sec.left_margin = Cm(MARGIN_SIDE_CM)
        sec.right_margin = Cm(MARGIN_SIDE_CM)
        sec.header_distance = Cm(1.0)
        sec.footer_distance = Cm(1.0)


def _restart_page_numbering(sec):
    sectPr = sec._sectPr
    pg = OxmlElement("w:pgNumType")
    pg.set(qn("w:start"), "1")
    _insert(sectPr, pg, SECTPR_ORDER)


def _fold_section_break(doc):
    """把 add_section 产生的空段落折进上一段：封面/前置页不因分节符多出一行。"""
    body = doc.element.body
    paras = body.findall(qn("w:p"))
    if len(paras) < 2:
        return
    brk, prev = paras[-1], paras[-2]
    brk_ppr = brk.find(qn("w:pPr"))
    sect = brk_ppr.find(qn("w:sectPr")) if brk_ppr is not None else None
    if sect is None:
        return
    prev_ppr = prev.find(qn("w:pPr"))
    if prev_ppr is None:
        prev_ppr = OxmlElement("w:pPr")
        prev.insert(0, prev_ppr)
    prev_ppr.append(sect)
    body.remove(brk)


def _add_page_field(p, size=9, color=GRAY_TEXT):
    run = p.add_run()
    style_run(run, size=size, color=color)
    begin = OxmlElement("w:fldChar")
    begin.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText")
    instr.set(qn("xml:space"), "preserve")
    instr.text = " PAGE "
    sep = OxmlElement("w:fldChar")
    sep.set(qn("w:fldCharType"), "separate")
    text = OxmlElement("w:t")
    text.text = "1"
    end = OxmlElement("w:fldChar")
    end.set(qn("w:fldCharType"), "end")
    for el in (begin, instr, sep, text, end):
        run._r.append(el)


def _exact_para(doc, height_cm, runs=None, align=WD_ALIGN_PARAGRAPH.CENTER,
                fill=NAVY):
    p = doc.add_paragraph()
    p.alignment = align
    ppr = p._p.get_or_add_pPr()
    _set_shading(ppr, fill)
    _set_exact_line(ppr, round(height_cm * CM_TO_TW))
    style_paragraph(p, size=10.5, color=WHITE)
    for text, size, bold, color, font in (runs or []):
        r = p.add_run(text)
        style_run(r, size=size, bold=bold, color=color, font=font)
    return p


def _content_width_twips():
    return int(round(TEXT_W_CM * CM_TO_TW))


def _table_col_widths(rows, total_tw, font_size=9, min_cm=2.0):
    ncols = len(rows[0])
    units = [4] * ncols
    for row in rows:
        for c, cells in enumerate(row):
            w = display_width(plain_text(cells))
            units[c] = max(units[c], w)
    pad_tw = int(round(0.3 * CM_TO_TW))
    per_unit_tw = 0.155 * CM_TO_TW
    raw = [u * per_unit_tw + pad_tw for u in units]
    total = sum(raw)
    avail = total_tw
    if total <= avail:
        scale = 1.0
        extra = avail - total
        return [w + extra * w / total for w in raw]
    floor_tw = [max(int(round(min_cm * CM_TO_TW)), int(w * 0.55)) for w in raw]
    floor_sum = sum(floor_tw)
    if floor_sum >= avail:
        base = floor_tw
        s = avail / sum(base)
        return [w * s for w in base]
    rest = avail - floor_sum
    raw_rest = [max(0.0, r - f) for r, f in zip(raw, floor_tw)]
    rest_sum = sum(raw_rest) or 1.0
    return [f + rest * (r / rest_sum) for f, r in zip(floor_tw, raw_rest)]


def _border_el(tag, sz, color):
    el = OxmlElement("w:" + tag)
    el.set(qn("w:val"), "single")
    el.set(qn("w:sz"), str(sz))
    el.set(qn("w:space"), "0")
    el.set(qn("w:color"), color)
    return el


def _style_table(table, rows, font_size=9, header=True):
    tbl = table._tbl
    tblPr = tbl.tblPr
    widths = _table_col_widths(rows, _content_width_twips(), font_size)
    total = int(round(sum(widths)))
    table.alignment = WD_TABLE_ALIGNMENT.LEFT
    table.autofit = False

    tblW = OxmlElement("w:tblW")
    tblW.set(qn("w:type"), "dxa")
    tblW.set(qn("w:w"), str(total))
    _insert(tblPr, tblW, TBLPR_ORDER)

    borders = OxmlElement("w:tblBorders")
    for side in ("top", "left", "bottom", "right", "insideH", "insideV"):
        borders.append(_border_el(side, 4, BORDER_GRAY))
    _insert(tblPr, borders, TBLPR_ORDER)

    mar = OxmlElement("w:tblCellMar")
    for side, val in (("top", 30), ("left", 85), ("bottom", 30), ("right", 85)):
        el = OxmlElement("w:" + side)
        el.set(qn("w:w"), str(val))
        el.set(qn("w:type"), "dxa")
        mar.append(el)
    _insert(tblPr, mar, TBLPR_ORDER)

    grid = tbl.find(qn("w:tblGrid"))
    for gc, w in zip(grid.findall(qn("w:gridCol")), widths):
        gc.set(qn("w:w"), str(int(round(w))))

    for r_idx, row in enumerate(table.rows):
        trPr = row._tr.get_or_add_trPr()
        cant = OxmlElement("w:cantSplit")
        _insert(trPr, cant, TRPR_ORDER)
        if header and r_idx == 0:
            th = OxmlElement("w:tblHeader")
            _insert(trPr, th, TRPR_ORDER)
        for c_idx, cell in enumerate(row.cells):
            cell.width = Twips(int(round(widths[c_idx])))
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            tcPr = cell._tc.get_or_add_tcPr()
            if header and r_idx == 0:
                fill = TABLE_HEAD_BG
            elif r_idx % 2 == 0:
                fill = ZEBRA
            else:
                fill = None
            if fill:
                shd = OxmlElement("w:shd")
                shd.set(qn("w:val"), "clear")
                shd.set(qn("w:color"), "auto")
                shd.set(qn("w:fill"), fill)
                _insert(tcPr, shd, TCPR_ORDER)
            p = cell.paragraphs[0]
            pf = p.paragraph_format
            pf.space_before = Pt(1.5)
            pf.space_after = Pt(1.5)
            pf.line_spacing = 1.15
            p.alignment = WD_ALIGN_PARAGRAPH.LEFT
            for (text, bold) in rows[r_idx][c_idx]:
                r = p.add_run(text)
                if header and r_idx == 0:
                    style_run(r, size=font_size, bold=True, color=WHITE)
                else:
                    style_run(r, size=font_size, bold=bold,
                              color="1B2433" if not bold else NAVY_2)


def _add_table(doc, block):
    rows = block["rows"]
    ncols = len(rows[0])
    table = doc.add_table(rows=len(rows), cols=ncols)
    _style_table(table, rows, font_size=9, header=block.get("header", True))
    return table


def add_inline_runs(p, runs, size=10.5, color="1B2433", bold_color=NAVY_2,
                    base_bold=False):
    for text, bold in runs:
        if not text:
            continue
        r = p.add_run(text)
        style_run(r, size=size, bold=(bold or base_bold),
                  color=(bold_color if bold else color))


def _body_paragraph(doc, block, first_block=False):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.line_spacing = 1.6
    pf.space_before = Pt(0)
    pf.space_after = Pt(4)
    p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    add_inline_runs(p, block["runs"], size=10.5)
    return p


def _entry_title(doc, block):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.line_spacing = 1.45
    pf.space_before = Pt(8)
    pf.space_after = Pt(3)
    pf.left_indent = Cm(0)
    pf.keep_with_next = True
    p.alignment = WD_ALIGN_PARAGRAPH.LEFT
    for text, _bold in block["runs"]:
        if text:
            r = p.add_run(text)
            style_run(r, size=11, bold=True, color=NAVY_2)
    return p


def _tip_box(doc, block):
    p = doc.add_paragraph()
    ppr = p._p.get_or_add_pPr()
    _set_shading(ppr, TIP_BG)
    _set_para_borders(ppr, {
        "left": (24, NAVY_2, 8),      # 3pt 竖线
        "top": (4, TIP_BG, 4),
        "bottom": (4, TIP_BG, 4),
    })
    pf = p.paragraph_format
    pf.left_indent = Cm(0.55)
    pf.right_indent = Cm(0.2)
    pf.line_spacing = 1.5
    pf.space_before = Pt(6)
    pf.space_after = Pt(8)
    p.alignment = WD_ALIGN_PARAGRAPH.LEFT
    first = True
    for line_runs in block["lines"]:
        if not first:
            p.add_run().add_break()
        first = False
        add_inline_runs(p, line_runs, size=10, color=TIP_TEXT, bold_color=NAVY_2)
    # 提示框内 run 颜色统一为 TIP_TEXT
    return p


def _list_item(doc, item):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    level = item["level"]
    left = Cm(0.55 + level * 0.65)
    pf.left_indent = left
    pf.first_line_indent = Cm(-0.35)
    pf.line_spacing = 1.6
    pf.space_before = Pt(0)
    pf.space_after = Pt(2)
    p.alignment = WD_ALIGN_PARAGRAPH.LEFT
    pf.tab_stops.add_tab_stop(left, WD_TAB_ALIGNMENT.LEFT)
    marker = f"{item['number']}." if item["ordered"] else "•"
    run = p.add_run(marker + "\t")
    style_run(run, size=10.5, bold=False, color=NAVY_2)
    add_inline_runs(p, item["runs"], size=10.5)
    return p


def _heading_h2(doc, text, break_before):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.page_break_before = break_before
    pf.space_before = Pt(12)
    pf.space_after = Pt(12)
    pf.line_spacing = 1.25
    pf.keep_with_next = True
    p.alignment = WD_ALIGN_PARAGRAPH.LEFT
    ppr = p._p.get_or_add_pPr()
    _set_para_borders(ppr, {"bottom": (8, NAVY_2, 6)})
    ol = OxmlElement("w:outlineLvl")
    ol.set(qn("w:val"), "0")
    _insert(ppr, ol, PPR_ORDER)
    r = p.add_run(text)
    style_run(r, size=16, bold=True, color=NAVY_2)
    return p


def _heading_h3(doc, text):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(10)
    pf.space_after = Pt(4)
    pf.line_spacing = 1.3
    pf.keep_with_next = True
    p.alignment = WD_ALIGN_PARAGRAPH.LEFT
    ppr = p._p.get_or_add_pPr()
    ol = OxmlElement("w:outlineLvl")
    ol.set(qn("w:val"), "1")
    _insert(ppr, ol, PPR_ORDER)
    r = p.add_run(text)
    style_run(r, size=12.5, bold=True, color=BLUE_3)
    return p


# ---- 封面 -----------------------------------------------------------------
def _add_cover(doc, model):
    """整页深海军蓝封面（分节符折进最后一段，避免多出一行）。"""
    _configure_section(doc.sections[-1], cover=True)
    total_tw = int(round(PAGE_H_CM * CM_TO_TW)) - 10
    kicker = model.kicker
    spec = [
        ("spacer", 3.4, None),
        ("kicker", 0.95, [(kicker, 10, False, LIGHT_BLUE, FONT)]),
        ("spacer", 0.9, None),
        ("title", 2.3, [(model.title, 34, True, WHITE, FONT)]),
        ("spacer", 0.45, None),
        ("subtitle", 1.1, [(model.subtitle, 16, False, GOLD, FONT)]),
        ("spacer", 0.9, None),
        ("stars", 0.9, [("✦   ✧   ⋆   ✧   ✦", 13, False, GOLD, FONT_SYMBOL)]),
        ("spacer", 0.35, None),
        ("rule", 0.55, [("──────────────", 9, False, GOLD, FONT)]),
        ("spacer", 6.2, None),
    ]
    used_tw = sum(int(round(h * CM_TO_TW)) for _, h, _ in spec)
    bottom_tw = int(round(1.0 * CM_TO_TW))
    fill_tw = max(240, total_tw - used_tw - bottom_tw)

    for _kind, height, runs in spec:
        _exact_para(doc, height, runs)

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    ppr = p._p.get_or_add_pPr()
    _set_shading(ppr, NAVY)
    _set_exact_line(ppr, fill_tw)
    style_paragraph(p, size=10.5, color=WHITE)

    bottom = _exact_para(
        doc, 1.0,
        [(f"{model.org} · {model.date}", 11, False, LIGHT_BLUE, FONT)],
    )

    doc.add_section(WD_SECTION.NEW_PAGE)
    _fold_section_break(doc)


# ---- 文档信息页 -----------------------------------------------------------
def _revision_summary(model, max_items=8):
    blocks = model.blocks
    target = None
    for idx, b in enumerate(blocks):
        if b["type"] == "h2" and ("修订" in b["text"]):
            target = idx
            break
    if target is None:
        for idx, b in enumerate(blocks):
            if b["type"] == "h2" and ("定案" in b["text"]):
                target = idx
                break
    items = []
    if target is not None:
        for b in blocks[target + 1:]:
            if b["type"] == "h2":
                break
            if b["type"] == "list":
                for it in b["items"]:
                    text = re.sub(r"\s+", " ", plain_text(it["runs"])).strip()
                    if text:
                        items.append(text)
            elif b["type"] == "bold":
                text = plain_text(b["runs"]).strip()
                if text and not items:
                    pass
            if len(items) >= max_items:
                break
    if not items:
        nature = model.nature or "正式文档"
        items = [f"本版为{nature}，修订与定案内容见文内各章节。"]
    out = []
    for text in items[:max_items]:
        if len(text) > 46:
            text = text[:46] + "…"
        out.append(text)
    return out


def _add_doc_info_page(doc, model):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after = Pt(10)
    ppr = p._p.get_or_add_pPr()
    _set_para_borders(ppr, {"bottom": (8, BORDER_GRAY, 6)})
    r = p.add_run("文档信息")
    style_run(r, size=20, bold=True, color=NAVY)

    rows = []
    for key, value in model.info:
        rows.append([parse_inline(key), parse_inline(value)])
    extra = [("版本", model.version or "—"), ("生成日期", model.date or "—")]
    present = {k for k, _ in model.info}
    for key, value in extra:
        if key not in present:
            rows.append([parse_inline(key), parse_inline(value)])
    data = [[parse_inline("项目"), parse_inline("内容")]] + rows
    table = doc.add_table(rows=len(data), cols=2)
    for r_idx, row in enumerate(data):
        for c_idx, cells in enumerate(row):
            cell = table.cell(r_idx, c_idx)
            cell.text = ""
            para = cell.paragraphs[0]
            para.paragraph_format.space_before = Pt(2)
            para.paragraph_format.space_after = Pt(2)
            para.paragraph_format.line_spacing = 1.2
            for text, bold in cells:
                run = para.add_run(text)
                if r_idx == 0:
                    style_run(run, size=10, bold=True, color=WHITE)
                else:
                    style_run(run, size=10, bold=bold,
                              color=(NAVY_2 if bold else "1B2433"))
            if r_idx == 0:
                tcPr = cell._tc.get_or_add_tcPr()
                shd = OxmlElement("w:shd")
                shd.set(qn("w:val"), "clear")
                shd.set(qn("w:color"), "auto")
                shd.set(qn("w:fill"), TABLE_HEAD_BG)
                _insert(tcPr, shd, TCPR_ORDER)
            elif r_idx % 2 == 0:
                tcPr = cell._tc.get_or_add_tcPr()
                shd = OxmlElement("w:shd")
                shd.set(qn("w:val"), "clear")
                shd.set(qn("w:color"), "auto")
                shd.set(qn("w:fill"), ZEBRA)
                _insert(tcPr, shd, TCPR_ORDER)
    _apply_table_frame(table, data, font_size=10, widths_cm=(4.0, 13.0))

    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(14)
    pf.space_after = Pt(5)
    r = p.add_run("本次修订摘要")
    style_run(r, size=12, bold=True, color=NAVY_2)

    for text in _revision_summary(model):
        p = doc.add_paragraph()
        pf = p.paragraph_format
        pf.left_indent = Cm(0.5)
        pf.first_line_indent = Cm(-0.35)
        pf.line_spacing = 1.45
        pf.space_before = Pt(0)
        pf.space_after = Pt(2)
        p.alignment = WD_ALIGN_PARAGRAPH.LEFT
        run = p.add_run("· ")
        style_run(run, size=10, color=NAVY_2)
        run = p.add_run(text)
        style_run(run, size=10, color="1B2433")

    # 生成说明
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(18)
    r = p.add_run(f"本文档由 Markdown 出版流水线自动生成 · {model.date}")
    style_run(r, size=9, color=GRAY_TEXT)

    doc.add_section(WD_SECTION.NEW_PAGE)
    _fold_section_break(doc)


def _apply_table_frame(table, data, font_size=10, widths_cm=(4.0, 13.0)):
    """文档信息表：固定列宽 + 细边框 + 表头重复。"""
    tbl = table._tbl
    tblPr = tbl.tblPr
    table.autofit = False
    table.alignment = WD_TABLE_ALIGNMENT.LEFT
    widths = [int(round(w * CM_TO_TW)) for w in widths_cm]
    total = sum(widths)
    tblW = OxmlElement("w:tblW")
    tblW.set(qn("w:type"), "dxa")
    tblW.set(qn("w:w"), str(total))
    _insert(tblPr, tblW, TBLPR_ORDER)
    borders = OxmlElement("w:tblBorders")
    for side in ("top", "left", "bottom", "right", "insideH", "insideV"):
        borders.append(_border_el(side, 4, BORDER_GRAY))
    _insert(tblPr, borders, TBLPR_ORDER)
    mar = OxmlElement("w:tblCellMar")
    for side, val in (("top", 30), ("left", 100), ("bottom", 30), ("right", 100)):
        el = OxmlElement("w:" + side)
        el.set(qn("w:w"), str(val))
        el.set(qn("w:type"), "dxa")
        mar.append(el)
    _insert(tblPr, mar, TBLPR_ORDER)
    grid = tbl.find(qn("w:tblGrid"))
    for gc, w in zip(grid.findall(qn("w:gridCol")), widths):
        gc.set(qn("w:w"), str(w))
    for r_idx, row in enumerate(table.rows):
        trPr = row._tr.get_or_add_trPr()
        th = OxmlElement("w:cantSplit")
        _insert(trPr, th, TRPR_ORDER)
        if r_idx == 0:
            th = OxmlElement("w:tblHeader")
            _insert(trPr, th, TRPR_ORDER)
        for c_idx, cell in enumerate(row.cells):
            cell.width = Twips(widths[c_idx])
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER


# ---- 目录 -----------------------------------------------------------------
def _add_toc_page(doc, model, numbers):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.alignment = WD_ALIGN_PARAGRAPH.CENTER
    pf.space_before = Pt(6)
    pf.space_after = Pt(14)
    ppr = p._p.get_or_add_pPr()
    _set_para_borders(ppr, {"bottom": (8, BORDER_GRAY, 8)})
    r = p.add_run("目 录")
    style_run(r, size=22, bold=True, color=NAVY, spacing=80)

    numbered = any(n is not None for n in numbers)
    tab_pos = Cm(TEXT_W_CM - 0.1)
    for idx, heading in enumerate(model.headings):
        is_h2 = heading["kind"] == "h2"
        p = doc.add_paragraph()
        pf = p.paragraph_format
        pf.space_before = Pt(4 if is_h2 else 0)
        pf.space_after = Pt(1)
        pf.line_spacing = 1.05
        pf.keep_with_next = False
        p.alignment = WD_ALIGN_PARAGRAPH.LEFT
        if is_h2:
            pf.left_indent = Cm(0)
        else:
            pf.left_indent = Cm(0.8)
        page = numbers[idx] if idx < len(numbers) else None
        if numbered and page is not None:
            pf.tab_stops.add_tab_stop(tab_pos, WD_TAB_ALIGNMENT.RIGHT,
                                      WD_TAB_LEADER.DOTS)
        text = heading["text"]
        run = p.add_run(text)
        if is_h2:
            style_run(run, size=12, bold=True, color=NAVY_2)
        else:
            style_run(run, size=10.5, bold=False, color="333A45")
        if numbered and page is not None:
            run = p.add_run("\t" + str(page))
            if is_h2:
                style_run(run, size=11, bold=True, color=NAVY_2)
            else:
                style_run(run, size=10.5, bold=False, color="333A45")

    if not numbered:
        p = doc.add_paragraph()
        p.paragraph_format.space_before = Pt(18)
        r = p.add_run("（本目录为无页码版）")
        style_run(r, size=9, color=GRAY_TEXT)
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER

    doc.add_section(WD_SECTION.NEW_PAGE)
    _fold_section_break(doc)


# ---- 正文 -----------------------------------------------------------------
def _add_header_footer(doc, model):
    sec = doc.sections[-1]
    sec.header.is_linked_to_previous = False
    hp = sec.header.paragraphs[0]
    hp.paragraph_format.space_before = Pt(0)
    hp.paragraph_format.space_after = Pt(4)
    hp.paragraph_format.tab_stops.add_tab_stop(
        Cm(TEXT_W_CM), WD_TAB_ALIGNMENT.RIGHT)
    ppr = hp._p.get_or_add_pPr()
    _set_para_borders(ppr, {"bottom": (4, BORDER_GRAY, 2)})
    left = model.doc_name
    r = hp.add_run(left)
    style_run(r, size=9, bold=False, color=GRAY_TEXT)
    r = hp.add_run("\t")
    style_run(r, size=9, color=GRAY_TEXT)
    r = hp.add_run(model.org)
    style_run(r, size=9, bold=False, color=GRAY_TEXT)

    sec.footer.is_linked_to_previous = False
    fp = sec.footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    fp.paragraph_format.space_before = Pt(0)
    fp.paragraph_format.space_after = Pt(0)
    r = fp.add_run("第 ")
    style_run(r, size=9, color=GRAY_TEXT)
    _add_page_field(fp)
    r = fp.add_run(" 页")
    style_run(r, size=9, color=GRAY_TEXT)


def _add_body(doc, model, block_range=None):
    blocks = model.blocks
    start, end = block_range if block_range is not None else (0, len(blocks))
    h2_count = 0
    for idx in range(start, end):
        b = blocks[idx]
        t = b["type"]
        if t == "h2":
            # 首个 H2 已在正文节首页，不再加分页符（避免空白页）
            _heading_h2(doc, b["text"], h2_count > 0)
            h2_count += 1
        elif t == "h3":
            _heading_h3(doc, b["text"])
        elif t == "p":
            _body_paragraph(doc, b)
        elif t == "bold":
            _entry_title(doc, b)
        elif t == "quote":
            _tip_box(doc, b)
        elif t == "list":
            for item in b["items"]:
                _list_item(doc, item)
        elif t == "table":
            _add_table(doc, b)


def build_docx(model, out_path, numbers=None):
    if numbers is None:
        numbers = [None] * len(model.headings)
    doc = _new_document()
    doc.core_properties.title = model.title
    doc.core_properties.author = model.org

    # 封面（含分节）
    _add_cover(doc, model)
    # 文档信息页（含分节），前置页用正式页边距
    _configure_section(doc.sections[-1])
    _add_doc_info_page(doc, model)
    # 目录页（含分节）
    _configure_section(doc.sections[-1])
    _add_toc_page(doc, model, numbers)

    # 正文节：页眉页脚 + 页码从 1 重新开始
    sec = doc.sections[-1]
    _configure_section(sec)
    _restart_page_numbering(sec)
    _add_header_footer(doc, model)
    _add_body(doc, model)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)) or ".", exist_ok=True)
    doc.save(out_path)
    return out_path


def build_chapter_docx(model, chapter, out_path):
    """单独一章（同版式）——用于页数复核。"""
    doc = _new_document()
    doc.core_properties.title = model.title
    sec = doc.sections[-1]
    _configure_section(sec)
    _restart_page_numbering(sec)
    _add_header_footer(doc, model)
    _add_body(doc, model, block_range=chapter)
    os.makedirs(os.path.dirname(os.path.abspath(out_path)) or ".", exist_ok=True)
    doc.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 页码测量
# ---------------------------------------------------------------------------
def _outline_numbers(pdf_path, heading_count):
    _refs, entries = pdf_outline(pdf_path)
    if len(entries) != heading_count:
        raise RuntimeError(
            f"PDF 大纲条目数 {len(entries)} != 标题数 {heading_count}")
    if not entries or entries[0][2] is None:
        raise RuntimeError("PDF 大纲无有效页码")
    body_start = entries[0][2]
    numbers = []
    last = 0
    for level, title, page in entries:
        if page is None:
            raise RuntimeError(f"大纲条目缺少页码：{title}")
        num = page - body_start + 1
        if num < last:
            raise RuntimeError("PDF 大纲页码非单调")
        last = num
        numbers.append(num)
    return numbers


def measure_by_outline(model, tmpdir, log):
    """两遍法：测量 → 重建 → 校验。返回 (numbers, pdf_path, docx_path, page_count)。"""
    head_count = len(model.headings)
    numbers = None
    final = None
    for attempt in range(1, 4):
        docx_path = os.path.join(tmpdir, f"pass{attempt}.docx")
        pdf_path = os.path.join(tmpdir, f"pass{attempt}.pdf")
        build_docx(model, docx_path, numbers)
        kit_convert(docx_path, pdf_path)
        try:
            measured = _outline_numbers(pdf_path, head_count)
        except Exception as exc:  # noqa: BLE001
            log(f"[measure] 第 {attempt} 遍 PDF 大纲测量失败：{exc}")
            if numbers is None:
                raise
            log("[measure] 沿用上一轮页码继续校验")
            measured = numbers
            final = (numbers, pdf_path, docx_path)
            break
        page_count = len(pdf_outline(pdf_path)[0])
        if numbers is None:
            numbers = measured
            log(f"[measure] 第 1 遍测得 {head_count} 个标题页码（PDF 共 {page_count} 页），重建带页码版本")
            continue
        if measured == numbers:
            final = (numbers, pdf_path, docx_path)
            log(f"[measure] 第 2 遍校验通过：目录页码与 PDF 实际页一致（PDF 共 {page_count} 页）")
            break
        log(f"[measure] 第 {attempt} 遍页码漂移，按实测值重建")
        numbers = measured
    if final is None:
        raise RuntimeError("两遍法未能收敛")
    return final


def measure_by_chapters(model, tmpdir, log):
    """每章单独 docx → 导出 PDF → 取页数累加，返回 H2 起始页（H3 无页码）。"""
    numbers = [None] * len(model.headings)
    page = 1
    h2_count = 0
    for ci, chapter in enumerate(model.chapters):
        docx_path = os.path.join(tmpdir, f"chapter{ci}.docx")
        pdf_path = os.path.join(tmpdir, f"chapter{ci}.pdf")
        build_chapter_docx(model, chapter, docx_path)
        kit_convert(docx_path, pdf_path)
        count = len(pdf_outline(pdf_path)[0]) if _has_outline(pdf_path) else _pdf_plain_page_count(pdf_path)
        h2_block = chapter[0]
        for hi, h in enumerate(model.headings):
            if h["block_index"] == h2_block:
                numbers[hi] = page
                break
        page += count
        h2_count += 1
        log(f"[chapters] 第 {ci + 1}/{len(model.chapters)} 章 页数={count}，累计起始页={page - count}")
    return numbers


def _has_outline(pdf_path):
    try:
        pdf_outline(pdf_path)
        return True
    except Exception:  # noqa: BLE001
        return False


def _pdf_plain_page_count(pdf_path):
    with open(pdf_path, "rb") as fh:
        data = fh.read()
    return len(_pdf_page_refs(_pdf_objects(data)))


def verify_chapters(model, tmpdir, numbers, log):
    """独立复核：按章页数累加得到的 H2 页码 vs 两遍法页码。"""
    try:
        chapter_numbers = measure_by_chapters(model, tmpdir, log)
    except Exception as exc:  # noqa: BLE001
        log(f"[verify] 章页数复核失败：{exc}")
        return False
    ok = True
    h2_seen = 0
    for hi, h in enumerate(model.headings):
        if h["kind"] != "h2":
            continue
        h2_seen += 1
        a, b = numbers[hi], chapter_numbers[hi]
        if a != b:
            ok = False
            log(f"[verify] ⚠ H2 页码不一致：{h['text']} 两遍法={a} 章页数法={b}")
    if ok:
        log(f"[verify] ✓ 章页数法复核通过：{h2_seen} 个 H2 页码完全一致")
    return ok


# ---------------------------------------------------------------------------
# CLI 流程
# ---------------------------------------------------------------------------
def resolve_meta(model, args):
    if getattr(args, "title", None):
        model.title = args.title
    if getattr(args, "version", None):
        model.version = args.version
    if getattr(args, "date", None):
        model.date = args.date
    if not model.date:
        model.date = _dt.datetime.now().strftime("%Y-%m")
    project = model.project
    model.org = getattr(args, "org", None) or (f"{project}项目组" if project else "项目组")
    if getattr(args, "cover_kicker", None):
        model.kicker = args.cover_kicker
    elif project == "星屿秘境":
        model.kicker = "STAR ISLAND · 星屿秘境"
    elif project:
        model.kicker = f"{project} · 项目出版物"
    else:
        model.kicker = "PROJECT DOCUMENT"
    if getattr(args, "subtitle", None):
        model.subtitle = args.subtitle
    else:
        nature = model.nature
        model.subtitle = f"{model.version} / {nature}" if model.version and nature \
            else (model.version or nature or "正式文档")


def _prepare_outdir(outdir):
    os.makedirs(outdir, exist_ok=True)
    tmpdir = os.path.join(outdir, ".md2publish-tmp")
    shutil.rmtree(tmpdir, ignore_errors=True)
    os.makedirs(tmpdir, exist_ok=True)
    return tmpdir


def cmd_build(args):
    model = parse_md(args.input)
    resolve_meta(model, args)
    out_path = os.path.abspath(args.output)
    outdir = os.path.dirname(out_path) or "."
    tmpdir = os.path.join(outdir, ".md2publish-tmp")
    shutil.rmtree(tmpdir, ignore_errors=True)
    os.makedirs(tmpdir, exist_ok=True)

    def log(msg):
        print(msg, flush=True)

    numbers = None
    try:
        numbers, _pdf, _docx = measure_by_outline(model, tmpdir, log)
    except Exception as exc:  # noqa: BLE001
        log(f"[measure] 两遍法不可用：{exc}")
        try:
            numbers = measure_by_chapters(model, tmpdir, log)
            log(f"[measure] 已退化为章页数法（仅 H2 页码，共 {len(model.headings)} 个标题）")
        except Exception as exc2:  # noqa: BLE001
            log(f"[measure] 章页数法亦不可用：{exc2}")
            numbers = [None] * len(model.headings)
            log("[measure] 退化为无页码目录")
    build_docx(model, out_path, numbers)
    shutil.rmtree(tmpdir, ignore_errors=True)

    numbered = sum(1 for n in numbers if n is not None)
    kind = "H2+H3" if numbered == len(model.headings) else (
        f"H2（{numbered}/{len(model.headings)}）" if numbered else "无页码")
    log(f"[build] docx: {out_path}")
    log(f"[build] 标题 {len(model.headings)} 个（H2 {sum(1 for h in model.headings if h['kind'] == 'h2')}，"
        f"H3 {sum(1 for h in model.headings if h['kind'] == 'h3')}），目录页码：{kind}")
    return 0


def cmd_pdf(args):
    pdf = os.path.abspath(args.output)
    kit_convert(os.path.abspath(args.input), pdf)
    tmpdir = tempfile.mkdtemp(prefix="md2publish-")
    try:
        pages = kit_page_count(pdf, tmpdir)
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)
    print(f"[pdf] {pdf}")
    print(f"[pages] {pages}")
    return 0


def cmd_publish(args):
    model = parse_md(args.input)
    resolve_meta(model, args)
    outdir = os.path.abspath(args.outdir)
    os.makedirs(outdir, exist_ok=True)
    stem = os.path.splitext(os.path.basename(args.input))[0]
    docx_path = os.path.join(outdir, stem + ".docx")
    pdf_path = os.path.join(outdir, stem + ".pdf")
    tmpdir = _prepare_outdir(outdir)

    def log(msg):
        print(msg, flush=True)

    numbers = None
    try:
        numbers, pdf_tmp, docx_tmp = measure_by_outline(model, tmpdir, log)
        shutil.copyfile(docx_tmp, docx_path)
        shutil.copyfile(pdf_tmp, pdf_path)
        log("[measure] 采用两遍法（PDF 大纲实测 + 重建校验），目录含真实页码")
    except Exception as exc:  # noqa: BLE001
        log(f"[measure] 两遍法不可用：{exc}")
        try:
            numbers = measure_by_chapters(model, tmpdir, log)
            build_docx(model, docx_path, numbers)
            kit_convert(docx_path, pdf_path)
            log("[measure] 已退化为章页数法（仅 H2 页码）")
        except Exception as exc2:  # noqa: BLE001
            log(f"[measure] 章页数法亦不可用：{exc2}")
            numbers = [None] * len(model.headings)
            build_docx(model, docx_path, numbers)
            kit_convert(docx_path, pdf_path)
            log("[measure] 退化为无页码目录")

    if not os.path.exists(docx_path):
        build_docx(model, docx_path, numbers)
    if not os.path.exists(pdf_path):
        kit_convert(docx_path, pdf_path)

    if args.verify_chapters:
        verify_chapters(model, tmpdir, numbers, log)

    pages = kit_page_count(pdf_path, tmpdir)
    shutil.rmtree(tmpdir, ignore_errors=True)

    numbered = sum(1 for n in numbers if n is not None)
    if numbered == len(model.headings) and numbered:
        kind = "有页码（H2 + H3）"
    elif numbered:
        kind = f"有页码（仅 H2，{numbered}/{len(model.headings)}）"
    else:
        kind = "无页码（已退化，无占位符）"
    print(f"[publish] docx: {docx_path}")
    print(f"[publish] pdf : {pdf_path}")
    print(f"[pages] {pages}")
    print(f"[toc] {kind}")
    return 0


def _add_common_args(p):
    p.add_argument("--title")
    p.add_argument("--subtitle")
    p.add_argument("--version")
    p.add_argument("--date")
    p.add_argument("--org")
    p.add_argument("--cover-kicker")


def main(argv=None):
    ap = argparse.ArgumentParser(
        description="Markdown → Word → PDF 出版流水线（A4 正式文档版式）")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_pub = sub.add_parser("publish", help="生成 docx + pdf")
    p_pub.add_argument("--input", required=True)
    p_pub.add_argument("--outdir", required=True)
    _add_common_args(p_pub)
    p_pub.add_argument("--verify-chapters", action="store_true",
                       help="用每章单独 docx 的页数累加独立复核 H2 页码")
    p_pub.set_defaults(func=cmd_publish)

    p_build = sub.add_parser("build", help="仅生成 docx")
    p_build.add_argument("--input", required=True)
    p_build.add_argument("--output", required=True)
    _add_common_args(p_build)
    p_build.set_defaults(func=cmd_build)

    p_pdf = sub.add_parser("pdf", help="docx → pdf")
    p_pdf.add_argument("--input", required=True)
    p_pdf.add_argument("--output", required=True)
    p_pdf.set_defaults(func=cmd_pdf)

    args = ap.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
