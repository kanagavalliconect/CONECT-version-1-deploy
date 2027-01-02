import { BadRequestException, Body, Controller, Get, Param, Patch, Post, Query, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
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
import { TaskManagementService } from './task-management.service';

@Controller('tasks')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF')
export class TaskManagementController {
  constructor(private readonly tasks: TaskManagementService) {}
  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser) { return this.tasks.dashboard(user); }
  @Get('recipients') recipients(@CurrentUser() user: JwtUser, @Query() query: any) { return this.tasks.recipients(user, query); }
  @Get('children') children(@CurrentUser() user: JwtUser) { return this.tasks.children(user); }
  @Get('templates') templates(@CurrentUser() user: JwtUser) { return this.tasks.templates(user); }
  @Get('reports/export') async exportReport(@CurrentUser() user: JwtUser, @Query('format') format: string, @Res() response: Response) {
    const tasks = await this.tasks.reportRows(user);
    const rows = tasks.flatMap(task => task.assignments.map(assignment => ({ Task: task.title, 'Task ID': task.taskCode, Category: task.category, Priority: task.priority, Assignee: assignment.assignee, Status: assignment.status, Progress: assignment.progress, Deadline: assignment.dueAt?.toISOString() ?? task.dueAt?.toISOString() ?? '', Submitted: assignment.submissions[0]?.submittedAt?.toISOString() ?? '', Marks: assignment.submissions[0]?.marks ?? '' })));
    if (format === 'xlsx') {
      const sheet = XLSX.utils.json_to_sheet(rows); const book = XLSX.utils.book_new(); XLSX.utils.book_append_sheet(book, sheet, 'Tasks');
      response.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'); response.setHeader('Content-Disposition', 'attachment; filename="school-task-report.xlsx"');
      response.send(XLSX.write(book, { type: 'buffer', bookType: 'xlsx' })); return;
    }
    if (format !== 'pdf') throw new BadRequestException('Choose PDF or Excel report format.');
    response.setHeader('Content-Type', 'application/pdf'); response.setHeader('Content-Disposition', 'attachment; filename="school-task-report.pdf"');
    const pdf = new PDFDocument({ margin: 36, size: 'A4' }); pdf.pipe(response); pdf.fontSize(18).text('School Task Management Report'); pdf.moveDown();
    rows.forEach(row => pdf.fontSize(9).text(`${row['Task ID']} | ${row.Task} | ${row.Assignee} | ${row.Status} | ${row.Progress}% | ${row.Deadline}`)); pdf.end();
  }
  @Post('templates') createTemplate(@CurrentUser() user: JwtUser, @Body() body: any) { return this.tasks.saveTemplate(user, body); }
  @Patch('templates/:id') updateTemplate(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.saveTemplate(user, body, id); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.tasks.list(user, query); }
  @Post() create(@CurrentUser() user: JwtUser, @Body() body: any) { return this.tasks.create(user, body); }
  @Get(':id') detail(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.tasks.detail(user, id); }
  @Patch(':id') update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.update(user, id, body); }
  @Patch(':id/assignments') reassign(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.reassign(user, id, body); }
  @Post(':id/comments') comment(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.comment(user, id, body); }
  @Get(':id/history') history(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.tasks.history(user, id); }
  @Patch('assignments/:id/status') status(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.updateStatus(user, id, body); }
  @Post('assignments/:id/submissions') submit(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.submit(user, id, body); }
  @Patch('submissions/:id/review') review(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.tasks.review(user, id, body); }
  @Post('attachments')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 20 * 1024 * 1024 } }))
  upload(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file) throw new BadRequestException('Choose a task file to upload.');
    if (file.size > 20 * 1024 * 1024) throw new BadRequestException('Files must be 20 MB or smaller.');
    if (!/^(application\/pdf|image\/(jpeg|png|webp)|application\/msword|application\/vnd\.openxmlformats-officedocument\.(wordprocessingml\.document|spreadsheetml\.sheet)|application\/vnd\.ms-excel|text\/plain)$/.test(file.mimetype)) throw new BadRequestException('Upload a PDF, image, Word, Excel or text document.');
    return this.tasks.upload(user, file);
  }
  @Get('files/link') file(@CurrentUser() user: JwtUser, @Query('key') key: string) { return this.tasks.fileLink(user, key); }
}
