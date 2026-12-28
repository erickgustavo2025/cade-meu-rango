export interface AttendanceReportSummary {
  classroom: string;
  registered: number;
  present: number;
  absent: number;
  pending: number;
  eating: number;
  notEating: number;
}

export interface AttendanceReportRow {
  classroom: string;
  enrollment: string;
  student: string;
  attendance: string;
  meal: string;
  studentIntent: string;
  source: string;
}

export interface AttendanceReportData {
  date: string;
  generatedAt: string;
  summaries: AttendanceReportSummary[];
  rows: AttendanceReportRow[];
}

export function buildAttendanceXlsx(data: AttendanceReportData): Buffer {
  const summaryRows: Array<Array<string | number>> = [
    ["Ata de presença e alimentação", data.date],
    ["Gerado em", data.generatedAt],
    [],
    [
      "Sala",
      "Matriculados",
      "Presentes",
      "Ausentes",
      "Pendentes",
      "Vão comer",
      "Não vão comer",
    ],
    ...data.summaries.map((item) => [
      item.classroom,
      item.registered,
      item.present,
      item.absent,
      item.pending,
      item.eating,
      item.notEating,
    ]),
  ];
  const detailRows: Array<Array<string | number>> = [
    ["Detalhamento nominal - uso restrito à gestão", data.date],
    ["Gerado em", data.generatedAt],
    [],
    [
      "Sala",
      "Matrícula",
      "Aluno",
      "Presença",
      "Almoço confirmado",
      "Declaração do aluno",
      "Registrado por",
    ],
    ...data.rows.map((item) => [
      item.classroom,
      item.enrollment,
      item.student,
      item.attendance,
      item.meal,
      item.studentIntent,
      item.source,
    ]),
  ];

  const entries = [
    {
      name: "[Content_Types].xml",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>`,
    },
    {
      name: "_rels/.rels",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>`,
    },
    {
      name: "xl/workbook.xml",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Resumo" sheetId="1" r:id="rId1"/><sheet name="Detalhes" sheetId="2" r:id="rId2"/></sheets></workbook>`,
    },
    {
      name: "xl/_rels/workbook.xml.rels",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>`,
    },
    {
      name: "xl/styles.xml",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF5D4037"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>`,
    },
    {
      name: "xl/worksheets/sheet1.xml",
      content: worksheetXml(summaryRows, [34, 14, 12, 12, 12, 14, 16], 4),
    },
    {
      name: "xl/worksheets/sheet2.xml",
      content: worksheetXml(detailRows, [28, 16, 35, 24, 20, 24, 18], 4),
    },
  ];
  return zipStore(entries);
}

export function buildAttendancePdf(data: AttendanceReportData): Buffer {
  const pages: string[][] = [];
  const school = "ETE Advogado José David Gil Rodrigues";
  const title = `Ata de presença e alimentação - ${formatBrazilianDate(data.date)}`;
  const summary = [
    school,
    title,
    `Gerado em ${data.generatedAt}`,
    "RESUMO POR SALA",
    "Sala                         Mat.  Pres.  Aus.  Pend.  Comem  Não comem",
  ];
  for (const item of data.summaries) {
    summary.push(
      `${fixed(item.classroom, 28)} ${pad(item.registered, 5)} ${pad(item.present, 6)} ${pad(item.absent, 5)} ${pad(item.pending, 6)} ${pad(item.eating, 6)} ${pad(item.notEating, 9)}`,
    );
  }
  pages.push(summary);
  const heading = [
    school,
    title,
    "DETALHAMENTO NOMINAL - USO RESTRITO À GESTÃO",
    "Sala               Matrícula       Aluno                                      Presença             Almoço     Declaração",
  ];
  let page = [...heading];
  for (const row of data.rows) {
    const lines: string[] = [];
    let name = row.student.trim().replaceAll(/\s+/g, " ");
    while (name.length > 42) {
      const split = name.lastIndexOf(" ", 42);
      const end = split > 0 ? split : 42;
      lines.push(name.slice(0, end));
      name = name.slice(end).trimStart();
    }
    lines.push(name);
    if (page.length + lines.length > 43) {
      pages.push(page);
      page = [...heading];
    }
    page.push(
      `${fixed(row.classroom, 18)} ${fixed(row.enrollment, 15)} ${fixed(lines[0]!, 42)} ${fixed(row.attendance, 20)} ${fixed(row.meal, 10)} ${fixed(row.studentIntent, 18)}`,
    );
    for (const line of lines.slice(1)) page.push(" ".repeat(35) + line);
  }
  if (page.length > heading.length) pages.push(page);
  return simplePdf(pages);
}

function worksheetXml(
  rows: Array<Array<string | number>>,
  widths: number[],
  headerRow: number,
): string {
  const columns = widths
    .map(
      (width, index) =>
        `<col min="${index + 1}" max="${index + 1}" width="${width}" customWidth="1"/>`,
    )
    .join("");
  const body = rows
    .map((row, rowIndex) => {
      const cells = row
        .map((value, columnIndex) => {
          const reference = `${columnName(columnIndex + 1)}${rowIndex + 1}`;
          const style = rowIndex === headerRow - 1 ? ` s="1"` : "";
          return typeof value === "number"
            ? `<c r="${reference}"${style}><v>${value}</v></c>`
            : `<c r="${reference}" t="inlineStr"${style}><is><t xml:space="preserve">${xmlEscape(value)}</t></is></c>`;
        })
        .join("");
      return `<row r="${rowIndex + 1}">${cells}</row>`;
    })
    .join("");
  const endColumn = columnName(Math.max(1, widths.length));
  return `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><dimension ref="A1:${endColumn}${Math.max(1, rows.length)}"/><sheetViews><sheetView workbookViewId="0"><pane ySplit="${headerRow}" topLeftCell="A${headerRow + 1}" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>${columns}</cols><sheetData>${body}</sheetData><autoFilter ref="A${headerRow}:${endColumn}${Math.max(headerRow, rows.length)}"/></worksheet>`;
}

function columnName(index: number): string {
  let value = index;
  let result = "";
  while (value > 0) {
    value -= 1;
    result = String.fromCharCode(65 + (value % 26)) + result;
    value = Math.floor(value / 26);
  }
  return result;
}

function xmlEscape(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");
}

function zipStore(entries: Array<{ name: string; content: string }>): Buffer {
  const localParts: Buffer[] = [];
  const centralParts: Buffer[] = [];
  let offset = 0;
  for (const entry of entries) {
    const name = Buffer.from(entry.name, "utf8");
    const content = Buffer.from(entry.content, "utf8");
    const crc = crc32(content);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x0800, 6);
    local.writeUInt16LE(0, 8);
    local.writeUInt16LE(0, 10);
    local.writeUInt16LE(0, 12);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(content.length, 18);
    local.writeUInt32LE(content.length, 22);
    local.writeUInt16LE(name.length, 26);
    local.writeUInt16LE(0, 28);
    localParts.push(local, name, content);

    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0x0800, 8);
    central.writeUInt16LE(0, 10);
    central.writeUInt16LE(0, 12);
    central.writeUInt16LE(0, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(content.length, 20);
    central.writeUInt32LE(content.length, 24);
    central.writeUInt16LE(name.length, 28);
    central.writeUInt16LE(0, 30);
    central.writeUInt16LE(0, 32);
    central.writeUInt16LE(0, 34);
    central.writeUInt16LE(0, 36);
    central.writeUInt32LE(0, 38);
    central.writeUInt32LE(offset, 42);
    centralParts.push(central, name);
    offset += local.length + name.length + content.length;
  }

  const centralDirectory = Buffer.concat(centralParts);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(0, 4);
  end.writeUInt16LE(0, 6);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(centralDirectory.length, 12);
  end.writeUInt32LE(offset, 16);
  end.writeUInt16LE(0, 20);
  return Buffer.concat([...localParts, centralDirectory, end]);
}

const CRC_TABLE = Array.from({ length: 256 }, (_, index) => {
  let value = index;
  for (let bit = 0; bit < 8; bit += 1) {
    value = (value & 1) !== 0 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
  }
  return value >>> 0;
});

function crc32(data: Buffer): number {
  let crc = 0xffffffff;
  for (const byte of data) crc = CRC_TABLE[(crc ^ byte) & 0xff]! ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

function simplePdf(pages: string[][]): Buffer {
  const objects: Buffer[] = [Buffer.alloc(0)];
  const pageObjectIds = pages.map((_, index) => 5 + index * 2);
  objects[1] = latin("<< /Type /Catalog /Pages 2 0 R >>");
  objects[2] = latin(
    `<< /Type /Pages /Kids [${pageObjectIds.map((id) => `${id} 0 R`).join(" ")}] /Count ${pages.length} >>`,
  );
  objects[3] = latin(
    "<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>",
  );
  objects[4] = latin(
    "<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold /Encoding /WinAnsiEncoding >>",
  );

  for (const [index, lines] of pages.entries()) {
    const pageId = 5 + index * 2;
    const contentId = pageId + 1;
    const commands = lines
      .map((line, lineIndex) => {
        const size = lineIndex === 0 ? 14 : 9;
        const font = lineIndex === 0 || lineIndex === 3 ? "F2" : "F1";
        const y = 565 - lineIndex * 12;
        return `BT /${font} ${size} Tf 28 ${y} Td (${pdfEscape(line)}) Tj ET`;
      })
      .join("\n");
    const footer = `BT /F1 9 Tf 28 28 Td (Assinatura: ___________________________________) Tj ET
BT /F1 9 Tf 720 28 Td (Página ${index + 1} de ${pages.length}) Tj ET`;
    const stream = latin(commands + "\n" + footer);
    objects[pageId] = latin(
      `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 842 595] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents ${contentId} 0 R >>`,
    );
    objects[contentId] = Buffer.concat([
      latin(`<< /Length ${stream.length} >>\nstream\n`),
      stream,
      latin("\nendstream"),
    ]);
  }

  const header = latin("%PDF-1.4\n%âãÏÓ\n");
  const parts: Buffer[] = [header];
  const offsets = [0];
  let offset = header.length;
  for (let id = 1; id < objects.length; id += 1) {
    offsets[id] = offset;
    const object = Buffer.concat([
      latin(`${id} 0 obj\n`),
      objects[id]!,
      latin("\nendobj\n"),
    ]);
    parts.push(object);
    offset += object.length;
  }
  const xrefOffset = offset;
  const xref = [
    `xref\n0 ${objects.length}\n`,
    "0000000000 65535 f \n",
    ...offsets
      .slice(1)
      .map((value) => `${String(value).padStart(10, "0")} 00000 n \n`),
    `trailer\n<< /Size ${objects.length} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF\n`,
  ].join("");
  parts.push(latin(xref));
  return Buffer.concat(parts);
}

function latin(value: string): Buffer {
  const normalized = value
    .replaceAll("—", "-")
    .replaceAll("–", "-")
    .replaceAll("“", '"')
    .replaceAll("”", '"');
  const winAnsi = [...normalized]
    .map((character) =>
      (character.codePointAt(0) ?? 0) <= 0xff ? character : "?",
    )
    .join("");
  return Buffer.from(winAnsi, "latin1");
}

function pdfEscape(value: string): string {
  return value
    .replaceAll("\\", "\\\\")
    .replaceAll("(", "\\(")
    .replaceAll(")", "\\)");
}

function fixed(value: string, size: number): string {
  const normalized = value.replaceAll(/\s+/g, " ").trim();
  return normalized.length > size
    ? `${normalized.slice(0, Math.max(1, size - 3))}...`
    : normalized.padEnd(size, " ");
}

function pad(value: number, size: number): string {
  return String(value).padStart(size, " ");
}

function formatBrazilianDate(date: string): string {
  const [year, month, day] = date.split("-");
  return `${day}/${month}/${year}`;
}
