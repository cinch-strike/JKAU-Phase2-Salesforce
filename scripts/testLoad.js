#!/usr/bin/env node

const path = require('path');
const SalesforceFileLoader = require('./SalesforceFileLoader');

async function testLoad() {
    console.log('🧪 Salesforce File Loader - TEST MODE (First 2 Files Only)\n');
    
    // Configuration
    const projectRoot = path.join(__dirname, '..');
    const clientExportPath = path.join(projectRoot, 'Data', 'CLientExport.txt');
    const dataFolderPath = path.join(projectRoot, 'Data');
    
    console.log('📋 Configuration:');
    console.log(`   Project Root: ${projectRoot}`);
    console.log(`   Client Export: ${clientExportPath}`);
    console.log(`   Data Folder: ${dataFolderPath}`);
    console.log(`   🚨 TEST MODE: Processing only first 2 files`);
    console.log();
    
    const loader = new SalesforceFileLoader();
    
    // Override the batch size to process only 2 files
    loader.batchSize = 2;
    
    try {
        // Connect to Salesforce
        await loader.connect();
        
        // Parse the export file
        console.log('📄 Parsing ClientExport.txt...');
        const allRecords = await loader.parseClientExport(clientExportPath);
        
        // Take only first 2 records for testing
        const testRecords = allRecords.slice(0, 2);
        console.log(`✅ Selected first ${testRecords.length} records for testing:`);
        testRecords.forEach((record, index) => {
            console.log(`   ${index + 1}. ${record.Filename}${record.Extension} (Record: ${record.Record_Id})`);
        });
        console.log();
        
        if (testRecords.length === 0) {
            console.log('⚠️  No records found in ClientExport.txt');
            return;
        }
        
        // Get unique Maximiser IDs from test records
        const maximiserIds = [...new Set(testRecords.map(r => r.Client_Id))];
        
        // Get record mapping
        const recordMap = await loader.getRecordMapping(maximiserIds, 'Account');
        
        if (recordMap.size === 0) {
            console.log('❌ No matching Account records found');
            return;
        }
        
        // Process test files
        console.log(`🔄 Processing ${testRecords.length} test files...`);
        
        const results = {
            processed: 0,
            successful: 0,
            failed: 0,
            errors: [],
            successes: []
        };
        
        for (let i = 0; i < testRecords.length; i++) {
            const record = testRecords[i];
            console.log(`\n📎 Processing ${i + 1}/${testRecords.length}: ${record.Filename}${record.Extension}`);
            
            try {
                results.processed++;
                const result = await loader.processFileRecord(record, recordMap, dataFolderPath, 'Account');
                results.successful++;
                results.successes.push(result);
                console.log(`  ✅ SUCCESS: ${result.fileName} → ${result.parentName}`);
                console.log(`     📄 ContentDocument ID: ${result.contentDocumentId}`);
                console.log(`     🔗 Linked to Account: ${result.parentId}`);
            } catch (error) {
                results.failed++;
                const errorInfo = {
                    recordId: record.Record_Id,
                    fileName: `${record.Filename}${record.Extension}`,
                    maximiserId: record.Client_Id,
                    error: error.message
                };
                results.errors.push(errorInfo);
                console.log(`  ❌ FAILED: ${record.Filename}${record.Extension} - ${error.message}`);
            }
        }
        
        // Print test summary
        console.log('\n' + '='.repeat(60));
        console.log('📊 TEST LOAD SUMMARY');
        console.log('='.repeat(60));
        console.log(`Total Processed: ${results.processed}`);
        console.log(`✅ Successful: ${results.successful}`);
        console.log(`❌ Failed: ${results.failed}`);
        console.log(`📈 Success Rate: ${((results.successful / results.processed) * 100).toFixed(1)}%`);
        
        if (results.successes.length > 0) {
            console.log('\n✅ SUCCESSFUL UPLOADS:');
            results.successes.forEach((success, index) => {
                console.log(`${index + 1}. ${success.fileName}`);
                console.log(`   Account: ${success.parentName} (${success.parentId})`);
                console.log(`   ContentDocument: ${success.contentDocumentId}`);
            });
        }
        
        if (results.errors.length > 0) {
            console.log('\n❌ ERRORS:');
            results.errors.forEach((error, index) => {
                console.log(`${index + 1}. ${error.fileName} (Record: ${error.recordId})`);
                console.log(`   Maximiser ID: ${error.maximiserId}`);
                console.log(`   Error: ${error.error}`);
            });
        }
        
        console.log('\n🎯 NEXT STEPS:');
        if (results.successful > 0) {
            console.log('✅ Test upload successful! You can now:');
            console.log('   1. Check the files in Salesforce under the Account record');
            console.log('   2. Run the full upload: npm run file-loader:run');
            console.log('   3. Or test more files by modifying this script');
        } else {
            console.log('❌ Test upload failed. Please check the errors above.');
        }
        
        console.log('='.repeat(60));
        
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
    console.log('\n👋 Test interrupted by user');
    process.exit(130);
});

process.on('SIGTERM', () => {
    console.log('\n👋 Test terminated');
    process.exit(143);
});

// Run the test function
if (require.main === module) {
    testLoad().catch(error => {
        console.error('💥 Unhandled error:', error);
        process.exit(1);
    });
}

module.exports = testLoad;
