#!/usr/bin/env node

const FolderBasedFileLoader = require('./FolderBasedFileLoader');

async function main() {
    try {
        const loader = new FolderBasedFileLoader();
        
        // Check command line arguments
        const args = process.argv.slice(2);
        const dryRun = args.includes('--dry-run');
        
        await loader.processAllFolders(dryRun);
        
        console.log('\n🎉 Folder-based upload process completed!');
        
    } catch (error) {
        console.error('\n❌ Process failed:', error.message);
        console.error(error.stack);
        process.exit(1);
    }
}

if (require.main === module) {
    main();
}