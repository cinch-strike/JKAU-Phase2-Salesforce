require('dotenv').config();
const SalesforceFileLoader = require('./SalesforceFileLoader');
const fs = require('fs-extra');
const path = require('path');

const PROCESSED_FOLDERS_FILE = path.join(__dirname, '..', 'processedFolders.json');

async function testSingleFolder() {
    console.log('🧪 Salesforce File Loader - SINGLE FOLDER TEST\n');
    
    try {
        // Setup paths
        const projectRoot = path.join(__dirname, '..');
        const clientExportPath = path.join(projectRoot, 'Data', 'ClientExport.txt');
        const dataFolderPath = path.join(projectRoot, 'Data');
        
        // Load processed folders list
        let processedFolders = [];
        if (await fs.pathExists(PROCESSED_FOLDERS_FILE)) {
            processedFolders = await fs.readJson(PROCESSED_FOLDERS_FILE);
            console.log(`📋 Previously processed folders: ${processedFolders.length}`);
        }

        // Initialize the loader
        const loader = new SalesforceFileLoader();

        // Parse data and find first unprocessed folder
        console.log('📄 Parsing ClientExport.txt...');
        const allRecords = await loader.parseClientExport(clientExportPath);
        
        // Get all unique Client_IDs in order
        const allClientIds = [...new Set(allRecords.map(r => r.Client_Id))];
        console.log(`📊 Total unique Client IDs: ${allClientIds.length}`);
        
        // Find first unprocessed folder
        const unprocessedFolder = allClientIds.find(id => !processedFolders.includes(id));
        
        if (!unprocessedFolder) {
            console.log('🎉 All folders have been processed!');
            return;
        }

        console.log(`🎯 Processing folder: ${unprocessedFolder}`);
        
        // Filter records to only include this folder
        const folderRecords = allRecords.filter(r => r.Client_Id === unprocessedFolder);
        
        console.log(`📁 Files in this folder: ${folderRecords.length}`);
        
        // Connect to Salesforce
        console.log('🔗 Connecting to Salesforce...');
        await loader.connect();

        // Process the files - but just for this folder
        console.log(`\n🚀 Starting upload for folder: ${unprocessedFolder}`);
        console.log('=' .repeat(60));
        
        // Create a temporary file with just this folder's records
        const tempExportPath = path.join(projectRoot, 'temp_single_folder.txt');
        
        // Write header + filtered records to temp file
        const header = 'Record_Id\tClient_Id\tFilename\tExtension\tType';
        const recordLines = folderRecords.map(r => 
            `${r.Record_Id}\t${r.Client_Id}\t${r.Filename}\t${r.Extension}\t${r.Type || ''}`
        );
        
        await fs.writeFile(tempExportPath, header + '\n' + recordLines.join('\n'));
        
        try {
            const results = await loader.processFiles(tempExportPath, dataFolderPath, 'Account');
            
            // Show results
            console.log('\n' + '=' .repeat(60));
            console.log('📊 SINGLE FOLDER TEST RESULTS');
            console.log('=' .repeat(60));
            console.log(`📁 Folder processed: ${unprocessedFolder}`);
            console.log(`✅ Files uploaded: ${results.successful}`);
            console.log(`❌ Files failed: ${results.failed}`);
            console.log(`⚠️  Files skipped: ${results.skipped}`);
            console.log(`📈 Success rate: ${results.successful > 0 ? ((results.successful / (results.successful + results.failed)) * 100).toFixed(1) : 0}%`);
            
            if (results.errors.length > 0) {
                console.log('\n⚠️  Errors encountered:');
                results.errors.slice(0, 5).forEach(error => {
                    console.log(`   - ${error.filename || error.record}: ${error.error || error.message}`);
                });
                if (results.errors.length > 5) {
                    console.log(`   ... and ${results.errors.length - 5} more errors`);
                }
            }

            // Add this folder to processed list if any files were successful
            if (results.successful > 0) {
                processedFolders.push(unprocessedFolder);
                await fs.writeJson(PROCESSED_FOLDERS_FILE, processedFolders, { spaces: 2 });
                console.log(`\n✅ Folder ${unprocessedFolder} marked as processed`);
            }
            
            console.log('\n🎯 NEXT STEPS:');
            console.log('1. Review the upload results above');
            console.log('2. Check Salesforce to verify files were attached correctly');  
            console.log('3. Run this script again to process the next folder');
            console.log(`4. Remaining folders to process: ${allClientIds.length - processedFolders.length}`);
            
        } finally {
            // Clean up temp file
            await fs.remove(tempExportPath);
        }

    } catch (error) {
        console.error('❌ Error:', error.message);
        console.error(error.stack);
        process.exit(1);
    }
}

// Run the test
testSingleFolder();