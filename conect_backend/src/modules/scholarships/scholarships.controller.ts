import { BadRequestException, Body, Controller, Delete, Get, Param, Patch, Post, Query, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Response } from 'express';
import { Res } from '@nestjs/common';
import * as XLSX from 'xlsx';
import PDFDocument from 'pdfkit';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { ScholarshipsService } from './scholarships.service';

@Controller('scholarships')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class ScholarshipsController {
  constructor(private readonly scholarships: ScholarshipsService) {}
  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser) { return this.scholarships.dashboard(user); }
  @Get('applications') applications(@CurrentUser() user: JwtUser, @Query() query: any) { return this.scholarships.applications(user, query); }
  @Get('applications/:id/history') applicationHistory(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.scholarships.applicationHistory(user, id); }
  @Get('children') children(@CurrentUser() user: JwtUser) { return this.scholarships.children(user); }
  @Get('students') students(@CurrentUser() user: JwtUser) { return this.scholarships.students(user); }
  @Get('classes') classes(@CurrentUser() user: JwtUser) { return this.scholarships.classes(user); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.scholarships.list(user, query); }
  @Post() create(@CurrentUser() user: JwtUser, @Body() body: any) { return this.scholarships.save(user, body); }
  @Patch(':id') update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.scholarships.save(user, body, id); }
  @Delete(':id') remove(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.scholarships.remove(user, id); }
  @Get(':id/eligibility') eligibility(@CurrentUser() user: JwtUser, @Param('id') id: string, @Query('studentProfileId') studentProfileId?: string) { return this.scholarships.eligibility(user, id, studentProfileId); }
  @Post(':id/apply') apply(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.scholarships.apply(user, id, body); }
  @Patch('applications/:id/review') review(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.scholarships.review(user, id, body); }
  @Patch('applications/:id/teacher-verification') verifyApplication(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.scholarships.verifyApplication(user, id, body); }
  @Get('applications/:id/documents/:index') document(@CurrentUser() user: JwtUser, @Param('id') id: string, @Param('index') index: string) { return this.scholarships.documentLink(user, id, Number(index)); }
  @Post(':id/recommend') recommend(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.scholarships.recommend(user, id, body); }
  @Post('documents')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 12 * 1024 * 1024 } }))
  upload(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file) throw new BadRequestException('Choose a document to upload.');
    if (!['application/pdf', 'image/jpeg', 'image/png'].includes(file.mimetype)) throw new BadRequestException('Upload a PDF, JPG, or PNG document.');
    return this.scholarships.upload(user, file);
  }
  @Get('reports/export')
  async exportReport(@CurrentUser() user: JwtUser, @Query('format') format: string, @Res() response: Response) {
    const rows = await this.scholarships.reportRows(user);
    const safeRows = rows.map(row => ({ Scholarship: row.scholarship?.name ?? '', Student: row.student?.user?.name ?? '', Admission: row.student?.admissionNo ?? '', Class: [row.student?.classRoom?.name, row.student?.classRoom?.section].filter(Boolean).join(' '), Status: row.status, Award: row.disbursedAmount ?? '', Submitted: row.submittedAt?.toISOString() ?? '' }));
    if (format === 'xlsx') {
      const sheet = XLSX.utils.json_to_sheet(safeRows);
      const book = XLSX.utils.book_new();
      XLSX.utils.book_append_sheet(book, sheet, 'Scholarship Applications');
      const output = XLSX.write(book, { type: 'buffer', bookType: 'xlsx' });
      response.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      response.setHeader('Content-Disposition', 'attachment; filename="scholarship-applications.xlsx"');
      return response.send(output);
    }
    if (format === 'pdf') {
      const document = new PDFDocument({ size: 'A4', margin: 36 });
      const chunks: Buffer[] = [];
      document.on('data', chunk => chunks.push(Buffer.from(chunk)));
      const finished = new Promise<Buffer>((resolve, reject) => { document.on('end', () => resolve(Buffer.concat(chunks))); document.on('error', reject); });
      document.fontSize(18).fillColor('#0F172A').text('Scholarship Applications', { continued: false });
      document.moveDown(0.5).fontSize(9).fillColor('#475569').text(`Generated ${new Date().toLocaleDateString()} · ${safeRows.length} applications`);
      document.moveDown();
      for (const row of safeRows) {
        document.fontSize(11).fillColor('#172033').text(`${row.Scholarship} · ${row.Student}`, { continued: false });
        document.fontSize(9).fillColor('#64748B').text(`${row.Class || 'Class not assigned'} · ${row.Status} · Award: ${row.Award || '—'} · Submitted: ${row.Submitted || '—'}`);
        document.moveDown(0.45);
        if (document.y > 740) document.addPage();
      }
      document.end();
      const output = await finished;
      response.setHeader('Content-Type', 'application/pdf');
      response.setHeader('Content-Disposition', 'attachment; filename="scholarship-applications.pdf"');
      return response.send(output);
    }
    throw new BadRequestException('Choose pdf or xlsx report format.');
  }
}
