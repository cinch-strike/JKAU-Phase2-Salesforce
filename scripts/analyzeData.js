#!/usr/bin/env node

const fs = require('fs-extra');
const path = require('path');
const csv = require('csv-parser');

async function analyzeProductionData() {
    console.log('🔍 Analyzing Production Data...\n');
    
    const projectRoot = path.join(__dirname, '..');
    const clientExportPath = path.join(projectRoot, 'Data', 'CLientExport.txt');
    const dataFolderPath = path.join(projectRoot, 'Data');
    
    try {
        // Parse the export file
        console.log('📄 Parsing ClientExport.txt...');
        const records = [];
        
        await new Promise((resolve, reject) => {
            fs.createReadStream(clientExportPath)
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
                    resolve(records);
                })
                .on('error', reject);
        });
        
        console.log(`✅ Parsed ${records.length} records`);
        
        if (records.length === 0) {
            console.log('⚠️  No records found');
            return;
        }
        
        // Show sample record structure
        console.log('\n📋 Sample record structure:');
        const sample = records[0];
        Object.keys(sample).forEach(key => {
            console.log(`   ${key}: "${sample[key]}"`);
        });
        
        // Analyze Client_IDs
        const clientIds = records.map(r => r.Client_ID || r.Client_Id).filter(id => id && id.trim());
        const uniqueClientIds = [...new Set(clientIds)];
        
        console.log(`\n📊 DATA SUMMARY:`);
        console.log(`Total Records: ${records.length}`);
        console.log(`Records with Client_ID: ${clientIds.length}`);
        console.log(`Unique Client_IDs (Accounts): ${uniqueClientIds.length}`);
        
        if (uniqueClientIds.length > 0) {
            console.log(`\n📁 Client_IDs found:`);
            uniqueClientIds.slice(0, 10).forEach((id, index) => {
                const count = clientIds.filter(cid => cid === id).length;
                console.log(`   ${index + 1}. ${id} (${count} files)`);
            });
            
            if (uniqueClientIds.length > 10) {
                console.log(`   ... and ${uniqueClientIds.length - 10} more`);
            }
        }
        
        // Check file structure
        console.log(`\n📁 Checking folder structure...`);
        const folders = fs.readdirSync(dataFolderPath)
            .filter(item => {
                const itemPath = path.join(dataFolderPath, item);
                return fs.existsSync(itemPath) && fs.statSync(itemPath).isDirectory();
            })
            .filter(folder => folder !== '.DS_Store' && !folder.startsWith('.'));
        
        console.log(`Found ${folders.length} data folders`);
        
        // Match folders to Client_IDs
        const matchedFolders = folders.filter(folder => uniqueClientIds.includes(folder));
        const unmatchedFolders = folders.filter(folder => !uniqueClientIds.includes(folder));
        const missingFolders = uniqueClientIds.filter(id => !folders.includes(id));
        
        console.log(`\n📂 FOLDER ANALYSIS:`);
        console.log(`✅ Matched folders (have data + files): ${matchedFolders.length}`);
        console.log(`❓ Extra folders (no data records): ${unmatchedFolders.length}`);
        console.log(`❌ Missing folders (have data, no files): ${missingFolders.length}`);
        
        if (matchedFolders.length > 0) {
            console.log(`\n📄 FILE COUNT BY FOLDER:`);
            let totalFiles = 0;
            
            matchedFolders.slice(0, 10).forEach(folder => {
                const folderPath = path.join(dataFolderPath, folder);
                const files = fs.readdirSync(folderPath).filter(f => !f.startsWith('.'));
                const recordCount = clientIds.filter(id => id === folder).length;
                totalFiles += files.length;
                console.log(`   ${folder}: ${files.length} physical files, ${recordCount} records`);
            });
            
            if (matchedFolders.length > 10) {
                // Count remaining files
                for (let i = 10; i < matchedFolders.length; i++) {
                    const folderPath = path.join(dataFolderPath, matchedFolders[i]);
                    const files = fs.readdirSync(folderPath).filter(f => !f.startsWith('.'));
                    totalFiles += files.length;
                }
                console.log(`   ... and ${matchedFolders.length - 10} more folders`);
            }
            
            console.log(`\n📈 TOTAL PHYSICAL FILES: ${totalFiles}`);
        }
        
        // Processing estimates
        if (matchedFolders.length > 0) {
            const estimatedBatches = Math.ceil(clientIds.length / 50);
            const estimatedHours = estimatedBatches * 0.02; // ~1.2 minutes per batch
            
            console.log(`\n⏱️  PROCESSING ESTIMATES:`);
            console.log(`Records to process: ${clientIds.length}`);
            console.log(`Estimated batches: ${estimatedBatches}`);
            console.log(`Estimated time: ${estimatedHours < 1 ? (estimatedHours * 60).toFixed(0) + ' minutes' : estimatedHours.toFixed(1) + ' hours'}`);
        }
        
        // Show issues if any
        if (unmatchedFolders.length > 0) {
            console.log(`\n⚠️  EXTRA FOLDERS (no matching records):`);
            unmatchedFolders.slice(0, 5).forEach(folder => {
                console.log(`   - ${folder}`);
            });
            if (unmatchedFolders.length > 5) {
                console.log(`   ... and ${unmatchedFolders.length - 5} more`);
            }
        }
        
        if (missingFolders.length > 0) {
            console.log(`\n❌ MISSING FOLDERS (have records but no files):`);
            missingFolders.slice(0, 5).forEach(folder => {
                const count = clientIds.filter(id => id === folder).length;
                console.log(`   - ${folder} (${count} records)`);
            });
            if (missingFolders.length > 5) {
                console.log(`   ... and ${missingFolders.length - 5} more`);
            }
        }
        
        console.log('\n' + '='.repeat(60));
        console.log('🎯 READY FOR PRODUCTION LOAD');
        console.log('='.repeat(60));
        
    } catch (error) {
        console.error('💥 Analysis error:', error.message);
    }
}

analyzeProductionData();