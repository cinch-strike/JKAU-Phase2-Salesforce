#!/usr/bin/env node

const path = require('path');
const fs = require('fs');
const SalesforceFileLoader = require('./SalesforceFileLoader');

async function dryRun() {
    console.log('🧪 Salesforce File Loader - DRY RUN MODE\n');
    console.log('This will show what would be processed without actually uploading files.\n');
    
    // Configuration
    const projectRoot = path.join(__dirname, '..');
    const clientExportPath = path.join(projectRoot, 'Data', 'CLientExport.txt');
    const dataFolderPath = path.join(projectRoot, 'Data');
    
    const loader = new SalesforceFileLoader();
    
    try {
        // Parse the export file
        console.log('📄 Parsing ClientExport.txt...');
        const records = await loader.parseClientExport(clientExportPath);
        
        if (records.length === 0) {
            console.log('⚠️  No records found in ClientExport.txt');
            return;
        }
        
        console.log(`✅ Found ${records.length} records to process\n`);
        
        // Get unique Maximiser IDs
        const maximiserIds = [...new Set(records.map(r => r.Client_Id))];
        console.log(`📊 Unique Maximiser IDs: ${maximiserIds.length}`);
        console.log(`   IDs: ${maximiserIds.join(', ')}\n`);
        
        // Check file structure
        console.log('📁 Checking file structure...');
        const fileStats = {
            totalFiles: 0,
            foundFiles: 0,
            missingFiles: 0,
            largeFiles: 0,
            emptyFolders: 0,
            byFolder: new Map()
        };
        
        for (const record of records) {
            const maximiserId = record.Client_Id;
            const fileName = record.Filename;
            const extension = record.Extension;
            
            if (!fileStats.byFolder.has(maximiserId)) {
                fileStats.byFolder.set(maximiserId, {
                    found: 0,
                    missing: 0,
                    totalSize: 0,
                    isEmpty: false
                });
            }
            
            const folderStats = fileStats.byFolder.get(maximiserId);
            const folderPath = path.join(dataFolderPath, maximiserId);
            
            fileStats.totalFiles++;
            
            try {
                // Check if folder exists and has files
                if (!fs.existsSync(folderPath)) {
                    fileStats.missingFiles++;
                    folderStats.missing++;
                    console.log(`   ❌ Folder not found: ${maximiserId}/`);
                    continue;
                }
                
                let folderFiles = fs.readdirSync(folderPath).filter(file => !file.startsWith('.') && !file.startsWith('__'));
                
                if (folderFiles.length === 0) {
                    // Mark folder as empty (only once per folder)
                    if (!folderStats.isEmpty) {
                        folderStats.isEmpty = true;
                        fileStats.emptyFolders++;
                        console.log(`   📂 Empty folder: ${maximiserId}/ (no files)`);
                    }
                    fileStats.missingFiles++;
                    folderStats.missing++;
                    continue;
                }
                
                const physicalFileName = loader.getPhysicalFileName(fileName, extension, folderPath);
                
                if (physicalFileName) {
                    const filePath = path.join(folderPath, physicalFileName);
                    const stats = fs.statSync(filePath);
                    const fileSizeMB = stats.size / (1024 * 1024);
                    
                    fileStats.foundFiles++;
                    folderStats.found++;
                    folderStats.totalSize += fileSizeMB;
                    
                    if (fileSizeMB > loader.maxFileSizeMB) {
                        fileStats.largeFiles++;
                        console.log(`   ⚠️  Large file: ${physicalFileName} (${fileSizeMB.toFixed(2)}MB)`);
                    }
                } else {
                    fileStats.missingFiles++;
                    folderStats.missing++;
                    console.log(`   ❌ Missing: ${fileName}${extension} in ${maximiserId}/`);
                }
            } catch (error) {
                fileStats.missingFiles++;
                folderStats.missing++;
                console.log(`   ❌ Error checking: ${fileName}${extension} - ${error.message}`);
            }
        }
        
        // Print summary
        console.log('\n' + '='.repeat(60));
        console.log('📊 DRY RUN SUMMARY');
        console.log('='.repeat(60));
        console.log(`Total files to process: ${fileStats.totalFiles}`);
        console.log(`✅ Files found: ${fileStats.foundFiles}`);
        console.log(`❌ Files missing: ${fileStats.missingFiles}`);
        console.log(`⚠️  Files too large: ${fileStats.largeFiles}`);
        console.log(`� Empty folders: ${fileStats.emptyFolders}`);
        console.log(`�📈 Success rate: ${((fileStats.foundFiles / fileStats.totalFiles) * 100).toFixed(1)}%`);
        
        // Folder breakdown
        console.log('\n📁 BY FOLDER:');
        let emptyFoldersShown = 0;
        for (const [folderId, stats] of fileStats.byFolder) {
            const totalSizeGB = stats.totalSize / 1024;
            if (stats.isEmpty && emptyFoldersShown < 5) {
                console.log(`   ${folderId}: 📂 EMPTY FOLDER`);
                emptyFoldersShown++;
            } else if (!stats.isEmpty) {
                console.log(`   ${folderId}:`);
                console.log(`     ✅ Found: ${stats.found}`);
                console.log(`     ❌ Missing: ${stats.missing}`);
                console.log(`     💾 Total size: ${totalSizeGB < 1 ? stats.totalSize.toFixed(2) + 'MB' : totalSizeGB.toFixed(2) + 'GB'}`);
            }
        }
        
        if (fileStats.emptyFolders > emptyFoldersShown) {
            console.log(`   ... and ${fileStats.emptyFolders - emptyFoldersShown} more empty folders`);
        }
        
        // Processing estimate
        const batchCount = Math.ceil(fileStats.foundFiles / loader.batchSize);
        const estimatedTimeMinutes = batchCount * 0.5; // Rough estimate
        
        console.log('\n⏱️  PROCESSING ESTIMATE:');
        console.log(`   Batches: ${batchCount} (${loader.batchSize} files per batch)`);
        console.log(`   Estimated time: ~${estimatedTimeMinutes.toFixed(1)} minutes`);
        
        // Next steps
        console.log('\n🚀 NEXT STEPS:');
        if (fileStats.foundFiles > 0) {
            console.log('1. Configure your .env file with Salesforce credentials');
            console.log('2. Run: npm run file-loader:test (to test Salesforce connection)');
            console.log('3. Run: npm run file-loader:run (to start the actual upload)');
            if (fileStats.emptyFolders > 0) {
                console.log(`\n📝 Note: ${fileStats.emptyFolders} empty folders will be skipped and logged`);
            }
        } else {
            console.log('❌ No files can be processed. Check the missing files above.');
        }
        
        console.log('='.repeat(60));
        
    } catch (error) {
        console.error('💥 Error during dry run:', error.message);
        process.exit(1);
    }
}

// Run the dry run
if (require.main === module) {
    dryRun().catch(error => {
        console.error('💥 Unhandled error:', error);
        process.exit(1);
    });
}

module.exports = dryRun;
