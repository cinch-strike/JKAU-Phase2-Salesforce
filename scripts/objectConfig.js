/**
 * Configuration for different Salesforce object types
 * This allows the same file loader to work with Account, ServiceContract, Opportunity, etc.
 */

const OBJECT_CONFIGS = {
    Account: {
        objectApiName: 'Account',
        lookupField: 'Maximiser_ID__c',
        displayNameField: 'Name',
        queryFields: ['Id', 'Name', 'Maximiser_ID__c'],
        description: 'Account records'
    },
    
    ServiceContract: {
        objectApiName: 'ServiceContract',
        lookupField: 'Maximiser_ID__c', // Assuming this field exists on ServiceContract
        displayNameField: 'Name',
        queryFields: ['Id', 'Name', 'Maximiser_ID__c'],
        description: 'Service Contract records'
    },
    
    Opportunity: {
        objectApiName: 'Opportunity',
        lookupField: 'Maximiser_ID__c', // Assuming this field exists on Opportunity
        displayNameField: 'Name',
        queryFields: ['Id', 'Name', 'Maximiser_ID__c'],
        description: 'Opportunity records'
    }
};

/**
 * Get configuration for a specific object type
 * @param {string} objectType - The object type (Account, ServiceContract, Opportunity)
 * @returns {object} Configuration object
 */
function getObjectConfig(objectType) {
    const config = OBJECT_CONFIGS[objectType];
    if (!config) {
        throw new Error(`Unsupported object type: ${objectType}. Supported types: ${Object.keys(OBJECT_CONFIGS).join(', ')}`);
    }
    return config;
}

/**
 * Get all supported object types
 * @returns {array} Array of supported object type names
 */
function getSupportedObjectTypes() {
    return Object.keys(OBJECT_CONFIGS);
}

/**
 * Validate if an object type is supported
 * @param {string} objectType - The object type to validate
 * @returns {boolean} True if supported, false otherwise
 */
function isObjectTypeSupported(objectType) {
    return OBJECT_CONFIGS.hasOwnProperty(objectType);
}

module.exports = {
    OBJECT_CONFIGS,
    getObjectConfig,
    getSupportedObjectTypes,
    isObjectTypeSupported
};
