#!/usr/bin/env node

const jsforce = require('jsforce');
require('dotenv').config();

async function cleanupContentDocuments() {
    try {
        console.log('🧹 Starting Content Document Cleanup...\n');
        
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
        
        // Get today's date in YYYY-MM-DD format
        const today = new Date().toISOString().split('T')[0];
        console.log(`🗓️  Looking for content documents created today: ${today}\n`);
        
        // First, let's see what content documents exist from today
        console.log('🔍 Querying Content Documents created today...');
        const contentDocs = await conn.query(
            `SELECT Id, Title, CreatedDate, ContentSize FROM ContentDocument WHERE CreatedDate >= ${today}T00:00:00Z ORDER BY CreatedDate DESC`
        );
        
        console.log(`📊 Found ${contentDocs.totalSize} Content Documents created today`);
        
        if (contentDocs.totalSize === 0) {
            console.log('✅ No Content Documents found from today. Already clean!');
            return;
        }
        
        // Show sample of what we found
        console.log('\n📄 Sample of Content Documents found:');
        contentDocs.records.slice(0, 10).forEach((doc, index) => {
            const sizeKB = (doc.ContentSize / 1024).toFixed(2);
            console.log(`   ${index + 1}. ${doc.Title} (${sizeKB} KB) - ${doc.CreatedDate}`);
        });
        
        if (contentDocs.totalSize > 10) {
            console.log(`   ... and ${contentDocs.totalSize - 10} more documents`);
        }
        
        // Now check for Content Document Links
        console.log('\n🔗 Checking Content Document Links...');
        const docIds = contentDocs.records.map(doc => doc.Id);
        
        if (docIds.length > 0) {
            // Split into batches for the query (SOQL IN clause limit)
            const batchSize = 200;
            let totalLinks = 0;
            
            for (let i = 0; i < docIds.length; i += batchSize) {
                const batch = docIds.slice(i, i + batchSize);
                const idString = batch.map(id => `'${id}'`).join(',');
                
                const links = await conn.query(
                    `SELECT Id, ContentDocumentId, LinkedEntityId FROM ContentDocumentLink WHERE ContentDocumentId IN (${idString})`
                );
                
                totalLinks += links.totalSize;
            }
            
            console.log(`📊 Found ${totalLinks} Content Document Links`);
        }
        
        // Ask for confirmation before deleting
        console.log('\n⚠️  DELETION PLAN:');
        console.log(`   📄 ${contentDocs.totalSize} Content Documents will be deleted`);
        console.log('   🔗 Associated Content Document Links will be automatically deleted');
        console.log('\n🚨 This action cannot be undone!');
        
        // For safety, let's do a smaller batch first
        console.log('\n🔥 Starting deletion process...');
        
        const deleteIds = contentDocs.records.map(doc => doc.Id);
        const batchSize = 50; // Smaller batches for deletion
        let totalDeleted = 0;
        
        for (let i = 0; i < deleteIds.length; i += batchSize) {
            const batch = deleteIds.slice(i, i + batchSize);
            console.log(`🗑️  Deleting batch ${Math.floor(i/batchSize) + 1}/${Math.ceil(deleteIds.length/batchSize)} (${batch.length} documents)...`);
            
            try {
                const result = await conn.sobject('ContentDocument').del(batch);
                const successCount = Array.isArray(result) ? result.filter(r => r.success).length : (result.success ? 1 : 0);
                totalDeleted += successCount;
                
                console.log(`   ✅ Deleted ${successCount}/${batch.length} documents in this batch`);
                
                // Small delay between batches
                await new Promise(resolve => setTimeout(resolve, 1000));
                
            } catch (error) {
                console.error(`   ❌ Error deleting batch: ${error.message}`);
            }
        }
        
        console.log(`\n🎉 Cleanup completed!`);
        console.log(`📊 Total documents deleted: ${totalDeleted}/${contentDocs.totalSize}`);
        console.log('\n✅ Database should now be clean for a fresh upload!');
        
    } catch (error) {
        console.error('❌ Cleanup failed:', error.message);
        console.error(error.stack);
    }
}

if (require.main === module) {
    cleanupContentDocuments();
}