#!/usr/bin/env node

const path = require('path');
const fs = require('fs-extra');
const SalesforceFileLoader = require('./SalesforceFileLoader');

async function testSetup() {
    console.log('🧪 Testing Salesforce File Loader Setup...\n');
    
    const projectRoot = path.join(__dirname, '..');
    const clientExportPath = path.join(projectRoot, 'Data', 'CLientExport.txt');
    const dataFolderPath = path.join(projectRoot, 'Data');
    
    let allTestsPassed = true;
    
    // Test 1: Check if .env file exists
    console.log('1️⃣  Checking environment configuration...');
    const envPath = path.join(projectRoot, '.env');
    if (fs.existsSync(envPath)) {
        console.log('   ✅ .env file found');
        
        // Check if required variables are set
        require('dotenv').config();
        const requiredVars = ['SF_USERNAME', 'SF_PASSWORD', 'SF_LOGIN_URL'];
        const missingVars = requiredVars.filter(varName => !process.env[varName]);
        
        if (missingVars.length > 0) {
            console.log(`   ⚠️  Missing environment variables: ${missingVars.join(', ')}`);
            console.log('   📝 Please update your .env file');
            allTestsPassed = false;
        } else {
            console.log('   ✅ All required environment variables are set');
        }
    } else {
        console.log('   ❌ .env file not found');
        console.log('   📝 Please copy .env.example to .env and configure your Salesforce credentials');
        allTestsPassed = false;
    }
    
    // Test 2: Check ClientExport.txt
    console.log('\n2️⃣  Checking ClientExport.txt...');
    if (fs.existsSync(clientExportPath)) {
        console.log('   ✅ ClientExport.txt found');
        
        try {
            const loader = new SalesforceFileLoader();
            const records = await loader.parseClientExport(clientExportPath);
            console.log(`   📊 Found ${records.length} records`);
            
            if (records.length > 0) {
                const sample = records[0];
                console.log('   📋 Sample record:');
                console.log(`      Record_Id: ${sample.Record_Id}`);
                console.log(`      Client_Id: ${sample.Client_Id}`);
                console.log(`      Filename: ${sample.Filename}`);
                console.log(`      Extension: ${sample.Extension}`);
            }
        } catch (error) {
            console.log(`   ❌ Error parsing ClientExport.txt: ${error.message}`);
            allTestsPassed = false;
        }
    } else {
        console.log('   ❌ ClientExport.txt not found');
        allTestsPassed = false;
    }
    
    // Test 3: Check data folders
    console.log('\n3️⃣  Checking data folder structure...');
    if (fs.existsSync(dataFolderPath)) {
        console.log('   ✅ Data folder found');
        
        const folders = fs.readdirSync(dataFolderPath)
            .filter(item => {
                const itemPath = path.join(dataFolderPath, item);
                return fs.statSync(itemPath).isDirectory();
            });
        
        console.log(`   📁 Found ${folders.length} subfolders`);
        
        if (folders.length > 0) {
            // Check first folder
            const firstFolder = folders[0];
            const folderPath = path.join(dataFolderPath, firstFolder);
            const files = fs.readdirSync(folderPath);
            console.log(`   📂 Sample folder "${firstFolder}" contains ${files.length} files`);
            
            if (files.length > 0) {
                console.log(`   📄 Sample files: ${files.slice(0, 3).join(', ')}${files.length > 3 ? '...' : ''}`);
            }
        }
    } else {
        console.log('   ❌ Data folder not found');
        allTestsPassed = false;
    }
    
    // Test 4: Test Salesforce connection (if .env is configured)
    if (process.env.SF_USERNAME && process.env.SF_PASSWORD) {
        console.log('\n4️⃣  Testing Salesforce connection...');
        try {
            const loader = new SalesforceFileLoader();
            await loader.connect();
            console.log('   ✅ Salesforce connection successful');
            
            // Test a simple query
            const result = await loader.conn.query('SELECT COUNT() FROM Account LIMIT 1');
            console.log(`   📊 Found ${result.totalSize} accounts in org`);
            
        } catch (error) {
            console.log(`   ❌ Salesforce connection failed: ${error.message}`);
            allTestsPassed = false;
        }
    } else {
        console.log('\n4️⃣  Skipping Salesforce connection test (credentials not configured)');
    }
    
    // Summary
    console.log('\n' + '='.repeat(50));
    if (allTestsPassed) {
        console.log('🎉 All tests passed! Ready to load files.');
        console.log('\n🚀 To run the file loader:');
        console.log('   node scripts/loadFiles.js');
    } else {
        console.log('⚠️  Some tests failed. Please fix the issues above before running the file loader.');
    }
    console.log('='.repeat(50));
    
    return allTestsPassed;
}

// Run the test
if (require.main === module) {
    testSetup().catch(error => {
        console.error('💥 Test error:', error);
        process.exit(1);
    });
}

module.exports = testSetup;
