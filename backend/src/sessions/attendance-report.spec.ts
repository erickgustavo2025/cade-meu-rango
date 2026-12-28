import {
  AttendanceReportData,
  buildAttendancePdf,
  buildAttendanceXlsx,
} from "./attendance-report";

const data: AttendanceReportData = {
  date: "2026-08-30",
  generatedAt: "30/08/2026 12:30:00",
  summaries: [
    {
      classroom: "2º A ADM",
      registered: 2,
      present: 1,
      absent: 1,
      pending: 0,
      eating: 1,
      notEating: 1,
    },
  ],
  rows: [
    {
      classroom: "2º A ADM",
      enrollment: "2026001",
      student: "João da Silva",
      attendance: "Presente",
      meal: "Sim",
      studentIntent: "Vai comer",
      source: "Representante",
    },
  ],
};

describe("attendance reports", () => {
  it("creates an XLSX ZIP with both worksheets", () => {
    const result = buildAttendanceXlsx(data);
    expect(result.subarray(0, 4).toString("hex")).toBe("504b0304");
    expect(result.includes(Buffer.from("xl/worksheets/sheet1.xml"))).toBe(true);
    expect(result.includes(Buffer.from("xl/worksheets/sheet2.xml"))).toBe(true);
    expect(result.subarray(-22, -18).toString("hex")).toBe("504b0506");
    const endOffset = result.length - 22;
    expect(result.readUInt16LE(endOffset + 10)).toBe(7);
    const centralOffset = result.readUInt32LE(endOffset + 16);
    expect(result.readUInt32LE(centralOffset)).toBe(0x02014b50);
  });

  it("preserva nomes longos e pagina a ata de 517 alunos fictícios", () => {
    const rows = Array.from({ length: 517 }, (_, index) => ({
      ...data.rows[0]!,
      student: `Aluno fictício de nome muito comprido da Silva ${index + 1}`,
      enrollment: String(index + 1),
    }));
    const pdf = buildAttendancePdf({ ...data, rows }).toString("latin1");
    expect(pdf.match(/Aluno fictício/g)).toHaveLength(517);
    expect(pdf).toContain("Silva 517");
    expect(pdf).toContain("Página 29 de 29");
    expect(pdf.match(/Assinatura:/g)).toHaveLength(29);
    expect(pdf).toContain("/MediaBox [0 0 842 595]");
  });

  it("creates a PDF with a valid xref pointer", () => {
    const result = buildAttendancePdf(data);
    expect(result.subarray(0, 8).toString("latin1")).toBe("%PDF-1.4");
    const text = result.toString("latin1");
    const match = /startxref\n(\d+)\n%%EOF/.exec(text);
    expect(match).not.toBeNull();
    const xrefOffset = Number(match?.[1]);
    expect(result.subarray(xrefOffset, xrefOffset + 4).toString()).toBe("xref");
  });
});
