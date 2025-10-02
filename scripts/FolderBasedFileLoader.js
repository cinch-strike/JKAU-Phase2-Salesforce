const jsforce = require('jsforce');
const fs = require('fs-extra');
const path = require('path');
require('dotenv').config();

class FolderBasedFileLoader {
    constructor() {
        this.conn = new jsforce.Connection({
            loginUrl: process.env.SF_LOGIN_URL || 'https://login.salesforce.com',
            version: process.env.SF_API_VERSION || '59.0'
        });
        
        this.batchSize = parseInt(process.env.BATCH_SIZE) || 50;
        this.statistics = {
            foldersProcessed: 0,
            emptyFolders: 0,
            accountsFound: 0,
            accountsNotFound: 0,
            filesUploaded: 0,
            filesSkipped: 0,
            errors: 0
        };
        this.issues = [];
        this.results = [];
    }

    async connect() {
        console.log('🔗 Connecting to Salesforce...');
        
        const username = process.env.SF_USERNAME;
        const password = process.env.SF_PASSWORD;
        const securityToken = process.env.SF_SECURITY_TOKEN;
        
        if (!username || !password) {
            throw new Error('Missing Salesforce credentials in .env file');
        }
        
        const fullPassword = securityToken ? password + securityToken : password;
        
        await this.conn.login(username, fullPassword);
        console.log('✅ Connected successfully');
        console.log(`📋 Organization: ${this.conn.userInfo.organizationName}`);
        console.log(`👤 User: ${this.conn.userInfo.displayName}\n`);
    }

    extractMaximiserId(folderName) {
        // Use the full folder name as the Maximiser ID
        // Most folder names are already the complete Maximiser ID
        // Examples: "101208116074158200544C" -> "101208116074158200544C"
        //           "001122000023479670096C" -> "001122000023479670096C"
        return folderName;
    }

    async findAccountByMaximiserId(maximiserId) {
        try {
            const result = await this.conn.query(
                `SELECT Id, Name, Maximiser_ID__c FROM Account WHERE Maximiser_ID__c = '${maximiserId}' LIMIT 1`
            );
            
            if (result.totalSize > 0) {
                return result.records[0];
            }
            return null;
        } catch (error) {
            console.error(`❌ Error querying account for Maximiser ID ${maximiserId}:`, error.message);
            return null;
        }
    }

    async getAllFilesInFolder(folderPath) {
        try {
            const items = await fs.readdir(folderPath);
            const files = [];
            
            for (const item of items) {
                const itemPath = path.join(folderPath, item);
                const stats = await fs.stat(itemPath);
                
                if (stats.isFile()) {
                    // Skip hidden files and system files
                    if (!item.startsWith('.') && !item.startsWith('~')) {
                        files.push({
                            name: item,
                            path: itemPath,
                            size: stats.size
                        });
                    }
                }
            }
            
            return files;
        } catch (error) {
            console.error(`❌ Error reading folder ${folderPath}:`, error.message);
            return [];
        }
    }

    async uploadFile(file, accountId, accountName, maximiserId) {
        try {
            // Read file content
            const fileContent = await fs.readFile(file.path);
            const base64Content = fileContent.toString('base64');
            
            // Create ContentVersion (file)
            const contentVersion = {
                Title: file.name,
                PathOnClient: file.name,
                VersionData: base64Content,
                FirstPublishLocationId: accountId
            };
            
            const cvResult = await this.conn.sobject('ContentVersion').create(contentVersion);
            
            if (cvResult.success) {
                // Get the ContentDocument ID for logging purposes
                const cvQuery = await this.conn.query(
                    `SELECT ContentDocumentId FROM ContentVersion WHERE Id = '${cvResult.id}'`
                );
                
                const contentDocumentId = cvQuery.records[0].ContentDocumentId;
                
                // FirstPublishLocationId automatically creates the ContentDocumentLink
                // No need to create it manually
                console.log(`   ✅ ${file.name} (${(file.size / 1024).toFixed(2)} KB)`);
                this.statistics.filesUploaded++;
                
                this.results.push({
                    maximiserId: maximiserId,
                    accountName: accountName,
                    accountId: accountId,
                    fileName: file.name,
                    fileSize: file.size,
                    status: 'Success',
                    contentVersionId: cvResult.id,
                    contentDocumentId: contentDocumentId,
                    uploadTime: new Date().toISOString()
                });
                
                return { success: true };
            } else {
                throw new Error(`Failed to create ContentVersion: ${cvResult.errors?.[0]?.message || 'Unknown error'}`);
            }
            
        } catch (error) {
            console.error(`   ❌ ${file.name}: ${error.message}`);
            this.statistics.errors++;
            
            this.issues.push({
                maximiserId: maximiserId,
                accountName: accountName,
                fileName: file.name,
                fileSize: file.size,
                status: 'Error',
                issue: `File Upload Failed: ${error.message}`,
                timestamp: new Date().toISOString()
            });
            
            return { success: false, error: error.message };
        }
    }

    async processFolderBatch(folders) {
        console.log(`📦 Processing batch of ${folders.length} folders...\n`);
        
        for (const folder of folders) {
            await this.processFolder(folder);
        }
    }

    async processFolder(folderInfo) {
        const { name: folderName, path: folderPath } = folderInfo;
        console.log(`📁 Processing folder: ${folderName}`);
        
        // Extract Maximiser ID from folder name
        const maximiserId = this.extractMaximiserId(folderName);
        if (!maximiserId) {
            console.log(`   ⚠️  Cannot extract Maximiser ID from folder name`);
            this.issues.push({
                maximiserId: folderName,
                accountName: 'N/A',
                fileName: 'N/A',
                fileSize: 0,
                status: 'Skipped',
                issue: 'Cannot extract Maximiser ID from folder name',
                timestamp: new Date().toISOString()
            });
            this.statistics.foldersProcessed++;
            return;
        }
        
        // Find account by Maximiser ID
        const account = await this.findAccountByMaximiserId(maximiserId);
        if (!account) {
            console.log(`   ❌ No Account found for Maximiser ID: ${maximiserId}`);
            this.issues.push({
                maximiserId: maximiserId,
                accountName: 'Not Found',
                fileName: 'N/A',
                fileSize: 0,
                status: 'Error',
                issue: `No Account found for Maximiser ID: ${maximiserId}`,
                timestamp: new Date().toISOString()
            });
            this.statistics.accountsNotFound++;
            this.statistics.foldersProcessed++;
            return;
        }
        
        this.statistics.accountsFound++;
        console.log(`   ✅ Account found: ${account.Name} (${account.Id})`);
        
        // Get all files in folder
        const files = await this.getAllFilesInFolder(folderPath);
        
        if (files.length === 0) {
            console.log(`   📂 Empty folder - no files to process`);
            this.issues.push({
                maximiserId: maximiserId,
                accountName: account.Name,
                fileName: 'N/A',
                fileSize: 0,
                status: 'Skipped',
                issue: 'Empty Folder - No files found',
                timestamp: new Date().toISOString()
            });
            this.statistics.emptyFolders++;
            this.statistics.foldersProcessed++;
            return;
        }
        
        console.log(`   📄 Found ${files.length} files to upload:`);
        
        // Upload all files in the folder
        let successCount = 0;
        for (const file of files) {
            const result = await this.uploadFile(file, account.Id, account.Name, maximiserId);
            if (result.success) {
                successCount++;
            }
            
            // Small delay to avoid rate limits
            await new Promise(resolve => setTimeout(resolve, 100));
        }
        
        console.log(`   📊 Folder completed: ${successCount}/${files.length} files uploaded successfully\n`);
        this.statistics.foldersProcessed++;
    }

    async scanDataFolders() {
        const dataPath = path.join(process.cwd(), 'Data');
        console.log(`🔍 Scanning for folders in: ${dataPath}\n`);
        
        try {
            const items = await fs.readdir(dataPath);
            const folders = [];
            
            for (const item of items) {
                const itemPath = path.join(dataPath, item);
                const stats = await fs.stat(itemPath);
                
                if (stats.isDirectory()) {
                    // Skip hidden folders
                    if (!item.startsWith('.')) {
                        folders.push({
                            name: item,
                            path: itemPath
                        });
                    }
                }
            }
            
            console.log(`📊 Found ${folders.length} folders to process:`);
            folders.forEach(folder => {
                console.log(`   📁 ${folder.name}`);
            });
            console.log();
            
            return folders;
        } catch (error) {
            console.error(`❌ Error scanning Data folder: ${error.message}`);
            return [];
        }
    }

    async processAllFolders(dryRun = false) {
        console.log('🚀 Starting Folder-Based File Upload Process...\n');
        
        if (dryRun) {
            console.log('🔍 DRY RUN MODE - No files will be uploaded\n');
        }
        
        // Connect to Salesforce
        if (!dryRun) {
            await this.connect();
        }
        
        // Scan for all folders
        const folders = await this.scanDataFolders();
        
        if (folders.length === 0) {
            console.log('❌ No folders found to process');
            return;
        }
        
        // Process folders in batches
        const batches = [];
        for (let i = 0; i < folders.length; i += this.batchSize) {
            batches.push(folders.slice(i, i + this.batchSize));
        }
        
        console.log(`📦 Processing ${folders.length} folders in ${batches.length} batches...\n`);
        
        if (dryRun) {
            console.log('📋 DRY RUN SUMMARY:');
            for (const folder of folders) {
                const maximiserId = this.extractMaximiserId(folder.name);
                const files = await this.getAllFilesInFolder(folder.path);
                console.log(`   📁 ${folder.name} (Maximiser ID: ${maximiserId || 'Invalid'}) - ${files.length} files`);
            }
            return;
        }
        
        // Process each batch
        for (let i = 0; i < batches.length; i++) {
            console.log(`🔄 Processing batch ${i + 1}/${batches.length}...`);
            await this.processFolderBatch(batches[i]);
            
            // Progress update
            console.log(`📈 Progress: ${((i + 1) / batches.length * 100).toFixed(1)}%`);
            console.log(`📊 Current Stats: ${this.statistics.filesUploaded} uploaded, ${this.statistics.errors} errors\n`);
        }
        
        // Save results
        await this.saveResults();
        
        // Final statistics
        this.printFinalStatistics();
    }

    async saveResults() {
        const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
        
        // Save successful results
        if (this.results.length > 0) {
            const resultsPath = `scripts/folder-upload-results-${timestamp}.json`;
            await fs.writeJson(resultsPath, this.results, { spaces: 2 });
            console.log(`💾 Results saved: ${resultsPath}`);
        }
        
        // Save issues log
        if (this.issues.length > 0) {
            const issuesPath = `scripts/folder-upload-issues-${timestamp}.csv`;
            const csvHeader = 'Maximiser_ID,Account_Name,File_Name,File_Size,Status,Issue,Timestamp\n';
            const csvRows = this.issues.map(issue => 
                `"${issue.maximiserId}","${issue.accountName}","${issue.fileName}",${issue.fileSize},"${issue.status}","${issue.issue}","${issue.timestamp}"`
            );
            const csvContent = csvHeader + csvRows.join('\n') + '\n';
            
            await fs.writeFile(issuesPath, csvContent);
            console.log(`📋 Issues log saved: ${issuesPath}`);
        }
    }

    printFinalStatistics() {
        console.log('\n' + '='.repeat(60));
        console.log('📊 FINAL STATISTICS');
        console.log('='.repeat(60));
        console.log(`📁 Folders Processed: ${this.statistics.foldersProcessed}`);
        console.log(`📂 Empty Folders: ${this.statistics.emptyFolders}`);
        console.log(`✅ Accounts Found: ${this.statistics.accountsFound}`);
        console.log(`❌ Accounts Not Found: ${this.statistics.accountsNotFound}`);
        console.log(`📤 Files Uploaded: ${this.statistics.filesUploaded}`);
        console.log(`⏭️  Files Skipped: ${this.statistics.filesSkipped}`);
        console.log(`🚫 Errors: ${this.statistics.errors}`);
        console.log(`📋 Total Issues: ${this.issues.length}`);
        console.log('='.repeat(60));
    }
}

module.exports = FolderBasedFileLoader;