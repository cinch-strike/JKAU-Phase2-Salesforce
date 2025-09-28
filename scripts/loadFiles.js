#!/usr/bin/env node

const path = require('path');
const fs = require('fs-extra');
const SalesforceFileLoader = require('./SalesforceFileLoader');

const PROCESSED_FOLDERS_FILE = path.join(__dirname, '..', 'processedFolders.json');

async function main() {
    console.log('🚀 Salesforce File Loader Starting...\n');
    
    // Configuration
    const projectRoot = path.join(__dirname, '..');
    const clientExportPath = path.join(projectRoot, 'Data', 'CLientExport.txt');
    const dataFolderPath = path.join(projectRoot, 'Data');
    
    console.log('📋 Configuration:');
    console.log(`   Project Root: ${projectRoot}`);
    console.log(`   Client Export: ${clientExportPath}`);
    console.log(`   Data Folder: ${dataFolderPath}`);
    console.log();

    // Load processed folders list
    let processedFolders = [];
    if (await fs.pathExists(PROCESSED_FOLDERS_FILE)) {
        processedFolders = await fs.readJson(PROCESSED_FOLDERS_FILE);
        console.log(`📋 Previously processed folders: ${processedFolders.length}`);
        console.log(`📁 Skipping: ${processedFolders.join(', ')}`);
        console.log();
    }
    
    const loader = new SalesforceFileLoader();
    
    try {
        // Connect to Salesforce
        await loader.connect();
        
        // Process files with processed folders tracking
        const results = await loader.processFiles(
            clientExportPath, 
            dataFolderPath, 
            'Account',
            processedFolders
        );
        
        // Print summary
        loader.printSummary();
        
        // Save error log if needed
        await loader.saveErrorLog();
        
        // Final save of processed folders
        await loader.saveProcessedFolders();
        
        console.log('🎉 File loading completed!');
        console.log(`📁 Total processed folders: ${Array.from(loader.results.processedFolders).length}`);
        
        // Exit with appropriate code
        process.exit(results.failed > 0 ? 1 : 0);
        
    } catch (error) {
        console.error('💥 Fatal error:', error.message);
        console.error(error.stack);
        process.exit(1);
    }
}

// Handle process signals gracefully
process.on('SIGINT', () => {
    console.log('\n👋 Process interrupted by user');
    process.exit(130);
});

process.on('SIGTERM', () => {
    console.log('\n👋 Process terminated');
    process.exit(143);
});

// Run the main function
if (require.main === module) {
    main().catch(error => {
        console.error('💥 Unhandled error:', error);
        process.exit(1);
    });
}

module.exports = main;
