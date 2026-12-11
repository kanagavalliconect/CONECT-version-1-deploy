import { AppController } from './app.controller';

describe('AppController', () => {
  let controller: AppController;

  beforeEach(() => {
    controller = new AppController();
  });

  it('should be defined', () => {
    expect(controller).toBeDefined();
  });

  it('health returns ok status', () => {
    const result = controller.health();
    expect(result.status).toBe('ok');
    expect(result.service).toBe('conect-api');
  });
});
