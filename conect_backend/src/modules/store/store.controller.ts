import { BadRequestException, Body, Controller, Delete, Get, Param, Patch, Post, Query, ServiceUnavailableException, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { v2 as cloudinary } from 'cloudinary';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { StoreService } from './store.service';

const ADMIN_ROLES = [Role.ADMIN, Role.SUPER_ADMIN];
const SHOPPER_ROLES = [Role.PARENT, Role.TEACHER, Role.STUDENT];

@Controller('store')
@UseGuards(JwtAuthGuard, RolesGuard)
export class StoreController {
  constructor(private readonly store: StoreService) {}

  @Get('products')
  @Roles(...SHOPPER_ROLES, ...ADMIN_ROLES)
  products(@CurrentUser() user: JwtUser, @Query('category') category?: string) {
    return this.store.listProducts(user, category);
  }

  @Get('cart')
  @Roles(Role.PARENT)
  cart(@CurrentUser() user: JwtUser, @Query('childId') childId: string) {
    return this.store.getCart(user, childId);
  }

  @Post('cart/items')
  @Roles(Role.PARENT)
  addCartItem(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.store.addCartItem(user, body);
  }

  @Patch('cart/items/:itemId')
  @Roles(Role.PARENT)
  updateCartItem(@CurrentUser() user: JwtUser, @Param('itemId') itemId: string, @Body() body: any) {
    return this.store.updateCartItem(user, itemId, body);
  }

  @Delete('cart/items/:itemId')
  @Roles(Role.PARENT)
  removeCartItem(@CurrentUser() user: JwtUser, @Param('itemId') itemId: string) {
    return this.store.removeCartItem(user, itemId);
  }

  @Post('orders')
  @Roles(Role.PARENT)
  createOrder(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.store.createOrder(user, body);
  }

  @Get('orders')
  @Roles(...SHOPPER_ROLES, ...ADMIN_ROLES)
  orders(@CurrentUser() user: JwtUser) {
    return this.store.listOrders(user);
  }

  @Get('orders/:id')
  @Roles(...SHOPPER_ROLES, ...ADMIN_ROLES)
  order(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.store.getOrder(user, id);
  }

  @Post('orders/:id/payment')
  @Roles(Role.PARENT)
  submitPayment(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.store.submitPayment(user, id, body);
  }

  @Post('orders/:id/cancel')
  @Roles(Role.PARENT, Role.ADMIN)
  cancelOrder(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.store.cancelOrder(user, id);
  }

  @Get('admin/products')
  @Roles(...ADMIN_ROLES)
  adminProducts(@CurrentUser() user: JwtUser) {
    return this.store.listProducts(user, undefined, true);
  }

  @Post('admin/products')
  @Roles(...ADMIN_ROLES)
  createProduct(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.store.createProduct(user, body);
  }

  @Post('admin/upload-image')
  @Roles(...ADMIN_ROLES)
  @UseInterceptors(FileInterceptor('file', {
    limits: { fileSize: 5 * 1024 * 1024 },
    fileFilter: (_req, file, callback) => {
      if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.mimetype)) {
        return callback(new BadRequestException('Choose a JPG, PNG, or WEBP product image.'), false);
      }
      callback(null, true);
    },
  }))
  async uploadProductImage(@UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) throw new BadRequestException('Choose a product image first.');
    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;
    if (!cloudName || !apiKey || !apiSecret) {
      throw new ServiceUnavailableException('Product image upload is not configured. Add CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET to conect_backend/.env, then restart the backend.');
    }
    cloudinary.config({ cloud_name: cloudName, api_key: apiKey, api_secret: apiSecret });
    return new Promise<{ publicUrl: string }>((resolve, reject) => {
      const stream = cloudinary.uploader.upload_stream(
        { resource_type: 'image', folder: 'conect_school_store' },
        (error, result) => {
          if (error || !result?.secure_url) {
            return reject(new BadRequestException('Product image upload failed.'));
          }
          resolve({ publicUrl: result.secure_url });
        },
      );
      stream.end(file.buffer);
    });
  }

  @Patch('admin/products/:id')
  @Roles(...ADMIN_ROLES)
  updateProduct(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.store.updateProduct(user, id, body);
  }

  @Delete('admin/products/:id')
  @Roles(...ADMIN_ROLES)
  deleteProduct(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.store.deleteProduct(user, id);
  }

  @Post('admin/variants/:id/stock')
  @Roles(...ADMIN_ROLES)
  adjustStock(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.store.adjustStock(user, id, body);
  }

  @Patch('admin/orders/:id')
  @Roles(...ADMIN_ROLES)
  adminUpdateOrder(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.store.adminUpdateOrder(user, id, body);
  }

  @Post('teacher/orders/:id/distribute')
  @Roles(Role.TEACHER)
  distribute(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.store.distribute(user, id, body);
  }
}
