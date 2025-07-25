/**
 * @description Apex class to handle Opportunity creation with elevated rights for Field Service users
 * @author Salesforce Developer
 * @date 2025
 */
public without sharing class FSL_OpportunityCreatorController {
    
    /**
     * @description Creates an opportunity with elevated rights
     * @param opportunityName The name of the opportunity
     * @param description The description of the opportunity
     * @param amount The amount of the opportunity
     * @param accountId The Account ID to associate with the opportunity (optional)
     * @return OpportunityResult containing success status and opportunity details
     */
    @AuraEnabled
    public static OpportunityResult createOpportunity(String opportunityName, String description, Decimal amount, String accountId) {
        OpportunityResult result = new OpportunityResult();
        
        try {
            // Validate required fields
            if (String.isBlank(opportunityName)) {
                result.success = false;
                result.errorMessage = 'Opportunity Name is required.';
                return result;
            }
            
            if (amount == null || amount <= 0) {
                result.success = false;
                result.errorMessage = 'Amount must be greater than 0.';
                return result;
            }
            
            // Get default values - Updated for Jani-King specific record type
            String defaultRecordTypeId = getJaniKingOpportunityRecordType();
            String defaultStage = getDefaultOpportunityStage();
            Date defaultCloseDate = Date.today().addDays(30); // Default to 30 days from today
            
            // Create opportunity with elevated rights
            Opportunity newOpp = new Opportunity();
            newOpp.Name = opportunityName;
            newOpp.Description = description;
            newOpp.Amount = amount;
            newOpp.StageName = defaultStage;
            newOpp.CloseDate = defaultCloseDate;
            newOpp.RecordTypeId = defaultRecordTypeId;
            
            // Account ID removed - will be handled separately later
            
            // Set Lead Source to Field Service for tracking
            newOpp.LeadSource = 'Field Service';
            
            // Insert with elevated rights (without sharing)
            Database.SaveResult saveResult = Database.insert(newOpp, false);
            
            if (saveResult.isSuccess()) {
                result.success = true;
                result.opportunityId = saveResult.getId();
                result.opportunityName = newOpp.Name;
                result.message = 'Opportunity created successfully!';
            } else {
                result.success = false;
                result.errorMessage = 'Failed to create opportunity: ' + saveResult.getErrors()[0].getMessage();
            }
            
        } catch (Exception e) {
            result.success = false;
            result.errorMessage = 'An error occurred: ' + e.getMessage();
            System.debug('Error creating opportunity: ' + e.getMessage());
        }
        
        return result;
    }
    
    /**
     * @description Get available stages for opportunity picklist
     * @return List of picklist values for Opportunity Stage
     */
    @AuraEnabled(cacheable=true)
    public static List<PicklistValue> getOpportunityStages() {
        List<PicklistValue> stages = new List<PicklistValue>();
        
        try {
            Schema.DescribeFieldResult fieldResult = Opportunity.StageName.getDescribe();
            List<Schema.PicklistEntry> picklistEntries = fieldResult.getPicklistValues();
            
            for (Schema.PicklistEntry entry : picklistEntries) {
                if (entry.isActive()) {
                    stages.add(new PicklistValue(entry.getValue(), entry.getLabel()));
                }
            }
        } catch (Exception e) {
            System.debug('Error getting opportunity stages: ' + e.getMessage());
        }
        
        return stages;
    }
    
    /**
     * @description Search for accounts by name
     * @param searchTerm The search term to find accounts
     * @return List of matching accounts
     */
    @AuraEnabled
    public static List<Account> searchAccounts(String searchTerm) {
        List<Account> accounts = new List<Account>();
        
        if (String.isNotBlank(searchTerm)) {
            String searchKey = '%' + searchTerm + '%';
            accounts = [
                SELECT Id, Name, BillingCity, BillingState 
                FROM Account 
                WHERE Name LIKE :searchKey 
                ORDER BY Name 
                LIMIT 10
            ];
        }
        
        return accounts;
    }
    
    /**
     * @description Get the Jani-King specific opportunity record type
     * @return Jani-King record type ID
     */
    private static String getJaniKingOpportunityRecordType() {
        try {
            List<RecordType> recordTypes = [
                SELECT Id 
                FROM RecordType 
                WHERE SObjectType = 'Opportunity' 
                AND IsActive = true 
                AND DeveloperName = 'Jani_King_Client_Opportunity'
                LIMIT 1
            ];
            
            if (!recordTypes.isEmpty()) {
                return recordTypes[0].Id;
            }
        } catch (Exception e) {
            System.debug('Error getting Jani-King record type: ' + e.getMessage());
        }
        
        return null;
    }

    /**
     * @description Get the default opportunity record type (fallback method)
     * @return Default record type ID
     */
    private static String getDefaultOpportunityRecordType() {
        try {
            List<RecordType> recordTypes = [
                SELECT Id 
                FROM RecordType 
                WHERE SObjectType = 'Opportunity' 
                AND IsActive = true 
                AND DeveloperName = 'Standard'
                LIMIT 1
            ];
            
            if (!recordTypes.isEmpty()) {
                return recordTypes[0].Id;
            }
        } catch (Exception e) {
            System.debug('Error getting default record type: ' + e.getMessage());
        }
        
        return null;
    }
    
    /**
     * @description Get the default opportunity stage
     * @return Default stage name
     */
    private static String getDefaultOpportunityStage() {
        try {
            Schema.DescribeFieldResult fieldResult = Opportunity.StageName.getDescribe();
            List<Schema.PicklistEntry> picklistEntries = fieldResult.getPicklistValues();
            
            // Return the first active stage
            for (Schema.PicklistEntry entry : picklistEntries) {
                if (entry.isActive()) {
                    return entry.getValue();
                }
            }
        } catch (Exception e) {
            System.debug('Error getting default stage: ' + e.getMessage());
        }
        
        return 'Prospecting'; // Fallback default
    }
    
    /**
     * @description Wrapper class for opportunity creation result
     */
    public class OpportunityResult {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String opportunityId;
        @AuraEnabled public String opportunityName;
        @AuraEnabled public String message;
        @AuraEnabled public String errorMessage;
        
        public OpportunityResult() {
            this.success = false;
        }
    }
    
    /**
     * @description Wrapper class for picklist values
     */
    public class PicklistValue {
        @AuraEnabled public String value;
        @AuraEnabled public String label;
        
        public PicklistValue(String value, String label) {
            this.value = value;
            this.label = label;
        }
    }
}
