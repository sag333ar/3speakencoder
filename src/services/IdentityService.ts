import { EncoderConfig } from '../config/ConfigLoader';
import * as crypto from 'crypto';
import { logger } from './Logger';

// ES Module loader function
async function loadESModule(moduleName: string) {
  const module = await eval(`import("${moduleName}")`);
  return module;
}

export interface JWSPayload {
  [key: string]: any;
}

export class IdentityService {
  private config: EncoderConfig;
  private identity: any = null;

  constructor(config: EncoderConfig) {
    this.config = config;
  }

  async initialize(): Promise<void> {
    try {
      // Load ES modules dynamically
      const Ed25519ProviderModule = await loadESModule('key-did-provider-ed25519');
      const KeyResolverModule = await loadESModule('key-did-resolver');
      const DIDModule = await loadESModule('dids');
      
      const { Ed25519Provider } = Ed25519ProviderModule;
      const { DID } = DIDModule;
      
      // Handle KeyResolver - it exports both default.getResolver and direct getResolver
      let KeyResolver: any;
      if (KeyResolverModule.getResolver) {
        // Direct export
        KeyResolver = KeyResolverModule;
      } else if (KeyResolverModule.default && KeyResolverModule.default.getResolver) {
        // Default export
        KeyResolver = KeyResolverModule.default;
      } else {
        throw new Error('Could not find getResolver function in key-did-resolver module');
      }
      
      let privateKey: Buffer | null = null;
      
      if (this.config.node.privateKey) {
        // Use provided private key (base64 encoded)
        privateKey = Buffer.from(this.config.node.privateKey, 'base64');
      } else {
        // Generate new private key if none provided
        logger.warn('⚠️ No encoder private key configured - generating new one');
        privateKey = crypto.randomBytes(32);
        const base64Key = privateKey.toString('base64');
        logger.info('🔑 Generated encoder authentication key (save this to your .env):');
        logger.info('   Add to .env: ENCODER_PRIVATE_KEY=' + base64Key);
        logger.info('   📝 Note: This is NOT your Hive key - it\'s for encoder-gateway authentication');
      }

      // Create Ed25519 provider and DID (matching old encoder exactly)
      const provider = new Ed25519Provider(privateKey);
      const did = new DID({ 
        provider: provider, 
        resolver: KeyResolver.default.getResolver() 
      });
      
      await did.authenticate();
      this.identity = did;
      
      logger.info(`🔐 Identity initialized: ${did.id}`);
    } catch (error) {
      logger.error('❌ Failed to initialize identity:', error);
      throw error;
    }
  }

  async createJWS(payload: JWSPayload): Promise<any> {
    try {
      if (!this.identity) {
        throw new Error('Identity not initialized - cannot create JWS without private key');
      }
      
      // Use the DID library's createJWS method (exactly like old encoder)
      return await this.identity.createJWS(payload);
    } catch (error) {
      logger.error('❌ Failed to create JWS:', error);
      throw error;
    }
  }

  getDIDKey(): string {
    return this.identity?.id || 'no-identity';
  }

  getIdentity(): any {
    return this.identity;
  }
}