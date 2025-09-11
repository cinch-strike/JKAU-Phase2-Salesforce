# Salesforce File Loader

A Node.js script to bulk upload files from local folders to Salesforce as ContentDocument attachments, linking them to parent records (Account, ServiceContract, Opportunity) based on Maximiser_ID__c matching.

## 📋 Overview

This solution processes tab-delimited export files and uploads corresponding physical files to Salesforce, creating ContentDocument and ContentDocumentLink records. It's designed to handle large volumes of files efficiently with proper error handling and logging.

## 🏗️ Architecture

```
┌─ ClientExport.txt (tab-delimited metadata)
├─ Data/
│  ├─ 101208116074158200544C/ (folder named by Maximiser_ID__c)
│  │  ├─ document1-020190411.pdf
│  │  ├─ document2-020190412.pdf
│  │  └─ ...
│  └─ [other Maximiser_ID folders]
└─ scripts/
   ├─ SalesforceFileLoader.js (main class)
   ├─ loadFiles.js (execution script)
   ├─ testSetup.js (validation script)
   └─ objectConfig.js (object type configurations)
```

## 🚀 Quick Start

### 1. Install Dependencies
```bash
npm install jsforce csv-parser fs-extra dotenv
```

### 2. Configure Environment
```bash
cp .env.example .env
# Edit .env with your Salesforce credentials
```

### 3. Test Setup
```bash
node scripts/testSetup.js
```

### 4. Run File Upload
```bash
node scripts/loadFiles.js
```

## ⚙️ Configuration

### Environment Variables (.env)
```env
# Salesforce Connection
SF_LOGIN_URL=https://login.salesforce.com
SF_USERNAME=your-username@yourorg.com
SF_PASSWORD=yourpassword+securitytoken
SF_API_VERSION=59.0

# Processing Settings
BATCH_SIZE=50
MAX_FILE_SIZE_MB=35
```

### Object Type Support
Currently supports:
- **Account** (default)
- **ServiceContract** 
- **Opportunity**

Each object type requires a `Maximiser_ID__c` field for matching.

## 📁 Data Structure

### ClientExport.txt Format
Tab-delimited file with columns:
```
Record_Id	Client_Id	Filename	Extension	Type
541855	101208116074158200544C	Document Name	.pdf	
```

### File Organization
- Files organized in folders named by `Client_Id` (Maximiser_ID__c value)
- Physical files may have date suffixes (e.g., "Document-020190411.pdf")
- Script matches base filename from ClientExport.txt to physical files

## 🔧 Usage Examples

### Basic Usage (Account)
```bash
node scripts/loadFiles.js
```

### For Different Object Types
Modify the `loadFiles.js` script to change the object type:
```javascript
const results = await loader.processFiles(
    clientExportPath, 
    dataFolderPath, 
    'ServiceContract'  // Change to ServiceContract or Opportunity
);
```

## 🛠️ Script Components

### SalesforceFileLoader.js
Main class handling:
- Salesforce connection via JSForce
- File parsing and processing
- ContentDocument/ContentDocumentLink creation
- Batch processing and error handling

### loadFiles.js
Execution script that:
- Configures paths and settings
- Instantiates and runs the loader
- Handles process termination gracefully

### testSetup.js
Validation script that checks:
- Environment configuration
- File structure integrity
- Salesforce connectivity
- Data parsing capability

### objectConfig.js
Configuration for different Salesforce objects:
- Field mappings
- Query configurations
- Display settings

## 📊 Processing Features

### Batch Processing
- Configurable batch size (default: 50)
- Rate limiting between batches
- Memory-efficient processing

### Error Handling
- Detailed error logging
- JSON error reports with timestamps
- Graceful failure handling
- Process continuation on individual file errors

### File Matching
- Intelligent filename matching with regex
- Handles date suffixes in physical files
- Case-insensitive matching
- Extension validation

### Salesforce Integration
- Modern ContentDocument API usage
- Automatic ContentDocumentLink creation
- Proper file metadata handling
- Base64 encoding for file content

## 📈 Output and Logging

### Console Output
```
🚀 Salesforce File Loader Starting...
🔌 Connecting to Salesforce...
✅ Connected to Salesforce successfully
📄 Parsing ClientExport.txt...
✅ Parsed 26 records from ClientExport.txt
🔍 Querying Account records by Maximiser_ID__c...
✅ Found 1 matching Account records
🔄 Processing 26 files in batches of 50...

📦 Processing batch 1/1 (26 files)
  ✅ 1/26: 324_Ops Admin Working Copy.pdf → Test Client Account
  ✅ 2/26: Appointment Lead Sheet - 10/02/12.pdf → Test Client Account
  ...

📊 PROCESSING SUMMARY
==================================================
Total Processed: 26
✅ Successful: 25
❌ Failed: 1
📈 Success Rate: 96.2%
```

### Error Logging
Failed uploads are logged to timestamped JSON files:
```json
{
  "summary": {
    "processed": 26,
    "successful": 25,
    "failed": 1,
    "timestamp": "2025-09-12T10:30:00.000Z"
  },
  "errors": [
    {
      "recordId": "541855",
      "fileName": "document.pdf",
      "maximiserId": "101208116074158200544C",
      "error": "File size 40.5MB exceeds limit of 35MB"
    }
  ]
}
```

## 🔒 Security Considerations

- Store credentials in `.env` file (never commit to version control)
- Use Salesforce security tokens
- Implement file size limits
- Validate file types and content
- Use proper Salesforce sharing settings

## 🚨 Limitations

- **File Size**: 35MB per file (Salesforce REST API limit)
- **Rate Limits**: Salesforce API call limits apply
- **Memory**: Large files are loaded into memory for Base64 conversion
- **Network**: Requires stable internet connection

## 🔄 Extending for Other Objects

To add support for new object types:

1. Update `objectConfig.js`:
```javascript
MyCustomObject: {
    objectApiName: 'MyCustomObject__c',
    lookupField: 'Maximiser_ID__c',
    displayNameField: 'Name',
    queryFields: ['Id', 'Name', 'Maximiser_ID__c'],
    description: 'My Custom Object records'
}
```

2. Ensure the target object has the `Maximiser_ID__c` field

3. Run with the new object type:
```javascript
loader.processFiles(clientExportPath, dataFolderPath, 'MyCustomObject');
```

## 🐛 Troubleshooting

### Common Issues

1. **Authentication Failed**
   - Check SF_USERNAME and SF_PASSWORD in .env
   - Ensure security token is appended to password
   - Verify login URL (sandbox vs production)

2. **File Not Found**
   - Check folder structure matches Maximiser_ID__c values
   - Verify filename matching logic
   - Check file permissions

3. **Upload Failed**
   - Verify file size under 35MB
   - Check Salesforce storage limits
   - Ensure proper permissions for ContentDocument creation

4. **No Records Found**
   - Verify Maximiser_ID__c field exists and is populated
   - Check object type configuration
   - Validate ClientExport.txt format

### Debug Mode
Add debugging to any script:
```javascript
const loader = new SalesforceFileLoader();
loader.debug = true; // Enable verbose logging
```

## 📞 Support

For issues or enhancements:
1. Check the error logs for specific failure details
2. Run `testSetup.js` to validate configuration
3. Review Salesforce debug logs for API-related issues
4. Verify data structure matches expected format
