import { Injectable } from '@nestjs/common';
import * as XLSX from 'xlsx';

@Injectable()
export class ExcelExportService {
  /**
   * Build an XLSX buffer from a list of row objects.
   * All values are real — computed by ReportsV3Service. This service
   * only formats. No fake data path exists.
   */
  build(sheetName: string, rows: Record<string, any>[], title?: string): Buffer {
    const header: string[] = rows.length > 0 ? Object.keys(rows[0]) : [];
    const data: any[][] = [header];

    if (title) {
      data.unshift([title]);
      data.unshift([]);
    }

    for (const row of rows) {
      data.push(header.map((h) => this.coerce(row[h])));
    }

    const ws = XLSX.utils.aoa_to_sheet(data);
    // Auto column widths
    if (header.length > 0) {
      ws['!cols'] = header.map((h) => {
        const maxLen = Math.max(
          h.length,
          ...rows.map((r) => String(r[h] ?? '').length),
        );
        return { wch: Math.min(40, Math.max(10, maxLen + 2)) };
      });
    }

    const wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, ws, sheetName.substring(0, 31));
    return XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
  }

  private coerce(v: any): any {
    if (v === null || v === undefined) return '';
    if (typeof v === 'number' || typeof v === 'boolean') return v;
    if (v instanceof Date) return v.toISOString();
    return String(v);
  }
}