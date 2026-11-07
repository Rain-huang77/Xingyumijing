# -*- coding: utf-8 -*-
"""Test: does LibreOffice update a TOC field when converting DOCX -> PDF?"""
import sys
from docx import Document
from docx.enum.text import WD_BREAK
from docx.oxml.ns import qn
from docx.oxml import OxmlElement


def add_toc_field(paragraph, instr='TOC \\o "1-3" \\h \\z \\u'):
    r = paragraph.add_run()
    fld_begin = OxmlElement('w:fldChar')
    fld_begin.set(qn('w:fldCharType'), 'begin')
    r._r.append(fld_begin)
    r2 = paragraph.add_run()
    it = OxmlElement('w:instrText')
    it.set(qn('xml:space'), 'preserve')
    it.text = instr
    r2._r.append(it)
    r3 = paragraph.add_run()
    sep = OxmlElement('w:fldChar')
    sep.set(qn('w:fldCharType'), 'separate')
    r3._r.append(sep)
    r4 = paragraph.add_run('（目录占位）')
    r5 = paragraph.add_run()
    end = OxmlElement('w:fldChar')
    end.set(qn('w:fldCharType'), 'end')
    r5._r.append(end)


doc = Document()
doc.add_paragraph('目录', style='Heading 1')
add_toc_field(doc.add_paragraph())
for i in range(1, 4):
    h = doc.add_heading('第%d章 测试章节标题' % i, level=1)
    h.paragraph_format.page_break_before = True
    for j in range(40):
        doc.add_paragraph('这是第%d章的第%d段正文内容，用于撑开页面以验证目录页码。' % (i, j))

# ask Word (and possibly LO) to refresh fields on open
settings = doc.settings.element
uf = OxmlElement('w:updateFields')
uf.set(qn('w:val'), 'true')
settings.append(uf)

doc.save(sys.argv[1])
print('saved', sys.argv[1])
