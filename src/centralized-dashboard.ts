import { CentralizedDashboardService } from './services/CentralizedDashboardService';
import { logger } from './services/Logger';

async function main() {
  try {
    logger.info('🚀 Starting Centralized Dashboard Service...');
    
    const dashboard = new CentralizedDashboardService(3001);
    await dashboard.start();
    
    logger.info('✅ Centralized Dashboard Service is running!');
    logger.info('📊 Dashboard available at: http://localhost:3001');
    logger.info('🔍 Individual encoder status: http://localhost:3001/api/encoder/{1-8}/status');
    logger.info('❤️ Health check: http://localhost:3001/api/encoders/health');
    
    // Graceful shutdown
    process.on('SIGINT', async () => {
      logger.info('🛑 Shutting down Centralized Dashboard Service...');
      await dashboard.stop();
      process.exit(0);
    });
    
    process.on('SIGTERM', async () => {
      logger.info('🛑 Shutting down Centralized Dashboard Service...');
      await dashboard.stop();
      process.exit(0);
    });
    
  } catch (error: any) {
    logger.error('💥 Failed to start Centralized Dashboard Service:', error);
    process.exit(1);
  }
}

main();
