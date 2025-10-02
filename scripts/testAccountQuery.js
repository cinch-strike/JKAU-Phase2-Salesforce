#!/usr/bin/env node

const jsforce = require('jsforce');
require('dotenv').config();

async function testAccountQuery() {
    try {
        console.log('🔍 Testing Account Query for Maximiser ID: 001122000023479670096\n');
        
        const conn = new jsforce.Connection({
            loginUrl: process.env.SF_LOGIN_URL || 'https://login.salesforce.com',
            version: process.env.SF_API_VERSION || '59.0'
        });
        
        const username = process.env.SF_USERNAME;
        const password = process.env.SF_PASSWORD;
        const securityToken = process.env.SF_SECURITY_TOKEN;
        
        const fullPassword = securityToken ? password + securityToken : password;
        
        await conn.login(username, fullPassword);
        console.log('✅ Connected to Salesforce');
        console.log(`📋 Org: ${conn.userInfo.organizationName}`);
        console.log(`👤 User: ${conn.userInfo.displayName}\n`);
        
        // Test different variations of the query
        const testIds = [
            '001122000023479670096',
            '1122000023479670096',  // without leading zeros
            '001122000023479670096C' // with C suffix
        ];
        
        for (const testId of testIds) {
            console.log(`🔍 Testing Maximiser_ID__c = '${testId}'`);
            
            const result = await conn.query(
                `SELECT Id, Name, Maximiser_ID__c FROM Account WHERE Maximiser_ID__c = '${testId}' LIMIT 5`
            );
            
            console.log(`   📊 Found ${result.totalSize} records`);
            
            if (result.totalSize > 0) {
                result.records.forEach((record, index) => {
                    console.log(`   ${index + 1}. ${record.Name} (${record.Id}) - Maximiser_ID__c: "${record.Maximiser_ID__c}"`);
                });
            }
            console.log();
        }
        
        // Also try a LIKE query to see similar IDs
        console.log('🔍 Trying LIKE query for similar IDs...');
        const likeResult = await conn.query(
            `SELECT Id, Name, Maximiser_ID__c FROM Account WHERE Maximiser_ID__c LIKE '%001122000023479670096%' LIMIT 10`
        );
        
        console.log(`   📊 LIKE query found ${likeResult.totalSize} records`);
        if (likeResult.totalSize > 0) {
            likeResult.records.forEach((record, index) => {
                console.log(`   ${index + 1}. ${record.Name} (${record.Id}) - Maximiser_ID__c: "${record.Maximiser_ID__c}"`);
            });
        }
        
        // Try without leading zeros
        console.log('\n🔍 Trying without leading zeros...');
        const noZerosResult = await conn.query(
            `SELECT Id, Name, Maximiser_ID__c FROM Account WHERE Maximiser_ID__c LIKE '%1122000023479670096%' LIMIT 10`
        );
        
        console.log(`   📊 No-zeros query found ${noZerosResult.totalSize} records`);
        if (noZerosResult.totalSize > 0) {
            noZerosResult.records.forEach((record, index) => {
                console.log(`   ${index + 1}. ${record.Name} (${record.Id}) - Maximiser_ID__c: "${record.Maximiser_ID__c}"`);
            });
        }
        
    } catch (error) {
        console.error('❌ Error:', error.message);
        console.error(error.stack);
    }
}

if (require.main === module) {
    testAccountQuery();
}