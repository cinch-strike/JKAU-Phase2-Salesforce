#!/usr/bin/env node

const path = require('path');
const SalesforceFileLoader = require('./SalesforceFileLoader');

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
    
    const loader = new SalesforceFileLoader();
    
    try {
        // Connect to Salesforce
        await loader.connect();
        
        // Process files
        const results = await loader.processFiles(
            clientExportPath, 
            dataFolderPath, 
            'Account'
        );
        
        // Print summary
        loader.printSummary();
        
        // Save error log if needed
        await loader.saveErrorLog();
        
        console.log('🎉 File loading completed!');
        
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
