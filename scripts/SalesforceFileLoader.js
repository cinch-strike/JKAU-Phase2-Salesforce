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
            skipped: 0,
            errors: [],
            skipped_records: [],
            empty_folders: [],
            processedFolders: new Set() // Track successfully processed folders
        };
        
        // Track processed folders file path
        this.processedFoldersFile = path.join(__dirname, '..', 'processedFolders.json');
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
        // Check if folder exists and has files
        if (!fs.existsSync(folderPath)) {
            return null;
        }
        
        let files;
        try {
            files = fs.readdirSync(folderPath);
        } catch (error) {
            console.log(`   ⚠️  Cannot read folder: ${folderPath} - ${error.message}`);
            return null;
        }
        
        // Filter out system files
        files = files.filter(file => !file.startsWith('.') && !file.startsWith('__'));
        
        if (files.length === 0) {
            return null; // Empty folder
        }
        
        // Normalize the base filename for better matching
        // Handle common character substitutions in filenames
        const normalizedBase = baseFileName
            .replace(/\//g, ' ')     // Replace slashes with spaces
            .replace(/:/g, ' ')      // Replace colons with spaces
            .replace(/%/g, '_')      // Replace percent with underscore (common in file systems)
            .replace(/\*/g, '_')     // Replace asterisk with underscore
            .replace(/\?/g, '_')     // Replace question mark with underscore
            .replace(/"/g, '_')      // Replace quotes with underscore
            .replace(/</g, '_')      // Replace less than with underscore
            .replace(/>/g, '_')      // Replace greater than with underscore
            .replace(/\|/g, '_')     // Replace pipe with underscore
            .replace(/\s+/g, ' ')    // Normalize multiple spaces
            .trim();
        
        // Create multiple patterns to try
        const patterns = [
            // Try normalized pattern
            new RegExp(`^${this.escapeRegExp(normalizedBase)}.*\\${extension}$`, 'i'),
            // Try original pattern
            new RegExp(`^${this.escapeRegExp(baseFileName)}.*\\${extension}$`, 'i'),
            // Try with additional common replacements
            new RegExp(`^${this.escapeRegExp(baseFileName.replace(/%/g, '_'))}.*\\${extension}$`, 'i'),
            // Try flexible matching (replace spaces and special chars with wildcards)
            new RegExp(`^${this.escapeRegExp(baseFileName).replace(/[%*?"|<>]/g, '.')}.*\\${extension}$`, 'i')
        ];
        
        // Try each pattern until we find a match
        for (const pattern of patterns) {
            const matchingFile = files.find(file => pattern.test(file));
            if (matchingFile) {
                return matchingFile;
            }
        }
        
        return null;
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
        
        // Check if folder is empty before looking for specific files
        let folderFiles;
        try {
            folderFiles = fs.readdirSync(folderPath).filter(file => !file.startsWith('.') && !file.startsWith('__'));
        } catch (error) {
            throw new Error(`Cannot read folder ${folderPath}: ${error.message}`);
        }
        
        if (folderFiles.length === 0) {
            // Log empty folder
            if (!this.results.empty_folders.some(ef => ef.folderId === maximiserId)) {
                this.results.empty_folders.push({
                    folderId: maximiserId,
                    folderPath: folderPath,
                    parentName: parentRecord.name,
                    parentId: parentRecord.id
                });
            }
            throw new Error(`Empty folder (no files): ${folderPath}`);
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

    async processFiles(clientExportPath, dataFolderPath, objectType = 'Account', processedFolders = []) {
        console.log('🚀 Starting file processing...');
        console.log(`📁 Data folder: ${dataFolderPath}`);
        console.log(`📋 Object type: ${objectType}`);
        
        // Parse the export file
        const records = await this.parseClientExport(clientExportPath);
        
        if (records.length === 0) {
            console.log('⚠️  No records found in ClientExport.txt');
            return this.results;
        }
        
        // Filter out records from already processed folders
        let filteredRecords = records;
        if (processedFolders.length > 0) {
            const originalCount = records.length;
            filteredRecords = records.filter(record => !processedFolders.includes(record.Client_Id));
            const filteredCount = originalCount - filteredRecords.length;
            console.log(`🔄 Filtered out ${filteredCount} files from ${processedFolders.length} already processed folders`);
            console.log(`📊 Processing ${filteredRecords.length} remaining files`);
        }
        
        if (filteredRecords.length === 0) {
            console.log('🎉 All files have been processed already!');
            return this.results;
        }
        
        // Get unique Maximiser IDs from filtered records
        const maximiserIds = [...new Set(filteredRecords.map(r => r.Client_Id))];
        
        // Get record mapping
        const recordMap = await this.getRecordMapping(maximiserIds, objectType);
        
        // Process files in batches
        console.log(`🔄 Processing ${filteredRecords.length} files in batches of ${this.batchSize}...`);
        
        for (let i = 0; i < filteredRecords.length; i += this.batchSize) {
            const batch = filteredRecords.slice(i, i + this.batchSize);
            console.log(`\n📦 Processing batch ${Math.floor(i/this.batchSize) + 1}/${Math.ceil(filteredRecords.length/this.batchSize)} (${batch.length} files)`);
            
            const batchPromises = batch.map(async (record, index) => {
                try {
                    this.results.processed++;
                    const result = await this.processFileRecord(record, recordMap, dataFolderPath, objectType);
                    this.results.successful++;
                    console.log(`  ✅ ${index + 1}/${batch.length}: ${result.fileName} → ${result.parentName}`);
                    return result;
                } catch (error) {
                    // Check if this is an empty folder error
                    if (error.message.includes('Empty folder')) {
                        this.results.skipped++;
                        const skippedInfo = {
                            recordId: record.Record_Id,
                            fileName: `${record.Filename}${record.Extension}`,
                            maximiserId: record.Client_Id,
                            reason: 'Empty folder - no files to process',
                            error: error.message
                        };
                        this.results.skipped_records.push(skippedInfo);
                        console.log(`  ⏭️  ${index + 1}/${batch.length}: ${record.Filename}${record.Extension} - SKIPPED (empty folder)`);
                    } else {
                        this.results.failed++;
                        const errorInfo = {
                            recordId: record.Record_Id,
                            fileName: `${record.Filename}${record.Extension}`,
                            maximiserId: record.Client_Id,
                            error: error.message
                        };
                        this.results.errors.push(errorInfo);
                        console.log(`  ❌ ${index + 1}/${batch.length}: ${record.Filename}${record.Extension} - ${error.message}`);
                    }
                    return null;
                }
            });
            
            await Promise.all(batchPromises);
            
            // Track successfully processed folders from this batch
            const batchFolders = [...new Set(batch.map(record => record.Client_Id))];
            for (const folderId of batchFolders) {
                // Check if all files in this folder were processed successfully
                const folderFiles = batch.filter(record => record.Client_Id === folderId);
                const successfulFiles = batchPromises
                    .map((promise, idx) => ({ result: promise, record: batch[idx] }))
                    .filter(item => item.record.Client_Id === folderId && item.result !== null);
                
                if (successfulFiles.length > 0) {
                    this.results.processedFolders.add(folderId);
                }
            }
            
            // Save processed folders periodically
            await this.saveProcessedFolders();
            
            // Small delay between batches to avoid rate limits
            if (i + this.batchSize < filteredRecords.length) {
                await new Promise(resolve => setTimeout(resolve, 1000));
            }
        }
        
        return this.results;
    }

    async saveProcessedFolders() {
        try {
            const processedArray = Array.from(this.results.processedFolders);
            
            // Load existing processed folders to merge
            let existingFolders = [];
            if (await fs.pathExists(this.processedFoldersFile)) {
                existingFolders = await fs.readJson(this.processedFoldersFile);
            }
            
            // Merge and deduplicate
            const mergedFolders = [...new Set([...existingFolders, ...processedArray])];
            
            await fs.writeJson(this.processedFoldersFile, mergedFolders, { spaces: 2 });
        } catch (error) {
            console.error('⚠️  Warning: Could not save processed folders:', error.message);
        }
    }

    printSummary() {
        console.log('\n' + '='.repeat(60));
        console.log('📊 PROCESSING SUMMARY');
        console.log('='.repeat(60));
        console.log(`Total Processed: ${this.results.processed}`);
        console.log(`✅ Successful: ${this.results.successful}`);
        console.log(`⏭️  Skipped (empty folders): ${this.results.skipped}`);
        console.log(`❌ Failed: ${this.results.failed}`);
        console.log(`📈 Success Rate: ${((this.results.successful / this.results.processed) * 100).toFixed(1)}%`);
        console.log(`📁 Folders Processed: ${this.results.processedFolders.size}`);
        
        if (this.results.empty_folders.length > 0) {
            console.log(`\n📁 EMPTY FOLDERS (${this.results.empty_folders.length}):`);
            this.results.empty_folders.forEach((folder, index) => {
                console.log(`${index + 1}. ${folder.folderId} - ${folder.parentName}`);
            });
        }
        
        if (this.results.errors.length > 0) {
            console.log(`\n❌ ERRORS (${this.results.errors.length}):`);
            this.results.errors.slice(0, 10).forEach((error, index) => {
                console.log(`${index + 1}. ${error.fileName} (Record: ${error.recordId})`);
                console.log(`   Maximiser ID: ${error.maximiserId}`);
                console.log(`   Error: ${error.error}\n`);
            });
            
            if (this.results.errors.length > 10) {
                console.log(`   ... and ${this.results.errors.length - 10} more errors (see log file)`);
            }
        }
        
        console.log('='.repeat(60));
    }

    async saveErrorLog() {
        const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
        const logPath = path.join(__dirname, `file-upload-results-${timestamp}.json`);
        
        const logData = {
            summary: {
                processed: this.results.processed,
                successful: this.results.successful,
                skipped: this.results.skipped,
                failed: this.results.failed,
                success_rate: ((this.results.successful / this.results.processed) * 100).toFixed(1) + '%',
                timestamp: new Date().toISOString(),
                total_empty_folders: this.results.empty_folders.length
            },
            empty_folders: this.results.empty_folders,
            skipped_records: this.results.skipped_records,
            errors: this.results.errors
        };
        
        await fs.writeJson(logPath, logData, { spaces: 2 });
        
        console.log(`💾 Complete results log saved to: ${logPath}`);
        
        // Also create a simplified CSV for easy review
        if (this.results.empty_folders.length > 0 || this.results.errors.length > 0) {
            const csvPath = path.join(__dirname, `file-upload-issues-${timestamp}.csv`);
            let csvContent = 'Type,Record_ID,Client_ID,Filename,Parent_Name,Issue\n';
            
            // Add empty folders
            this.results.empty_folders.forEach(folder => {
                csvContent += `Empty Folder,,${folder.folderId},,${folder.parentName},"No files in folder"\n`;
            });
            
            // Add skipped records
            this.results.skipped_records.forEach(skipped => {
                csvContent += `Skipped,${skipped.recordId},${skipped.maximiserId},${skipped.fileName},,${skipped.reason}\n`;
            });
            
            // Add errors
            this.results.errors.forEach(error => {
                csvContent += `Error,${error.recordId},${error.maximiserId},${error.fileName},,${error.error.replace(/"/g, '""')}\n`;
            });
            
            await fs.writeFile(csvPath, csvContent);
            console.log(`📋 Issues summary CSV saved to: ${csvPath}`);
        }
    }
}

module.exports = SalesforceFileLoader;
