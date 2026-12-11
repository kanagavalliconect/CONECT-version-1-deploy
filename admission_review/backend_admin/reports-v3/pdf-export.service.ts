import { Injectable } from '@nestjs/common';
import PDFDocument = require('pdfkit');

@Injectable()
export class PdfExportService {
  /**
   * Minimal PDF generator — a clean table layout.
   * All data comes from ReportsV3Service (real DB). This service only
   * renders. If pdfkit is not installed, add `pdfkit` + `@types/pdfkit`.
   */
  async build(opts: {
    title: string;
    subtitle?: string;
    institution: string;
    academicYear?: string;
    generatedAt: Date;
    columns: { key: string; label: string; width?: number }[];
    rows: Record<string, any>[];
  }): Promise<Buffer> {
    return new Promise((resolve, reject) => {
      try {
        const doc = new PDFDocument({ margin: 30, size: 'A4' });
        const chunks: Buffer[] = [];
        doc.on('data', (c: Buffer) => chunks.push(c));
        doc.on('end', () => resolve(Buffer.concat(chunks)));
        doc.on('error', reject);

        // Header
        doc.fontSize(16).font('Helvetica-Bold').text(opts.institution, { align: 'left' });
        if (opts.academicYear) {
          doc.fontSize(10).font('Helvetica').text(`AY ${opts.academicYear}`);
        }
        doc.moveDown(0.5);
        doc.fontSize(13).font('Helvetica-Bold').text(opts.title);
        if (opts.subtitle) {
          doc.fontSize(9).font('Helvetica').fillColor('#555').text(opts.subtitle);
        }
        doc.fillColor('#000');
        doc.fontSize(8).fillColor('#666').text(
          `Generated ${opts.generatedAt.toISOString().replace('T', ' ').substring(0, 19)}`,
        );
        doc.moveDown(1);

        // Table
        const pageWidth = doc.page.width - doc.page.margins.left - doc.page.margins.right;
        const totalWidth = opts.columns.reduce((s, c) => s + (c.width ?? 1), 0);
        const widths = opts.columns.map((c) => ((c.width ?? 1) / totalWidth) * pageWidth);

        const drawRow = (cells: string[], bold = false) => {
          const y = doc.y;
          const font = bold ? 'Helvetica-Bold' : 'Helvetica';
          doc.fontSize(8).font(font);
          let x = doc.page.margins.left;
          cells.forEach((cell, i) => {
            doc.text(cell, x + 2, y + 2, {
              width: widths[i] - 4,
              height: 20,
              ellipsis: true,
            });
            x += widths[i];
          });
          doc.y = y + 18;
          doc.moveTo(doc.page.margins.left, doc.y)
            .lineTo(doc.page.width - doc.page.margins.right, doc.y)
            .strokeColor('#ddd').stroke();
        };

        drawRow(opts.columns.map((c) => c.label), true);
        for (const row of opts.rows) {
          if (doc.y > doc.page.height - 60) doc.addPage();
          drawRow(opts.columns.map((c) => String(row[c.key] ?? '')));
        }

        doc.end();
      } catch (e) {
        reject(e);
      }
    });
  }
}