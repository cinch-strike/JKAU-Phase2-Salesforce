#!/usr/bin/env node

const FolderBasedFileLoader = require('./FolderBasedFileLoader');

async function testSingleFolder() {
    try {
        console.log('🧪 Testing Single Folder Upload...\n');
        
        const loader = new FolderBasedFileLoader();
        
        // Connect to Salesforce
        await loader.connect();
        
        // Test with the first available folder
        const folders = await loader.scanDataFolders();
        
        if (folders.length === 0) {
            console.log('❌ No folders found to test');
            return;
        }
        
        console.log(`🎯 Testing with folder: ${folders[0].name}\n`);
        
        // Process just the first folder
        await loader.processFolder(folders[0]);
        
        // Show results
        console.log('\n📊 Test Results:');
        console.log(`Files Uploaded: ${loader.statistics.filesUploaded}`);
        console.log(`Errors: ${loader.statistics.errors}`);
        console.log(`Issues: ${loader.issues.length}`);
        
        if (loader.issues.length > 0) {
            console.log('\n📋 Issues Found:');
            loader.issues.forEach(issue => {
                console.log(`   ❌ ${issue.issue}`);
            });
        }
        
        if (loader.results.length > 0) {
            console.log('\n✅ Files Uploaded:');
            loader.results.forEach(result => {
                console.log(`   📄 ${result.fileName} → ${result.accountName}`);
            });
        }
        
        console.log('\n🎉 Single folder test completed!');
        
    } catch (error) {
        console.error('\n❌ Test failed:', error.message);
        console.error(error.stack);
    }
}

if (require.main === module) {
    testSingleFolder();
}