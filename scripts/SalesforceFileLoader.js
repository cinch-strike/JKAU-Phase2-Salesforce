const jsforce = require('jsforce');
const fs = require('fs-extra');
const path = require('path');
const csv = require('csv-parser');
const { getObjectConfig } = require('./objectConfig');
require('dotenv').config();

class SalesforceFileLoader {
    constructor() {
        this.conn = new jsforce.Connection({
            loginUrl: process.env.SF_LOGIN_URL || 'https://login.salesforce.com',
            version: process.env.SF_API_VERSION || '59.0'
        });
        
        this.batchSize = parseInt(process.env.BATCH_SIZE) || 50;
        this.maxFileSizeMB = parseInt(process.env.MAX_FILE_SIZE_MB) || 35;
        this.results = {
            processed: 0,
            successful: 0,
            failed: 0,
            errors: []
        };
    }

    async connect() {
        try {
            console.log('🔌 Connecting to Salesforce...');
            await this.conn.login(process.env.SF_USERNAME, process.env.SF_PASSWORD);
            console.log('✅ Connected to Salesforce successfully');
            console.log(`📊 Organization: ${this.conn.instanceUrl}`);
            return true;
        } catch (error) {
            console.error('❌ Failed to connect to Salesforce:', error.message);
            throw error;
        }
    }

    async parseClientExport(filePath) {
        console.log('📄 Parsing ClientExport.txt...');
        const records = [];
        
        return new Promise((resolve, reject) => {
            fs.createReadStream(filePath)
                .pipe(csv({ separator: '\t' }))
                .on('data', (row) => {
                    // Clean up the row data
                    const cleanRow = {};
                    Object.keys(row).forEach(key => {
                        const cleanKey = key.trim();
                        cleanRow[cleanKey] = row[key] ? row[key].trim() : '';
                    });
                    records.push(cleanRow);
                })
                .on('end', () => {
                    console.log(`✅ Parsed ${records.length} records from ClientExport.txt`);
                    resolve(records);
                })
                .on('error', reject);
        });
    }

    async getRecordMapping(maximiserIds, objectType) {
        console.log(`🔍 Querying ${objectType} records by Maximiser_ID__c...`);
        
        const config = getObjectConfig(objectType);
        const uniqueIds = [...new Set(maximiserIds)];
        const recordMap = new Map();
        
        // Query in batches to avoid SOQL limits
        for (let i = 0; i < uniqueIds.length; i += 200) {
            const batch = uniqueIds.slice(i, i + 200);
            const quotedIds = batch.map(id => `'${id}'`).join(',');
            
            const query = `SELECT ${config.queryFields.join(', ')} FROM ${config.objectApiName} WHERE ${config.lookupField} IN (${quotedIds})`;
            
            try {
                const result = await this.conn.query(query);
                result.records.forEach(record => {
                    recordMap.set(record[config.lookupField], {
                        id: record.Id,
                        name: record[config.displayNameField] || record.Name,
                        record: record
                    });
                });
            } catch (error) {
                console.error(`❌ Error querying ${objectType} batch ${i/200 + 1}:`, error.message);
            }
        }
        
        console.log(`✅ Found ${recordMap.size} matching ${config.description}`);
        return recordMap;
    }

    getPhysicalFileName(baseFileName, extension, folderPath) {
        // Handle the date suffix in physical file names
        const files = fs.readdirSync(folderPath);
        
        // Normalize the base filename for better matching
        // Replace common variations like / with spaces, remove special chars
        const normalizedBase = baseFileName
            .replace(/\//g, ' ')     // Replace slashes with spaces
            .replace(/:/g, ' ')      // Replace colons with spaces  
            .replace(/\s+/g, ' ')    // Normalize multiple spaces
            .trim();
        
        const targetPattern = new RegExp(`^${this.escapeRegExp(normalizedBase)}.*\\${extension}$`, 'i');
        
        // Also try the original filename pattern
        const originalPattern = new RegExp(`^${this.escapeRegExp(baseFileName)}.*\\${extension}$`, 'i');
        
        let matchingFile = files.find(file => targetPattern.test(file));
        
        // If no match found with normalized name, try original
        if (!matchingFile) {
            matchingFile = files.find(file => originalPattern.test(file));
        }
        
        return matchingFile || null;
    }

    escapeRegExp(string) {
        return string.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    }

    async readFileAsBase64(filePath) {
        try {
            const stats = fs.statSync(filePath);
            const fileSizeMB = stats.size / (1024 * 1024);
            
            if (fileSizeMB > this.maxFileSizeMB) {
                throw new Error(`File size ${fileSizeMB.toFixed(2)}MB exceeds limit of ${this.maxFileSizeMB}MB`);
            }
            
            const fileBuffer = fs.readFileSync(filePath);
            return fileBuffer.toString('base64');
        } catch (error) {
            throw new Error(`Failed to read file ${filePath}: ${error.message}`);
        }
    }

    async createContentDocument(fileName, fileExtension, base64Content, title) {
        const contentDocument = {
            Title: title || fileName,
            PathOnClient: `${fileName}${fileExtension}`,
            VersionData: base64Content,
            ContentLocation: 'S', // Salesforce
            FirstPublishLocationId: null // Will be set via ContentDocumentLink
        };
        
        try {
            const result = await this.conn.sobject('ContentVersion').create(contentDocument);
            
            if (result.success) {
                // Get the ContentDocumentId from the created ContentVersion
                const cvQuery = await this.conn.query(
                    `SELECT ContentDocumentId FROM ContentVersion WHERE Id = '${result.id}'`
                );
                return cvQuery.records[0].ContentDocumentId;
            } else {
                throw new Error(`ContentVersion creation failed: ${JSON.stringify(result.errors)}`);
            }
        } catch (error) {
            throw new Error(`Failed to create ContentDocument: ${error.message}`);
        }
    }

    async createContentDocumentLink(contentDocumentId, linkedEntityId, shareType = 'V') {
        const link = {
            ContentDocumentId: contentDocumentId,
            LinkedEntityId: linkedEntityId,
            ShareType: shareType, // V = Viewer, C = Collaborator, I = Inferred
            Visibility: 'AllUsers'
        };
        
        try {
            const result = await this.conn.sobject('ContentDocumentLink').create(link);
            if (!result.success) {
                throw new Error(`ContentDocumentLink creation failed: ${JSON.stringify(result.errors)}`);
            }
            return result.id;
        } catch (error) {
            throw new Error(`Failed to create ContentDocumentLink: ${error.message}`);
        }
    }

    async processFileRecord(record, recordMap, dataFolderPath, objectType) {
        const maximiserId = record.Client_Id;
        const fileName = record.Filename;
        const extension = record.Extension;
        
        if (!recordMap.has(maximiserId)) {
            throw new Error(`No ${objectType} found for Maximiser_ID__c: ${maximiserId}`);
        }
        
        const parentRecord = recordMap.get(maximiserId);
        const folderPath = path.join(dataFolderPath, maximiserId);
        
        if (!fs.existsSync(folderPath)) {
            throw new Error(`Folder not found: ${folderPath}`);
        }
        
        const physicalFileName = this.getPhysicalFileName(fileName, extension, folderPath);
        if (!physicalFileName) {
            throw new Error(`Physical file not found for: ${fileName}${extension} in ${folderPath}`);
        }
        
        const filePath = path.join(folderPath, physicalFileName);
        console.log(`📎 Processing: ${physicalFileName} for ${objectType}: ${parentRecord.name}`);
        
        // Read file and convert to base64
        const base64Content = await this.readFileAsBase64(filePath);
        
        // Create ContentDocument
        const contentDocumentId = await this.createContentDocument(
            fileName, 
            extension, 
            base64Content,
            `${fileName}${extension}`
        );
        
        // Link to parent record
        await this.createContentDocumentLink(contentDocumentId, parentRecord.id);
        
        return {
            recordId: record.Record_Id,
            fileName: `${fileName}${extension}`,
            parentId: parentRecord.id,
            parentName: parentRecord.name,
            contentDocumentId: contentDocumentId,
            objectType: objectType
        };
    }

    async processFiles(clientExportPath, dataFolderPath, objectType = 'Account') {
        console.log('🚀 Starting file processing...');
        console.log(`📁 Data folder: ${dataFolderPath}`);
        console.log(`📋 Object type: ${objectType}`);
        
        // Parse the export file
        const records = await this.parseClientExport(clientExportPath);
        
        if (records.length === 0) {
            console.log('⚠️  No records found in ClientExport.txt');
            return this.results;
        }
        
        // Get unique Maximiser IDs
        const maximiserIds = [...new Set(records.map(r => r.Client_Id))];
        
        // Get record mapping
        const recordMap = await this.getRecordMapping(maximiserIds, objectType);
        
        // Process files in batches
        console.log(`🔄 Processing ${records.length} files in batches of ${this.batchSize}...`);
        
        for (let i = 0; i < records.length; i += this.batchSize) {
            const batch = records.slice(i, i + this.batchSize);
            console.log(`\n📦 Processing batch ${Math.floor(i/this.batchSize) + 1}/${Math.ceil(records.length/this.batchSize)} (${batch.length} files)`);
            
            const batchPromises = batch.map(async (record, index) => {
                try {
                    this.results.processed++;
                    const result = await this.processFileRecord(record, recordMap, dataFolderPath, objectType);
                    this.results.successful++;
                    console.log(`  ✅ ${index + 1}/${batch.length}: ${result.fileName} → ${result.parentName}`);
                    return result;
                } catch (error) {
                    this.results.failed++;
                    const errorInfo = {
                        recordId: record.Record_Id,
                        fileName: `${record.Filename}${record.Extension}`,
                        maximiserId: record.Client_Id,
                        error: error.message
                    };
                    this.results.errors.push(errorInfo);
                    console.log(`  ❌ ${index + 1}/${batch.length}: ${record.Filename}${record.Extension} - ${error.message}`);
                    return null;
                }
            });
            
            await Promise.all(batchPromises);
            
            // Small delay between batches to avoid rate limits
            if (i + this.batchSize < records.length) {
                await new Promise(resolve => setTimeout(resolve, 1000));
            }
        }
        
        return this.results;
    }

    printSummary() {
        console.log('\n' + '='.repeat(60));
        console.log('📊 PROCESSING SUMMARY');
        console.log('='.repeat(60));
        console.log(`Total Processed: ${this.results.processed}`);
        console.log(`✅ Successful: ${this.results.successful}`);
        console.log(`❌ Failed: ${this.results.failed}`);
        console.log(`📈 Success Rate: ${((this.results.successful / this.results.processed) * 100).toFixed(1)}%`);
        
        if (this.results.errors.length > 0) {
            console.log('\n❌ ERRORS:');
            this.results.errors.forEach((error, index) => {
                console.log(`${index + 1}. ${error.fileName} (Record: ${error.recordId})`);
                console.log(`   Maximiser ID: ${error.maximiserId}`);
                console.log(`   Error: ${error.error}\n`);
            });
        }
        
        console.log('='.repeat(60));
    }

    async saveErrorLog() {
        if (this.results.errors.length > 0) {
            const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
            const logPath = path.join(__dirname, `file-upload-errors-${timestamp}.json`);
            
            await fs.writeJson(logPath, {
                summary: {
                    processed: this.results.processed,
                    successful: this.results.successful,
                    failed: this.results.failed,
                    timestamp: new Date().toISOString()
                },
                errors: this.results.errors
            }, { spaces: 2 });
            
            console.log(`💾 Error log saved to: ${logPath}`);
        }
    }
}

module.exports = SalesforceFileLoader;
