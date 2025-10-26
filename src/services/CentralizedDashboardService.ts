import express from 'express';
import axios from 'axios';
import { logger } from './Logger';

export class CentralizedDashboardService {
  private app: express.Application;
  private server: any;
  private port: number;
  private encoderUrls: string[];

  constructor(port: number = 3001) {
    this.port = port;
    this.app = express();
    this.server = require('http').createServer(this.app);
    
    // Define encoder URLs
    this.encoderUrls = [];
    for (let i = 1; i <= 8; i++) {
      this.encoderUrls.push(`http://encoder-${i}:3001`);
    }
    
    this.setupExpress();
  }

  private setupExpress(): void {
    // Serve static files
    this.app.use(express.static(require('path').join(__dirname, '../dashboard')));
    
    // Root route to serve dashboard
    this.app.get('/', (req, res) => {
      res.sendFile(require('path').join(__dirname, '../dashboard/index.html'));
    });

    // Centralized status endpoint
    this.app.get('/api/status', async (req, res) => {
      try {
        const encoderStatuses = await this.getAllEncoderStatuses();
        const aggregatedStatus = this.aggregateStatus(encoderStatuses);
        res.json(aggregatedStatus);
      } catch (error: any) {
        logger.error('Failed to get aggregated status:', error);
        res.status(500).json({ error: 'Failed to get status' });
      }
    });

    // Individual encoder status
    this.app.get('/api/encoder/:id/status', async (req, res) => {
      try {
        const encoderId = parseInt(req.params.id);
        if (encoderId < 1 || encoderId > 8) {
          res.status(400).json({ error: 'Invalid encoder ID' });
          return;
        }
        
        const encoderUrl = this.encoderUrls[encoderId - 1];
        const response = await axios.get(`${encoderUrl}/api/status`, { timeout: 5000 });
        res.json(response.data);
      } catch (error: any) {
        logger.error(`Failed to get status for encoder ${req.params.id}:`, error);
        res.status(500).json({ error: 'Failed to get encoder status' });
      }
    });

    // Health check endpoint
    this.app.get('/api/health', (req, res) => {
      res.json({ status: 'ok', timestamp: new Date().toISOString() });
    });

    // All encoders health check
    this.app.get('/api/encoders/health', async (req, res) => {
      try {
        const healthChecks = await Promise.allSettled(
          this.encoderUrls.map(url => 
            axios.get(`${url}/api/health`, { timeout: 3000 })
              .then(response => ({ url, status: 'healthy', data: response.data }))
              .catch(error => ({ url, status: 'unhealthy', error: error.message }))
          )
        );
        
        const results = healthChecks.map((result, index) => ({
          encoderId: index + 1,
          encoderUrl: this.encoderUrls[index],
          ...(result.status === 'fulfilled' ? result.value : { status: 'error', error: result.reason })
        }));
        
        res.json({ encoders: results });
      } catch (error: any) {
        logger.error('Failed to check encoder health:', error);
        res.status(500).json({ error: 'Failed to check health' });
      }
    });
  }

  private async getAllEncoderStatuses() {
    const statusPromises = this.encoderUrls.map(async (url, index) => {
      try {
        const response = await axios.get(`${url}/api/status`, { timeout: 5000 });
        return {
          encoderId: index + 1,
          url,
          status: 'online',
          data: response.data
        };
      } catch (error: any) {
        return {
          encoderId: index + 1,
          url,
          status: 'offline',
          error: error.message
        };
      }
    });

    return Promise.all(statusPromises);
  }

  private aggregateStatus(encoderStatuses: any[]) {
    const onlineEncoders = encoderStatuses.filter(e => e.status === 'online');
    const offlineEncoders = encoderStatuses.filter(e => e.status === 'offline');
    
    const totalActiveJobs = onlineEncoders.reduce((sum, e) => sum + (e.data.activeJobs || 0), 0);
    const totalProcessedJobs = onlineEncoders.reduce((sum, e) => sum + (e.data.totalJobs || 0), 0);
    
    return {
      clusterStatus: {
        totalEncoders: 8,
        onlineEncoders: onlineEncoders.length,
        offlineEncoders: offlineEncoders.length,
        totalActiveJobs,
        totalProcessedJobs,
        lastCheck: new Date().toISOString()
      },
      encoders: encoderStatuses.map(e => ({
        id: e.encoderId,
        status: e.status,
        url: e.url,
        data: e.data || null,
        error: e.error || null
      }))
    };
  }

  async start(): Promise<void> {
    return new Promise((resolve) => {
      this.server.listen(this.port, () => {
        logger.info(`🎯 Centralized Dashboard Service started on port ${this.port}`);
        resolve();
      });
    });
  }

  async stop(): Promise<void> {
    return new Promise((resolve) => {
      this.server.close(() => {
        logger.info('Centralized Dashboard Service stopped');
        resolve();
      });
    });
  }
}
